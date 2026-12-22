"""Most — local live interpreter for Windows."""
import ctypes
import os
import queue
import sys
import threading
import time
import traceback
from pathlib import Path

os.environ["QT_QUICK_CONTROLS_STYLE"] = "Basic"
from PySide6.QtCore import QObject, QSettings, QTimer, QUrl, Signal, Slot, Qt, QLockFile, QLocale
from PySide6.QtGui import QIcon, QImage, QPainter, QColor, QPen
from PySide6.QtWidgets import QApplication, QFileDialog
from PySide6.QtQml import QQmlApplicationEngine

ROOT = Path(__file__).resolve().parent


class Controller(QObject):
    ready = Signal()
    failure = Signal(str)
    devicesChanged = Signal("QVariantList", int)
    listening = Signal(str)
    stopped = Signal()
    level = Signal(float, bool)
    busy = Signal(str)
    result = Signal(str, str, str, str)
    toast = Signal(str)
    fatal = Signal(str)

    def __init__(self):
        super().__init__()
        self.settings = QSettings("MostPL", "Interpreter")
        self.jobs = queue.Queue(maxsize=32)
        self.stop_event = threading.Event()
        self.closing = threading.Event()
        self.source = self.settings.value("source", "")
        self.lang = ""
        self.pause = self.settings.value("pause", 544, int)
        self.limit = self.settings.value("limit", 12, int)
        self.generation = 0
        self.reader = None
        self.worker = threading.Thread(target=self.process, daemon=True)

    @Slot(str, int, result=int)
    def preference(self, name, default):
        return self.settings.value(name, default, int)

    @Slot(str, int)
    def savePreference(self, name, value):
        self.settings.setValue(name, value)
        if name in ("pause", "limit"):
            setattr(self, name, value)

    @Slot()
    def refresh(self):
        try:
            from audio import devices
            entries = devices()
            idx = next((i for i, d in enumerate(entries) if d["key"] == self.source), 0)
            if self.source and not idx:
                self.toast.emit("Device unavailable. Using the default Windows output.")
            self.source = entries[idx]["key"]
            self.devicesChanged.emit(entries, idx)
        except Exception as e:
            self.failure.emit(str(e))

    @Slot(str)
    def device(self, key):
        self.source = key
        self.settings.setValue("source", key)

    @Slot(str)
    def mode(self, code):
        self.lang = code

    @Slot()
    def start(self):
        if self.reader and self.reader.is_alive():
            return
        self.stop_event.clear()
        self.reader = threading.Thread(target=self.record, daemon=True)
        self.reader.start()

    @Slot()
    def stop(self):
        self.stop_event.set()

    def record(self):
        try:
            from audio import capture
            capture(self.source, self.pause, self.limit, self.stop_event,
                    lambda audio: self.enqueue(audio, self.lang),
                    self.level.emit, self.listening.emit)
        except Exception as e:
            self.failure.emit(f"Audio capture failed. Select another device.\n{e}")
        finally:
            self.stopped.emit()

    @Slot(str, str)
    def enqueue(self, payload, language):
        try:
            self.jobs.put_nowait((self.generation, payload, language, time.strftime("%H:%M:%S")))
        except queue.Full:
            self.stop()
            self.failure.emit("The translation queue is full. Listening stopped and one segment was skipped.")

    def process(self):
        engine = None
        try:
            from engine import Engine
            from audio import Detector
            engine = Engine()
            engine.start()
            Detector()
            self.ready.emit()
            while not self.closing.is_set():
                request = self.jobs.get()
                if request is None:
                    break
                gen, payload, lang, stamp = request
                if gen != self.generation:
                    continue
                try:
                    if isinstance(payload, str):
                        text = payload.strip()
                    else:
                        self.busy.emit("Transcribing…")
                        lang, text = engine.recognize(payload, lang or None)
                    if text and gen == self.generation:
                        self.busy.emit("Translating…")
                        translated = engine.translate(text, lang)
                        if gen == self.generation:
                            self.result.emit(stamp, lang, text, translated)
                except Exception as e:
                    self.stop()
                    self.failure.emit("Translation failed. " + str(e))
                finally:
                    self.busy.emit("")
                    payload = request = None
        except Exception as e:
            self.fatal.emit(f"Could not load the models. Close Most and run Repair.cmd.\n{e}")
            traceback.print_exc()
        finally:
            if engine:
                engine.close()

    @Slot()
    def clear(self):
        self.generation += 1

    @Slot(str)
    def copy(self, text):
        QApplication.clipboard().setText(text)
        self.toast.emit("Copied to clipboard")

    @Slot(str)
    def export(self, text):
        name = time.strftime("Most %Y-%m-%d %H-%M.txt")
        path, _ = QFileDialog.getSaveFileName(None, "Save conversation", str(Path.home()/name),
                                              "Text files (*.txt)", options=QFileDialog.DontUseNativeDialog)
        if path:
            try:
                Path(path).write_text(text, encoding="utf-8-sig")
                self.toast.emit("Conversation saved")
            except OSError as e:
                self.failure.emit("Could not save the conversation.\n" + str(e))

    def close(self):
        self.closing.set()
        self.stop()
        if self.reader:
            self.reader.join(1)
        if self.jobs.empty():
            self.jobs.put_nowait(None)
        self.worker.join(4)


def logo():
    img = QImage(256, 256, QImage.Format_ARGB32)
    img.fill(Qt.transparent)
    p = QPainter(img)
    p.setRenderHint(QPainter.Antialiasing)
    p.setPen(Qt.NoPen)
    p.setBrush(QColor("#6049E5"))
    p.drawRoundedRect(0, 0, 256, 256, 70, 70)
    for i, h in enumerate((48, 108, 158, 80, 120, 48)):
        pen = QPen(QColor("#ffffff" if i < 4 else "#9CF4E0"), 18)
        pen.setCapStyle(Qt.RoundCap)
        p.setPen(pen)
        p.drawLine(48+32*i, 128-h//2, 48+32*i, 128+h//2)
    p.end()
    img.save(str(ROOT/"most.png"))
    img.save(str(ROOT/"most.ico"))


def main():
    ctypes.windll.shell32.SetCurrentProcessExplicitAppUserModelID("MostPL.Interpreter")
    QLocale.setDefault(QLocale(QLocale.English, QLocale.UnitedStates))
    app = QApplication(sys.argv)
    app.setApplicationName("Most")
    app.setOrganizationName("MostPL")
    lock = QLockFile(str(ROOT/"most.lock"))
    if not lock.tryLock(100):
        hwnd = ctypes.windll.user32.FindWindowW(None, "Most — Live Translator")
        if hwnd:
            ctypes.windll.user32.ShowWindow(hwnd, 9)
            ctypes.windll.user32.SetForegroundWindow(hwnd)
        return
    if not (ROOT/"most.png").exists():
        logo()
    app.setWindowIcon(QIcon(str(ROOT/"most.png")))
    ctl = Controller()
    qml = QQmlApplicationEngine()
    qml.rootContext().setContextProperty("backend", ctl)
    qml.load(QUrl.fromLocalFile(str(ROOT/"Main.qml")))
    if not qml.rootObjects():
        raise SystemExit(1)
    window = qml.rootObjects()[0]
    ctl.worker.start()
    QTimer.singleShot(100, ctl.refresh)
    app.aboutToQuit.connect(ctl.close)
    app.exec()
    lock.unlock()


if __name__ == "__main__":
    main()
