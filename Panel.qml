import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell.Io
import Quickshell.Services.UPower
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

Panel {
  id: root
  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }
  moduleName: "omarchy.power"
  ipcTarget: "omarchy.power"
  // manageIpc: false so this panel can own the single IpcHandler the target
  // permits — needed for the togglePercentage method below.
  manageIpc: false
  property var batteryInfo: ({})
  property var health: null
  property var busy: []
  property var profiles: []
  property string activeProfile: ""
  property int profileIndex: 0
  property string activeChargeLimit: ""
  property string focusRow: "profile"
  property string chargeLimitError: ""
  property bool cursorActive: false
  readonly property var batteryService: bar && bar.shell && typeof bar.shell.firstPartyServiceFor === "function"
    ? bar.shell.firstPartyServiceFor("omarchy.battery") : null
  readonly property bool showPercentage: setting("showPercentage", false) === true
  // With the percentage shown the button paints a text block wider than an
  // icon, so the open-panel mark takes the painted width instead of the
  // icon-sized fraction of the slot the fallback assumes.
  readonly property real openPanelIndicatorWidth: showPercentage && !button.vertical ? button.paintedContentWidth : 0
  readonly property bool batteryPresent: {
    var device = UPower.displayDevice
    return !!(device && device.isPresent)
  }
  readonly property bool chargeLimitSupported: root.batteryInfo.limit_supported === "1"
  readonly property bool chargeLimitEnabled: root.activeChargeLimit === "on" || root.activeChargeLimit === "once"
  readonly property real chargeLimitFraction: Model.chargeLimitFraction(root.batteryInfo)
  readonly property string chargeLimitLabel: Model.chargeLimitLabel(root.batteryInfo, Commons.I18n.t, Commons.I18n.formatNumber)
  readonly property bool showTopUpButton: root.chargeLimitSupported && root.chargeLimitEnabled
  readonly property bool toppingUpOnce: root.chargeLimitSupported && root.activeChargeLimit === "once"
  readonly property string sleepShort: Model.formatSleepShort(root.batteryInfo, Commons.I18n.formatNumber)
  readonly property string sleepTooltip: Model.formatSleepTooltip(root.batteryInfo, Commons.I18n.formatNumber)
  readonly property bool sleepLowS0ix: Model.isLowS0ix(root.batteryInfo)

  function upowerStates() {
    return {
      Charging: UPowerDeviceState.Charging,
      Discharging: UPowerDeviceState.Discharging,
      FullyCharged: UPowerDeviceState.FullyCharged,
      PendingCharge: UPowerDeviceState.PendingCharge
    }
  }

  function moveCursor(dx, dy) {
    var next = Model.moveFocus(
      focusRow,
      profileIndex,
      dx,
      dy,
      chargeLimitSupported,
      showTopUpButton,
      profiles.length
    )
    focusRow = next.focusRow
    profileIndex = next.profileIndex
  }

  function activateCursor() {
    if (focusRow === "limit" && chargeLimitSupported) {
      toggleChargeLimit()
      return
    }
    if (focusRow === "topup" && showTopUpButton) {
      toggleTopUpOnce()
      return
    }
    if (profileIndex < 0 || profileIndex >= profiles.length) return
    setProfile(profiles[profileIndex])
  }

  function batteryIcon() {
    var device = UPower.displayDevice
    return Model.batteryIcon(device, root.discharging, upowerStates(), root.chargeRateFresh, root.activeChargeLimit)
  }

  function modeLabel() {
    var device = UPower.displayDevice
    return Model.modeLabel(device, root.discharging, upowerStates(), Commons.I18n.t, root.chargeRateFresh, root.activeChargeLimit)
  }

  function profileIcon(name) {
    return Model.profileIcon(name)
  }

  readonly property bool fullyCharged: {
    var device = UPower.displayDevice
    return device && device.isPresent && device.state === UPowerDeviceState.FullyCharged && !root.chargeThresholdActive
  }
  readonly property bool discharging: {
    var device = UPower.displayDevice
    return !!(device && device.isPresent && UPower.onBattery)
  }
  // False from the moment external power arrives until the battery has had
  // time to report a charge rate measured with it. Some batteries refresh
  // the rate only every half minute, and until then it reads 0 W.
  property bool chargeRateFresh: true
  onDischargingChanged: {
    chargeRateFresh = discharging
    if (discharging) chargeRateSettle.stop()
    else chargeRateSettle.restart()
  }
  Timer {
    id: chargeRateSettle
    interval: 90000
    onTriggered: root.chargeRateFresh = true
  }
  readonly property bool chargeThresholdActive: {
    var device = UPower.displayDevice
    return Model.chargeThresholdActive(device, root.discharging, upowerStates(), root.chargeRateFresh, root.activeChargeLimit)
  }
  readonly property bool batteryFull: fullyCharged || (!root.discharging && batteryFraction >= 1)
  readonly property bool batteryFlowIdle: batteryFull || chargeThresholdActive

  // 0..1 charge level, used by the visual progress bar.
  readonly property real batteryFraction: {
    var d = UPower.displayDevice
    return Model.batteryFraction(d)
  }

  readonly property bool charging: {
    var d = UPower.displayDevice
    return d && d.isPresent && !UPower.onBattery && !root.batteryFlowIdle
  }

  readonly property color batteryFillColor: {
    return root.bar ? root.bar.foreground : Commons.Color.foreground
  }

  // Cute agent-flavored phrases shown in the hero status line, rotated on a
  // timer so the panel feels alive when current is flowing (either direction).
  readonly property var chargingPhrases: [
    Commons.I18n.t("power.chargingPhrase1"),
    Commons.I18n.t("power.chargingPhrase2"),
    Commons.I18n.t("power.chargingPhrase3"),
    Commons.I18n.t("power.chargingPhrase4"),
    Commons.I18n.t("power.chargingPhrase5"),
    Commons.I18n.t("power.chargingPhrase6"),
    Commons.I18n.t("power.chargingPhrase7"),
    Commons.I18n.t("power.chargingPhrase8"),
    Commons.I18n.t("power.chargingPhrase9")
  ]
  readonly property var onBatteryPhrases: [
    Commons.I18n.t("power.dischargingPhrase1"),
    Commons.I18n.t("power.dischargingPhrase2"),
    Commons.I18n.t("power.dischargingPhrase3"),
    Commons.I18n.t("power.dischargingPhrase4"),
    Commons.I18n.t("power.dischargingPhrase5"),
    Commons.I18n.t("power.dischargingPhrase6"),
    Commons.I18n.t("power.dischargingPhrase7"),
    Commons.I18n.t("power.dischargingPhrase8"),
    Commons.I18n.t("power.dischargingPhrase9")
  ]
  property int phraseIndex: 0

  // Whichever list is "active" given the current power state.
  readonly property var activePhrases: {
    if (fullyCharged) return []
    if (charging) return chargingPhrases
    if (discharging) return onBatteryPhrases
    return []
  }
  readonly property bool rotatingPhrases: activePhrases.length > 0

  // The battery script's readings in the current language's digits; the
  // time field already comes translated, so it is shown as it arrives.
  function reading(raw) {
    return Model.localizeReading(raw, Commons.I18n.formatNumber)
  }

  readonly property string heroStatusText: {
    if (chargeThresholdActive && batteryInfo.threshold)
      return Commons.I18n.t("power.holdingAt").arg(root.reading(batteryInfo.threshold))
    if (fullyCharged) return Commons.I18n.t("power.fullyCharged")
    if (rotatingPhrases) return activePhrases[phraseIndex % activePhrases.length]
    return modeLabel()
  }

  // The battery history chart, rebuilt from the battery service's tallies
  // only while the panel is open.
  property var usage: Model.usageChart(null, 0)

  function usageDuration(seconds) {
    var minutes = Math.round(seconds / 60)
    var h = Commons.I18n.formatNumber(Math.floor(minutes / 60))
    var m = Commons.I18n.formatNumber(minutes % 60)
    if (minutes < 60) return Commons.I18n.t("power.durationMinutes").arg(m)
    if (minutes % 60 === 0) return Commons.I18n.t("power.durationHours").arg(h)
    return Commons.I18n.t("power.durationHoursMinutes").arg(h).arg(m)
  }

  function usageTime(seconds) {
    return Qt.locale(Commons.I18n.formatLocale).toString(new Date(seconds * 1000), "HH:mm")
  }

  function profileName(profile) {
    switch (profile) {
      case PowerProfile.PowerSaver: return "power-saver"
      case PowerProfile.Performance: return "performance"
      default: return "balanced"
    }
  }

  property string deferredProfile: ""

  function syncActiveProfile(name, force) {
    if (!name) return
    if (!force && actionProc.running) {
      deferredProfile = name
      return
    }
    activeProfile = name
    if (opened && !cursorActive) {
      var idx = profiles.indexOf(activeProfile)
      if (idx >= 0) profileIndex = idx
    }
  }

  property bool batteryRefreshPending: false

  function refreshBatteryInfo() {
    if (!batteryPresent) return
    if (batteryProc.running) {
      batteryRefreshPending = true
      return
    }
    batteryRefreshPending = false
    batteryProc.running = true
  }

  function refresh() {
    if (!batteryPresent) return

    refreshBatteryInfo()
    healthProc.running = true
    usage = Model.usageChart(batteryService ? batteryService.usage : null, Math.floor(Date.now() / 1000))
    if (profiles.length === 0 && !profilesProc.running) profilesProc.running = true
  }

  function updateBatteryInfo(raw) {
    var next = Model.parseKeyValue(raw)
    // Keep last known good data if a refresh briefly returns nothing — happens
    // around AC plug/unplug events. Avoids the section collapsing mid-transition.
    if (Object.keys(next).length === 0) return
    batteryInfo = next
    if (!limitProc.running && next.limit_state) {
      activeChargeLimit = next.limit_state
    }
    if (next.limit_supported !== "1" && focusRow !== "profile") {
      focusRow = "profile"
    } else if (focusRow === "topup" && !chargeLimitEnabled) {
      focusRow = "limit"
    }
  }

  function updateProfiles(raw) {
    var parsed = Model.parseProfiles(raw, profileIndex)
    // Same guard as battery: preserve the last known profile list across
    // transient empty payloads so the buttons don't blink out.
    if (parsed.profiles.length === 0) return
    profiles = parsed.profiles
    activeProfile = parsed.activeProfile
    profileIndex = parsed.profileIndex
    if (opened && !cursorActive) {
      var idx = profiles.indexOf(activeProfile)
      if (idx >= 0) profileIndex = idx
    }
  }

  function setProfile(profile) {
    if (!profile || actionProc.running) return
    // Reflect the chosen profile immediately; on failure or daemon change, the
    // exit/reactive handlers reconcile back to the true active profile.
    deferredProfile = ""
    activeProfile = profile
    var idx = profiles.indexOf(profile)
    if (idx >= 0) profileIndex = idx
    actionProc.command = ["omarchy-powerprofiles-set", root.discharging ? "battery" : "ac", profile]
    actionProc.running = true
  }

  function setChargeLimit(mode) {
    if (!mode || limitProc.running || !chargeLimitSupported) return
    chargeLimitError = ""
    activeChargeLimit = mode
    if (mode === "off" && focusRow === "topup") focusRow = "limit"
    limitProc.command = ["omarchy-battery-limit", mode]
    limitProc.running = true
  }

  function toggleChargeLimit() {
    setChargeLimit(chargeLimitEnabled ? "off" : "on")
  }

  function toggleTopUpOnce() {
    setChargeLimit(toppingUpOnce ? "on" : "once")
  }

  function togglePercentage() {
    root.settings = Object.assign({}, root.settings, { showPercentage: !root.showPercentage })
    if (root.bar && root.bar.shell) root.bar.shell.updateEntryInline(root.moduleName, root.settings)
  }

  ShellIpc {
    target: "omarchy.power"

    function open() { root.open() }
    function close() { root.close() }
    function show() { root.open() }
    function hide() { root.close() }
    function toggle() { root.toggle() }
    function togglePercentage() { root.togglePercentage() }
  }

  onOpenedChanged: {
    if (opened) {
      if (!batteryPresent) {
        // Deferred: closing here writes the very property whose change
        // is being notified, which QML reports as a binding loop for
        // Panel.opened on every open attempt without a battery.
        Qt.callLater(function() { root.close() })
        return
      }

      if (batteryService && batteryService.activePowerProfile)
        syncActiveProfile(batteryService.activePowerProfile)
      chargeLimitError = ""
      refresh()
      var idx = profiles.indexOf(activeProfile)
      profileIndex = idx >= 0 ? idx : 0
      focusRow = "profile"
      cursorActive = false
    }
  }

  onBatteryPresentChanged: if (!batteryPresent) close()

  visible: batteryPresent
  implicitWidth: batteryPresent ? button.implicitWidth : 0
  implicitHeight: batteryPresent ? button.implicitHeight : 0

  Connections {
    target: PowerProfiles
    function onProfileChanged() { root.syncActiveProfile(root.profileName(PowerProfiles.profile)) }
  }

  Connections {
    target: root.batteryService
    function onActivePowerProfileChanged() {
      if (root.batteryService) root.syncActiveProfile(root.batteryService.activePowerProfile)
    }
    function onChargeLimitSignalsChanged() {
      if (root.opened) root.refresh()
      else root.refreshBatteryInfo()
    }
  }

  Process {
    id: batteryProc
    command: ["omarchy-battery-status", "--shell"]
    stdout: StdioCollector { waitForEnd: true; onStreamFinished: root.updateBatteryInfo(text) }
    onExited: {
      // After the panel's own commands, so they do not show up as busy apps.
      if (root.opened) busyProc.running = true
      if (root.batteryRefreshPending) Qt.callLater(root.refreshBatteryInfo)
    }
  }

  Process {
    id: healthProc
    command: ["bash", "-c", "grep -Hs . /sys/class/power_supply/*/{type,scope,cycle_count,energy_full,energy_full_design,charge_full,charge_full_design,voltage_min_design}"]
    stdout: StdioCollector { onStreamFinished: root.health = Model.parseHealth(text) }
  }

  // CPU time is only a stand-in for power: the screen and GPU are not in it.
  Process {
    id: busyProc
    command: ["sh", "-c", "nproc; LC_ALL=C exec top -bn2 -d1 -w512"]
    stdout: StdioCollector { onStreamFinished: root.busy = Model.busyApps(text, 3) }
  }

  Process {
    id: profilesProc
    command: ["omarchy-powerprofiles-list", "--active-state"]
    stdout: StdioCollector { waitForEnd: true; onStreamFinished: root.updateProfiles(text) }
  }

  Process {
    id: actionProc
    onExited: function(exitCode) {
      var deferred = root.deferredProfile
      root.deferredProfile = ""
      if (exitCode !== 0) {
        if (root.batteryService && root.batteryService.activePowerProfile)
          root.syncActiveProfile(root.batteryService.activePowerProfile, true)
        if (!profilesProc.running) profilesProc.running = true
      } else {
        if (deferred !== "") root.syncActiveProfile(deferred, true)
        if (root.batteryService) root.batteryService.refreshPowerProfile()
        else if (!profilesProc.running) profilesProc.running = true
      }
    }
  }

  Process {
    id: limitProc
    onExited: function(exitCode) {
      if (exitCode !== 0) {
        root.chargeLimitError = Commons.I18n.t("power.chargeLimitFailed")
      } else {
        root.chargeLimitError = ""
      }
      root.refreshBatteryInfo()
    }
  }

  Timer { interval: 5000; running: root.opened; repeat: true; onTriggered: root.refresh() }

  // Rotate the status phrase while the panel is open and we're in a
  // rotating state (charging or on battery). The text swap is wrapped in a
  // fade so the changeover reads as one organism rather than a hard cut.
  Timer {
    id: phraseTimer
    interval: 2800
    running: root.opened && root.rotatingPhrases
    repeat: true
    triggeredOnStart: false
    onTriggered: phraseSwap.restart()
  }

  SequentialAnimation {
    id: phraseSwap
    PropertyAnimation {
      target: panel.loadedContent ? panel.loadedContent.heroStatus : null; property: "opacity"
      to: 0.0; duration: Style.duration(150); easing.type: Easing.OutCubic
    }
    ScriptAction {
      script: {
        var n = root.activePhrases.length
        if (n > 0) root.phraseIndex = (root.phraseIndex + 1) % n
      }
    }
    PropertyAnimation {
      target: panel.loadedContent ? panel.loadedContent.heroStatus : null; property: "opacity"
      to: 1.0; duration: Style.duration(200); easing.type: Easing.OutCubic
    }
  }

  // If we leave a rotating state mid-swap, halt the animation and snap back
  // to full opacity so "FULLY CHARGED" is legible immediately rather than
  // appearing dimmed.
  Connections {
    target: root
    function onRotatingPhrasesChanged() {
      if (!root.rotatingPhrases) {
        phraseSwap.stop()
        if (panel.loadedContent) panel.loadedContent.heroStatus.opacity = 1.0
      }
    }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    hasVisualContent: true
    fixedWidth: vertical ? -1 : pill.implicitWidth + Style.space(8)
    fixedHeight: vertical ? pill.implicitWidth + Style.space(8) : -1
    readonly property real paintedContentWidth: pill.implicitWidth
    tooltipText: ""
    onPressed: function(b) {
      if (!root.batteryPresent) return
      if (b === Qt.RightButton) root.togglePercentage()
      else root.toggle()
    }

    BatteryPill {
      id: pill
      anchors.centerIn: parent
      scale: button.pressScale
      pillHeight: Style.space(14)
      // Stands upright on a side bar, terminal on top.
      rotation: button.vertical ? -90 : 0
      showNumber: root.showPercentage
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened && root.batteryPresent
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(380))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)

    content: PanelKeyCatcher {
      id: keyCatcher
      property alias heroStatus: heroStatus
      anchors.fill: parent
      implicitHeight: column.implicitHeight
      onMoveRequested: function(dx, dy) {
        if (!root.cursorActive) { root.cursorActive = true; return }
        root.moveCursor(dx, dy)
      }
      onActivateRequested: if (root.cursorActive) root.activateCursor()
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }

      Column {
        id: column
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: Style.space(14)

        // ---------- Hero: charge ring · title, status, time and rate ----------
        Row {
          width: parent.width
          spacing: Style.space(18)

          Item {
            id: ring
            width: Style.space(104)
            height: width
            anchors.verticalCenter: parent.verticalCenter
            readonly property real stroke: Style.space(9)
            readonly property bool low: root.discharging && root.batteryFraction <= 0.2
            readonly property color ink: low ? Commons.Color.urgent : root.charging ? Commons.Color.accent : root.batteryFillColor
            property real level: root.batteryFraction
            Behavior on level { NumberAnimation { duration: Style.duration(320); easing.type: Easing.OutCubic } }

            RingArc { sweep: 360; ink: Qt.alpha(root.bar.foreground, 0.12) }
            RingArc {
              sweep: 360 * ring.level
              ink: ring.ink
              // Subtle pulse while charging — visible signal that energy is flowing in.
              SequentialAnimation on opacity {
                running: root.charging && root.opened && !Style.reduceMotion
                loops: Animation.Infinite
                alwaysRunToEnd: true
                NumberAnimation { from: 1.0; to: 0.55; duration: Style.duration(950); easing.type: Easing.InOutSine }
                NumberAnimation { from: 0.55; to: 1.0; duration: Style.duration(950); easing.type: Easing.InOutSine }
              }
            }

            // Marks the charge limit on the ring while it is enforced.
            Item {
              anchors.fill: parent
              rotation: 360 * root.chargeLimitFraction
              visible: root.chargeLimitFraction > 0 && root.activeChargeLimit === "on" && !root.chargeThresholdActive
              Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: -Style.space(2)
                width: Math.max(2, Style.space(3))
                height: ring.stroke + Style.space(4)
                radius: width / 2
                color: root.bar.foreground
              }
            }

            Column {
              anchors.centerIn: parent
              Text {
                anchors.horizontalCenter: parent.horizontalCenter
                textFormat: Text.PlainText
                text: Commons.I18n.formatNumber(Math.round(root.batteryFraction * 100)) + "%"
                color: root.bar.foreground
                font.family: root.bar.fontFamily
                font.pixelSize: Style.font.display
                font.bold: true
              }
              Text {
                anchors.horizontalCenter: parent.horizontalCenter
                textFormat: Text.PlainText
                text: root.batteryIcon()
                color: ring.ink
                font.family: root.bar.fontFamily
                font.pixelSize: Style.font.body
              }
            }
          }

          Column {
            width: parent.width - ring.width - parent.spacing
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(4)

            Text {
              text: Commons.I18n.t("power.battery")
              textFormat: Text.PlainText
              color: root.bar.foreground
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.title
              font.bold: true
              elide: Text.ElideRight
              width: parent.width
            }

            Text {
              id: heroStatus
              textFormat: Text.PlainText
              text: root.heroStatusText
              color: Qt.darker(root.bar.foreground, 1.4)
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.caption
              elide: Text.ElideRight
              width: parent.width
              bottomPadding: Style.space(6)
            }

            InfoPair {
              label: root.chargeThresholdActive ? Commons.I18n.t("power.chargeLimit") : (root.discharging ? Commons.I18n.t("power.timeLeft") : Commons.I18n.t("power.timeToFull"))
              value: root.chargeThresholdActive ? (root.reading(root.batteryInfo.threshold) || "-") : (root.batteryFlowIdle ? "-" : (root.batteryInfo.time || "—"))
            }
            InfoPair {
              label: root.chargeThresholdActive ? Commons.I18n.t("power.batteryState") : (root.discharging ? Commons.I18n.t("power.discharging") : Commons.I18n.t("power.charging"))
              value: root.chargeThresholdActive ? Commons.I18n.t("power.holding") : (root.batteryFull ? "-" : root.reading(root.batteryInfo.rate))
            }
            Item {
              visible: root.sleepShort !== ""
              width: parent.width
              implicitHeight: sleepPair.implicitHeight

              InfoPair {
                id: sleepPair
                label: Commons.I18n.t("power.lastSleep")
                value: root.sleepShort
                valueColor: root.sleepLowS0ix ? Commons.Color.warning : root.bar.foreground
              }

              MouseArea {
                id: sleepMouse
                anchors.fill: parent
                hoverEnabled: true
              }

              PanelToolTip {
                visible: root.sleepTooltip !== "" && sleepMouse.containsMouse
                text: root.sleepTooltip
                fontFamily: root.bar.fontFamily
              }
            }
          }
        }

        // ---------- Shallow-sleep warning ----------
        Column {
          visible: root.sleepLowS0ix
          width: parent.width

          Row {
            visible: root.sleepLowS0ix
            width: parent.width
            spacing: Style.space(6)

            Text {
              id: s0ixWarnIcon
              text: "󰀦"
              textFormat: Text.PlainText
              color: Commons.Color.warning
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.caption
              anchors.verticalCenter: parent.verticalCenter
            }

            Text {
              text: Commons.I18n.t("power.shallowSleep").arg(root.reading(root.batteryInfo.sleep_s0ix))
              textFormat: Text.PlainText
              color: Commons.Color.warning
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.caption
              elide: Text.ElideRight
              width: parent.width - s0ixWarnIcon.implicitWidth - parent.spacing
              anchors.verticalCenter: parent.verticalCenter
            }
          }
        }

        // ---------- Battery health: wear against the design capacity, and cycles ----------
        PanelSeparator {
          visible: root.health !== null
          foreground: root.bar.foreground
        }

        Column {
          id: healthSection
          visible: root.health !== null
          width: parent.width
          spacing: Style.space(8)
          readonly property real percent: root.health ? root.health.percent : 0
          readonly property string grade: Model.healthGrade(percent)
          readonly property color ink: grade === "good" ? Commons.Color.accent : grade === "worn" ? Commons.Color.warning : Commons.Color.urgent

          Item {
            width: parent.width
            implicitHeight: healthHeader.implicitHeight
            PanelSectionHeader {
              id: healthHeader
              text: Commons.I18n.t("power.batteryHealth").toUpperCase()
              foreground: root.bar.foreground
              fontFamily: root.bar.fontFamily
            }
            InfoValue {
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              color: healthSection.ink
              text: Commons.I18n.formatNumber(Math.round(healthSection.percent)) + "% · " + strings.t(healthSection.grade)
            }
          }

          Meter { fraction: healthSection.percent / 100; ink: healthSection.ink; thickness: Style.space(6) }

          InfoPair {
            visible: !!root.health && root.health.design > 0
            label: strings.t("capacity")
            value: root.health ? strings.t("ofNew").replace("%1", Commons.I18n.formatNumber(root.health.full, 1)).replace("%2", Commons.I18n.formatNumber(root.health.design, 1)) : ""
          }
          InfoPair {
            visible: !!root.health && root.health.cycles > 0
            label: strings.t("cycles")
            value: root.health ? Commons.I18n.formatNumber(root.health.cycles) : ""
          }
        }

        // ---------- Last 24 hours: level, external power, screen-on time ----------
        PanelSeparator {
          foreground: root.bar.foreground
        }

        Column {
          id: usageSection
          width: parent.width
          spacing: Style.space(10)

          readonly property int hoveredIndex: chartMouse.containsMouse
            ? Math.max(0, Math.min(23, Math.floor(chartMouse.mouseX / usageChart.slot))) : -1
          readonly property var hovered: hoveredIndex >= 0 ? root.usage.columns[hoveredIndex] : null

          PanelSectionHeader {
            text: Commons.I18n.t("power.batteryHistory")
            foreground: root.bar.foreground
            fontFamily: root.bar.fontFamily
          }

          readonly property bool empty: !root.usage.columns.some(c => c.level >= 0)

          EmptyState {
            visible: usageSection.empty
            width: parent.width
            glyph: "󰄧"
            title: strings.t("none")
          }

          // One column per hour, oldest first in every language: the level as
          // a bar (dimmed where it is only the line between two readings) over
          // a strip for the part of the hour on external power.
          Item {
            id: usageChart
            visible: !usageSection.empty
            width: parent.width
            implicitHeight: levelHeight + Style.space(3) + stripHeight

            readonly property real slot: width / 24
            readonly property int levelHeight: Style.space(36)
            readonly property int stripHeight: Style.space(3)

            Repeater {
              model: root.usage.columns

              Item {
                id: hourColumn
                required property var modelData
                required property int index

                x: Math.round(index * usageChart.slot)
                width: Math.round((index + 1) * usageChart.slot) - x - 1
                height: usageChart.implicitHeight

                Rectangle {
                  visible: usageSection.hoveredIndex === hourColumn.index
                  x: -1
                  y: -Style.space(2)
                  width: parent.width + 2
                  height: parent.height + Style.space(4)
                  radius: Style.space(2)
                  color: Qt.rgba(root.bar.foreground.r, root.bar.foreground.g, root.bar.foreground.b, 0.14)
                }

                Rectangle {
                  visible: hourColumn.modelData.level >= 0
                  width: parent.width
                  height: Math.max(1, Math.round(usageChart.levelHeight * hourColumn.modelData.level / 100))
                  y: usageChart.levelHeight - height
                  radius: 1
                  color: root.bar.foreground
                  opacity: hourColumn.modelData.measured ? 0.9 : 0.3
                }

                Rectangle {
                  y: usageChart.implicitHeight - height
                  width: parent.width
                  height: usageChart.stripHeight
                  color: Qt.rgba(root.bar.foreground.r, root.bar.foreground.g, root.bar.foreground.b, 0.12)

                  Rectangle {
                    width: Math.round(parent.width * hourColumn.modelData.plugged / 3600)
                    height: parent.height
                    color: Style.selectedStateColor(root.bar.foreground, Commons.Color.accent)
                  }
                }
              }
            }

            MouseArea {
              id: chartMouse
              anchors.fill: parent
              hoverEnabled: true
            }

            // Follows the hovered hour: its time and the level's change over it.
            PanelToolTip {
              visible: usageSection.hovered !== null
              delay: 0
              fontFamily: root.bar.fontFamily
              x: Math.max(0, Math.min(usageChart.width - width, (usageSection.hoveredIndex + 0.5) * usageChart.slot - width / 2))
              y: -height - Style.space(6)
              text: {
                var hour = usageSection.hovered
                if (!hour) return ""
                var from = root.usageTime(hour.start)
                var to = root.usageTime(hour.start + 3600)
                // A single-digit change keeps a decimal, unless that decimal is zero.
                var change = Math.abs(hour.change) < 9.95 ? Math.round(hour.change * 10) / 10 : Math.round(hour.change)
                if (hour.level < 0 || change === 0) return Commons.I18n.t("power.usageHourEmpty").arg(from).arg(to)
                return (change > 0 ? Commons.I18n.t("power.usageHourGained") : Commons.I18n.t("power.usageHourUsed"))
                  .arg(from).arg(to).arg(Commons.I18n.formatNumber(Math.abs(change), change % 1 === 0 ? 0 : 1) + "%")
              }
            }
          }

          Row {
            visible: !usageSection.empty
            width: parent.width
            spacing: Style.space(20)

            InfoPair {
              width: (parent.width - parent.spacing) / 2
              label: Commons.I18n.t("power.screenOn")
              value: root.usageDuration(root.usage.screen)
            }

            InfoPair {
              width: (parent.width - parent.spacing) / 2
              label: Commons.I18n.t("power.batteryUsed")
              value: Commons.I18n.formatNumber(Math.round(root.usage.used)) + "%"
            }
          }
        }

        // ---------- Apps using the most CPU right now ----------
        PanelSeparator {
          visible: busySection.visible
          foreground: root.bar.foreground
        }

        Column {
          id: busySection
          // The panel does not scroll: on a short screen the profile buttons matter more.
          visible: panel.availableCardHeight <= 0 || panel.availableCardHeight >= Style.space(740)
          width: parent.width
          spacing: Style.space(8)

          PanelSectionHeader {
            text: strings.t("busy")
            foreground: root.bar.foreground
            fontFamily: root.bar.fontFamily
          }

          // Always three rows tall, so the panel keeps its height as apps come and go.
          Item {
            width: parent.width
            height: busyRows.rowHeight * 3
            InfoLabel { visible: root.busy.length === 0; text: strings.t("idle") }
            Column {
              id: busyRows
              readonly property real rowHeight: Style.space(24)
              width: parent.width
              Repeater {
                model: root.busy
                Item {
                  required property var modelData
                  width: busyRows.width
                  height: busyRows.rowHeight
                  InfoValue { id: appName; width: parent.width - appShare.width - Style.space(8); elide: Text.ElideRight; text: parent.modelData.name }
                  InfoLabel { id: appShare; anchors.right: parent.right; text: Commons.I18n.formatNumber(parent.modelData.share, 1) + "%" }
                  Meter { anchors.top: appName.bottom; anchors.topMargin: Style.space(2); fraction: parent.modelData.share / 100; ink: root.bar.foreground; thickness: Style.space(3) }
                }
              }
            }
          }
        }

        // ---------- Battery saver: charge limit toggle (+ contextual one-time top-up) ----------
        PanelSeparator {
          visible: root.chargeLimitSupported
          foreground: root.bar.foreground
        }

        Column {
          visible: root.chargeLimitSupported
          width: parent.width
          spacing: Style.space(10)

          PanelSectionHeader {
            text: Commons.I18n.t("power.batterySaver")
            foreground: root.bar.foreground
            fontFamily: root.bar.fontFamily
          }

          // The two switches sit as close as the battery stats lines above.
          Column {
            width: parent.width
            spacing: Style.spacing.labelGap

            Item {
              width: parent.width
              implicitHeight: limitLabel.implicitHeight

              InfoLabel {
                id: limitLabel
                text: root.chargeLimitLabel
                elide: Text.ElideRight
                anchors.left: parent.left
                anchors.right: limitSwitch.left
                anchors.rightMargin: Style.space(8)
              }

              ToggleSwitch {
                id: limitSwitch
                checked: root.chargeLimitEnabled
                busy: limitProc.running
                trackHeight: Math.round(limitLabel.font.pixelSize * 1.2)
                cursorPad: Style.space(3)
                hasCursor: root.cursorActive && root.focusRow === "limit"
                foreground: root.bar.foreground
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                onHovered: function(h) {
                  if (h) {
                    root.cursorActive = true
                    root.focusRow = "limit"
                  }
                }
                onToggled: root.toggleChargeLimit()
              }
            }

            // Collapsing container matching the Wi-Fi band pills so toggling the
            // charge limit smoothly slides the section below instead of snapping.
            Item {
              id: topUpClip
              width: parent.width
              // Clip only while collapsing/expanding so topUpSwitch's outer cursor
              // ring isn't trimmed along the right/vertical edges at rest.
              clip: height < topUpRow.implicitHeight
              visible: height > 0
              height: root.showTopUpButton ? topUpRow.implicitHeight : 0
              opacity: root.showTopUpButton ? 1 : 0

              Behavior on height {
                NumberAnimation { duration: Style.duration(140); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
              }
              Behavior on opacity {
                NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic }
              }

              Item {
                id: topUpRow
                width: parent.width
                implicitHeight: topUpLabel.implicitHeight

                InfoLabel {
                  id: topUpLabel
                  text: Commons.I18n.t("power.topUpOnce")
                  font.italic: true
                  elide: Text.ElideRight
                  anchors.left: parent.left
                  anchors.right: topUpSwitch.left
                  anchors.rightMargin: Style.space(8)
                  anchors.verticalCenter: parent.verticalCenter
                }

                ToggleSwitch {
                  id: topUpSwitch
                  checked: root.toppingUpOnce
                  busy: limitProc.running
                  interactive: false
                  cursorRing: true
                  trackHeight: Math.round(limitLabel.font.pixelSize * 1.2)
                  cursorPad: Style.space(3)
                  hasCursor: root.cursorActive && root.focusRow === "topup"
                  foreground: root.bar.foreground
                  anchors.right: parent.right
                  anchors.verticalCenter: parent.verticalCenter
                }

                MouseArea {
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onContainsMouseChanged: {
                    if (containsMouse) {
                      root.cursorActive = true
                      root.focusRow = "topup"
                    }
                  }
                  onClicked: root.toggleTopUpOnce()
                }
              }
            }
          }

          Text {
            visible: root.chargeLimitError !== ""
            text: root.chargeLimitError
            textFormat: Text.PlainText
            color: Commons.Color.urgent
            font.family: root.bar.fontFamily
            font.pixelSize: Style.font.caption
            elide: Text.ElideRight
            width: parent.width
          }
        }

        // ---------- Power profile picker ----------
        PanelSeparator {
          foreground: root.bar.foreground
        }

        Column {
          width: parent.width
          spacing: Style.space(10)

          PanelSectionHeader {
            text: Commons.I18n.t("power.powerProfile")
            foreground: root.bar.foreground
            fontFamily: root.bar.fontFamily
          }

          Row {
            id: profileRow
            width: parent.width
            spacing: Style.space(6)

            readonly property real cellWidth: root.profiles.length > 0
              ? (width - spacing * (root.profiles.length - 1)) / root.profiles.length
              : 0

            Repeater {
              model: root.profiles
              Column {
                id: mode
                required property var modelData
                required property int index
                readonly property bool on: root.activeProfile === modelData
                readonly property bool cursor: root.cursorActive && root.focusRow === "profile" && root.profileIndex === index
                width: profileRow.cellWidth
                spacing: Style.space(6)

                Rectangle {
                  anchors.horizontalCenter: parent.horizontalCenter
                  width: Style.space(40)
                  height: width
                  radius: width / 2
                  color: mode.on ? Commons.Color.accent : Qt.alpha(root.bar.foreground, modeMouse.containsMouse ? 0.22 : 0.12)
                  border.width: mode.cursor ? 2 : 0
                  border.color: root.bar.foreground
                  Text {
                    anchors.centerIn: parent
                    textFormat: Text.PlainText
                    text: root.profileIcon(String(mode.modelData))
                    color: mode.on ? Commons.Color.popups.background : root.bar.foreground
                    font.family: root.bar.fontFamily
                    font.pixelSize: Style.font.title
                  }
                  MouseArea {
                    id: modeMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.setProfile(mode.modelData)
                    onContainsMouseChanged: if (containsMouse) {
                      root.cursorActive = true
                      root.focusRow = "profile"
                      root.profileIndex = mode.index
                    }
                  }
                }
                InfoValue {
                  width: parent.width
                  horizontalAlignment: Text.AlignHCenter
                  elide: Text.ElideRight
                  text: Model.profileLabel(mode.modelData, Commons.I18n.t)
                }
              }
            }
          }
        }
      }
    }
  }

  // Capsule in the style of One UI and end-4's bar: the fill is the charge level, and the
  // number is drawn twice so it stays readable on both sides of the fill edge.
  component BatteryPill: Item {
    id: cell
    property real pillHeight: Style.space(14)
    property bool showNumber: false
    readonly property bool low: root.discharging && root.batteryFraction <= 0.2
    readonly property color ink: low ? Commons.Color.urgent : (root.bar ? root.bar.barForeground : Commons.Color.foreground)
    readonly property color track: Qt.rgba(ink.r, ink.g, ink.b, 0.4)
    readonly property string label: (showNumber ? Commons.I18n.formatNumber(Math.round(root.batteryFraction * 100)) : "")
      + (root.charging ? "\u{F140B}" : "")

    implicitWidth: body.width + nub.width + 1
    implicitHeight: pillHeight
    width: implicitWidth
    height: implicitHeight

    // Track and fill are flattened, then the label is punched out of both.
    Item {
      id: body
      width: Math.round(cell.pillHeight * 2)
      height: cell.pillHeight
      layer.enabled: true
      layer.effect: MultiEffect {
        maskEnabled: true
        maskInverted: true
        maskSource: cutout
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1
      }

      Rectangle { anchors.fill: parent; radius: height * 0.35; color: cell.track }

      // Clipping the full-width capsule keeps the fill's left corners round at low levels.
      Item {
        width: Math.round(body.width * root.batteryFraction)
        height: body.height
        clip: true

        Rectangle { width: body.width; height: body.height; radius: height * 0.35; color: cell.ink }
      }
    }

    PillLabel {
      id: cutout
      width: body.width
      height: body.height
      visible: false
      layer.enabled: true
      text: cell.label
      font.pixelSize: Math.round(cell.pillHeight * 0.78)
    }

    Rectangle {
      id: nub
      anchors.left: body.right
      anchors.leftMargin: 1
      anchors.verticalCenter: body.verticalCenter
      width: Math.max(2, Math.round(cell.pillHeight * 0.14))
      height: Math.round(cell.pillHeight * 0.42)
      radius: width / 2
      color: root.batteryFraction >= 1 ? cell.ink : cell.track
    }
  }

  component RingArc: Shape {
    id: arc
    property real sweep
    property real stroke: Style.space(9)
    property color ink
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeColor: arc.ink
      strokeWidth: arc.stroke
      fillColor: "transparent"
      capStyle: ShapePath.RoundCap
      PathAngleArc {
        centerX: arc.width / 2; centerY: arc.height / 2
        radiusX: (arc.width - arc.stroke) / 2; radiusY: radiusX
        startAngle: -90; sweepAngle: arc.sweep
      }
    }
  }

  component Meter: Rectangle {
    id: meter
    property real fraction
    property color ink
    property real thickness
    width: parent.width
    height: thickness
    radius: height / 2
    color: Qt.alpha(root.bar.foreground, 0.12)
    Rectangle {
      width: parent.width * Math.max(0, Math.min(1, meter.fraction))
      height: parent.height
      radius: height / 2
      color: meter.ink
      Behavior on width { NumberAnimation { duration: Style.duration(320); easing.type: Easing.OutCubic } }
    }
  }

  component PillLabel: Text {
    textFormat: Text.PlainText
    font.family: root.bar ? root.bar.fontFamily : Style.font.family
    font.bold: true
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
  }

  component InfoPair: Row {
    property string label: ""
    property string value: ""
    property color valueColor: root.bar.foreground

    width: parent.width
    spacing: Style.space(8)

    InfoLabel { text: label }
    Item { width: Math.max(0, parent.width - parent.children[0].implicitWidth - parent.children[2].implicitWidth - parent.spacing * 2); height: 1 }
    InfoValue { text: value; color: valueColor }
  }

  component InfoLabel: Text {
    textFormat: Text.PlainText
    color: root.bar.foreground
    opacity: 0.6
    font.family: root.bar.fontFamily
    font.pixelSize: Style.font.bodySmall
  }

  component InfoValue: Text {
    textFormat: Text.PlainText
    color: root.bar.foreground
    font.family: root.bar.fontFamily
    font.pixelSize: Style.font.bodySmall
  }

  // macOS-style empty state: round glyph, one line, optional action.
  component EmptyState: Column {
    id: empty
    property string glyph
    property string title
    property string action: ""
    signal triggered()
    spacing: Style.space(10)
    topPadding: Style.space(16)
    bottomPadding: Style.space(16)

    Rectangle {
      anchors.horizontalCenter: parent.horizontalCenter
      width: Style.space(48)
      height: width
      radius: width / 2
      color: Qt.alpha(root.bar.foreground, 0.1)
      Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: empty.glyph; color: root.bar.foreground; opacity: 0.6; font.family: root.bar.fontFamily; font.pixelSize: Style.font.title }
    }
    Text {
      width: parent.width
      horizontalAlignment: Text.AlignHCenter
      wrapMode: Text.WordWrap
      textFormat: Text.PlainText
      text: empty.title
      color: root.bar.foreground
      opacity: 0.6
      font.family: root.bar.fontFamily
      font.pixelSize: Style.font.body
    }
    Button {
      visible: empty.action !== ""
      anchors.horizontalCenter: parent.horizontalCenter
      text: empty.action
      foreground: root.bar.foreground
      fontFamily: root.bar.fontFamily
      fontSize: Style.font.bodySmall
      bordered: true
      onClicked: empty.triggered()
    }
  }
}
