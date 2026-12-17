#!/usr/bin/env bash
# Validate the package and build OctoPlasma.plasmoid at the project root.
set -euo pipefail
cd -- "$(dirname -- "$0")/.."

python3 -m json.tool package/metadata.json >/dev/null
python3 -c "import xml.etree.ElementTree as E; E.parse('package/contents/config/main.xml')"

version=$(python3 -c "import json; print(json.load(open('package/metadata.json'))['KPlugin']['Version'])")
grep -q "^## ${version}\$" CHANGELOG.md || { echo "CHANGELOG.md has no section for ${version}" >&2; exit 1; }

stray=$(find package -type f \( -name '*.bak' -o -name '*.orig' -o -name '*.tmp' -o -name '*~' -o -name '*.swp' -o -name '.DS_Store' \))
[ -z "$stray" ] || { echo "Stray files in package/:" >&2; echo "$stray" >&2; exit 1; }

rm -f OctoPlasma.plasmoid
(cd package && zip -qrX ../OctoPlasma.plasmoid .)

python3 - <<'EOF'
import zipfile
z = zipfile.ZipFile('OctoPlasma.plasmoid')
assert z.testzip() is None
names = set(z.namelist())
for required in ('metadata.json', 'contents/ui/main.qml', 'contents/config/main.xml',
                 'contents/images/scalable/apps/org.plasma.octoprint.svg'):
    assert required in names, 'missing from archive: ' + required
EOF

echo "Built OctoPlasma.plasmoid (version ${version})"
