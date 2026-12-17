<p align="center">
  <img src="package/contents/images/scalable/apps/org.plasma.octoprint.svg" alt="Logo OctoPlasma" width="144">
</p>

<h1 align="center">OctoPlasma</h1>

<p align="center">
  <a href="https://www.opendesktop.org/p/2384595/"><img src="https://img.shields.io/badge/KDE%20Store-OctoPlasma%200.3.0-1d99f3?logo=kde&logoColor=white" alt="Disponible sur le KDE Store"></a>
</p>

<p align="center">Surveillez les serveurs OctoPrint et les imprimantes 3D depuis KDE Plasma 6.</p>

OctoPlasma est un widget expérimental pour Plasma 6 qui surveille plusieurs serveurs OctoPrint. Les aperçus webcam et le contrôle des prises TP-Link sont optionnels. Le widget communique directement avec OctoPrint et n’installe aucun service sur le poste.

> **État du projet :** version préliminaire. Les contrôles automatisés utilisent uniquement des API simulées. L’intégration TP-Link a été confirmée uniquement avec la prise et l’imprimante de l’auteur. Les vérifications avant extinction ne constituent pas un dispositif de sécurité électrique.

## Fonctionnalités

- Surveiller plusieurs serveurs OctoPrint et distinguer leur accessibilité de l’état de connexion de l’imprimante.
- Afficher l’état du travail, sa progression, le temps restant, ainsi que les températures actuelles et cibles de la buse et du plateau lorsque ces informations sont fournies par OctoPrint.
- Configurer une URL webcam facultative par imprimante et afficher un aperçu d’image.
- Lire et contrôler une prise TP-Link par l’intermédiaire du plugin OctoPrint-TPLinkSmartplug.
- Demander confirmation et récupérer à nouveau l’état de l’imprimante et du travail avant une extinction ; refuser si l’impression est active/en pause, si l’imprimante est déconnectée, ou si les températures sont trop élevées ou inconnues.
- Respecter le thème Plasma actif.

La webcam et le contrôle de prise sont activés imprimante par imprimante. Il n’y a pas de catégorie Apparence car aucune option d’apparence indépendante n’est actuellement implémentée.

## Prérequis

