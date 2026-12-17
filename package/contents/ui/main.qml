import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as C
import QtQuick.Controls.Material
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as K
import "Api.js" as Api

PlasmoidItem {
    id: root
    property var devices: []
    property int generation: 0
    property var requests: []
    property bool busy: false
    property bool dark: K.Theme.backgroundColor.hslLightness < 0.5
    property color accent: K.Theme.highlightColor
    property int confirmIndex: -1
    property string confirmAction: ""
    property int commandBusyIndex: -1
    property int commandGeneration: 0
    property string powerMessage: ""
    
    property string printerStats: {
        var online = 0, printing = 0
        for (var i = 0; i < devices.length; i++) {
            if (devices[i].serverOnline) online++
            if (devices[i].printing) printing++
        }
        if (devices.length === 0) return i18n("No printers")
        return i18n("%1 OctoPrint servers reachable, %2 printers printing", online, printing)
    }

    function apiErrorMessage(status, error) {
        if (error === "timeout") return i18n("The request timed out.")
        if (error === "network" || status === 0) return i18n("The OctoPrint server could not be reached.")
        if (status === 401) return i18n("The API key was rejected.")
        if (status === 403) return i18n("The API key does not have permission for this operation.")
        if (status === 404) return i18n("The requested OctoPrint API endpoint was not found.")
        if (status >= 500) return i18n("OctoPrint reported a server error.")
        return i18n("Request failed (HTTP %1).", status)
    }

    function formatDuration(seconds) {
        if (seconds === null || seconds === undefined || !isFinite(seconds) || seconds < 0) {
            return i18n("Unknown")
        }
        var minutes = Math.ceil(seconds / 60)
        if (minutes < 60) return i18n("%1 min", minutes)
        return i18n("%1 h %2 min", Math.floor(minutes / 60), minutes % 60)
    }

    function printerStatusText(device) {
        if (!device.printerStateKnown) return i18n("Printer state unknown")
        if (device.printerError) return i18n("Printer error")
        return device.printerConnected ? i18n("Printer connected") : i18n("Printer disconnected")
    }

    function jobStatusText(device) {
        if (device.paused) return i18n("Print paused")
        if (device.printing) return i18n("Printing")
        if (!device.jobStateKnown) return i18n("Print state unknown")
        var state = String(device.jobState || "").toLowerCase()
        if (state.indexOf("error") !== -1) return i18n("Print error")
        if (state.indexOf("offline") !== -1) return i18n("Printer offline")
        return i18n("Available")
    }
    
    property string summary: {
        var a = []
        for (var i = 0; i < devices.length; i++) {
            if (devices[i].printing) {
                a.push(devices[i].progress === null || devices[i].progress === undefined
                       ? devices[i].label
                       : devices[i].label + ' ' + Math.round(devices[i].progress) + '%')
            }
        }

        return a.length ? a.join(' · ') : i18n("3D printers")
    }
    
    Plasmoid.icon: "org.plasma.octoprint"
    toolTipMainText: i18n("OctoPlasma")
    toolTipSubText: summary
    preferredRepresentation: (Plasmoid.formFactor === PlasmaCore.Types.Horizontal || Plasmoid.formFactor === PlasmaCore.Types.Vertical) ? compactRepresentation : fullRepresentation
    
    function reload() {
        generation++
        commandGeneration++
        commandBusyIndex = -1
        var old = requests
        requests = []
        busy = false
        deadline.stop()
        for (var i = 0; i < old.length; i++) old[i].abort()
        
        var a = []
        powerMessage = ""
        try {
            a = JSON.parse(Plasmoid.configuration.printers)
        } catch(e) {
            powerMessage = i18n("The saved printer configuration could not be read.")
        }
        if (!Array.isArray(a)) a = []
        
        devices = a.map(function(p) {
            return {
                label: p.label,
                url: p.url,
                key: p.key,
                camera: p.camera,
                webcamEnabled: p.webcamEnabled !== false,
                smartplugEnabled: p.smartplugEnabled || false,
                smartplugIp: p.smartplugIp || '',
                tempThreshold: p.tempThreshold || 50,
                serverOnline: false,
                state: i18n("Connecting…"),
                progress: null,
                printing: false,
                paused: false,
                jobState: "",
                jobStateKnown: false,
                remaining: null,
                file: '',
                toolActual: null,
                toolTarget: null,
                bedActual: null,
                bedTarget: null,
                printerConnected: false,
                printerStateKnown: false,
                printerError: false,
                apiError: false,
                serverMessage: "",
                plugState: null,
                plugPower: null,
                plugMessage: ""
            }
        })
        refresh()
    }
    
    function refresh() {
        if (busy || commandBusyIndex !== -1 || !devices.length) return
        busy = true
        requests = []
        var token = ++generation
        var left = devices.length * 3
        
        function update(i, kind, s, d, error) {
            if (token !== generation) return
            var a = devices.slice()
            var p = Object.assign({}, a[i])
            
            if (kind === 'server') {
                p.serverOnline = s === 200 && !!d
                p.apiError = s === 401 || s === 403
                p.state = p.serverOnline ? i18n("Server reachable")
                                         : (p.apiError ? i18n("API access denied")
                                                       : i18n("Server unavailable"))
                p.serverMessage = p.serverOnline ? "" : root.apiErrorMessage(s, error)
            } else if (kind === 'job') {
                p.jobStateKnown = s === 200 && !!d
                                    && typeof d.state === "string" && !!d.state.trim()
                if (p.jobStateKnown) {
                    p.jobState = d.state
                    p.paused = /paused|pausing/i.test(p.jobState)
                    p.printing = /printing|paused|pausing/i.test(p.jobState)
                    p.progress = d.progress && typeof d.progress.completion === "number"
                                 ? Math.max(0, Math.min(100, d.progress.completion)) : null
                    p.remaining = d.progress ? d.progress.printTimeLeft : null
                    p.file = d.job && d.job.file ? d.job.file.display || d.job.file.name || '' : ''
                } else {
                    p.jobState = ""
                    p.printing = false
                    p.paused = false
                    p.progress = null
                    p.remaining = null
                    p.file = ''
                }
            } else if (kind === 'printer') {
                if (s === 200 && d) {
                    var state = d.state || {}
                    var flags = state.flags || {}
                    p.printerConnected = flags.operational === true
                    p.printerStateKnown = typeof flags.operational === "boolean"
                    p.printerError = flags.error === true
                    p.printing = p.printing || flags.printing === true || flags.paused === true
                    p.paused = p.paused || flags.paused === true
                    var temperatures = d.temperature || {}
                    p.toolActual = temperatures.tool0 && typeof temperatures.tool0.actual === "number"
                                   ? temperatures.tool0.actual : null
                    p.toolTarget = temperatures.tool0 && typeof temperatures.tool0.target === "number"
                                   ? temperatures.tool0.target : null
                    p.bedActual = temperatures.bed && typeof temperatures.bed.actual === "number"
                                  ? temperatures.bed.actual : null
                    p.bedTarget = temperatures.bed && typeof temperatures.bed.target === "number"
                                  ? temperatures.bed.target : null
                } else {
                    p.printerConnected = false
                    p.printerStateKnown = false
                    p.printerError = false
                    p.toolActual = null
                    p.toolTarget = null
                    p.bedActual = null
                    p.bedTarget = null
                }
            } else if (kind === 'smartplug') {
                if (s === 200 && d) {
                    p.plugState = d.currentState === "on" || d.currentState === "off"
                                  ? d.currentState : "unknown"
                    var meter = d.emeter && d.emeter.get_realtime
                                ? d.emeter.get_realtime : null
                    p.plugPower = meter && typeof meter.power === "number" ? meter.power : null
                    p.plugMessage = p.plugState === "unknown"
                                    ? i18n("The TP-Link plugin could not determine the device state.")
                                    : ""
                } else {
                    p.plugState = "unknown"
                    p.plugMessage = s === 404
                                    ? i18n("The TP-Link Smartplug plugin endpoint was not found.")
                                    : root.apiErrorMessage(s, error)
                }
            }
            
            a[i] = p
            devices = a
            if (--left === 0) {
                busy = false
                requests = []
                deadline.stop()
            }
        }
        
        for (var i = 0; i < devices.length; i++) (function(n) {
            var p = devices[n]
            requests.push(Api.read(p.url + '/api/version', p.key, function(s, d, error) {
                update(n, 'server', s, d, error)
            }))
            requests.push(Api.read(p.url + '/api/job', p.key, function(s, d) { update(n, 'job', s, d) }))
            requests.push(Api.read(p.url + '/api/printer', p.key, function(s, d) { update(n, 'printer', s, d) }))
            
            if (p.smartplugEnabled && p.smartplugIp) {
                requests.push(Api.readSmartplug(p.url, p.key, p.smartplugIp, function(d, s, error) {
                    update(n, 'smartplug', s, d)
                    if (error && token === generation) {
                        var a = devices.slice()
                        var item = Object.assign({}, a[n])
                        item.plugMessage = s === 404
                                           ? i18n("The TP-Link Smartplug plugin endpoint was not found.")
                                           : root.apiErrorMessage(s, error)
                        a[n] = item
                        devices = a
                    }
                }))
                left++
            }
        })(i)
        
        if (busy) deadline.restart()
    }
    
    function toggleSmartplug(index, action) {
        if (index < 0 || index >= devices.length) return
        var p = devices[index]
        if (!p.smartplugIp || !p.serverOnline || commandBusyIndex !== -1) return

        var commandToken = ++commandGeneration
        commandBusyIndex = index
        powerMessage = ""

        function finishCommand(success, state, detail) {
            if (commandToken !== commandGeneration || index !== commandBusyIndex) return
            commandBusyIndex = -1
            if (success) {
                var a = devices.slice()
                var item = Object.assign({}, a[index])
                item.plugState = state
                item.plugMessage = ""
                a[index] = item
                devices = a
            } else {
                var message = detail === "state-mismatch"
                             ? i18n("The plug did not report the requested power state.")
                             : root.apiErrorMessage(typeof detail === "number" ? detail : 0, detail)
                var next = devices.slice()
                var current = Object.assign({}, next[index])
                current.plugMessage = message
                next[index] = current
                devices = next
            }
        }

        function sendCommand() {
            Api.controlSmartplug(p.url, p.key, p.smartplugIp, action, finishCommand)
        }

        if (action === "turn_off") {
            Api.checkPowerOffSafety(p.url, p.key, p.tempThreshold, function(safe, reason) {
                if (commandToken !== commandGeneration || index !== commandBusyIndex) return
                if (!safe) {
                    commandBusyIndex = -1
                    var safetyMessage = reason === "print-active"
                                        ? i18n("Power-off is blocked while a print is running or paused.")
                                        : (reason === "temperature-high"
                                           ? i18n("Power-off is blocked while a heater is hot or still targeting heat.")
                                           : (reason === "printer-disconnected"
                                              ? i18n("Power-off is blocked because the printer is disconnected.")
                                              : (typeof reason === "number"
                                                 ? root.apiErrorMessage(reason, "")
                                                 : (reason === "timeout" || reason === "network"
                                                    ? root.apiErrorMessage(0, reason)
                                                    : i18n("Power-off is blocked because the printer state or temperatures are unknown.")))))
                    var a = devices.slice()
                    var item = Object.assign({}, a[index])
                    item.plugMessage = safetyMessage
                    a[index] = item
                    devices = a
                    return
                }
                sendCommand()
            })
        } else {
            sendCommand()
        }
    }
    
    C.Dialog {
        id: confirmDialog
        title: i18n("Confirm power off")
        parent: fullRepresentation
        x: (parent.width - width) / 2
        y: (parent.height - height) / 2
        modal: true
        
        C.Label {
            text: i18n("Power off %1? OctoPlasma will recheck the printer state and temperatures before sending the command.",
                       root.confirmIndex >= 0 && root.confirmIndex < root.devices.length
                       ? root.devices[root.confirmIndex].label : "")
            wrapMode: Text.WordWrap
        }
        
        standardButtons: C.Dialog.Ok | C.Dialog.Cancel
        onAccepted: {
            if (root.confirmIndex >= 0) root.toggleSmartplug(root.confirmIndex, root.confirmAction)
            root.confirmIndex = -1
            root.confirmAction = ""
        }
        onRejected: {
            root.confirmIndex = -1
            root.confirmAction = ""
        }
    }
    
    compactRepresentation: Item {
        implicitWidth: 32
        implicitHeight: 32
        K.Icon {
            anchors.fill: parent
            anchors.margins: K.Units.smallSpacing
            source: Qt.resolvedUrl("../images/scalable/apps/org.plasma.octoprint.svg")
        }
        MouseArea {
            anchors.fill: parent
            onClicked: root.expanded = !root.expanded
        }
    }
    
    fullRepresentation: ColumnLayout {
        Layout.minimumWidth: 300
        Layout.minimumHeight: 0
        Layout.preferredWidth: 380
        spacing: K.Units.largeSpacing
        
        // Header avec titre et bouton refresh
        Rectangle {
            Layout.fillWidth: true
            height: 48
            color: K.Theme.backgroundColor
            radius: K.Units.smallSpacing
            border.color: K.Theme.disabledTextColor
            border.width: 1
            
            RowLayout {
                anchors.fill: parent
                anchors.margins: K.Units.mediumSpacing
                spacing: K.Units.mediumSpacing
                
                // OctoPlasma logo
                K.Icon {
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 32
                    source: Qt.resolvedUrl("../images/scalable/apps/org.plasma.octoprint.svg")
                }
                
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    
                    C.Label {
                        text: i18n("OctoPlasma")
                        font.bold: true
                        font.pixelSize: 12
                        color: root.accent
                    }
                    
                    C.Label {
                        text: root.printerStats
                        font.pixelSize: 10
                        opacity: 0.7
                    }
                }
                
                Item { Layout.fillWidth: true }
                
                C.ToolButton {
                    icon.name: root.busy ? "process-working" : "view-refresh"
                    onClicked: root.refresh()
                    enabled: !root.busy && root.commandBusyIndex === -1
                    display: C.AbstractButton.IconOnly
                    ToolTip.text: i18n("Refresh")
                    ToolTip.visible: hovered
                    ToolTip.delay: 500
                }
            }
        }
        
        K.InlineMessage {
            Layout.fillWidth: true
            text: root.powerMessage
            type: K.MessageType.Error
            visible: !!text
            showCloseButton: false
        }

        C.Label {
            visible: !root.devices.length
            text: i18n("No printers configured. Add printers in the widget settings.")
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
            Layout.topMargin: 20
            horizontalAlignment: Text.AlignHCenter
            opacity: 0.6
        }
        
        C.ScrollView {
            id: scroll
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: availableWidth
            C.ScrollBar.vertical.policy: C.ScrollBar.AsNeeded
            
            ColumnLayout {
                width: scroll.availableWidth
                spacing: 10
                
                Repeater {
                    model: root.devices.length
                    delegate: Rectangle {
                        id: card
                        required property int index
                        readonly property var modelData: root.devices[index] || ({})
                        property int frame: 0
                        readonly property string cameraUrl: card.modelData.camera
                                                             || Api.defaultSnapshotUrl(card.modelData.url)
                        Layout.fillWidth: true
                        implicitHeight: body.implicitHeight + 20
                        radius: K.Units.smallSpacing
                        color: K.Theme.alternateBackgroundColor
                        border.color: K.Theme.disabledTextColor
                        border.width: 1.5
                        
                        ColumnLayout {
                            id: body
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: K.Units.mediumSpacing
                            spacing: K.Units.mediumSpacing
                            
                            // Header: Titre + État
                            RowLayout {
                                spacing: 8
                                
                                K.Icon {
                                    source: card.modelData.serverOnline ? "emblem-ok-symbolic" : "dialog-error-symbolic"
                                    Layout.preferredWidth: 20
                                    Layout.preferredHeight: 20
                                    color: card.modelData.serverOnline ? K.Theme.positiveTextColor : K.Theme.negativeTextColor
                                }
                                
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    
                                    C.Label {
                                        text: card.modelData.label
                                        font.bold: true
                                        font.pixelSize: 14
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                    }
                                    
                                    C.Label {
                                        text: card.modelData.serverOnline
                                              ? i18n("OctoPrint server reachable")
                                              : card.modelData.state
                                        color: card.modelData.serverOnline
                                               ? K.Theme.positiveTextColor : K.Theme.negativeTextColor
                                        Layout.fillWidth: true
                                        wrapMode: Text.WordWrap
                                    }

                                    C.Label {
                                        text: card.modelData.serverOnline
                                              ? root.printerStatusText(card.modelData) : ""
                                        visible: card.modelData.serverOnline
                                        color: card.modelData.printerError
                                               ? K.Theme.negativeTextColor
                                               : (card.modelData.printerConnected
                                                  ? K.Theme.textColor : K.Theme.neutralTextColor)
                                        Layout.fillWidth: true
                                        wrapMode: Text.WordWrap
                                    }

                                    C.Label {
                                        text: card.modelData.serverOnline
                                              ? root.jobStatusText(card.modelData) : ""
                                        visible: card.modelData.serverOnline
                                        color: card.modelData.printing
                                               ? K.Theme.highlightColor : K.Theme.neutralTextColor
                                        Layout.fillWidth: true
                                        wrapMode: Text.WordWrap
                                    }
                                }
                                
                                Item { Layout.fillWidth: true }
                            }

                            K.InlineMessage {
                                Layout.fillWidth: true
                                visible: !!card.modelData.serverMessage
                                text: card.modelData.serverMessage
                                type: K.MessageType.Error
                                showCloseButton: false
                            }
                            
                            // Fichier en cours
                            C.Label {
                                text: card.modelData.file
                                visible: !!text
                                elide: Text.ElideMiddle
                                Layout.fillWidth: true
                                font.pixelSize: 10
                                opacity: 0.7
                            }
                            
                            // Progression avec barre
                            RowLayout {
                                visible: card.modelData.printing
                                         && card.modelData.progress !== null
                                spacing: 10
                                
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 4
                                    
                                    RowLayout {
                                        C.Label {
                                            text: i18n("Progress")
                                            font.pixelSize: 10
                                            opacity: 0.7
                                            Layout.fillWidth: true
                                        }
                                        C.Label {
                                            text: Math.round(card.modelData.progress) + '%'
                                            font.bold: true
                                            font.pixelSize: 12
                                        }
                                    }
                                    
                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: 6
                                        radius: 3
                                        color: K.Theme.disabledTextColor
                                        
                                        Rectangle {
                                            height: parent.height
                                            width: parent.width * card.modelData.progress / 100
                                            radius: 3
                                            color: root.accent
                                            Behavior on width { NumberAnimation { duration: 300 } }
                                        }
                                    }
                                }
                            }
                            
                            // Temps restant
                            C.Label {
                                text: i18n("Time left: %1", root.formatDuration(card.modelData.remaining))
                                visible: card.modelData.printing
                                         && card.modelData.remaining !== null
                                         && card.modelData.remaining !== undefined
                                font.pixelSize: 10
                                opacity: 0.7
                            }
                            
                            // Températures
                            RowLayout {
                                visible: card.modelData.serverOnline
                                         && (card.modelData.toolActual !== null
                                             || card.modelData.bedActual !== null)
                                spacing: 12
                                
                                RowLayout {
                                    spacing: 4
                                    K.Icon {
                                        source: "temperature"
                                        Layout.preferredWidth: 16
                                        Layout.preferredHeight: 16
                                        color: root.accent
                                    }
                                    C.Label {
                                        text: card.modelData.toolActual === null
                                              ? i18n("Nozzle: unavailable")
                                              : (card.modelData.toolTarget === null
                                                 ? i18n("Nozzle: %1 °C", Math.round(card.modelData.toolActual))
                                                 : i18n("Nozzle: %1 °C (target %2 °C)",
                                                        Math.round(card.modelData.toolActual),
                                                        Math.round(card.modelData.toolTarget)))
                                        font.pixelSize: 11
                                    }
                                }
                                
                                RowLayout {
                                    spacing: 4
                                    K.Icon {
                                        source: "document-properties"
                                        Layout.preferredWidth: 16
                                        Layout.preferredHeight: 16
                                        color: K.Theme.neutralTextColor
                                    }
                                    C.Label {
                                        text: card.modelData.bedActual === null
                                              ? i18n("Bed: unavailable")
                                              : (card.modelData.bedTarget === null
                                                 ? i18n("Bed: %1 °C", Math.round(card.modelData.bedActual))
                                                 : i18n("Bed: %1 °C (target %2 °C)",
                                                        Math.round(card.modelData.bedActual),
                                                        Math.round(card.modelData.bedTarget)))
                                        font.pixelSize: 11
                                    }
                                }
                            }
                            
                            // Webcam
                            Rectangle {
                                id: previewBox
                                visible: card.modelData.webcamEnabled === true && !!card.cameraUrl
                                Layout.fillWidth: true
                                property real ratio: 0.75
                                // Based on the scroll view width, not the card width, so that the scrollbar appearing cannot change this height
                                Layout.preferredHeight: Math.max(60, Math.min((scroll.width - 40) * ratio, 300))
                                radius: 10
                                color: K.Theme.backgroundColor
                                border.color: K.Theme.disabledTextColor
                                border.width: 1
                                
                                property bool frontIsA: true
                                readonly property var nextImage: frontIsA ? imageB : imageA

                                function loadNext() {
                                    if (!visible || nextImage.status === Image.Loading) return
                                    nextImage.source = Api.snapshotUrl(card.modelData.url, card.cameraUrl, ++card.frame)
                                }

                                function frameReady(image) {
                                    if (image.implicitWidth > 0 && image.implicitHeight > 0)
                                        ratio = image.implicitHeight / image.implicitWidth
                                    frontIsA = image === imageA
                                }

                                onVisibleChanged: loadNext()
                                Connections {
                                    target: card
                                    function onCameraUrlChanged() { previewBox.loadNext() }
                                }

                                // Two images alternate: the displayed one is never reloaded, so the preview never goes blank
                                Image {
                                    id: imageA
                                    anchors.fill: parent
                                    anchors.margins: 1
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                    cache: false
                                    visible: previewBox.frontIsA
                                    onStatusChanged: if (status === Image.Ready) previewBox.frameReady(imageA)
                                }

                                Image {
                                    id: imageB
                                    anchors.fill: parent
                                    anchors.margins: 1
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                    cache: false
                                    visible: !previewBox.frontIsA
                                    onStatusChanged: if (status === Image.Ready) previewBox.frameReady(imageB)
                                }

                                readonly property bool hasImage: imageA.status === Image.Ready || imageB.status === Image.Ready

                                C.BusyIndicator {
                                    anchors.centerIn: parent
                                    running: !previewBox.hasImage && previewBox.nextImage.status === Image.Loading
                                    visible: running
                                    scale: 0.8
                                }

                                C.Label {
                                    visible: !previewBox.hasImage && previewBox.nextImage.status === Image.Error
                                    anchors.centerIn: parent
                                    text: i18n("Webcam unavailable")
                                    font.pointSize: 9
                                    opacity: 0.6
                                }

                                Timer {
                                    interval: 3000
                                    repeat: true
                                    triggeredOnStart: true
                                    running: previewBox.visible
                                    onTriggered: previewBox.loadNext()
                                }
                            }
                            
                            // Smartplug
                            RowLayout {
                                visible: card.modelData.smartplugEnabled === true && !!card.modelData.smartplugIp
                                spacing: K.Units.mediumSpacing
                                
                                K.Icon {
                                    source: "network-wired-connected"
                                    Layout.preferredWidth: 18
                                    Layout.preferredHeight: 18
                                    color: card.modelData.plugState === 'on' ? K.Theme.positiveTextColor
                                           : (card.modelData.plugState === 'off'
                                              ? K.Theme.neutralTextColor : K.Theme.negativeTextColor)
                                }
                                
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    
                                    C.Label {
                                        text: card.modelData.plugState === 'on' ? i18n("Plug on")
                                              : (card.modelData.plugState === 'off'
                                                 ? i18n("Plug off") : i18n("Plug state unknown"))
                                        font.pixelSize: 11
                                        font.bold: true
                                    }
                                    
                                    C.Label {
                                        text: card.modelData.plugPower !== null
                                              ? Api.power(card.modelData.plugPower) : ""
                                        visible: !!text
                                        font.pixelSize: 10
                                        opacity: 0.7
                                    }
                                }
                                
                                Item { Layout.fillWidth: true }
                                
                                C.Button {
                                    text: root.commandBusyIndex === index
                                          ? i18n("Working…")
                                          : (card.modelData.plugState === 'on'
                                             ? i18n("Off") : i18n("On"))
                                    flat: false
                                    enabled: !root.busy && root.commandBusyIndex === -1
                                             && card.modelData.serverOnline
                                             && (card.modelData.plugState === 'on'
                                                 || card.modelData.plugState === 'off')
                                    onClicked: {
                                        var action = card.modelData.plugState === 'on' ? 'turn_off' : 'turn_on'
                                        if (action === 'turn_off') {
                                            root.confirmIndex = index
                                            root.confirmAction = action
                                            confirmDialog.open()
                                        } else {
                                            root.toggleSmartplug(index, action)
                                        }
                                    }
                                    highlighted: true
                                }
                            }

                            K.InlineMessage {
                                Layout.fillWidth: true
                                visible: !!card.modelData.plugMessage
                                text: card.modelData.plugMessage
                                type: K.MessageType.Error
                                showCloseButton: false
                            }
                            
                            // Bouton Ouvrir OctoPrint
                            C.Button {
                                Layout.fillWidth: true
                                text: i18n("Open OctoPrint")
                                icon.name: "internet-web-browser"
                                onClicked: Qt.openUrlExternally(card.modelData.url)
                                flat: true
                            }
                        }
                    }
                }
            }
        }
    }
    
    Timer {
        id: deadline
        interval: 8000
        onTriggered: {
            busy = false
            requests = []
        }
    }
    
    Component.onCompleted: reload()
    Connections { target: Plasmoid.configuration; function onPrintersChanged() { root.reload() } }
    Timer { interval: Math.max(5, Plasmoid.configuration.interval) * 1000; running: true; repeat: true; onTriggered: root.refresh() }
}
