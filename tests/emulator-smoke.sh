#!/usr/bin/env bash
# Requires a disposable API 37 emulator with Magisk and a synthetic fixture or the original Watch Manager APK.
# This script intentionally refuses physical devices. Take an emulator snapshot first.
set -euo pipefail
: "${ANDROID_SERIAL:?Set ANDROID_SERIAL to the disposable emulator serial}"
APK="${1:?Path to original Watch Manager APK}"
ZIP="${2:?Path to experimental module ZIP}"
PKG=com.samsung.wearable.watchuniteplugin
MOD=galaxywatch_media_crash_fix
root() { adb shell su -c "$1"; }
read_fixture_package() {
  local dump=""
  for attempt in $(seq 1 15); do
    if dump="$(timeout 4 adb shell dumpsys package "$PKG" 2>&1)" &&
       grep -Fq "Package [$PKG]" <<< "$dump"; then
      printf '%s\n' "$dump"
      return 0
    fi
    sleep 2
  done
  printf 'Package service did not return the installed fixture after boot. Last dump:\n%s\n' "$dump" >&2
  timeout 8 adb shell service check package >&2 || true
  timeout 8 adb logcat -d -b crash -t 50 >&2 || true
  return 1
}
boot() {
  local old current
  old="$(adb shell cat /proc/sys/kernel/random/boot_id | tr -d '\r')"
  adb reboot
  for i in $(seq 1 60); do
    current="$(adb shell cat /proc/sys/kernel/random/boot_id 2>/dev/null | tr -d '\r' || true)"
    if [[ -n "$current" && "$current" != "$old" ]] && adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r' | grep -qx 1; then return 0; fi
    sleep 5
  done
  echo 'Boot timed out' >&2; return 1
}
[[ "$(adb shell getprop ro.kernel.qemu | tr -d '\r')" == 1 ]] || { echo "Not an emulator"; exit 1; }
[[ "$(adb shell getprop ro.build.version.sdk | tr -d '\r')" == 37 ]]
root "id" | grep -q 'uid=0'
USER_ID="$(adb shell am get-current-user | tr -d '\r')"
[[ "$USER_ID" =~ ^[0-9]+$ ]]
echo "Testing Android user $USER_ID"
adb install --no-incremental --user "$USER_ID" -r "$APK"
adb shell pm path --user "$USER_ID" "$PKG"
adb shell dumpsys package "$PKG" | grep -E 'dataDir=|User [0-9]+:|appId=|userId=' || true
BEFORE="$(adb shell dumpsys package "$PKG" | grep -m1 'userId=\|appId=' | tr -d '\r')"
[[ -n "$BEFORE" ]]
root "test ! -e /data/adb/modules/$MOD"
# Use device-encrypted app data; it must already exist, never create a fake app directory.
DATA_DIR="/data/user_de/$USER_ID/$PKG"
for attempt in $(seq 1 30); do
  if root "test -d $DATA_DIR"; then break; fi
  sleep 2
done
if ! root "test -d $DATA_DIR"; then
  root "ls -ld /data/user/$USER_ID/$PKG /data/user_de/$USER_ID/$PKG" || true
  adb shell dumpsys user
  echo "App data directory was not provisioned" >&2
  exit 1
fi
root "touch $DATA_DIR/.magisk-smoke-test"
adb push "$ZIP" /data/local/tmp/galaxywatch-fix.zip
root "magisk --install-module /data/local/tmp/galaxywatch-fix.zip"
for i in 1 2 3; do
  boot
  adb shell getenforce | grep -q Enforcing
  DUMP="$(read_fixture_package)"
  grep -q 'android.permission.BLUETOOTH_PRIVILEGED: granted=true' <<< "$DUMP"
  grep -q 'PRIVILEGED' <<< "$(grep -A 5 'privateFlags=' <<< "$DUMP")"
  root "test -f $DATA_DIR/.magisk-smoke-test"
done
# Try to restore an ordinary installed copy before disabling the overlay.
adb install --no-incremental --user "$USER_ID" -r "$APK"
adb shell pm path --user "$USER_ID" "$PKG" | grep -q '^package:/data/app/'
root "touch /data/adb/modules/$MOD/disable"
boot
DUMP="$(read_fixture_package)"
adb shell pm path --user "$USER_ID" "$PKG" | grep -q '^package:/data/app/'
AFTER="$(grep -m1 'userId=\|appId=' <<< "$DUMP" | tr -d '\r')"
[[ "$BEFORE" == "$AFTER" ]]
root "test -f $DATA_DIR/.magisk-smoke-test"
root "rm $DATA_DIR/.magisk-smoke-test"
root "touch /data/adb/modules/$MOD/remove"
boot
echo "Emulator smoke test passed."
