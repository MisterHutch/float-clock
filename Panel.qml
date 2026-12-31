import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons as Commons

// A floating desktop clock. See README.md for the optional shortcut.
//   omarchy-shell shell toggle io.github.misterhutch.float-clock '{}'
// Left click cycles the styles: 24 h with seconds, 24 h, 12 h, analog.
// Right click shows or hides the date. Esc closes it.
// The style, the date setting and whether it is open are saved in
// ~/.local/state/float-clock.json, so it comes back the same after a login.
// Colors and font come from the Omarchy theme and follow theme changes live.
Item {
  id: root

  readonly property string pluginId: "io.github.misterhutch.float-clock"
  property var shell: null
  property bool opened: false
  property bool closingFromHost: false

  readonly property var styles: ["HH:mm:ss", "HH:mm", "h:mm AP", "analog"]
  property int styleIndex: 0
  property bool showDate: true
  readonly property bool analog: styles[styleIndex] === "analog"
  property date now: new Date()

  // ---- saved state ----------------------------------------------------------
  property bool stateLoaded: false
  property bool wantOpen: false
  property bool restored: false

  readonly property string statePath: Quickshell.env("HOME") + "/.local/state/float-clock.json"
  readonly property int maxStateBytes: 4096

  // Read at most one byte past the limit, so an oversized file is detected
  // without ever being loaded into the shell. Oversized means defaults.
  Process {
    id: stateReader
    running: true
    command: ["timeout", "2", "head", "-c", String(root.maxStateBytes + 1), "--", root.statePath]
    stdout: StdioCollector {
      onStreamFinished: root.applyState(data.byteLength > root.maxStateBytes ? "{}" : text)
    }
  }

  // Only writes. preload is off and text() is never called, because FileView
  // has no size limit when it reads.
  FileView {
    id: stateFile
    path: root.statePath
    preload: false
    atomicWrites: true
    printErrors: false
  }

  function applyState(raw) {
    var s = {}
    try { s = JSON.parse(raw) || {} } catch (e) { s = {} }
    if (Number.isInteger(s.styleIndex) && s.styleIndex >= 0 && s.styleIndex < styles.length) styleIndex = s.styleIndex
    if (typeof s.showDate === "boolean") showDate = s.showDate
    wantOpen = s.open === true
    stateLoaded = true
    restore()
  }

  function saveState() {
    if (!stateLoaded) return
    stateFile.setText(JSON.stringify({ styleIndex: styleIndex, showDate: showDate, open: opened }, null, 2) + "\n")
  }

  // Reopen after a login or shell restart if it was open before. Going through
  // the shell keeps its open/closed bookkeeping right, so the toggle still works.
  function restore() {
    if (restored || !stateLoaded || !shell) return
    restored = true
    if (wantOpen && !opened) Qt.callLater(function() {
      if (shell && typeof shell.summon === "function") shell.summon(pluginId, "{}")
      else open("{}")
    })
  }

  onShellChanged: restore()
  onStyleIndexChanged: saveState()
  onShowDateChanged: saveState()
  onOpenedChanged: saveState()

  function cycleStyle() { styleIndex = (styleIndex + 1) % styles.length }
  function toggleDate() { showDate = !showDate }

  // ---- panel contract -------------------------------------------------------
  function open(payloadJson) {
    closingFromHost = false
    now = new Date()
    window.visible = true
    opened = true
  }

  function close() {
    closingFromHost = true
    window.visible = false
    opened = false
    closingFromHost = false
  }

  function requestClose() {
    if (shell && typeof shell.hide === "function") shell.hide(pluginId)
    else close()
  }

  Timer {
    interval: 1000
    running: window.visible
    repeat: true
    triggeredOnStart: true
    onTriggered: root.now = new Date()
  }

  FloatingWindow {
    id: window
    title: "Float Clock"
    visible: false
    color: Commons.Color.background
    implicitWidth: 340
    implicitHeight: 150
    minimumSize: Qt.size(120, 80)

    onVisibleChanged: {
      if (!visible && !root.closingFromHost) {
        root.opened = false
        if (root.shell && typeof root.shell.hide === "function") root.shell.hide(root.pluginId)
      }
    }

    Item {
      id: content
      anchors.fill: parent
      focus: true
      Keys.onEscapePressed: root.requestClose()
      Keys.onSpacePressed: root.cycleStyle()
      Keys.onPressed: function(event) { if (event.key === Qt.Key_D) { root.toggleDate(); event.accepted = true } }

      readonly property real pad: Math.max(6, Math.min(width, height) * 0.06)
      readonly property real dateHeight: root.showDate ? Math.max(12, Math.min(height * 0.14, width * 0.06)) : 0

      // ---- digital ----
      Column {
        visible: !root.analog
        anchors.centerIn: parent
        spacing: Math.max(2, window.height * 0.03)

        Text {
          textFormat: Text.PlainText
          anchors.horizontalCenter: parent.horizontalCenter
          text: Qt.formatTime(root.now, root.analog ? "HH:mm" : root.styles[root.styleIndex])
          color: Commons.Color.foreground
          font.family: Commons.Style.fontFamily
          font.bold: true
          // Scale with the window: whichever of width or height is tighter wins.
          font.pixelSize: Math.max(14, Math.min(window.height * (root.showDate ? 0.42 : 0.6), window.width / (text.length * 0.66)))
        }

        Text {
          textFormat: Text.PlainText
          visible: root.showDate
          anchors.horizontalCenter: parent.horizontalCenter
          text: root.now.toLocaleDateString(Qt.locale(Commons.I18n.formatLocale), content.width > 225 ? "dddd, d MMMM yyyy" : "ddd d MMM")
          color: Commons.Color.foreground
          opacity: 0.8
          font.family: Commons.Style.fontFamily
          font.pixelSize: Math.max(10, Math.min(window.height * 0.13, window.width / (text.length * 0.62)))
        }
      }

      // ---- analog ----
      Canvas {
        id: face
        visible: root.analog
        readonly property real size: Math.max(40, Math.min(content.width - content.pad * 2, content.height - content.pad * 2 - (root.showDate ? content.dateHeight + content.pad * 0.5 : 0)))
        width: size
        height: size
        anchors.horizontalCenter: parent.horizontalCenter
        y: content.pad + (content.height - content.pad * 2 - size - (root.showDate ? content.dateHeight + content.pad * 0.5 : 0)) / 2
        antialiasing: true

        // Theme colors as plain properties so a theme change triggers a repaint.
        property color fg: Commons.Color.foreground
        property color dim: Commons.Color.muted
        property color hand: Commons.Color.accent
        property color bg: Commons.Color.background
        onFgChanged: requestPaint()
        onDimChanged: requestPaint()
        onHandChanged: requestPaint()
        onBgChanged: requestPaint()
        onSizeChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()
        Connections { target: root; function onNowChanged() { if (face.visible) face.requestPaint() } }

        onPaint: {
          var ctx = getContext("2d")
          var r = size / 2
          ctx.reset()
          ctx.translate(r, r)
          ctx.lineCap = "round"

          // rim
          ctx.beginPath()
          ctx.arc(0, 0, r - Math.max(1, r * 0.03), 0, Math.PI * 2)
          ctx.lineWidth = Math.max(1, r * 0.03)
          ctx.strokeStyle = dim
          ctx.stroke()

          // ticks: long and bold on the hours, short on the minutes
          for (let i = 0; i < 60; i++) {
            let hour = i % 5 === 0
            if (!hour && r < 45) continue
            let a = i * Math.PI / 30
            let outer = r * 0.9
            let inner = hour ? r * (i % 15 === 0 ? 0.72 : 0.78) : r * 0.85
            ctx.beginPath()
            ctx.moveTo(Math.sin(a) * inner, -Math.cos(a) * inner)
            ctx.lineTo(Math.sin(a) * outer, -Math.cos(a) * outer)
            ctx.lineWidth = hour ? Math.max(1.5, r * (i % 15 === 0 ? 0.05 : 0.035)) : Math.max(1, r * 0.015)
            ctx.strokeStyle = hour ? fg : dim
            ctx.stroke()
          }

          var t = root.now
          var s = t.getSeconds()
          var m = t.getMinutes() + s / 60
          var h = (t.getHours() % 12) + m / 60
          function drawHand(angle, length, width, color, tail) {
            ctx.beginPath()
            ctx.moveTo(-Math.sin(angle) * tail, Math.cos(angle) * tail)
            ctx.lineTo(Math.sin(angle) * length, -Math.cos(angle) * length)
            ctx.lineWidth = width
            ctx.strokeStyle = color
            ctx.stroke()
          }
          drawHand(h * Math.PI / 6, r * 0.5, Math.max(2.5, r * 0.08), fg, r * 0.08)
          drawHand(m * Math.PI / 30, r * 0.74, Math.max(2, r * 0.055), fg, r * 0.08)
          drawHand(s * Math.PI / 30, r * 0.8, Math.max(1, r * 0.022), hand, r * 0.16)

          // hub
          ctx.beginPath()
          ctx.arc(0, 0, Math.max(2.5, r * 0.06), 0, Math.PI * 2)
          ctx.fillStyle = hand
          ctx.fill()
          ctx.beginPath()
          ctx.arc(0, 0, Math.max(1, r * 0.025), 0, Math.PI * 2)
          ctx.fillStyle = bg
          ctx.fill()
        }
      }

      Text {
        textFormat: Text.PlainText
        visible: root.analog && root.showDate
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: face.bottom
        anchors.topMargin: content.pad * 0.5
        text: root.now.toLocaleDateString(Qt.locale(Commons.I18n.formatLocale), content.width > 260 ? "ddd d MMMM yyyy" : "ddd d MMM")
        color: Commons.Color.foreground
        opacity: 0.8
        font.family: Commons.Style.fontFamily
        font.pixelSize: Math.max(10, Math.min(content.dateHeight, content.width / (text.length * 0.62)))
      }

      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: function(mouse) {
          if (mouse.button === Qt.RightButton) root.toggleDate()
          else root.cycleStyle()
        }
      }
    }
  }
}
