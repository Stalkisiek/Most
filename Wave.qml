import QtQuick

Canvas {
    id: wave
    property real phase: 0
    property real level: 0
    property bool running: false
    property bool mini: false
    onPhaseChanged: requestPaint()
    onRunningChanged: requestPaint()
    onWidthChanged: requestPaint()
    Timer {
        interval: 42; running: wave.visible && wave.running; repeat: true
        onTriggered: wave.phase += .22
    }
    onPaint: {
        const c = getContext("2d")
        c.clearRect(0,0,width,height)
        const g = c.createLinearGradient(0,0,width,0)
        g.addColorStop(0,"#b2a1ff");g.addColorStop(.33,"#8054ed")
        g.addColorStop(.57,"#554ff4");g.addColorStop(.79,"#249cca");g.addColorStop(1,"#63d5c6")
        c.strokeStyle = g
        c.lineWidth = mini ? 3 : 4
        c.lineCap = "round"
        const count = Math.floor(width / (mini?6:8))
        for (let i=0;i<count;i++){
            const t = i/(count-1)
            const x = 3 + t*(width-6)
            const shape = Math.pow(Math.sin(Math.PI*t),1.85)
            const signal = Math.abs(Math.cos(i*.72 + phase*.6)*.52+Math.sin(i*.39-phase)*.48)
            const amp = running ? (.105 + .9*level) : .93
            const h = Math.max(.25,(height/2-3)*shape*(.12+.88*signal)*amp)
            c.globalAlpha = .38+.62*Math.min(1,shape*3)
            c.beginPath();c.moveTo(x,height/2-h);c.lineTo(x,height/2+h);c.stroke()
        }
    }
}
