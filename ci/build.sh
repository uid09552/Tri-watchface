#!/usr/bin/env bash
# Build bin/TriWatchFace.prg on a clean Linux machine with Java, curl and unzip.
#
# Garmin's device files need a Garmin login, so CI uses the stand-in in
# ci/enduro3-compiler.json. Optional environment:
#   CIQ_DEVELOPER_KEY  base64 of your developer_key.der (else a temporary key)
#   VERSION            version to write into the manifest, e.g. 1.2.0
set -euo pipefail
cd "$(dirname "$0")/.."

SDK=connectiq-sdk-lin-9.3.1-2026-12-07-7ab200325.zip
SHA256=3547bb543c276a1bdf9a5c28638ebec83cb473cd92174994c2e08297882488f4

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
curl -fsSL --retry 3 -o "$work/sdk.zip" "https://developer.garmin.com/downloads/connect-iq/sdks/$SDK"
echo "$SHA256  $work/sdk.zip" | sha256sum -c -
unzip -q "$work/sdk.zip" -d "$work/sdk"

device="$HOME/.Garmin/ConnectIQ/Devices/enduro3"
if [ ! -e "$device/compiler.json" ]; then # keep real device files if present
    mkdir -p "$device"
    cp ci/enduro3-compiler.json "$device/compiler.json"
fi

if [ -n "${CIQ_DEVELOPER_KEY:-}" ]; then
    echo "$CIQ_DEVELOPER_KEY" | base64 -d > "$work/key.der"
else
    echo "No CIQ_DEVELOPER_KEY: signing with a temporary key."
    openssl genrsa 4096 2>/dev/null | openssl pkcs8 -topk8 -outform DER -nocrypt -out "$work/key.der"
fi

if [ -n "${VERSION:-}" ]; then
    [[ $VERSION =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "VERSION must look like 1.2.3"; exit 1; }
    sed -i "/<iq:application /s/ version=\"[^\"]*\"/ version=\"$VERSION\"/" manifest.xml
fi

mkdir -p bin
"$work/sdk/bin/monkeyc" -d enduro3 -f monkey.jungle -o bin/TriWatchFace.prg -y "$work/key.der" -r -w -l 3
test -s bin/TriWatchFace.prg
