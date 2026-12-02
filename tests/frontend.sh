#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "${BASH_SOURCE[0]%/*}/.." && pwd)
export fixture=$(mktemp -d)
trap 'rm -rf -- "$fixture"' EXIT
export PATH="$fixture/bin:$PATH"
mkdir "$fixture/bin"
cat > "$fixture/bin/tunwisp" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
[[ $# == 3 && $1 == api && $2 == 1 ]]
case $3 in
    version) printf '{"ok":true,"data":1}\n' ;;
    login)
        jq -e '.username == "p1234" and .password == "fixture password"' > /dev/null
        printf '{"ok":true,"data":{}}\n'
        ;;
    *) exit 2 ;;
esac
SH
cat > "$fixture/bin/kdialog" <<'SH'
#!/usr/bin/env bash
case $3 in
    --inputbox) printf 'p1234\n' ;;
    --password) printf 'fixture password\n' ;;
    *) exit 2 ;;
esac
SH
cat > "$fixture/bin/kpackagetool6" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
[[ $1 == --type && $2 == Plasma/Applet ]]
case $3 in
    --show)
        [[ $4 == local.pia.wireguard.routing && -e $fixture/installed ]]
        ;;
    --install|--upgrade)
        jq -e '.KPlugin.Id == "local.pia.wireguard.routing" and
               .KPlugin.Name == "Tunwisp for KDE"' "$4/metadata.json" >/dev/null
        printf '%s\n' "$3" >> "$fixture/installed"
        ;;
    *) exit 2 ;;
esac
SH
chmod 755 "$fixture/bin/"*
bash "$root/install.sh" >/dev/null
bash "$root/install.sh" >/dev/null
[[ $(< "$fixture/installed") == $'--install\n--upgrade' ]]
bash "$root/plasmoid/contents/code/login" | jq -e '.ok' >/dev/null
printf 'Widget install, in-place upgrade and login over stdin passed.\n'
