pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window

ApplicationWindow {
    id: win
    title: "Most — Live Translator"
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
    readonly property int pad: width < 760 ? 10 : 16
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
    readonly property string info: activity || (!loaded ? "Loading models…" : changing ? "Switching audio…" : speech && listening ? "Speech detected" : listening ? "Listening" : "Ready")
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
            // After wrapping settles, keep the translation in view even for long originals.
            Qt.callLater(latest.revealTranslation)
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
        contentItem: Txt { text:ch.displayText; font.pixelSize:ch.font.pixelSize; font.weight:Font.Medium; elide: Text.ElideRight }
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
        spacing: 6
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
        Txt {text:lang.polish?"Polish":"English";font.pixelSize:14;font.weight:Font.DemiBold}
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
                text:win.listening?"Stop":"Listen";enabled:win.loaded && !win.changing && win.sources.length>0;onClicked:win.toggle()}
            Btn {symbol:"expand";hint:"Full window  (F8)";onClicked:win.toggleCompact()}
        }
        Divider {y:52;width:parent.width}
        Flickable {
            id:captions;anchors{left:parent.left;right:parent.right;top:miniBar.bottom;bottom:parent.bottom;margins:12;leftMargin:18}
            clip:true;contentWidth:width;contentHeight:captionPair.height;boundsBehavior:Flickable.StopAtBounds
            ScrollBar.vertical:ScrollBar{}
            Column {
                id:captionPair;width:parent.width-13;spacing:6
                Txt {text:win.current?win.current.original:"";visible:!!win.current;color:win.dim;wrapMode:Text.Wrap;width:parent.width;font.pixelSize:16}
                Txt {text:win.current?win.current.translated:win.listening?"Waiting for speech…":"Start listening to see live captions.";font.pixelSize:24+win.zoom;wrapMode:Text.Wrap;width:parent.width;font.weight:Font.DemiBold}
            }
        }
    }
    Rectangle {
        id: header;visible:!win.compact
        width:parent.width;height:50;color:"white"
        RowLayout {
            anchors.fill:parent;anchors.leftMargin:win.pad;anchors.rightMargin:win.pad;spacing:6
            Image {source:"most.png";sourceSize:Qt.size(64,64);Layout.preferredWidth:29;Layout.preferredHeight:29}
            Txt {text:"Most";font.pixelSize:20;font.weight:Font.Bold;font.letterSpacing:-.6}
            Rectangle {Layout.leftMargin:5;Layout.rightMargin:5;implicitWidth:1;implicitHeight:17;color:win.edge}
            Txt {text:"Live Translator";color:win.dim;font.pixelSize:13}
            Item {Layout.fillWidth:true}
            Rectangle {
                implicitWidth: secure.width+18;implicitHeight:25;radius:13;color:"#e9f8f2"
                Row {id:secure;anchors.centerIn:parent;spacing:6
                    Glyph {name:"lock";px:14;tint:"#14745b";anchors.verticalCenter:parent.verticalCenter}
                    Txt {text:"On device";color:"#14745b";font.pixelSize:12;font.weight:Font.DemiBold}
                }
                ToolTip.visible:securityHover.hovered;ToolTip.text:"Audio and text stay on this computer."
                HoverHandler{id:securityHover}
            }
            Btn {symbol:"compact";hint:"Floating captions  (F8)";onClicked:win.toggleCompact()}
            Btn {symbol:"pin";active:win.pinned;hint:active?"Unpin window":"Always on top";onClicked:{win.pinned=!win.pinned;win.adjustPin()}}
            Btn {symbol:"sliders";hint:"Settings";onClicked:options.open()}
        }
        Divider {width:parent.width;anchors.bottom:parent.bottom}
    }

    ColumnLayout {
        visible:!win.compact
        anchors {top:header.bottom;bottom:parent.bottom;left:parent.left;right:parent.right;margins:win.pad;topMargin:10;bottomMargin:10}
        spacing: 5
        Rectangle {
            id: card
            readonly property int toolbarHeight: 46
            readonly property int audioHeight: 52
            readonly property int textInset: 8
            readonly property int frameHeight: toolbarHeight + audioHeight + 4 + 2 * textInset
            Layout.fillWidth:true
            // Reserve room for two short sentences, then grow for longer translations.
            Layout.preferredHeight: !win.current ? 260
                : Math.max(212, Math.min(Math.round(win.height * .44), frameHeight + Math.ceil(pair.implicitHeight)))
            radius:15;color:"white";border.color:win.edge
            ColumnLayout {
                anchors.fill:parent;anchors.margins:1;spacing:0
                RowLayout {
                    Layout.fillWidth:true;Layout.leftMargin:14;Layout.rightMargin:12;Layout.preferredHeight:card.toolbarHeight;spacing:10
                    Language {polish:mode.currentIndex!==2}
                    Glyph {name:mode.currentIndex===0?"swap":"arrow";tint:win.violet;px:18}
                    Language {polish:mode.currentIndex===2}
                    Item {Layout.fillWidth:true}
                    Choice {
                        id:mode;objectName:"mode"
                        model:["Auto-detect","Polish → English","English → Polish"]
                        Layout.preferredWidth:160;implicitHeight:32;font.pixelSize:13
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
                            width:parent.width;anchors.centerIn:parent;spacing:4
                            Wave {width:Math.min(300,parent.width*.55);height:54;anchors.horizontalCenter:parent.horizontalCenter;running:win.listening||!win.loaded;level:win.loaded?win.volume:.3}
                            Txt {anchors.horizontalCenter:parent.horizontalCenter;text:!win.loaded?"Loading models…":win.listening?(win.activity|| (win.speech?"Speech detected…":"Waiting for speech")):"Ready to translate";font.pixelSize:19;font.weight:Font.DemiBold;font.letterSpacing:-.3}
                            Txt {anchors.horizontalCenter:parent.horizontalCenter;color:win.dim;text:!win.loaded?"Preparing speech recognition and translation.":win.listening?"Your translation will appear after a brief pause.":win.mic?"Click Start listening, then speak into your microphone.":"Click Start listening, then play a conversation on your computer.";font.pixelSize:13}
                        }
                    }
                    Flickable {
                        id:latest;visible:!!win.current;anchors.fill:parent;anchors.margins:card.textInset;anchors.leftMargin:15
                        clip:true;contentWidth:width;contentHeight:pair.height;boundsBehavior:Flickable.StopAtBounds
                        function revealTranslation() {
                            contentY = Math.max(0, Math.min(translationTitle.y, contentHeight - height))
                        }
                        ScrollBar.vertical:ScrollBar {policy: latest.contentHeight > latest.height ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff}
                        Column {
                            id:pair;width:latest.width-9;spacing:3
                            Row {
                                spacing:9
                                Txt {text:win.current?(win.current.code==="pl"?"POLISH":"ENGLISH"):"";font.weight:Font.Bold;color:win.dim;font.pixelSize:11;font.letterSpacing:.7}
                                Txt {text:win.current?win.current.clock:"";color:win.dim;font.pixelSize:11}
                            }
                            Txt {text:win.current?win.current.original:"";font.pixelSize:15+win.zoom/2;color:"#555c76";width:parent.width;wrapMode:Text.Wrap}
                            RowLayout {
                                id:translationTitle
                                width:parent.width
                                Txt {text:win.current?(win.current.code==="en"?"POLISH":"ENGLISH"):"";font.weight:Font.Bold;color:win.violet;font.pixelSize:11;font.letterSpacing:.7}
                                Item {Layout.fillWidth:true}
                                Btn {symbol:"copy";hint:"Copy translation";size:15;implicitHeight:24;onClicked:backend.copy(win.current.translated)}
                            }
                            Txt {text:win.current?win.current.translated:"";width:parent.width;wrapMode:Text.Wrap;font.pixelSize:20+win.zoom;font.weight:Font.DemiBold}
                        }
                    }
                }
                Divider {}
                RowLayout {
                    Layout.fillWidth:true;Layout.preferredHeight:card.audioHeight;Layout.leftMargin:13;Layout.rightMargin:12;spacing:7
                    Glyph {name:win.mic?"mic":"monitor";px:16;tint:win.dim}
                    Txt {text:win.mic?"Microphone":"System audio";font.pixelSize:12;font.weight:Font.DemiBold;color:win.dim}
                    Choice {
                        id:device;objectName:"device"
                        enabled:!win.listening&&!win.changing
                        model:win.sources;textRole:"label";currentIndex:win.chosen
                        Layout.fillWidth:true;Layout.maximumWidth:350;Layout.minimumWidth:135;Layout.preferredWidth:325;implicitHeight:34;font.pixelSize:13
                        leftPadding:10
                        onActivated: {win.chosen=currentIndex;backend.device(win.sources[currentIndex].key)}
                        displayText:win.listening?win.actualDevice:currentText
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
                        Txt {text:win.loaded?win.info:"Loading";color:win.dim;font.pixelSize:13}
                    }
                    Btn {
                        objectName:"toggle";primary:true;danger:win.listening;symbol:win.listening?"stop":"play";Layout.leftMargin:4;implicitHeight:36;size:16
                        text:win.listening?"Stop":"Start listening";hint:"Ctrl + Space"
                        enabled:win.loaded && !win.changing && win.sources.length>0
                        onClicked:win.toggle()
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth:true;spacing:4
            Txt {text:"Previous translations";font.pixelSize:15;font.weight:Font.DemiBold}
            Rectangle {visible:log.count>1;implicitWidth:Math.max(21,n.width+10);implicitHeight:20;radius:10;color:"#eae6ff"
                Txt {id:n;anchors.centerIn:parent;text:Math.max(0,log.count-1);color:win.violet;font.pixelSize:12;font.weight:Font.DemiBold}}
            Item {Layout.fillWidth:true}
            Btn {symbol:"write";text:"Type text";hint:"Ctrl + T";enabled:win.loaded;onClicked:manual.open();fg:win.violet;size:16;implicitHeight:30}
            Btn {symbol:"save";hint:"Save entire conversation as a text file";enabled:log.count>0;onClicked:win.save();size:16;implicitHeight:30}
            Btn {symbol:"trash";hint:"Clear conversation";enabled:log.count>0;onClicked:confirm.open();size:16;implicitHeight:30}
        }
        Rectangle {
            Layout.fillWidth:true;Layout.fillHeight:true;radius:13;color:"white";border.color:win.edge;clip:true
            Row {
                visible:log.count<2;anchors.centerIn:parent;spacing:7
                Glyph {name:"history";tint:"#9196ad";px:18;anchors.verticalCenter:parent.verticalCenter}
                Txt {text:"Earlier translations will appear here.";color:win.dim;font.pixelSize:13}
            }
            ListView {
                id:history;objectName:"history";anchors.fill:parent;anchors.margins:4;clip:true;model:log;boundsBehavior:Flickable.StopAtBounds
                ScrollBar.vertical:ScrollBar{}
                delegate:Item {
                    id:item
                    required property int index
                    required property string clock
                    required property string code
                    required property string original
                    required property string translated
                    // The latest entry stays in the model for export and is shown above.
                    visible:index>0
                    width:history.width;height:index>0 ? Math.max(50,words.height+12) : 0
                    RowLayout {
                        anchors.fill:parent;anchors.leftMargin:11;anchors.rightMargin:9;spacing:13
                        Column {spacing:2
                            Txt {text:item.code==="pl"?"PL → EN":"EN → PL";color:win.violet;font.pixelSize:12;font.weight:Font.DemiBold}
                            Txt {text:item.clock;color:win.dim;font.pixelSize:11}
                        }
                        Column {
                            id:words;spacing:1;Layout.fillWidth:true
                            Txt {text:item.original;wrapMode:Text.Wrap;width:parent.width;color:win.dim;font.pixelSize:13}
                            Txt {text:item.translated;wrapMode:Text.Wrap;width:parent.width;font.weight:Font.DemiBold;font.pixelSize:14}
                        }
                        Btn {symbol:"copy";hint:"Copy translation";size:15;implicitHeight:28;onClicked:backend.copy(item.translated)}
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
                Txt {text:"Settings";font.pixelSize:21;font.weight:Font.DemiBold;Layout.fillWidth:true}
                Btn {symbol:"close";hint:"Close";onClicked:options.close()}
            }
            Divider {}
            RowLayout {
                Txt {text:"Translation text size";Layout.fillWidth:true}
                Choice {model:["Small","Medium","Large","Extra large"];currentIndex:[-4,0,5,10].indexOf(win.zoom);Layout.preferredWidth:164
                    onActivated:{win.zoom=[-4,0,5,10][currentIndex];backend.savePreference("zoom",win.zoom)}}
            }
            RowLayout {
                Txt {text:"Pause between phrases";Layout.fillWidth:true}
                Choice {model:["Short · 0.35 s","Normal · 0.54 s","Long · 0.86 s"];currentIndex:[352,544,864].indexOf(win.gap);Layout.preferredWidth:164
                    enabled:!win.listening;onActivated:{win.gap=[352,544,864][currentIndex];backend.savePreference("pause",win.gap)}}
            }
            RowLayout {
                Txt {text:"Maximum segment length";Layout.fillWidth:true}
                Choice {model:["6 seconds","12 seconds","20 seconds"];currentIndex:[6,12,20].indexOf(win.limit);Layout.preferredWidth:164
                    enabled:!win.listening;onActivated:{win.limit=[6,12,20][currentIndex];backend.savePreference("limit",win.limit)}}
            }
            Txt {visible:win.listening;text:"Stop listening to change how speech is split.";color:win.dim}
            Divider {}
            Txt {text:"Whisper large-v3-turbo   ·   TranslateGemma 4B";font.weight:Font.DemiBold}
            Txt {text:"Closing the window clears your history. Save it as a text file before you close Most.";color:win.dim;wrapMode:Text.Wrap;Layout.fillWidth:true}
            RowLayout {
                Btn {symbol:"refresh";text:"Refresh devices";enabled:!win.listening;framed:true;onClicked:{backend.refresh();win.notify("Device list refreshed")}}
                Item {Layout.fillWidth:true}
                Btn {text:"Done";primary:true;onClicked:options.close()}
            }
        }
    }
    Sheet {
        id:manual;objectName:"manual"
        onOpened:input.forceActiveFocus()
        contentItem:ColumnLayout {
            spacing:16
            Txt {text:"Translate text";font.pixelSize:21;font.weight:Font.DemiBold}
            Choice {id:manualMode;model:["Polish → English","English → Polish"];Layout.fillWidth:true}
            ScrollView {
                Layout.fillWidth:true;Layout.preferredHeight:136;clip:true
                TextArea {
                    id:input;objectName:"manualInput";wrapMode:TextArea.Wrap;placeholderText:"Type or paste text…"
                    color:win.ink;placeholderTextColor:win.dim;selectByMouse:true;font.pixelSize:16;padding:13
                    background:Rectangle {radius:10;color:"#fafaff";border.color:input.activeFocus?win.violet:win.edge}
                }
            }
            RowLayout {
                Txt {text:input.length+" / 700";color:input.length>700?"#bc314c":win.dim;Layout.fillWidth:true}
                Btn {text:"Cancel";onClicked:manual.close()}
                Btn {text:"Translate";objectName:"translate";primary:true;enabled:input.text.trim().length>0 && input.length<=700
                    onClicked:{backend.enqueue(input.text,manualMode.currentIndex===0?"pl":"en");input.clear();manual.close()}}
            }
        }
    }
    Sheet {
        id:confirm
        contentItem:ColumnLayout {
            spacing:16
            Txt {text:"Clear conversation?";font.pixelSize:21;font.weight:Font.DemiBold}
            Txt {text:"This will remove the transcript and all translations.";color:win.dim}
            RowLayout {
                Item {Layout.fillWidth:true}
                Btn {text:"Cancel";onClicked:confirm.close()}
                Btn {text:"Clear";primary:true;danger:true;onClicked:{backend.clear();log.clear();confirm.close()}}
            }
        }
    }
    Sheet {
        id:problemBox
        contentItem:ColumnLayout {
            spacing:15
            Txt {text:"Something went wrong";font.pixelSize:20;font.weight:Font.DemiBold}
            Txt {text:win.problem;Layout.fillWidth:true;wrapMode:Text.Wrap}
            Btn {text:"Close";primary:true;Layout.alignment:Qt.AlignRight;onClicked:problemBox.close()}
        }
    }
    Popup {
        id:snack;anchors.centerIn:Overlay.overlay;padding:15;focus:false
        background:Rectangle {color:"#272941";radius:12}
        contentItem:Txt {id:snackText;color:"white"}
        Timer {id:snackTimer;interval:1800;onTriggered:snack.close()}
    }
}
