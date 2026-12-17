import QtQuick
import QtQuick.Controls as C
import QtQuick.Layouts
import org.kde.kirigami as K
import "Api.js" as Api

ColumnLayout {
    id: page
    spacing: K.Units.smallSpacing

    property string cfg_printers: "[]"
    property bool configurationValid: true
    property int selected: -2
    property int deleteIndex: -1
    property string message: ""
    property int messageType: K.MessageType.Information
    property var request: null
    property bool webcamBusy: false
    property bool plugBusy: false

    ListModel { id: printers }

    function setMessage(text, type) {
        message = text
        messageType = type
    }

    function apiErrorMessage(status, error) {
        if (error === "timeout") return i18n("The request timed out.")
        if (error === "network" || status === 0) return i18n("The server could not be reached.")
        if (status === 401) return i18n("The API key was rejected.")
        if (status === 403) return i18n("The API key does not have permission for this operation.")
        if (status === 404) return i18n("The requested OctoPrint API endpoint was not found.")
        if (status >= 500) return i18n("OctoPrint reported a server error.")
        return i18n("Request failed (HTTP %1).", status)
    }

    function load() {
        var data
        try {
            data = JSON.parse(cfg_printers)
        } catch(e) {
            configurationValid = false
            printers.clear()
            setMessage(i18n("The saved printer settings could not be read. They have not been changed."),
                       K.MessageType.Error)
            return
        }
        if (!Array.isArray(data)) {
            configurationValid = false
            printers.clear()
            setMessage(i18n("The saved printer settings have an unexpected format. They have not been changed."),
                       K.MessageType.Error)
            return
        }
        configurationValid = true
        printers.clear()
        for (var i = 0; i < data.length; i++) {
            var item = data[i]
            printers.append({
                label: String(item.label || ''),
                url: String(item.url || ''),
                key: String(item.key || ''),
                camera: String(item.camera || ''),
                webcamEnabled: item.webcamEnabled !== false,
                smartplugEnabled: item.smartplugEnabled === true,
                smartplugIp: String(item.smartplugIp || ''),
                tempThreshold: Number(item.tempThreshold || 50)
            })
        }
    }

    function persist() {
        if (!configurationValid) return
        var data = []
        for (var i = 0; i < printers.count; i++) {
            var item = printers.get(i)
            data.push({
                label: item.label,
                url: item.url,
                key: item.key,
                camera: item.camera,
                webcamEnabled: item.webcamEnabled,
                smartplugEnabled: item.smartplugEnabled,
                smartplugIp: item.smartplugIp,
                tempThreshold: item.tempThreshold
            })
        }
        cfg_printers = JSON.stringify(data)
    }

    function edit(index) {
        if (!configurationValid) return
        selected = index
        setMessage("", K.MessageType.Information)
        revealKey.checked = false
        var item = index < 0 ? {
            label: "",
            url: "",
            key: "",
            camera: "",
            webcamEnabled: true,
            smartplugEnabled: false,
            smartplugIp: "",
            tempThreshold: 50
        } : printers.get(index)

        nameField.text = item.label
        addressField.text = item.url
        keyField.text = item.key
        cameraField.text = item.camera
        webcamCheck.checked = item.webcamEnabled
        smartplugCheck.checked = item.smartplugEnabled
        smartplugIpField.text = item.smartplugIp
        tempSpinBox.value = item.tempThreshold
    }

    function showList() {
        selected = -2
        if (configurationValid) setMessage("", K.MessageType.Information)
    }

    function save() {
        if (!configurationValid) return
        var url = Api.base(addressField.text)
        if (!nameField.text.trim() || !url || !keyField.text.trim()) {
            setMessage(i18n("Enter a printer name, a valid server address, and an API key."),
                       K.MessageType.Error)
            return
        }

        var cameraUrl = cameraField.text.trim()
        if (cameraUrl && !/^https?:\/\/[^\s]+$/i.test(cameraUrl)) {
            setMessage(i18n("The webcam URL must start with http:// or https://."),
                       K.MessageType.Error)
            return
        }

        var plugIp = smartplugIpField.text.trim()
        if (smartplugCheck.checked && !plugIp) {
            setMessage(i18n("Enter the IP address configured in the TP-Link plugin."),
                       K.MessageType.Error)
            return
        }
        if (plugIp && !Api.validDeviceAddress(plugIp)) {
            setMessage(i18n("The TP-Link device address is not valid."),
                       K.MessageType.Error)
            return
        }

        var item = {
            label: nameField.text.trim(),
            url: url,
            key: keyField.text.trim(),
            camera: cameraUrl,
            webcamEnabled: webcamCheck.checked,
            smartplugEnabled: smartplugCheck.checked,
            smartplugIp: plugIp,
            tempThreshold: tempSpinBox.value
        }

        if (selected < 0) printers.append(item)
        else printers.set(selected, item)
        persist()
        showList()
        setMessage(i18n("Printer saved. Select Apply to keep the changes."),
                   K.MessageType.Positive)
    }

    function testConnection() {
        var url = Api.base(addressField.text)
        var key = keyField.text.trim()
        if (!url || !key) {
            setMessage(i18n("Enter a valid server address and API key first."),
                       K.MessageType.Error)
            return
        }
        setMessage(i18n("Testing the OctoPrint connection…"), K.MessageType.Information)
        connectionButton.enabled = false
        request = Api.read(url + "/api/version", key, function(status, data, error) {
            request = null
            connectionButton.enabled = true
            if (status === 200 && data) {
                setMessage(i18n("OctoPrint connection successful."), K.MessageType.Positive)
            } else {
                setMessage(page.apiErrorMessage(status, error), K.MessageType.Error)
            }
        })
    }

    function detectWebcam() {
        var url = Api.base(addressField.text)
        var key = keyField.text.trim()
        if (!url || !key) {
            setMessage(i18n("Enter a valid server address and API key first."),
                       K.MessageType.Error)
            return
        }
        webcamBusy = true
        setMessage(i18n("Looking for the webcam configured in OctoPrint…"),
                   K.MessageType.Information)
        Api.detectWebcam(url, key, function(cameraUrl, status, error) {
            webcamBusy = false
            if (cameraUrl) {
                cameraField.text = cameraUrl
                setMessage(i18n("Snapshot URL detected."), K.MessageType.Positive)
            } else if (error === "not-configured") {
                cameraField.text = Api.defaultSnapshotUrl(url)
                setMessage(i18n("OctoPrint did not return a snapshot URL. The standard address was filled in; check that it works."),
                           K.MessageType.Information)
            } else {
                setMessage(page.apiErrorMessage(status, error), K.MessageType.Error)
            }
        })
    }

    function testSmartplug() {
        var url = Api.base(addressField.text)
        var key = keyField.text.trim()
        var ip = smartplugIpField.text.trim()
        if (!url || !key || !ip) {
            setMessage(i18n("Enter the server address, API key, and configured device address first."),
                       K.MessageType.Error)
            return
        }
        plugBusy = true
        setMessage(i18n("Checking the TP-Link plugin and device…"), K.MessageType.Information)
        Api.readSmartplug(url, key, ip, function(data, status, error) {
            plugBusy = false
            if (!data) {
                setMessage(status === 404
                           ? i18n("The TP-Link Smartplug plugin is not available on this OctoPrint server.")
                           : page.apiErrorMessage(status, error),
                           K.MessageType.Error)
            } else if (data.currentState === "unknown") {
                setMessage(i18n("The plugin responded, but the device state is unknown. Check the configured address and device connection."),
                           K.MessageType.Warning)
            } else {
                setMessage(i18n("The device is reachable. Its reported power state is %1.",
                                data.currentState),
                           K.MessageType.Positive)
            }
        })
    }

    Component.onCompleted: {
        load()
        selected = -2
    }
    onCfg_printersChanged: load()

    C.ScrollView {
        id: scroll
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        contentWidth: availableWidth
        C.ScrollBar.vertical.policy: C.ScrollBar.AsNeeded
        C.ScrollBar.horizontal.policy: C.ScrollBar.AlwaysOff

        ColumnLayout {
            x: K.Units.largeSpacing
            width: Math.max(0, scroll.availableWidth - 2 * K.Units.largeSpacing)
            spacing: K.Units.largeSpacing

            ColumnLayout {
                Layout.fillWidth: true
                spacing: K.Units.smallSpacing
                RowLayout {
                    Layout.fillWidth: true
                    spacing: K.Units.mediumSpacing
                    K.Icon {
                        source: Qt.resolvedUrl("../images/scalable/apps/org.plasma.octoprint.svg")
                        Layout.preferredWidth: K.Units.iconSizes.large
                        Layout.preferredHeight: K.Units.iconSizes.large
                    }
                    C.Label {
                        text: selected === -2 ? i18n("Printers")
                                               : (selected < 0 ? i18n("Add printer") : i18n("Edit printer"))
                        font.bold: true
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                    }
                }
                C.Label {
                    visible: selected === -2
                    text: i18n("Manage the OctoPrint servers and optional devices shown in this widget.")
                    color: K.Theme.disabledTextColor
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }
            }

            ColumnLayout {
                visible: selected === -2
                Layout.fillWidth: true
                spacing: K.Units.smallSpacing

                C.Label {
                    visible: printers.count === 0
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    text: i18n("No printers are configured. Add an OctoPrint server to get started.")
                }

                Repeater {
                    model: printers
                    delegate: C.Frame {
                        required property int index
                        required property string label
                        required property string url
                        required property string camera
                        required property bool webcamEnabled
                        required property bool smartplugEnabled
                        required property string smartplugIp
                        Layout.fillWidth: true
                        padding: K.Units.mediumSpacing

                        RowLayout {
                            anchors.fill: parent
                            spacing: K.Units.mediumSpacing

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: K.Units.smallSpacing / 2
                                C.Label {
                                    text: label
                                    font.bold: true
                                    Layout.fillWidth: true
                                    wrapMode: Text.Wrap
                                }
                                C.Label {
                                    text: url
                                    color: K.Theme.disabledTextColor
                                    Layout.fillWidth: true
                                    wrapMode: Text.WrapAnywhere
                                }
                                C.Label {
                                    text: (camera && webcamEnabled ? i18n("Webcam configured") : i18n("No webcam"))
                                          + " · "
                                          + (smartplugEnabled && smartplugIp ? i18n("TP-Link device configured") : i18n("No TP-Link device"))
                                    color: K.Theme.disabledTextColor
                                    Layout.fillWidth: true
                                    wrapMode: Text.WordWrap
                                }
                            }

                            C.ToolButton {
                                text: i18n("Edit")
                                icon.name: "edit-entry"
                                display: C.AbstractButton.TextBesideIcon
                                enabled: page.configurationValid
                                onClicked: page.edit(index)
                            }
                            C.ToolButton {
                                text: i18n("Remove")
                                icon.name: "edit-delete"
                                display: C.AbstractButton.IconOnly
                                enabled: page.configurationValid
                                onClicked: {
                                    page.deleteIndex = index
                                    deleteDialog.open()
                                }
                                C.ToolTip.visible: hovered
                                C.ToolTip.text: i18n("Remove printer")
                            }
                        }
                    }
                }

                C.Button {
                    text: i18n("Add printer")
                    icon.name: "list-add"
                    Layout.alignment: Qt.AlignLeft
                    enabled: page.configurationValid
                    onClicked: page.edit(-1)
                }
            }

            ColumnLayout {
                visible: selected !== -2
                Layout.fillWidth: true
                spacing: K.Units.largeSpacing

                K.FormLayout {
                    Layout.fillWidth: true

                    C.Label {
                        K.FormData.isSection: true
                        text: i18n("OctoPrint connection")
                    }
                    C.TextField {
                        id: nameField
                        K.FormData.label: i18n("Printer name:")
                        placeholderText: i18n("e.g. Workshop printer")
                        Layout.fillWidth: true
                    }
                    C.TextField {
                        id: addressField
                        K.FormData.label: i18n("Server address:")
                        placeholderText: i18n("octopi.local or 192.168.1.100")
                        Layout.fillWidth: true
                    }
                    C.TextField {
                        id: keyField
                        K.FormData.label: i18n("API key:")
                        echoMode: revealKey.checked ? TextInput.Normal : TextInput.Password
                        placeholderText: i18n("OctoPrint API key")
                        Layout.fillWidth: true
                    }
                    C.CheckBox {
                        id: revealKey
                        K.FormData.label: ""
                        text: i18n("Show API key")
                    }
                    C.Label {
                        K.FormData.label: ""
                        text: i18n("The key is stored in the Plasma configuration file without encryption.")
                        color: K.Theme.disabledTextColor
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                    C.Button {
                        id: connectionButton
                        K.FormData.label: ""
                        text: page.request ? i18n("Testing…") : i18n("Test connection")
                        icon.name: "network-connect"
                        enabled: !page.request
                        onClicked: page.testConnection()
                    }

                    C.Label {
                        K.FormData.isSection: true
                        text: i18n("Webcam")
                    }
                    C.CheckBox {
                        id: webcamCheck
                        K.FormData.label: ""
                        text: i18n("Enable webcam for this printer")
                        onToggled: if (checked && !cameraField.text.trim()) cameraField.text = Api.defaultSnapshotUrl(addressField.text)
                    }
                    C.TextField {
                        id: cameraField
                        K.FormData.label: i18n("Snapshot URL:")
                        placeholderText: Api.defaultSnapshotUrl(addressField.text) || i18n("e.g. http://printer/webcam/?action=snapshot")
                        Layout.fillWidth: true
                    }
                    C.Button {
                        K.FormData.label: ""
                        text: page.webcamBusy ? i18n("Detecting…") : i18n("Auto-detect")
                        icon.name: "view-preview"
                        Layout.preferredWidth: K.Units.gridUnit * 12
                        enabled: !webcamBusy
                        onClicked: page.detectWebcam()
                    }
                    C.Label {
                        K.FormData.label: ""
                        text: i18n("Auto-detection reads the snapshot URL from the OctoPrint settings (the API key may need settings access).")
                        color: K.Theme.disabledTextColor
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }

                    C.Label {
                        K.FormData.isSection: true
                        text: i18n("TP-Link smart plug")
                    }
                    C.CheckBox {
                        id: smartplugCheck
                        K.FormData.label: ""
                        text: i18n("Enable power control for this printer")
                    }
                    C.TextField {
                        id: smartplugIpField
                        K.FormData.label: i18n("Device address:")
                        placeholderText: i18n("Address configured in the OctoPrint plugin")
                        Layout.fillWidth: true
                    }
                    C.Button {
                        K.FormData.label: ""
                        text: page.plugBusy ? i18n("Testing…") : i18n("Test plugin and device")
                        icon.name: "network-connect"
                        Layout.preferredWidth: K.Units.gridUnit * 12
                        enabled: !plugBusy
                        onClicked: page.testSmartplug()
                    }
                    C.SpinBox {
                        id: tempSpinBox
                        K.FormData.label: i18n("Maximum safe temperature:")
                        from: 20
                        to: 100
                        value: 50
                        textFromValue: function(value) { return i18n("%1 °C", value) }
                        valueFromText: function(text) { return parseInt(text) }
                        visible: smartplugCheck.checked
                    }
                    C.Label {
                        K.FormData.label: ""
                        visible: smartplugCheck.checked
                        text: i18n("Power-off is blocked if the printer is printing, disconnected, or any reported heater temperature is unknown or above this limit.")
                        color: K.Theme.disabledTextColor
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: K.Units.smallSpacing
                    C.Button {
                        id: cancelButton
                        text: i18n("Cancel")
                        onClicked: page.showList()
                    }
                    Item { Layout.fillWidth: true }
                    C.Button {
                        text: i18n("Save printer")
                        icon.name: "document-save"
                        highlighted: true
                        onClicked: page.save()
                    }
                }
            }
        }
    }

    K.InlineMessage {
        Layout.fillWidth: true
        Layout.leftMargin: K.Units.largeSpacing
        Layout.rightMargin: K.Units.largeSpacing
        Layout.bottomMargin: K.Units.smallSpacing
        text: page.message
        type: page.messageType
        visible: !!text
        showCloseButton: true
        onLinkActivated: function(link) { Qt.openUrlExternally(link) }
    }

    C.Dialog {
        id: deleteDialog
        title: i18n("Remove printer?")
        modal: true
        standardButtons: C.Dialog.Cancel | C.Dialog.Yes

        C.Label {
            text: i18n("Remove %1 and its saved settings from this widget?",
                       page.deleteIndex >= 0 && page.deleteIndex < printers.count
                       ? printers.get(page.deleteIndex).label : "")
            wrapMode: Text.WordWrap
        }

        onAccepted: {
            if (page.configurationValid && page.deleteIndex >= 0 && page.deleteIndex < printers.count) {
                printers.remove(page.deleteIndex)
                page.persist()
                page.showList()
                page.setMessage(i18n("Printer removed."), K.MessageType.Information)
            }
            page.deleteIndex = -1
        }
        onRejected: page.deleteIndex = -1
    }
}
