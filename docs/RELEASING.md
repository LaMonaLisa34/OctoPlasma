# Publishing a new version

Maintainer procedure. Nothing is published until you push a tag.

1. **Pick the version** (`MAJOR.MINOR.PATCH`) and update it in:
   - `package/metadata.json` → `KPlugin.Version`
   - `CHANGELOG.md` → add a `## X.Y.Z` section at the top (its text becomes the release notes)
2. **Check locally:**
   ```bash
   node --test tests/Api.test.js
   bash scripts/build-plasmoid.sh
   ```
   The script validates the metadata, the settings XML and the changelog entry, builds `OctoPlasma.plasmoid` and checks its content.
3. **Test the archive** in a throw-away location, without touching your own install:
   ```bash
   kpackagetool6 --type Plasma/Applet --packageroot /tmp/octoplasma-test --install OctoPlasma.plasmoid
   kpackagetool6 --type Plasma/Applet --packageroot /tmp/octoplasma-test --remove org.plasma.octoprint
   ```
   Then try the widget in Plasma (`bash install.sh`) before releasing.
4. **Commit and tag:**
   ```bash
   git commit -am "Release X.Y.Z"
   git tag vX.Y.Z
   git push origin main vX.Y.Z
   ```
5. **GitHub Actions** (`.github/workflows/release.yml`) then checks that the tag matches `metadata.json`, runs the tests, builds the archive and creates the GitHub release with `OctoPlasma.plasmoid` attached. If it fails, fix the problem, delete the tag (`git push --delete origin vX.Y.Z`, `git tag -d vX.Y.Z`) and tag again.
6. **KDE Store:** download `OctoPlasma.plasmoid` from the release, upload it as a new version of the product, and paste the text from [kde-store.md](kde-store.md). Add the changelog entry as the version description.

User settings (printers, API keys) are stored by Plasma outside the package, so an upgrade keeps them. When you rename or remove a setting in `package/contents/config/main.xml`, keep reading older saved printer entries (see `reload()` in `main.qml`).
