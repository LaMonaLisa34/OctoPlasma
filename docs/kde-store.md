# KDE Store listing

Text to paste into the KDE Store (store.kde.org) product page. Update it together with the version.

## Product settings

- **Category:** Plasma 6 Extensions → Plasma Widgets
- **Name:** OctoPlasma
- **Version:** same as `package/metadata.json`
- **License:** MIT
- **Source / bug reports:** https://github.com/LaMonaLisa34/OctoPlasma · https://github.com/LaMonaLisa34/OctoPlasma/issues
- **File to upload:** `OctoPlasma.plasmoid` from the matching GitHub release
- **Screenshots:** the three files in [screenshots/](screenshots)
- **Icon:** upload `package/contents/images/scalable/apps/org.plasma.octoprint.svg` (or a PNG export) as the product icon

## English

**Summary:** Monitor your OctoPrint 3D printers from the Plasma desktop, with webcam previews and TP-Link power control.

**Description:**

OctoPlasma is a Plasma 6 widget that shows all your OctoPrint printers in one place.

- Server reachability, printer connection and job state are displayed separately, with progress, time left, and nozzle and bed temperatures with their targets.
- Webcam snapshot preview in every printer card, refreshed every few seconds. It keeps working when the printer is powered off.
- Power button for printers connected to a TP-Link smart plug, through the OctoPrint-TPLinkSmartplug plugin, showing the real state of the plug.
- Power-off safeguards: confirmation, and refusal while printing or paused, when the printer is disconnected, or when temperatures are unknown or too high.
- Several printers, each with its own address, API key and options. Follows your Plasma theme.

**Requirements:** KDE Plasma 6, an OctoPrint server per printer and its API key. For power control: the OctoPrint-TPLinkSmartplug plugin.

**Good to know:** API keys are stored in the Plasma configuration without encryption. TP-Link control has only been validated on the author's own setup, and the safeguards are not an electrical safety interlock. OctoPlasma is independent and not affiliated with OctoPrint, TP-Link or KDE.

## Français

**Résumé :** Surveillez vos imprimantes 3D OctoPrint depuis le bureau Plasma, avec aperçu webcam et contrôle d'alimentation TP-Link.

**Description :**

OctoPlasma est un widget Plasma 6 qui regroupe toutes vos imprimantes OctoPrint au même endroit.

- Accessibilité du serveur, connexion de l'imprimante et état du travail sont affichés séparément, avec progression, temps restant, et températures de la buse et du plateau avec leurs cibles.
- Aperçu webcam par instantané dans chaque carte, actualisé toutes les quelques secondes. Il continue de fonctionner quand l'imprimante est éteinte.
- Bouton d'alimentation pour les imprimantes branchées sur une prise TP-Link, via le plugin OctoPrint-TPLinkSmartplug, avec l'état réel de la prise.
- Protections avant extinction : confirmation, et refus pendant une impression ou une pause, si l'imprimante est déconnectée, ou si les températures sont inconnues ou trop élevées.
- Plusieurs imprimantes, chacune avec son adresse, sa clé API et ses options. Suit le thème Plasma.

**Prérequis :** KDE Plasma 6, un serveur OctoPrint par imprimante et sa clé API. Pour le contrôle d'alimentation : le plugin OctoPrint-TPLinkSmartplug.

**À savoir :** les clés API sont stockées sans chiffrement dans la configuration de Plasma. Le contrôle TP-Link n'a été validé que sur l'installation de l'auteur, et les protections ne constituent pas un dispositif de sécurité électrique. OctoPlasma est indépendant et sans lien avec OctoPrint, TP-Link ou KDE.
