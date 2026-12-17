# Changelog

## 0.3.0

First public release, also available on the [KDE Store](https://www.opendesktop.org/p/2384595/).

- Monitor several OctoPrint servers: server reachability, printer connection and job state are shown separately, with progress, time left and nozzle/bed temperatures and targets.
- Webcam snapshot preview in each printer card, refreshed every 3 seconds without flicker, keeping the image proportions. It works even when the printer is off or disconnected.
- The snapshot URL defaults to `<printer address>/webcam/?action=snapshot`; **Auto-detect** reads it from OctoPrint's settings.
- TP-Link power button in each printer card showing the real plug state, through the OctoPrint-TPLinkSmartplug plugin, with the state verified after every command.
- Power-off safeguards: confirmation, and refusal while printing or paused, when the printer is disconnected, or when temperatures are unknown or too high.
- Settings split into **Printers** (list, add, edit, confirmed delete) and **General**.
- English and French documentation; offline API tests run by GitHub Actions.

Known limitations: API keys are stored in plaintext in the Plasma configuration (no KWallet yet) and there is no interface translation catalog yet. TP-Link control has only been validated on the author's own setup.
