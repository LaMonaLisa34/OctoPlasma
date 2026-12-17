import org.kde.plasma.configuration
ConfigModel {
    ConfigCategory {
        name: i18n("Printers")
        icon: "printer"
        source: "configPrinters.qml"
    }
    ConfigCategory {
        name: i18n("General")
        icon: "configure"
        source: "configGeneral.qml"
    }
}
