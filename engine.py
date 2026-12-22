"""Offline recognition and translation, with a private llama.cpp worker."""
import os
import sys
import time
import secrets
import socket
import subprocess
import http.client
import json
from pathlib import Path
import ctypes
from ctypes import wintypes

ROOT = Path(__file__).resolve().parent
os.environ.update(HF_HUB_OFFLINE="1", HF_HUB_DISABLE_TELEMETRY="1")
bins = list((Path(sys.prefix) / "Lib/site-packages/nvidia").glob("*/bin"))
os.environ["PATH"] = os.pathsep.join([*map(str, bins), os.environ["PATH"]])
_dll_handles = [os.add_dll_directory(str(d)) for d in bins]

from faster_whisper import WhisperModel

def other(lang):
    return "en" if lang == "pl" else "pl"


def bind_lifetime(process):
    # The kernel also closes the worker if the desktop application crashes.
    k = ctypes.WinDLL("kernel32", use_last_error=True)
    k.CreateJobObjectW.restype = wintypes.HANDLE
    job = k.CreateJobObjectW(None, None)
    if not job:
        return None
    h = wintypes.HANDLE(job)
    # JOBOBJECT_EXTENDED_LIMIT_INFORMATION, Win64
    limits = ctypes.create_string_buffer(144)
    ctypes.c_uint32.from_buffer(limits, 16).value = 0x2000
    if (k.SetInformationJobObject(h, 9, limits, len(limits))
            and k.AssignProcessToJobObject(h, wintypes.HANDLE(int(process._handle)))):
        return h
    k.CloseHandle(h)
    return None


class Engine:
    def __init__(self):
        self.proc = self.job = self.asr = None
        self.key = secrets.token_hex(24)

    def start(self):
        with socket.socket() as s:
            s.bind(("127.0.0.1", 0))
            self.port = s.getsockname()[1]
        args = [str(ROOT/"runtime/llama-server.exe"), "-m", str(ROOT/"models/translate.gguf"),
                "--host", "127.0.0.1", "--port", str(self.port),
                "--api-key", self.key, "--no-webui", "-c", "2048",
                "-np", "1", "-ngl", "99", "-t", "8", "--log-disable"]
        self.proc = subprocess.Popen(args, creationflags=subprocess.CREATE_NO_WINDOW,
                                     stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                                     stdin=subprocess.DEVNULL, cwd=ROOT/"runtime")
        self.job = bind_lifetime(self.proc)
        self.asr = WhisperModel(str(ROOT/"models/whisper"), device="cuda",
                                compute_type="float16", local_files_only=True)
        for _ in range(300):
            if self.proc.poll() is not None:
                raise RuntimeError(f"Nie udało się uruchomić TranslateGemma (kod {self.proc.returncode}).")
            try:
                if self.request("GET", "/health")["status"] == "ok":
                    return
            except (OSError, http.client.HTTPException, KeyError):
                pass
            time.sleep(.15)
        raise TimeoutError("Model tłumaczenia nie uruchomił się w wyznaczonym czasie.")

    def request(self, method, route, payload=None):
        conn = http.client.HTTPConnection("127.0.0.1", self.port, timeout=25)
        try:
            conn.request(method, route, json.dumps(payload) if payload else None,
                         {"Content-Type": "application/json", "Authorization": "Bearer "+self.key})
            resp = conn.getresponse()
            result = json.loads(resp.read())
            if resp.status >= 400 and route != "/health":
                raise RuntimeError("Błąd lokalnego modelu tłumaczenia (HTTP %d)." % resp.status)
            return result
        finally:
            conn.close()

    def recognize(self, samples, language=None):
        opts = dict(beam_size=3, temperature=0, condition_on_previous_text=False,
                    without_timestamps=True, task="transcribe", vad_filter=False)
        segments, info = self.asr.transcribe(samples, language=language, **opts)
        lang = info.language
        if lang not in ("en", "pl"):
            probs = dict(info.all_language_probs)
            lang = max(("en", "pl"), key=lambda l: probs.get(l, 0))
            segments, _ = self.asr.transcribe(samples, language=lang, **opts)
        text = " ".join(s.text.strip() for s in segments if s.avg_logprob > -1.35)
        return lang, text.strip()

    def translate(self, text, lang):
        languages = {"en": ("English", "en"), "pl": ("Polish", "pl-PL")}
        src, a = languages[lang]
        dst, b = languages[other(lang)]
        text = text.replace("<start_of_turn>", "").replace("<end_of_turn>", "")
        prompt = (
            "<start_of_turn>user\n"
            f"You are a professional {src} ({a}) to {dst} ({b}) translator. "
            f"Your goal is to accurately convey the meaning and nuances of the original {src} text "
            f"while adhering to {dst} grammar, vocabulary, and cultural sensitivities.\n"
            f"Produce only the {dst} translation, without any additional explanations or commentary. "
            f"Please translate the following {src} text into {dst}:\n\n\n"
            f"{text.strip()}<end_of_turn>\n<start_of_turn>model\n"
        )
        result = self.request("POST", "/completion", {
            "prompt": prompt, "temperature": 0, "n_predict": 320, "cache_prompt": True,
            "stop": ["<end_of_turn>", "<start_of_turn>"]
        })
        translation = result["content"].strip()
        if not translation or result.get("stopped_limit") or result.get("stop_type") == "limit":
            raise RuntimeError("Brak pełnego tłumaczenia. Spróbuj podzielić tekst na krótsze zdania.")
        return translation

    def close(self):
        if self.proc and self.proc.poll() is None:
            self.proc.terminate()
            self.proc.wait(timeout=5)
        if self.job:
            ctypes.windll.kernel32.CloseHandle(self.job)
            self.job = None
        self.asr = None
