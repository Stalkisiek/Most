pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window

ApplicationWindow {
    id: win
    title: "Most — tłumacz rozmów"
    width: 900; height: Math.min(780, Screen.desktopAvailableHeight-64)
    minimumWidth: compact ? 420 : 650; minimumHeight: compact ? 160 : 540
    visible: true
    color: "#f5f6fb"
    font.family: "Segoe UI"
    font.pixelSize: 14
    readonly property color ink: "#191c31"
    readonly property color dim: "#60677e"
    readonly property color violet: "#6046dc"
    readonly property color edge: "#e1e3ee"
    readonly property int pad: width < 760 ? 18 : 30
    property bool loaded: false
    property bool listening: false
    property bool changing: false
    property bool speech: false
    property real volume: 0
    property string activity: ""
    property string actualDevice: ""
    property string problem: ""
    property var sources: []
    property int chosen: 0
    property bool pinned: false
    property bool compact: false
    property size normalSize: Qt.size(900,780)
    property bool wasMaximized: false
    function adjustPin() {
        flags=(compact||pinned) ? flags|Qt.WindowStaysOnTopHint : flags & ~Qt.WindowStaysOnTopHint
        show()
    }
    function toggleCompact() {
        if(!compact) {
            wasMaximized=visibility===Window.Maximized
            if(wasMaximized) showNormal()
            normalSize=Qt.size(width,height)
            compact=true
            width=680; height=226
        } else {
            compact=false
            width=normalSize.width; height=normalSize.height
        }
        adjustPin()
        if(!compact && wasMaximized) showMaximized()
    }
    property int zoom: backend.preference("zoom", 0)
    property int gap: backend.preference("pause",544)
    property int limit: backend.preference("limit",12)
    readonly property bool mic: sources.length>0 && sources[chosen] && sources[chosen].mic
    readonly property string info: activity || (!loaded ? "Wczytywanie modeli…" : changing ? "Zmiana źródła…" : speech && listening ? "Wykryto mowę" : listening ? "Nasłuchuję" : "Gotowy")
    readonly property var current: log.count > 0 ? log.get(0) : null
    ListModel { id: log }
    function toggle() {
        if(changing || !loaded || !sources.length) return
        changing = true
        if(listening) backend.stop()
        else backend.start()
    }
    function save() {
        let lines = []
        for(let i=log.count-1; i>=0; i--) {
            const row = log.get(i)
            lines.push(row.clock+"  "+row.code.toUpperCase()+" → "+(row.code==="pl"?"EN":"PL")+"\n"+row.original+"\n"+row.translated+"\n")
        }
        backend.export(lines.join("\n"))
    }
    function notify(s) { snackText.text = s; snack.open(); snackTimer.restart() }
    Connections {
        target: backend
        function onReady() { win.loaded=true }
        function onDevicesChanged(rows, index) { win.sources=rows; win.chosen=index }
        function onListening(name) { win.actualDevice=name;win.listening=true;win.changing=false }
        function onStopped() { win.listening=false;win.changing=false;win.volume=0;win.speech=false }
        function onLevel(rms, talking) { win.volume=rms;win.speech=talking }
        function onBusy(status) { win.activity=status }
        function onResult(stamp,lang,source,target) {
            log.insert(0,{clock:stamp,code:lang,original:source,translated:target})
            history.positionViewAtBeginning()
            latest.contentY=0
            captions.contentY=0
        }
        function onFailure(message) { win.problem=message; problemBox.open() }
        function onFatal(message) {win.loaded=false;win.problem=message;problemBox.open()}
        function onToast(message) { win.notify(message) }
    }
    Shortcut {sequence:"Ctrl+Space"; onActivated:win.toggle(); enabled: !manual.opened && !options.opened && !confirm.opened && !problemBox.opened}
    Shortcut {sequence:"F8";onActivated:win.toggleCompact();enabled:!manual.opened && !options.opened && !confirm.opened && !problemBox.opened}
    Shortcut {sequence:"Ctrl+T"; onActivated:manual.open(); enabled:!win.compact && win.loaded && !manual.opened && !options.opened && !confirm.opened && !problemBox.opened}
    component Txt: Text {
        color: win.ink
        font.family: "Segoe UI"; font.pixelSize: 14
        textFormat: Text.PlainText
        verticalAlignment: Text.AlignVCenter
    }
    component Btn: AbstractButton {
        id: b
        property string symbol: ""
        property string hint: ""
        property bool primary: false
        property bool danger: false
        property bool framed: false
        property bool active: false
        property int size: 18
        property color fg: primary ? "white" : danger ? "#bc314c" : active ? win.violet : win.dim
        Accessible.name: text || hint
        hoverEnabled: true
        implicitHeight: primary?46:36
        implicitWidth: text ? body.implicitWidth + (primary?38:22) : implicitHeight
        opacity: enabled?1:.42
        ToolTip.visible: hovered && !!hint
        ToolTip.text: hint; ToolTip.delay: 450
        background: Rectangle {
            radius: b.primary?13:10
            color: b.primary ? (b.danger?(b.hovered?"#af2945":"#ca3956"):(b.hovered?"#5034c9":win.violet)) :
                    b.active?"#ede9ff":b.hovered?(b.danger?"#ffedef":"#eeeff7"):b.framed?"white":"transparent"
            border.width: b.visualFocus || b.framed?1:0
            border.color: b.visualFocus ? win.violet : win.edge
            opacity: b.down?.76:1
        }
        contentItem: Item {
            Row {
                id: body; anchors.centerIn: parent; spacing: 8
                Glyph { name:b.symbol; visible:!!b.symbol; tint:b.fg;px:b.size;anchors.verticalCenter:parent.verticalCenter }
                Txt { text:b.text;visible:!!b.text;color:b.fg;font.pixelSize:b.primary?15:14;font.weight:Font.DemiBold;anchors.verticalCenter:parent.verticalCenter }
            }
        }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
    }
    component Divider: Rectangle { color:win.edge;implicitHeight:1;Layout.fillWidth:true }
    component Choice: ComboBox {
        id: ch
        implicitHeight: 38
        leftPadding: 13; rightPadding: 33
        font.family:"Segoe UI"; font.pixelSize:14
        opacity: enabled ? 1 : .6
        contentItem: Txt { text:ch.displayText; font.weight:Font.Medium; elide: Text.ElideRight }
        background: Rectangle {radius:10;color:ch.hovered?"#f7f6ff":"white";border.color:ch.visualFocus||ch.popup.visible?win.violet:win.edge}
        indicator: Glyph { name:"down";px:15;x:ch.width-25;y:(ch.height-height)/2 }
        delegate: ItemDelegate {
            id: entry
            required property int index
            width:ch.popup.width-8; height:37
            contentItem: Txt { text:ch.textAt(entry.index);elide:Text.ElideRight;color:ch.currentIndex===entry.index?win.violet:win.ink }
            background: Rectangle {radius:7;color:entry.hovered || ch.highlightedIndex===entry.index?"#f2efff":"white"}
        }
        palette.mid:"transparent"
        popup.padding:4
        popup.height:Math.min(popup.contentItem.implicitHeight+8,win.height-32)
        popup.background:Rectangle {radius:12;color:"white";border.color:win.edge}
    }
    component Language: Row {
        id: lang
        property bool polish: true
        spacing: 9
        Rectangle {
            width:24;height:17;radius:3;anchors.verticalCenter:parent.verticalCenter
            color:lang.polish?"white":"#254692"
            Canvas {
                anchors.fill:parent
                property bool pl: lang.polish
                onPlChanged:requestPaint()
                onPaint: {
                    const ctx=getContext("2d")
                    ctx.clearRect(0,0,width,height)
                    if(pl){ctx.fillStyle="#e44261";ctx.fillRect(0,8.5,24,8.5)}
                    else {
                        for(const col of ["white","#e64156"]){
                            ctx.strokeStyle=col;ctx.lineWidth=col==="white"?4:1.6
                            ctx.beginPath();ctx.moveTo(0,0);ctx.lineTo(24,17);ctx.moveTo(0,17);ctx.lineTo(24,0);ctx.stroke()
                            ctx.lineWidth=col==="white"?6:3.3
                            ctx.beginPath();ctx.moveTo(12,0);ctx.lineTo(12,17);ctx.moveTo(0,8.5);ctx.lineTo(24,8.5);ctx.stroke()
                        }
                    }
                }
            }
            Rectangle {anchors.fill:parent;radius:3;color:"transparent";border.color:"#18000030"}
        }
        Txt {text:lang.polish?"Polski":"Angielski";font.pixelSize:16;font.weight:Font.DemiBold}
    }

    Rectangle {
        visible:win.compact;anchors.fill:parent;color:"white"
        RowLayout {
            id:miniBar;anchors {left:parent.left;right:parent.right;top:parent.top;leftMargin:14;rightMargin:10}
            height:52;spacing:9
            Image {source:"most.png";Layout.preferredWidth:27;Layout.preferredHeight:27}
            Txt {text:win.current?(win.current.code==="pl"?"PL → EN":"EN → PL"):"PL ⇄ EN";font.weight:Font.Bold;color:win.violet}
            Txt {text:win.info;Layout.fillWidth:true;elide:Text.ElideRight;color:win.dim;font.pixelSize:13}
            Btn {symbol:win.listening?"stop":"play";danger:win.listening;primary:true;implicitHeight:35;size:15
                text:win.listening?"Zatrzymaj":"Nasłuch";enabled:win.loaded && !win.changing && win.sources.length>0;onClicked:win.toggle()}
            Btn {symbol:"expand";hint:"Pełne okno  (F8)";onClicked:win.toggleCompact()}
        }
        Divider {y:52;width:parent.width}
        Flickable {
            id:captions;anchors{left:parent.left;right:parent.right;top:miniBar.bottom;bottom:parent.bottom;margins:12;leftMargin:18}
            clip:true;contentWidth:width;contentHeight:captionPair.height;boundsBehavior:Flickable.StopAtBounds
            ScrollBar.vertical:ScrollBar{}
            Column {
                id:captionPair;width:parent.width-13;spacing:6
                Txt {text:win.current?win.current.original:"";visible:!!win.current;color:win.dim;wrapMode:Text.Wrap;width:parent.width;font.pixelSize:16}
                Txt {text:win.current?win.current.translated:win.listening?"Czekam na wypowiedź…":"Włącz nasłuch, aby wyświetlić napisy.";font.pixelSize:24+win.zoom;wrapMode:Text.Wrap;width:parent.width;font.weight:Font.DemiBold}
            }
        }
    }
    Rectangle {
        id: header;visible:!win.compact
        width:parent.width;height:66;color:"white"
        RowLayout {
            anchors.fill:parent;anchors.leftMargin:win.pad;anchors.rightMargin:win.pad;spacing:10
            Image {source:"most.png";sourceSize:Qt.size(80,80);Layout.preferredWidth:36;Layout.preferredHeight:36}
            Txt {text:"Most";font.pixelSize:24;font.weight:Font.Bold;font.letterSpacing:-.8}
            Rectangle {Layout.leftMargin:7;Layout.rightMargin:7;implicitWidth:1;implicitHeight:21;color:win.edge}
            Txt {text:"Tłumacz rozmów";color:win.dim;font.pixelSize:15}
            Item {Layout.fillWidth:true}
            Rectangle {
                implicitWidth: secure.width+23;implicitHeight:30;radius:15;color:"#e9f8f2"
                Row {id:secure;anchors.centerIn:parent;spacing:6
                    Glyph {name:"lock";px:14;tint:"#14745b";anchors.verticalCenter:parent.verticalCenter}
                    Txt {text:"Lokalnie";color:"#14745b";font.pixelSize:13;font.weight:Font.DemiBold}
                }
                ToolTip.visible:securityHover.hovered;ToolTip.text:"Dźwięk i tekst pozostają na komputerze."
                HoverHandler{id:securityHover}
            }
            Btn {symbol:"compact";hint:"Tryb napisów nad innymi oknami  (F8)";onClicked:win.toggleCompact()}
            Btn {symbol:"pin";active:win.pinned;hint:active?"Odepnij okno":"Zawsze na wierzchu";onClicked:{win.pinned=!win.pinned;win.adjustPin()}}
            Btn {symbol:"sliders";hint:"Ustawienia";onClicked:options.open()}
        }
        Divider {width:parent.width;anchors.bottom:parent.bottom}
    }

    ColumnLayout {
        visible:!win.compact
        anchors {top:header.bottom;bottom:parent.bottom;left:parent.left;right:parent.right;margins:win.pad;topMargin:win.height<620?12:22;bottomMargin:14}
        spacing: 13
        Rectangle {
            id: card
            Layout.fillWidth:true
            Layout.preferredHeight: Math.max(312,Math.min(490,win.height*.535))
            radius:22;color:"white";border.color:win.edge
            ColumnLayout {
                anchors.fill:parent;anchors.margins:1;spacing:0
                RowLayout {
                    Layout.fillWidth:true;Layout.leftMargin:22;Layout.rightMargin:19;Layout.preferredHeight:68;spacing:15
                    Language {polish:mode.currentIndex!==2}
                    Glyph {name:mode.currentIndex===0?"swap":"arrow";tint:win.violet;px:21}
                    Language {polish:mode.currentIndex===2}
                    Item {Layout.fillWidth:true}
                    Choice {
                        id:mode;objectName:"mode"
                        model:["Wykryj język","Polski → angielski","Angielski → polski"]
                        Layout.preferredWidth:175
                        onActivated: backend.mode(["","pl","en"][currentIndex])
                    }
                }
                Divider {}
                Item {
                    Layout.fillWidth:true;Layout.fillHeight:true
                    Rectangle {
                        anchors.fill:parent
                        visible: !win.current
                        gradient:Gradient {GradientStop {position:0;color:"#ffffff"} GradientStop {position:.58;color:"#faf9ff"} GradientStop {position:1;color:"#ffffff"}}
                        Column {
                            width:parent.width;anchors.centerIn:parent;spacing:8
                            Wave {width:Math.min(365,parent.width*.6);height:Math.min(89,card.height*.19);anchors.horizontalCenter:parent.horizontalCenter;running:win.listening||!win.loaded;level:win.loaded?win.volume:.3}
                            Txt {anchors.horizontalCenter:parent.horizontalCenter;text:!win.loaded?"Wczytuję modele…":win.listening?(win.activity|| (win.speech?"Słyszę mowę…":"Czekam na wypowiedź")):"Gotowy do tłumaczenia";font.pixelSize:24;font.weight:Font.DemiBold;font.letterSpacing:-.45}
                            Txt {anchors.horizontalCenter:parent.horizontalCenter;color:win.dim;text:!win.loaded?"Przygotowuję rozpoznawanie mowy i tłumaczenie.":win.listening?"Tłumaczenie pojawi się po krótkiej pauzie.":win.mic?"Włącz nasłuch i powiedz zdanie do mikrofonu.":"Włącz nasłuch i odtwórz rozmowę na komputerze.";font.pixelSize:15}
                        }
                    }
                    Flickable {
                        id:latest;visible:!!win.current;anchors.fill:parent;anchors.margins:15;anchors.leftMargin:25
                        clip:true;contentWidth:width;contentHeight:pair.height;boundsBehavior:Flickable.StopAtBounds
                        ScrollBar.vertical:ScrollBar{}
                        Column {
                            id:pair;width:latest.width-14;spacing:7
                            Row {
                                spacing:12
                                Txt {text:win.current?(win.current.code==="pl"?"POLSKI":"ANGIELSKI"):"";font.weight:Font.Bold;color:win.dim;font.pixelSize:12;font.letterSpacing:1}
                                Txt {text:win.current?win.current.clock:"";color:win.dim;font.pixelSize:12}
                            }
                            Txt {text:win.current?win.current.original:"";font.pixelSize:18+win.zoom/2;color:"#555c76";width:parent.width;wrapMode:Text.Wrap}
                            Item{width:1;height:1}
                            RowLayout {
                                width:parent.width
                                Txt {text:win.current?(win.current.code==="en"?"POLSKI":"ANGIELSKI"):"";font.weight:Font.Bold;color:win.violet;font.pixelSize:12;font.letterSpacing:1}
                                Item {Layout.fillWidth:true}
                                Btn {symbol:"copy";text:"Kopiuj";size:15;implicitHeight:29;onClicked:backend.copy(win.current.translated)}
                            }
                            Txt {text:win.current?win.current.translated:"";width:parent.width;wrapMode:Text.Wrap;font.pixelSize:27+win.zoom;font.weight:Font.DemiBold;lineHeight:1.1}
                        }
                    }
                }
                Divider {}
                RowLayout {
                    Layout.fillWidth:true;Layout.preferredHeight:76;Layout.leftMargin:19;Layout.rightMargin:19;spacing:9
                    Choice {
                        id:device;objectName:"device"
                        enabled:!win.listening&&!win.changing
                        model:win.sources;textRole:"label";currentIndex:win.chosen
                        Layout.fillWidth:true;Layout.maximumWidth:370;Layout.minimumWidth:130;Layout.preferredWidth:350;implicitHeight:44
                        leftPadding:40
                        onActivated: {win.chosen=currentIndex;backend.device(win.sources[currentIndex].key)}
                        displayText:win.listening?win.actualDevice:currentText
                        Glyph {name:win.mic?"mic":"monitor";x:13;anchors.verticalCenter:parent.verticalCenter}
                        ToolTip.visible:hovered;ToolTip.text:displayText
                        popup.width:Math.max(width,415)
                        delegate:ItemDelegate {
                            id:deviceItem
                            required property int index
                            width:device.popup.width-8;height:39
                            contentItem:RowLayout {
                                spacing:10
                                Glyph {name:win.sources[deviceItem.index]?.mic?"mic":"monitor";px:17}
                                Txt {text:device.textAt(deviceItem.index);Layout.fillWidth:true;elide:Text.ElideRight}
                                Glyph {name:"check";visible:deviceItem.index===win.chosen;tint:win.violet;px:16}
                            }
                            background:Rectangle {radius:8;color:deviceItem.hovered||device.highlightedIndex===deviceItem.index?"#f3f1fe":"white"}
                        }
                    }
                    Item {Layout.fillWidth:true;Layout.preferredWidth:5}
                    Wave {mini:true;running:win.listening;level:win.volume;Layout.preferredWidth:66;Layout.preferredHeight:32;visible:win.listening && win.width>790}
                    Row {
                        spacing:7;visible:win.width>735 || !!win.activity
                        Rectangle {width:8;height:8;radius:4;anchors.verticalCenter:parent.verticalCenter;color:win.activity||!win.loaded?"#9473ff":win.listening?"#11a37b":"#a4a9bc"}
                        Txt {text:win.loaded?win.info:"Ładowanie";color:win.dim;font.pixelSize:13}
                    }
                    Btn {
                        objectName:"toggle";primary:true;danger:win.listening;symbol:win.listening?"stop":"play";Layout.leftMargin:6
                        text:win.listening?"Zatrzymaj":"Włącz nasłuch";hint:"Ctrl + Spacja"
                        enabled:win.loaded && !win.changing && win.sources.length>0
                        onClicked:win.toggle()
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth:true;spacing:6
            Txt {text:"Historia rozmowy";font.pixelSize:18;font.weight:Font.DemiBold}
            Rectangle {visible:log.count>0;implicitWidth:Math.max(25,n.width+13);implicitHeight:24;radius:12;color:"#eae6ff"
                Txt {id:n;anchors.centerIn:parent;text:log.count;color:win.violet;font.pixelSize:13;font.weight:Font.DemiBold}}
            Item {Layout.fillWidth:true}
            Btn {symbol:"write";text:"Wpisz tekst";hint:"Ctrl + T";enabled:win.loaded;onClicked:manual.open();fg:win.violet}
            Btn {symbol:"save";hint:"Zapisz rozmowę do pliku TXT";enabled:log.count>0;onClicked:win.save()}
            Btn {symbol:"trash";hint:"Wyczyść rozmowę";enabled:log.count>0;onClicked:confirm.open()}
        }
        Rectangle {
            Layout.fillWidth:true;Layout.fillHeight:true;radius:17;color:"white";border.color:win.edge;clip:true
            Row {
                visible:log.count===0;anchors.centerIn:parent;spacing:10
                Glyph {name:"history";tint:"#9196ad";px:21;anchors.verticalCenter:parent.verticalCenter}
                Txt {text:"Tutaj pojawią się kolejne wypowiedzi i tłumaczenia.";color:win.dim}
            }
            ListView {
                id:history;anchors.fill:parent;anchors.margins:6;clip:true;model:log;boundsBehavior:Flickable.StopAtBounds
                ScrollBar.vertical:ScrollBar{}
                delegate:Item {
                    id:item
                    required property string clock
                    required property string code
                    required property string original
                    required property string translated
                    width:history.width;height:Math.max(79,words.height+30)
                    RowLayout {
                        anchors.fill:parent;anchors.leftMargin:15;anchors.rightMargin:12;spacing:19
                        Column {spacing:5
                            Txt {text:item.code==="pl"?"PL → EN":"EN → PL";color:win.violet;font.pixelSize:13;font.weight:Font.DemiBold}
                            Txt {text:item.clock;color:win.dim;font.pixelSize:12}
                        }
                        Column {
                            id:words;spacing:4;Layout.fillWidth:true
                            Txt {text:item.original;wrapMode:Text.Wrap;width:parent.width;color:win.dim;font.pixelSize:14}
                            Txt {text:item.translated;wrapMode:Text.Wrap;width:parent.width;font.weight:Font.DemiBold;font.pixelSize:16}
                        }
                        Btn {symbol:"copy";hint:"Kopiuj tłumaczenie";onClicked:backend.copy(item.translated)}
                    }
                    Divider {width:parent.width-28;x:14;anchors.bottom:parent.bottom}
                }
            }
        }
    }

    component Sheet: Popup {
        id:sheet
        width:Math.min(win.width-60,490);anchors.centerIn:Overlay.overlay;modal:true;focus:true;padding:24
        background:Rectangle {radius:20;color:"white";border.color:win.edge}
        Overlay.modal:Rectangle {color:"#54191b36"}
    }
    Sheet {
        id:options;objectName:"options"
        contentItem:ColumnLayout {
            spacing:15
            RowLayout {
                Txt {text:"Ustawienia";font.pixelSize:21;font.weight:Font.DemiBold;Layout.fillWidth:true}
                Btn {symbol:"close";hint:"Zamknij";onClicked:options.close()}
            }
            Divider {}
            RowLayout {
                Txt {text:"Rozmiar tłumaczenia";Layout.fillWidth:true}
                Choice {model:["Mały","Standardowy","Duży","Bardzo duży"];currentIndex:[-4,0,5,10].indexOf(win.zoom);Layout.preferredWidth:164
                    onActivated:{win.zoom=[-4,0,5,10][currentIndex];backend.savePreference("zoom",win.zoom)}}
            }
            RowLayout {
                Txt {text:"Pauza między wypowiedziami";Layout.fillWidth:true}
                Choice {model:["Krótka · 0,35 s","Zwykła · 0,54 s","Długa · 0,86 s"];currentIndex:[352,544,864].indexOf(win.gap);Layout.preferredWidth:164
                    enabled:!win.listening;onActivated:{win.gap=[352,544,864][currentIndex];backend.savePreference("pause",win.gap)}}
            }
            RowLayout {
                Txt {text:"Maks. długość fragmentu";Layout.fillWidth:true}
                Choice {model:["6 sekund","12 sekund","20 sekund"];currentIndex:[6,12,20].indexOf(win.limit);Layout.preferredWidth:164
                    enabled:!win.listening;onActivated:{win.limit=[6,12,20][currentIndex];backend.savePreference("limit",win.limit)}}
            }
            Txt {visible:win.listening;text:"Zatrzymaj nasłuch, aby zmienić podział wypowiedzi.";color:win.dim}
            Divider {}
            Txt {text:"Whisper large-v3-turbo   ·   TranslateGemma 4B";font.weight:Font.DemiBold}
            Txt {text:"Historia znika po zamknięciu okna. Możesz ją wcześniej zapisać jako plik tekstowy.";color:win.dim;wrapMode:Text.Wrap;Layout.fillWidth:true}
            RowLayout {
                Btn {symbol:"refresh";text:"Odśwież urządzenia";enabled:!win.listening;framed:true;onClicked:{backend.refresh();win.notify("Odświeżono urządzenia")}}
                Item {Layout.fillWidth:true}
                Btn {text:"Gotowe";primary:true;onClicked:options.close()}
            }
        }
    }
    Sheet {
        id:manual;objectName:"manual"
        onOpened:input.forceActiveFocus()
        contentItem:ColumnLayout {
            spacing:16
            Txt {text:"Tłumaczenie tekstu";font.pixelSize:21;font.weight:Font.DemiBold}
            Choice {id:manualMode;model:["Polski → angielski","Angielski → polski"];Layout.fillWidth:true}
            ScrollView {
                Layout.fillWidth:true;Layout.preferredHeight:136;clip:true
                TextArea {
                    id:input;objectName:"manualInput";wrapMode:TextArea.Wrap;placeholderText:"Wpisz lub wklej zdanie…"
                    color:win.ink;placeholderTextColor:win.dim;selectByMouse:true;font.pixelSize:16;padding:13
                    background:Rectangle {radius:10;color:"#fafaff";border.color:input.activeFocus?win.violet:win.edge}
                }
            }
            RowLayout {
                Txt {text:input.length+" / 700";color:input.length>700?"#bc314c":win.dim;Layout.fillWidth:true}
                Btn {text:"Anuluj";onClicked:manual.close()}
                Btn {text:"Przetłumacz";objectName:"translate";primary:true;enabled:input.text.trim().length>0 && input.length<=700
                    onClicked:{backend.enqueue(input.text,manualMode.currentIndex===0?"pl":"en");input.clear();manual.close()}}
            }
        }
    }
    Sheet {
        id:confirm
        contentItem:ColumnLayout {
            spacing:16
            Txt {text:"Wyczyścić rozmowę?";font.pixelSize:21;font.weight:Font.DemiBold}
            Txt {text:"Usuniesz wszystkie wypowiedzi i tłumaczenia z okna.";color:win.dim}
            RowLayout {
                Item {Layout.fillWidth:true}
                Btn {text:"Anuluj";onClicked:confirm.close()}
                Btn {text:"Wyczyść";primary:true;danger:true;onClicked:{backend.clear();log.clear();confirm.close()}}
            }
        }
    }
    Sheet {
        id:problemBox
        contentItem:ColumnLayout {
            spacing:15
            Txt {text:"Wystąpił problem";font.pixelSize:20;font.weight:Font.DemiBold}
            Txt {text:win.problem;Layout.fillWidth:true;wrapMode:Text.Wrap}
            Btn {text:"Zamknij";primary:true;Layout.alignment:Qt.AlignRight;onClicked:problemBox.close()}
        }
    }
    Popup {
        id:snack;anchors.centerIn:Overlay.overlay;padding:15;focus:false
        background:Rectangle {color:"#272941";radius:12}
        contentItem:Txt {id:snackText;color:"white"}
        Timer {id:snackTimer;interval:1800;onTriggered:snack.close()}
    }
}
