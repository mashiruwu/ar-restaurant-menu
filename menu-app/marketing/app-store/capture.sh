#!/bin/bash
# Photographs the Debug app. Usage: capture.sh <simulator udid> <app-path> <raw-dir> <iphone|ipad>
set -euo pipefail
sim="$1"; out="$3/$4"; mkdir -p "$out"; id=com.diegohenrick.ar-app-scan
xcrun simctl install "$sim" "$2"
xcrun simctl status_bar "$sim" override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4
xcrun simctl terminate "$sim" $id 2>/dev/null || true
xcrun simctl launch "$sim" $id -demo YES >/dev/null; sleep 6 # The first launch is slow.
for lang in en:en_US pt-BR:pt_BR es:es_MX; do for shot in ${SHOTS:-customer:0 dish:0 home:0 editor:0}; do
  xcrun simctl launch --terminate-running-process "$sim" $id -demo YES -scene "${shot%:*}" -dish "${shot#*:}" -AppleLanguages "(${lang%:*})" -AppleLocale "${lang#*:}" >/dev/null
  sleep "${WAIT:-5}"; xcrun simctl io "$sim" screenshot "$out/${lang%:*}-${shot%:*}.png" >/dev/null 2>&1
done; done
