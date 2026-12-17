<p align="center">
  <img src="package/contents/images/scalable/apps/org.plasma.octoprint.svg" alt="OctoPlasma logo" width="144">
</p>

<h1 align="center">OctoPlasma</h1>

<p align="center">
  <a href="https://www.opendesktop.org/p/2384595/"><img src="https://img.shields.io/badge/KDE%20Store-OctoPlasma%200.3.0-1d99f3?logo=kde&logoColor=white" alt="Available on KDE Store"></a>
</p>

<p align="center">Monitor OctoPrint servers and 3D printers from KDE Plasma 6.</p>

OctoPlasma is an experimental Plasma 6 widget for monitoring multiple OctoPrint servers. Webcam previews and TP-Link smart-plug controls are optional. The widget talks directly to OctoPrint; it does not install a service on the desktop.

> **Status:** early release. Automated checks use mocked APIs only. The TP-Link integration has been confirmed working on the author's own plug and printer only. Do not treat the power-off checks as an electrical safety interlock.

## Features

- Monitor multiple OctoPrint servers and distinguish server reachability from printer connection state.
- View job state, progress, time remaining, nozzle/bed temperatures and targets when OctoPrint reports them.
- Configure an optional webcam URL per printer and show a snapshot preview.
- Query and control a TP-Link plug through the OctoPrint-TPLinkSmartplug plugin.
- Require confirmation and fresh printer/job/temperature data before requesting power-off; refuse if printing/paused, disconnected, too hot, or state data is unavailable.
- Follow the active Plasma theme.

Webcam and smart-plug controls are enabled per printer. No Appearance category is provided because there are currently no independent appearance settings.

## Requirements

