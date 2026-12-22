"""Run with the four synthetic fixtures from voices.ps1. No playback or microphone."""
import sys
import time
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
import numpy as np
from engine import Engine, ROOT
from audio import Segmenter
from faster_whisper.audio import decode_audio

cases = [("pl", "meeting"), ("en", "10"), ("pl2", "thank"), ("en2", "invoice")]
clips = []
seg = Segmenter(clips.append, pause=864)
seg.feed(np.zeros(32000,np.float32))
assert not clips
for name, _ in cases:
    samples = decode_audio(str(ROOT/"tests"/(name+".wav")))
    for chunk in range(0, len(samples), 947):
        seg.feed(samples[chunk:chunk+947])
    if name!="en2":
        seg.feed(np.zeros(17000,np.float32))
seg.flush()
assert len(clips)==len(cases),len(clips)

engine = Engine()
try:
    engine.start()
    for (name, expected), samples in zip(cases, clips):
        start=time.monotonic()
        lang,text=engine.recognize(samples)
        tr=engine.translate(text,lang)
        print(lang,text,tr, round(time.monotonic()-start,2))
        assert lang==name[:2] and tr and tr.casefold()!=text.casefold()
        english = tr if lang=="pl" else engine.translate(tr, "pl")
        assert expected in english.casefold(), english
    greeting = engine.translate("Good morning.", "en")
    assert greeting != "Good morning." and "morning" in engine.translate(greeting, "pl").lower()
finally:
    engine.close()
print("PASS")
