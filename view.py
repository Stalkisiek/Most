from PySide6.QtQuick import QQuickWindow,QQuickItem
from PySide6.QtTest import QTest
from PySide6.QtCore import QPointF
from app import *
app=QApplication([])
ctl=Controller()
qml=QQmlApplicationEngine()
qml.rootContext().setContextProperty("backend",ctl)
qml.load(QUrl.fromLocalFile(str(ROOT/"Main.qml")))
win=qml.rootObjects()[0]
ctl.refresh()
ctl.ready.emit()
def dump(name):
    QTest.qWait(260)
    win.grabWindow().save("tests/"+name+".png")
def click(name):
    obj=win.findChild(QQuickItem,name)
    pt=obj.mapToScene(QPointF(obj.width()/2,obj.height()/2)).toPoint()
    QTest.mouseClick(win,Qt.LeftButton,Qt.NoModifier,pt)
QTest.qWait(400)
assert win.title() == "Most — Live Translator"
assert win.findChild(QQuickItem, "toggle").property("text") == "Start listening"
dump("idle")
click("device")
dump("devices")
QTest.keyClick(win,Qt.Key_Escape)
QTest.qWait(150)
QTest.keyClick(win,Qt.Key_T,Qt.ControlModifier)
dump("manual")
QTest.keyClick(win,Qt.Key_Escape)
ctl.result.emit("11:45:00","pl","OK, 10:00.","Okay, ten o’clock.")
QTest.qWait(200)
dump("active")
QTest.keyClick(win,Qt.Key_F8)
dump("mini")
QTest.keyClick(win,Qt.Key_F8)
QTest.qWait(200)
assert not win.property('compact')
win.resize(650,540)
QTest.qWait(200)
win.findChild(QObject,"options").open()
dump("settings")
win.close()
