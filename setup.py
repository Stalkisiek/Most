"""Prepare the local runtime and verify downloaded weights."""
import hashlib
from pathlib import Path
import subprocess
import zipfile
import concurrent.futures

ROOT = Path(__file__).resolve().parent
whisper = "https://huggingface.co/mobiuslabsgmbh/faster-whisper-large-v3-turbo/resolve/0a363e9161cbc7ed1431c9597a8ceaf0c4f78fcf/"
translation = "https://huggingface.co/mradermacher/translategemma-4b-it-GGUF/resolve/d37868f759d2f817a43d28dd80cf9f982ffa62fd/translategemma-4b-it.Q5_K_M.gguf"
llama = "https://github.com/ggml-org/llama.cpp/releases/download/b13604/llama-b13604-bin-win-cuda-12.4-x64.zip"
files = [
    ("models/translate.gguf", translation, "99427db6ae562d52f63d9d4e87b038692dc2821087088d0fc5c9c4151432f3d1"),
    ("models/whisper/model.bin", whisper+"model.bin", "e76620f83d5f5b69efd3d87e3dc180c1bd21df9fbebacfd4335e5e1efcc018da"),
    ("runtime/llama.zip", llama, "0e3587891f9b253b8741bae25b2d83813d7fda4d412f90b954a412f5ee93d8de"),
] + [("models/whisper/"+name, whisper+name, digest) for name, digest in {
    "config.json": "b0253ea6c0d3bea6b1e19e91a02acfd3b53f4467362efcb5a3e6b16c9b3a9b7e",
    "preprocessor_config.json": "7ccc62c6f2765af1f3b46c00c9b5894426835a05021c8b9c01eecb6dfb542711",
    "tokenizer.json": "297b13372ac43916285644fb9687add3cc62ee2a1adb60da3dc25cc94c1871fd",
    "vocabulary.json": "c69260f2ab26d659b7c398f9a2b2b48ed0df16c3b47d7326782fd9cba71690c1",
}.items()]

def valid(file, expected):
    with file.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest() == expected

def fetch(item):
    path, url, expected = item
    target = ROOT/path
    target.parent.mkdir(parents=True, exist_ok=True)
    tmp = target.with_name(target.name + ".part")
    if not target.exists() or not valid(target, expected):
        print("Downloading", path, flush=True)
        subprocess.run(["curl.exe","--retry","4","--connect-timeout","20","-fsSL","-C","-","-o",str(tmp),url], check=True)
        if not valid(tmp, expected):
            tmp.unlink()
            raise ValueError(f"{path}: SHA-256 checksum mismatch")
        tmp.replace(target)
    print("OK", path, flush=True)
    if path.endswith(".zip"):
        with zipfile.ZipFile(target) as z:
            for info in z.infolist():
                if info.filename.endswith(".dll") or info.filename.endswith("llama-server.exe") or "LICENSE" in info.filename:
                    info.filename = Path(info.filename).name
                    z.extract(info, target.parent)

if __name__ == "__main__":
    with concurrent.futures.ThreadPoolExecutor(5) as pool:
        list(pool.map(fetch, files))
