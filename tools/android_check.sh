#!/bin/bash
# Android эмуляторындағы тексеру (android_check.yml). Программа: tools/android_demo.dart. Нәтижесі out/ ішінде
P=kz.berikpos.berik_dst; F=/data/data/$P/files
mkdir -p out; : > out/check.log
log() { echo "$(date +%H:%M:%S) $*" | tee -a out/check.log; }
shot() { adb exec-out screencap -p > "out/$1.png"; log "сурет $1"; }
seen() { grep -a -q "$1" out/app.log; }
alive() { [ "$(adb get-state 2> /dev/null)" = device ] || { log "ҚАТЕ: эмулятордың өзі құлады"; finish; exit 1; }; }
# Программа құлаған болса, қалғанын күтудің мәні жоқ
crashed() { grep -a -q "FATAL EXCEPTION" out/app.log && { log "ҚАТЕ: программа құлады"; shot qulady; finish; exit 1; }; return 0; }
finish() {
  kill $LOGCAT 2> /dev/null
  # Оқиғаның уақыты осы сәтке жақын болуы керек
  grep -a "СЕРВЕР оқиға" out/app.log | grep -a -qE "=[a-z0-9]+ -?[0-9]{4,} с бұрын" && log "ҚАТЕ: оқиғаның уақыты дұрыс емес"
  grep -a -E "ҚАДАМ|FATAL|ҚАТЕ|FACE_TEST|berik" out/app.log | cut -c1-300 | tail -150 >> out/check.log
  grep -a -A25 "FATAL EXCEPTION" out/app.log | head -60 >> out/check.log
}
until_seen() { for _ in $(seq 1 "$2"); do seen "$1" && return 0; alive; crashed; sleep 1; done; log "ҚАТЕ: «$1» $2 секундта шықпады"; shot "qate_$(date +%s)"; return 1; }
fix() { adb emu geo fix "$2" "$1" > /dev/null; }

adb root > /dev/null; sleep 3; adb wait-for-device
adb shell settings put global window_animation_scale 1
adb logcat -c; adb logcat -v time flutter:V berik:V chromium:V cr_*:W AndroidRuntime:E ActivityManager:E '*:S' > out/app.log & LOGCAT=$!
log "Android $(adb shell getprop ro.build.version.release), жинақ $APK"
adb install -r -g "$APK" | tee -a out/check.log
adb shell appops set $P android:mock_location deny 2> /dev/null
fix 42.3417 69.5901
size=$(adb shell wm size | grep -o '[0-9]*x[0-9]*' | tail -1); W=${size%x*}; H=${size#*x}

# Баяу эмуляторда басқа программаның (Launcher) «isn't responding» терезесі экранды жауып қалады
adb shell settings put global hide_error_dialogs 1
adb shell am start -W -n $P/.MainActivity | tee -a out/check.log
# Камераның орнына дайын суреттер
adb shell mkdir -p $F/face_test; for f in face_test/*.png; do adb push "$f" $F/face_test/ > /dev/null; done
U=$(adb shell stat -c %U $F); adb shell chown -R "$U:$U" $F/face_test; adb shell restorecon -R $F 2> /dev/null
until_seen "БАСТАУ-1" 60; shot 01_bastau
pull() { adb shell input swipe $((W / 2)) $((H * 66 / 100)) $((W / 2)) $((H * 36 / 100)) 700; }
pull; until_seen "келісім терезесі ашық" 30; shot 02_kelisim
until_seen "басылды «Келісемін»" 30; sleep 3; shot 04_tirkeu
until_seen "СЕРВЕР att_face" 60; until_seen "БАСТАУ-2" 30; shot 05_tirkeldi
pull; sleep 9; shot 06_bet
until_seen "СЕРВЕР att_in vec=128" 60; until_seen "батарея терезесі" 30; shot 07_batareya
until_seen "ЖҰМЫСТА" 30; sleep 2; shot 08_zhumysta
adb shell dumpsys activity services $P | grep -E "ServiceRecord|isForeground|foregroundServiceType" | tee -a out/check.log
adb shell cmd statusbar expand-notifications; sleep 3; shot 09_habarlama; adb shell cmd statusbar collapse

# Фонда, экран өшік: жұмыс орнынан шығады
sleep 20; adb shell input keyevent HOME; sleep 1; adb shell input keyevent SLEEP
fix 42.3500 69.6000; log "жұмыс орнынан ~1.2 км алыстады"
until_seen "оқиға exit" 420 && log "«шықты» жазылды"
fix 42.3417 69.5901; log "қайтты"
until_seen "оқиға enter" 200 && log "«кірді» жазылды"
# Локация өшіріліп, қосылады
geo() { if [ "$(adb shell getprop ro.build.version.sdk)" -ge 30 ]; then adb shell cmd location set-location-enabled "$1"; else for i in gps network; do adb shell settings put secure location_providers_allowed "$2$i"; done; fi; }
geo false -; until_seen "geo_off" 60 && log "«локация өшті» жазылды"
geo true +; until_seen "geo_on" 60 && log "«локация қосылды» жазылды"
adb shell input keyevent WAKEUP; adb shell wm dismiss-keyguard
adb shell am start -n $P/.MainActivity > /dev/null; sleep 3
adb shell touch $F/go
until_seen "жұмысшының Аккаунты" 60; shot 10_akkaunt
until_seen "аватар" 40; shot 10_avatar
until_seen "Директор: Статистика" 60; shot 11_statistika
until_seen "Директор: «+»" 30; shot 12_qosu
until_seen "ВЕБ БЕТ" 40; shot 13_veb
# Веб беттегі файл өрісі
adb shell screencap -p /sdcard/Pictures/test.png
adb shell am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d file:///sdcard/Pictures/test.png > /dev/null
adb shell input tap $((W / 4)) $((H * 25 / 100)); sleep 5; shot 14_fail_tangdau
adb shell input keyevent BACK; sleep 2; adb shell input keyevent BACK; sleep 2; shot 15_artqa
until_seen "қараңғы" 60; shot 16_qaranghy
until_seen "БІТТІ" 30
adb shell dumpsys package $P | grep -E "versionName|targetSdk" | head -2 >> out/check.log
# Android 9 эмуляторының камерасы эмулятордың өзін құлатады (FATAL Unknown format: 0x18), онда бұл қадам жоқ
if [ "$(adb shell getprop ro.build.version.sdk)" -lt 30 ]; then finish; ! grep -a -q "FATAL EXCEPTION\|ҚАТЕ" out/check.log; exit; fi
# Нағыз камера ең соңында: кейбір эмулятордың жалған камерасы эмулятордың өзін құлатады
adb shell rm -r $F/face_test; adb shell touch $F/camera
sleep 8; adb get-state && shot 17_kamera; adb shell input keyevent BACK
until_seen "КАМЕРА" 20
finish
! grep -a -q "FATAL EXCEPTION\|ҚАТЕ" out/check.log
