import QtQuick
import QtQuick.Controls as C
import QtQuick.Layouts
import org.kde.kirigami as K

ColumnLayout {
    id: page
    spacing: K.Units.smallSpacing

    property int cfg_interval: 10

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
                        text: i18n("General")
                        font.bold: true
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                    }
                }
                C.Label {
                    text: i18n("Global settings apply to all printers. Webcam and TP-Link power control are enabled per printer.")
                    color: K.Theme.disabledTextColor
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }
            }

            K.FormLayout {
                Layout.fillWidth: true

                C.SpinBox {
                    K.FormData.label: i18n("Refresh interval:")
                    from: 5
                    to: 300
                    value: page.cfg_interval
                    textFromValue: function(value) { return i18n("%1 seconds", value) }
                    valueFromText: function(text) { return parseInt(text) }
                    onValueChanged: page.cfg_interval = value
                }

            }
        }
    }
}
