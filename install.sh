#!/usr/bin/env bash
set -euo pipefail

if (( EUID == 0 || $# != 0 )); then
    echo 'Run ./install.sh as the Plasma user after installing the Tunwisp service.' >&2
    exit 2
fi

for command in tunwisp kpackagetool6 kdialog jq; do
    command -v "$command" >/dev/null || { echo "Missing dependency: $command" >&2; exit 1; }
done
if ! tunwisp api 1 version | jq -e '.ok and .data == 1' >/dev/null; then
    echo 'This applet requires Tunwisp API version 1.' >&2
    exit 1
fi

bundle=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)
id=local.pia.wireguard.routing
if kpackagetool6 --type Plasma/Applet --show "$id" >/dev/null 2>&1; then
    kpackagetool6 --type Plasma/Applet --upgrade "$bundle/plasmoid"
else
    kpackagetool6 --type Plasma/Applet --install "$bundle/plasmoid"
fi
echo 'Add the Tunwisp for KDE using Plasma’s Add Widgets menu.'