- KDE Plasma 6 and Qt 6.
- An OctoPrint server for each printer.
- Optional: [OctoPrint-TPLinkSmartplug](https://github.com/jneilliii/OctoPrint-TPLinkSmartplug) installed and configured on the relevant OctoPrint server.

No local Python service or TP-Link client library is used.

## Installation

### From the KDE Store (recommended)

Version 0.3.0 is publicly available on the [KDE Store](https://www.opendesktop.org/p/2384595/). In Plasma, right-click the desktop or a panel, choose **Add Widgets… → Get New Widgets… → Download New Plasma Widgets**, search for **OctoPlasma**, and click **Install**. Then add it from the widget picker. Updates are offered by the same dialog and keep your printers and settings.

### Install a release from GitHub (manual alternative)

Download `OctoPlasma.plasmoid` from the [latest release](https://github.com/LaMonaLisa34/OctoPlasma/releases/latest), then install it as your normal user:

```bash
kpackagetool6 --type Plasma/Applet --install OctoPlasma.plasmoid
```

To update, use `--upgrade` instead of `--install`; your printers and settings are kept. To remove it: `kpackagetool6 --type Plasma/Applet --remove org.plasma.octoprint`. You can also use **Add Widgets → Get New Widgets → Install Widget From Local File**. No script is needed.

### Install from a local checkout

Run the installer as your normal user:

```bash
bash install.sh
```

Add **OctoPlasma** from Plasma's widget picker. The script installs or upgrades the applet package; it does not restart Plasma.

### Create and install a `.plasmoid` archive

From the project root, create an archive whose root contains `metadata.json` and `contents/`:

```bash
cd package
zip -rX ../OctoPlasma.plasmoid .
cd ..
kpackagetool6 --type Plasma/Applet --install OctoPlasma.plasmoid
```

For an update, use `--upgrade` with the archive. Installation from an archive does not require `install.sh`.

### Update and remove

Update a checkout installation with `bash install.sh`. Remove it with:

```bash
bash uninstall.sh
```

The script removes the widget package. Back up your Plasma configuration before removing the package if you need to preserve printer entries and API keys. No Plasma session restart is performed automatically.

## Configure printers

Open the widget settings and use the **Printers** category:

1. Select **Add printer**.
2. Enter a display name, the OctoPrint server address, and an API key.
3. Use **Test connection**, then save the printer.
4. To change a printer, use **Edit**. To remove it, confirm the prompt.
5. Add additional servers in the same way; settings are stored independently per printer.

The printer list is shown first. Webcam and smart-plug fields are optional and do not need to be configured when unused.

### API keys and permissions

Create a dedicated OctoPrint API key for the account used by the widget. Grant only the permissions needed by the selected features:

- Monitoring and connection checks need access to the OctoPrint version, job, printer, and (if used) webcam settings APIs.
- Smart-plug status and commands require the plugin's `PLUGIN_TPLINKSMARTPLUG_CONTROL` permission. A read-only key may not have this permission; OctoPrint/plugin authorization is reported as an error rather than bypassed.

**API keys are stored in the Plasma configuration in plaintext.** The password field hides the key on screen by default, but this is not encryption. KWallet integration is not implemented. Do not include your configuration file or key in screenshots, logs, bug reports, or source control. Prefer HTTPS with a trusted certificate and keep OctoPrint off the public internet.

### Webcam

Enable the webcam for the individual printer and leave the snapshot URL empty to use `<printer address>/webcam/?action=snapshot`, enter another one, or use **Auto-detect** to read it from OctoPrint's settings. The preview refreshes every few seconds, keeps the image proportions, and does not depend on the printer being connected or powered. MJPEG stream URLs are not supported. Webcam requests are made from the desktop to the configured URL.

### TP-Link smart plug

1. Install and configure OctoPrint-TPLinkSmartplug on the OctoPrint server.
2. Add the plug there first, then enable power control for the printer in OctoPlasma.
3. Enter the same plug address used by the plugin. For a strip socket, follow the plugin's documented `IP/socket-number` format.
4. Use **Test plugin and device** in the printer form. This only checks status; it does not switch the plug.

OctoPlasma uses the plugin's documented API:

- `GET /api/plugin/tplinksmartplug?checkStatus=<device-address>`
- `POST /api/plugin/tplinksmartplug` with `{"command":"turnOn","ip":"<device-address>"}` or `{"command":"turnOff","ip":"<device-address>"}`

The POST command goes through the plugin's own turn-on/turn-off methods, which may also apply options configured in that plugin (such as disconnect or G-code actions). Review those settings before use. After a command, OctoPlasma queries the reported state again and treats an unverified or mismatched state as a failure.

Before an off command, OctoPlasma asks for confirmation and re-reads the job and printer APIs. It refuses to send the command when a print is active or paused, the printer is disconnected, heater data is missing, a temperature exceeds the configured limit, or a heater still has a non-zero target. These checks happen on the desktop and are not atomic with the plug command; they cannot guarantee electrical safety if printer state changes immediately afterward or the network fails. Never use this as a substitute for supervision or the plugin's own safeguards.

The plugin's current listing warns that firmware updates have affected communication with some HS100/HS110 and other Kasa devices. OctoPlasma has only been tested on the author's own device; wider compatibility is not claimed.

## Multiple printers

Each entry has its own server address, API key, webcam URL, plug address and temperature threshold.

## Troubleshooting

- **Server unavailable:** check the address, DNS/network reachability, TLS certificate, and OctoPrint status.
- **API access denied:** verify the API key and its account permissions. Smart-plug calls additionally require the plugin control permission.
- **Plugin endpoint missing:** install and enable OctoPrint-TPLinkSmartplug, then restart OctoPrint if its plugin manager requires it.
- **Plug state unknown:** check the exact address configured in the plugin, network reachability, supported firmware, and the plugin's logs.
- **Power-off is blocked:** reconnect the printer and confirm OctoPrint reports job state and actual/target temperatures. The widget fails closed when it cannot verify these values.
- **Webcam unavailable:** open the snapshot URL from the desktop; it must return a JPEG/PNG image directly (not a login page or an MJPEG stream). The usual address is `<printer address>/webcam/?action=snapshot`.

View user-session messages with:

```bash
journalctl --user -b | grep -iE 'octoprint|qml|plasmoid'
```

The automated checks in this repository use mocked APIs: no hardware action, Plasma restart or visual test is performed.

## Known limitations

- API keys remain plaintext in Plasma configuration; KWallet support is not available.
- The plug control has only been validated on the author's own setup.
- Camera snapshots are supported; arbitrary MJPEG streams are not guaranteed.
- Plug discovery is performed by the OctoPrint plugin, not by OctoPlasma.
- The interface is English only for now: there is no translation catalog yet (planned for 0.4.0).
- The Plasma widget picker shows the system printer icon, not the OctoPlasma logo (a package cannot ship its own picker icon); the logo is shown inside the widget.
- No historical printer metrics or appearance controls are implemented.
- No real-device compatibility is claimed for HS100, HS110, or other models.

## Roadmap

- Extend the mocked API tests to cover the QML configuration flows.
- Planned for 0.4.0: KWallet storage for API keys and translation catalogs.
- Evaluate a secure credential-storage integration that preserves existing configurations.
- Add and validate translation catalogs for French and other locales.
- Test the widget across supported Plasma window and panel layouts.
- Perform explicitly authorized hardware tests and publish a device compatibility matrix.

## Screenshots

<p align="center">
  <img src="docs/screenshots/widget.png" alt="OctoPlasma widget with webcam previews and TP-Link power buttons" width="320">
</p>

<p align="center">
  <img src="docs/screenshots/settings-printers.png" alt="Printers settings page" width="400">
  <img src="docs/screenshots/settings-edit-printer.png" alt="Edit printer form" width="400">
</p>

## License

MIT. See [LICENSE](LICENSE).

OctoPlasma is an independent project, not affiliated with or endorsed by OctoPrint, TP-Link, or KDE.

## Development

Changes per version are listed in [CHANGELOG.md](CHANGELOG.md). Maintainers: see [docs/RELEASING.md](docs/RELEASING.md) to publish a version.

The package is in `package/`. Main QML UI: `package/contents/ui/main.qml`; printer settings: `package/contents/ui/configPrinters.qml`; general settings: `package/contents/ui/configGeneral.qml`; OctoPrint client: `package/contents/ui/Api.js`.

Run the available checks with:

```bash
node --test tests/Api.test.js
bash -n install.sh uninstall.sh
python3 -m json.tool package/metadata.json
```
