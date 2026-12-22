import QtQuick
import QtQuick.Layouts

Image {
    property string name
    property string tint: "#5c6275"
    property int px: 19
    sourceSize: Qt.size(px*2,px*2)
    width: px; height: px
    Layout.preferredWidth: px
    Layout.preferredHeight: px
    fillMode: Image.PreserveAspectFit
    readonly property var paths: ({
        pin: "M8 3h8m-7 0v7l-4 4v2h14v-2l-4-4V3m-3 13v6",
        sliders:"M4 6h6m4 0h6M4 12h10m4 0h2M4 18h2m4 0h10M10 4v4m8 2v4M6 16v4",
        lock:"M7 10V7a5 5 0 0 1 10 0v3M5 10h14v11H5zM12 14v3",
        monitor:"M3 4h18v13H3zM8 21h8m-4-4v4",
        mic:"M9 5a3 3 0 0 1 6 0v7a3 3 0 0 1-6 0zM5 11v1a7 7 0 0 0 14 0v-1M12 19v3",
        down:"M6 9l6 6 6-6", swap:"M3 8h17l-4-4M21 16H4l4 4",
        write:"M3 21l5-1L21 7l-4-4L4 16zM14 6l4 4",
        copy:"M8 8h13v13H8zM4 16H3V3h13v1",
        save:"M12 3v12m-5-5 5 5 5-5M4 16v5h16v-5",
        trash:"M3 6h18M9 6V3h6v3M6 6l1 15h10l1-15m-8 4v7m4-7v7",
        play:"M7 4L20 12 7 20Z",stop:"M6 6h12v12H6z",check:"M4 12l5 5L20 6",
        refresh:"M20 6v5h-5m5 0a8 8 0 1 0-2 7",close:"M6 6l12 12M18 6 6 18",
        compact:"M3 5h18v14H3zM7 15h4m3 0h3", expand:"M9 4H4v5m11-5h5v5M4 15v5h5m6 0h5v-5",
        history:"M3 4v6h6m-6 0a9 9 0 1 1 2 8M12 7v5l3 2",
        arrow:"M3 12h17m-6-6 6 6-6 6", sound:"M3 10v4m4-8v12m5-15v18m5-14v10m4-7v4"
    })
    source: "data:image/svg+xml," + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path d="'+(paths[name]||'')+'" fill="'+(name==="play"||name==="stop"?tint:"none")+'" stroke="'+tint+'" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg>')
}
