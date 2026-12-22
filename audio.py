"""WASAPI capture and streaming speech segmentation at 16 kHz."""
from collections import deque
import queue
import time

import numpy as np
import pyaudiowpatch as pa
import soxr

DEFAULT = "Domyślne wyjście Windows"


def devices():
    with pa.PyAudio() as api:
        rows = [dict(key="", label=DEFAULT, mic=False)]
        for d in api.get_device_info_generator_by_host_api(host_api_type=pa.paWASAPI):
            if d["maxInputChannels"]:
                mic = not d["isLoopbackDevice"]
                rows.append(dict(key=d["name"], label=d["name"].removesuffix(" [Loopback]"),
                                 mic=mic))
        return sorted(rows, key=lambda x: x["mic"])


class Detector:
    def __init__(self):
        from faster_whisper.vad import get_vad_model
        self.model = get_vad_model().session
        self.h = np.zeros((1, 1, 128), np.float32)
        self.c = self.h.copy()
        self.prev = np.zeros(64, np.float32)

    def __call__(self, x):
        buf = np.concatenate((self.prev, x))[None, :]
        self.prev = x[-64:].copy()
        out, self.h, self.c = self.model.run(None, {"input": buf, "h": self.h, "c": self.c})
        return out.item()


class Segmenter:
    def __init__(self, emit, pause=544, limit=12):
        self.vad = Detector()
        self.emit = emit
        self.pause = round(pause / 32)
        self.limit = round(limit / .032)
        self.pre = deque(maxlen=9)
        self.frames = []
        self.silence = self.voice = 0
        self.pending = np.empty(0, np.float32)

    def feed(self, chunk):
        data = np.concatenate((self.pending, chunk))
        end = len(data) // 512 * 512
        self.pending = data[end:].copy()
        for x in data[:end].reshape(-1, 512):
            prob = self.vad(x)
            if not self.frames:
                if prob < .5:
                    self.pre.append(x)
                    continue
                self.frames = list(self.pre)
                self.pre.clear()
            self.frames.append(x)
            if prob >= .35:
                self.voice += 1
                self.silence = 0
            else:
                self.silence += 1
            if (self.silence >= self.pause or len(self.frames) >= self.limit
                    or (len(self.frames) >= .7*self.limit and self.silence >= 5)):
                self.flush()

    def flush(self):
        if self.voice >= 5:
            end = len(self.frames) - max(0, self.silence - 5)
            audio = np.concatenate(self.frames[:end])
            peak = np.max(np.abs(audio))
            if peak > 1e-5:
                self.emit(np.pad(audio * min(12, .92/peak), (0, 3200)))
        self.frames.clear()
        self.silence = self.voice = 0


def capture(key, pause, limit, stop, emit, meter, started):
    seg = Segmenter(emit, pause, limit)
    incoming = queue.Queue(maxsize=180)
    overflow = False

    def callback(data, count, timing, flags):
        nonlocal overflow
        try:
            incoming.put_nowait(data)
        except queue.Full:
            overflow = True
        return None, pa.paContinue

    with pa.PyAudio() as api:
        if not key:
            device = api.get_default_wasapi_loopback()
        else:
            device = next((d for d in api.get_device_info_generator_by_host_api(host_api_type=pa.paWASAPI)
                           if d["name"] == key and d["maxInputChannels"]), None)
            if device is None:
                raise RuntimeError("Urządzenie odłączone. Wybierz inne źródło dźwięku.")
        channels = device["maxInputChannels"]
        rate = int(device["defaultSampleRate"])
        resampler = soxr.ResampleStream(rate, 16000, 1, quality="LQ")
        stream = api.open(format=pa.paFloat32, channels=channels, rate=rate,
                          frames_per_buffer=round(rate*.032), input=True,
                          input_device_index=device["index"], stream_callback=callback)
        try:
            started(device["name"].removesuffix(" [Loopback]"))
            last = 0
            while not stop.is_set():
                try:
                    raw = incoming.get(timeout=.065)
                    x = np.frombuffer(raw, np.float32).reshape(-1, channels).mean(axis=1)
                    data = resampler.resample_chunk(x)
                except queue.Empty:
                    # WASAPI loopback may stop delivering samples when playback ends.
                    if not stream.is_active():
                        raise RuntimeError("Utracono sygnał urządzenia. Uruchom nasłuch ponownie.")
                    data = np.zeros(1024, dtype=np.float32)
                if overflow:
                    raise RuntimeError("Przeciążenie wejścia dźwięku. Uruchom nasłuch ponownie.")
                if len(data):
                    seg.feed(data)
                    now = time.monotonic()
                    if now-last > .045:
                        rms = float(np.sqrt(np.mean(data**2)))
                        meter(min(1., (rms*8)**.5), seg.voice >= 3)
                        last = now
            seg.feed(resampler.resample_chunk(np.empty(0, np.float32), last=True))
            seg.flush()
        finally:
            stream.close()
