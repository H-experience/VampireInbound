#!/usr/bin/env bash
# Usage: tools/itch.sh [itch-name/game]
#
# Builds the game for Windows, Linux, macOS and the browser and puts it on itch.io from this computer.
# Once before: butler login

set -o errexit
set -o nounset
set -o pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
game="${1:-hexperienced/vampire-inbound}"
butler="$(command -v butler || echo "${HOME}/bin/butler")"
version="$(sed -n 's|^config/version="\(.*\)"|\1|p' project.godot)"
out=build/export

test -n "${BUTLER_API_KEY:-}" || test -s "${HOME}/.config/itch/butler_creds" || { echo "first: ${butler} login" >&2; exit 1; }
rm -rf "${out}"
mkdir -p "${out}"/{windows,linux,macos,web}
touch build/.gdignore
godot --headless --import .
godot --headless --export-release Windows "${out}/windows/VampireInbound-${version}.exe"
godot --headless --export-release Linux "${out}/linux/VampireInbound-${version}.x86_64"
godot --headless --export-release macOS "${out}/macos/VampireInbound.zip"
godot --headless --export-release Web "${out}/web/index.html"
test -s "${out}/windows/VampireInbound-${version}.exe"
test -s "${out}/linux/VampireInbound-${version}.x86_64"
test -s "${out}/web/index.pck"
(cd "${out}/macos" && unzip -q VampireInbound.zip && rm VampireInbound.zip)
godot --headless -s tools/notices.gd -- "${out}"/{windows,linux,macos,web}/LICENSES.txt
for channel in windows linux macos web; do
    "${butler}" push "${out}/${channel}" "${game}:${channel}" --userversion "${version}"
done
"${butler}" status "${game}"
