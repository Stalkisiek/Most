"""Play two quiet synthetic test sentences on the default WASAPI endpoint."""
import sys
import time
import threading
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from app import QApplication, Controller, QQmlApplicationEngine, QUrl, ROOT, QTimer, Qt
from PySide6.QtQuick import QQuickWindow, QQuickItem
from PySide6.QtCore import QPointF
from PySide6.QtTest import QTest

def play():
    import pyaudiowpatch as pa
    import numpy as np
    from faster_whisper.audio import decode_audio
    with pa.PyAudio() as api:
        out = api.get_default_wasapi_device(d_out=True)
        rate = int(out["defaultSampleRate"])
        ch = out["maxOutputChannels"]
        s = api.open(format=pa.paFloat32,channels=ch,rate=rate,output=True,output_device_index=out["index"])
        try:
            for name in ("pl","en2"):
                x = decode_audio(str(ROOT/"tests"/(name+".wav")), sampling_rate=rate)
                x *= .06 / max(abs(x))
                s.write(np.repeat(x,ch).tobytes())
                print("played",name,round(time.monotonic(),2))
                s.write(bytes(rate*ch*4))
        finally:
            s.close()

app = QApplication([])
ctl = Controller()
qml = QQmlApplicationEngine()
qml.rootContext().setContextProperty("backend",ctl)
qml.load(QUrl.fromLocalFile(str(ROOT/"Main.qml")))
win = qml.rootObjects()[0]
btn = win.findChild(QQuickItem, "toggle")
results = []

def click():
    pos = btn.mapToScene(QPointF(btn.width()/2,btn.height()/2)).toPoint()
    QTest.mouseClick(win,Qt.LeftButton,Qt.NoModifier,pos)
def start():
    print("ready")
    ctl.source = ""
    QTimer.singleShot(300, click)
def run(name):
    print("listening",name)
    QTimer.singleShot(500,lambda:threading.Thread(target=play,daemon=True).start())
    QTimer.singleShot(11800,click)
    QTimer.singleShot(12800,finish)
def result(stamp, lang, src, dst):
    print("received",round(time.monotonic(),2),lang)
    results.append((lang,src,dst))
def finish():
    if [r[0] for r in results]==["pl","en"] and "meeting" in results[0][2].lower() and "invoice" in results[1][1].lower():
        print(results)
        win.grabWindow().save(str(ROOT/"tests"/"live.png"))
    app.quit()

ctl.ready.connect(start)
ctl.listening.connect(run)
ctl.stopped.connect(lambda:print("stopped"))
ctl.result.connect(result)
ctl.fatal.connect(print)
ctl.failure.connect(print)
app.aboutToQuit.connect(ctl.close)
ctl.refresh()
ctl.worker.start()
QTimer.singleShot(30000,app.quit)
app.exec()
assert [r[0] for r in results]==["pl","en"]
assert "meeting" in results[0][2].lower() and "invoice" in results[1][1].lower()
assert results[1][2] and "invoice" not in results[1][2].lower()
assert not ctl.reader.is_alive()
print("PASS")