- KDE Plasma 6 et Qt 6.
- Un serveur OctoPrint pour chaque imprimante.
- Facultatif : [OctoPrint-TPLinkSmartplug](https://github.com/jneilliii/OctoPrint-TPLinkSmartplug) installé et configuré sur le serveur OctoPrint concerné.

Aucun service Python local ni bibliothèque TP-Link locale ne sont utilisés.

## Installation

### Depuis le KDE Store (recommandé)

La version 0.3.0 est disponible publiquement sur le [KDE Store](https://www.opendesktop.org/p/2384595/). Dans Plasma, faites un clic droit sur le bureau ou un panneau, choisissez **Ajouter des composants graphiques… → Obtenir de nouveaux composants… → Télécharger de nouveaux composants graphiques Plasma**, cherchez **OctoPlasma**, puis cliquez sur **Installer**. Ajoutez-le ensuite depuis le sélecteur de widgets. Les mises à jour sont proposées dans la même fenêtre et conservent vos imprimantes et réglages.

### Installer une release depuis GitHub (alternative manuelle)

Téléchargez `OctoPlasma.plasmoid` depuis la [dernière release](https://github.com/LaMonaLisa34/OctoPlasma/releases/latest), puis installez-le avec votre utilisateur habituel :

```bash
kpackagetool6 --type Plasma/Applet --install OctoPlasma.plasmoid
```

Pour mettre à jour, utilisez `--upgrade` à la place de `--install` ; vos imprimantes et réglages sont conservés. Pour désinstaller : `kpackagetool6 --type Plasma/Applet --remove org.plasma.octoprint`. Vous pouvez aussi passer par **Ajouter des composants graphiques → Obtenir de nouveaux composants → Installer depuis un fichier local**. Aucun script n’est nécessaire.

### Depuis une copie locale du projet

Lancez l’installation avec votre compte utilisateur habituel :

```bash
bash install.sh
```

Ajoutez **OctoPlasma** depuis le sélecteur de widgets Plasma. Le script installe ou met à jour le paquet ; il ne redémarre pas Plasma.

### Créer et installer une archive `.plasmoid`

Depuis la racine du projet, créez une archive dont la racine contient `metadata.json` et `contents/` :

```bash
cd package
zip -rX ../OctoPlasma.plasmoid .
cd ..
kpackagetool6 --type Plasma/Applet --install OctoPlasma.plasmoid
```

Pour une mise à jour, utilisez `--upgrade` avec l’archive. L’installation depuis une archive ne dépend pas de `install.sh`.

### Mise à jour et désinstallation

Mettez à jour une installation issue du dépôt avec `bash install.sh`. Désinstallez-la avec :

```bash
bash uninstall.sh
```

Le script supprime le paquet du widget. Sauvegardez la configuration Plasma avant la désinstallation si vous souhaitez conserver les imprimantes et clés API enregistrées. Aucun redémarrage de Plasma n’est lancé automatiquement.

## Configurer les imprimantes

Ouvrez les paramètres du widget et sélectionnez la catégorie **Imprimantes** :

1. Cliquez sur **Ajouter une imprimante**.
2. Saisissez un nom, l’adresse du serveur OctoPrint et une clé API.
3. Utilisez **Tester la connexion**, puis enregistrez l’imprimante.
4. Pour modifier une imprimante, choisissez **Modifier**. Sa suppression demande confirmation.
5. Ajoutez les autres serveurs de la même façon ; chaque imprimante possède ses propres paramètres.

La liste est affichée en premier. Les champs webcam et prise connectée sont facultatifs lorsqu’ils ne sont pas utilisés.

### Clés API et permissions

Créez une clé API OctoPrint dédiée pour le compte utilisé par le widget. N’accordez que les permissions requises par les fonctions utilisées :

- La surveillance et le test de connexion nécessitent l’accès aux API de version, de travail, d’imprimante et, si elle est utilisée, aux paramètres webcam.
- La lecture et les commandes de la prise requièrent la permission `PLUGIN_TPLINKSMARTPLUG_CONTROL` du plugin. Une clé en lecture seule peut ne pas avoir cette permission ; les refus d’accès sont signalés et ne sont pas contournés.

**Les clés API sont enregistrées en clair dans la configuration Plasma.** Le champ masque la clé à l’écran par défaut, mais ne la chiffre pas. L’intégration KWallet n’est pas implémentée. N’incluez pas le fichier de configuration ni une clé dans des captures d’écran, journaux, rapports de bogue ou dépôts de code. Privilégiez HTTPS avec un certificat fiable et n’exposez pas OctoPrint directement sur Internet.

### Webcam

Activez la webcam pour l’imprimante concernée et laissez l’URL d’instantané vide pour utiliser `<adresse de l’imprimante>/webcam/?action=snapshot`, saisissez-en une autre, ou utilisez **Détection automatique** pour la lire dans les paramètres d’OctoPrint. L’aperçu s’actualise toutes les quelques secondes, conserve les proportions et ne dépend pas de la connexion ni de l’alimentation de l’imprimante. Les flux MJPEG ne sont pas pris en charge. Les requêtes webcam partent du poste de travail vers l’URL configurée.

### Prise connectée TP-Link

1. Installez et configurez OctoPrint-TPLinkSmartplug sur le serveur OctoPrint.
2. Ajoutez d’abord la prise dans ce plugin, puis activez le contrôle pour l’imprimante dans OctoPlasma.
3. Saisissez la même adresse que celle utilisée dans le plugin. Pour une multiprise, suivez le format `IP/numéro-de-prise` documenté par le plugin.
4. Choisissez **Tester le plugin et la prise** dans le formulaire de l’imprimante. Ce test lit l’état et ne commute pas la prise.

OctoPlasma utilise l’API documentée du plugin :

- `GET /api/plugin/tplinksmartplug?checkStatus=<adresse-de-la-prise>`
- `POST /api/plugin/tplinksmartplug` avec `{"command":"turnOn","ip":"<adresse-de-la-prise>"}` ou `{"command":"turnOff","ip":"<adresse-de-la-prise>"}`

La commande POST passe par les méthodes d’allumage et d’extinction du plugin, qui peuvent également appliquer ses options (par exemple des commandes G-code ou une déconnexion). Vérifiez ces paramètres avant utilisation. Après une commande, OctoPlasma relit l’état déclaré par le plugin et signale tout état absent ou différent de celui attendu.

Avant une extinction, OctoPlasma demande confirmation et récupère à nouveau les API du travail et de l’imprimante. La commande n’est pas envoyée si une impression est active ou en pause, si l’imprimante est déconnectée, si des températures manquent, si une température dépasse le seuil configuré, ou si une cible de chauffe est non nulle. Ces vérifications ont lieu sur le poste et ne sont pas atomiques avec la commande de prise ; elles ne peuvent garantir la sécurité électrique si l’état de l’imprimante change juste après ou si le réseau tombe. Elles ne remplacent ni la surveillance ni les protections du plugin.

La page actuelle du plugin signale que des mises à jour de firmware ont perturbé la communication avec certaines prises HS100/HS110 et d’autres appareils Kasa. OctoPlasma n’a été testé que sur l’appareil de l’auteur et ne revendique pas de compatibilité plus large.

## Plusieurs imprimantes

Chaque entrée possède son propre serveur, sa clé API, son URL webcam, son adresse de prise et son seuil de température.

## Dépannage

- **Serveur inaccessible :** vérifiez l’adresse, le DNS, le réseau, le certificat TLS et l’état d’OctoPrint.
- **Accès API refusé :** vérifiez la clé API et les permissions du compte. Les appels au plugin nécessitent également sa permission de contrôle.
- **Endpoint du plugin absent :** installez et activez OctoPrint-TPLinkSmartplug ; redémarrez OctoPrint si son gestionnaire de plugins l’exige.
- **État de la prise inconnu :** vérifiez l’adresse exacte configurée dans le plugin, le réseau, le firmware et les journaux du plugin.
- **Extinction refusée :** reconnectez l’imprimante et vérifiez que les états du travail et les températures actuelles/cibles sont accessibles. Le widget refuse l’action s’il ne peut pas les vérifier.
- **Webcam indisponible :** ouvrez l’URL d’instantané depuis le poste ; elle doit renvoyer directement une image JPEG/PNG (pas une page de connexion ni un flux MJPEG). L’adresse usuelle est `<adresse de l’imprimante>/webcam/?action=snapshot`.

Pour consulter les messages de la session utilisateur :

```bash
journalctl --user -b | grep -iE 'octoprint|qml|plasmoid'
```

Les contrôles automatisés du dépôt utilisent des API simulées : aucune commande matérielle, aucun redémarrage de Plasma ni aucun test visuel.

## Limitations connues

- Les clés API restent en clair dans la configuration Plasma ; KWallet n’est pas intégré.
- Le contrôle des prises n’a été validé que sur l’installation de l’auteur.
- Les instantanés webcam sont pris en charge ; les flux MJPEG arbitraires ne sont pas garantis.
- La découverte des prises est effectuée par le plugin OctoPrint, pas par OctoPlasma.
- L’interface n’existe qu’en anglais pour l’instant : pas de catalogue de traduction (prévu pour la 0.4.0).
- Le sélecteur de widgets Plasma affiche l’icône système d’imprimante et non le logo OctoPlasma (un paquet ne peut pas embarquer sa propre icône de sélecteur) ; le logo apparaît dans le widget.
- Il n’y a pas d’historique des métriques ni de réglage d’apparence.
- Aucune compatibilité matérielle n’est annoncée pour les HS100, HS110 ou autres modèles.

## Feuille de route

- Étendre les tests simulés aux parcours de configuration QML.
- Prévu pour la 0.4.0 : stockage des clés API dans KWallet et catalogues de traduction.
- Étudier une intégration de stockage sécurisé des identifiants qui préserve les configurations existantes.
- Ajouter des catalogues de traduction français et autres langues, puis les valider.
- Tester le widget dans les différents layouts Plasma, bureau et panneau.
- Effectuer des tests matériels explicitement autorisés et publier une matrice de compatibilité.

## Captures d’écran

<p align="center">
  <img src="docs/screenshots/widget.png" alt="Widget OctoPlasma avec aperçus webcam et boutons d’alimentation TP-Link" width="320">
</p>

<p align="center">
  <img src="docs/screenshots/settings-printers.png" alt="Page des paramètres des imprimantes" width="400">
  <img src="docs/screenshots/settings-edit-printer.png" alt="Formulaire de modification d’une imprimante" width="400">
</p>

## Licence

MIT. Voir [LICENSE](LICENSE).

OctoPlasma est un projet indépendant, sans lien ni approbation de la part d’OctoPrint, de TP-Link ou de KDE.

## Développement

Les changements de chaque version sont listés dans [CHANGELOG.md](CHANGELOG.md). Mainteneurs : voir [docs/RELEASING.md](docs/RELEASING.md) pour publier une version.

Le paquet se trouve dans `package/`. Interface principale : `package/contents/ui/main.qml` ; paramètres des imprimantes : `package/contents/ui/configPrinters.qml` ; paramètres généraux : `package/contents/ui/configGeneral.qml` ; client OctoPrint : `package/contents/ui/Api.js`.

Lancez les vérifications disponibles avec :

```bash
node --test tests/Api.test.js
bash -n install.sh uninstall.sh
python3 -m json.tool package/metadata.json
```
