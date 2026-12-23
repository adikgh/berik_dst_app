#!/bin/bash
# CI жинаған APK-ға өз кілтімізді қою. Кілтсіз таратуға болмайды: CI-дың уақытша кілті әр жолы басқа, ондай APK бұрынғысының үстіне орнамайды.
# Репо ашық, сондықтан кілт мұнда тұрмайды: папкасында berikpos.p12 мен parol.txt болуы керек.
# tools/sign_apk.sh <кірген.apk> <шығатын.apk> <кілт папкасы>    (apt install apksigner zipalign)
set -e
T=$(mktemp); trap 'rm -f "$T"' EXIT
zipalign -f -P 16 4 "$1" "$T"
apksigner sign --ks "$3/berikpos.p12" --ks-key-alias berikpos --ks-pass "file:$3/parol.txt" --out "$2" "$T"
rm -f "$2.idsig"
apksigner verify --print-certs "$2" | grep "SHA-256"
