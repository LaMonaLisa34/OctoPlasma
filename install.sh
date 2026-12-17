#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
command -v kpackagetool6 >/dev/null || { echo 'KDE Plasma 6 / kpackagetool6 required'; exit 1; }

# Install or upgrade the plasmoid
if kpackagetool6 --type Plasma/Applet --show org.plasma.octoprint >/dev/null 2>&1; then
  kpackagetool6 --type Plasma/Applet --upgrade package
else
  kpackagetool6 --type Plasma/Applet --install package
fi

# Update icon cache if available
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
  ICON_DIR="$HOME/.local/share/icons/hicolor"
  if [ -d "$ICON_DIR" ]; then
    gtk-update-icon-cache -q "$ICON_DIR" 2>/dev/null || true
  fi
fi

# Update kbuildsycoca6 cache (KDE config)
if command -v kbuildsycoca6 >/dev/null 2>&1; then
  kbuildsycoca6 --noincremental 2>/dev/null || true
fi

echo 'Add Plasma OctoPrint (OctoPlasma) from the KDE widget picker.'

