#!/usr/bin/env bash
# Requires a disposable API 37 emulator with Magisk and the original Watch Manager APK.
# This script intentionally refuses physical devices. Take an emulator snapshot first.
set -euo pipefail
: "${ANDROID_SERIAL:?Set ANDROID_SERIAL to the disposable emulator serial}"
APK="${1:?Path to original Watch Manager APK}"
ZIP="${2:?Path to experimental module ZIP}"
PKG=com.samsung.wearable.watchuniteplugin
MOD=galaxywatch_media_crash_fix
root() { adb shell su -c "$1"; }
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
# Wait for the disposable device's credential-encrypted app data. The dummy
# APK has no activity; avoid incremental installation and do not fabricate storage.
adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard
adb install --no-incremental -r "$APK"
for i in $(seq 1 30); do
  if root "test -d /data/user/0/$PKG"; then break; fi
  sleep 1
done
if ! root "test -d /data/user/0/$PKG"; then
  echo 'Fixture installed but its user-0 data directory was not created' >&2
  adb shell dumpsys user >&2
  adb shell pm path "$PKG" >&2
  exit 1
fi
BEFORE="$(adb shell dumpsys package "$PKG" | grep -m1 'userId=\|appId=' | tr -d '\r')"
[[ -n "$BEFORE" ]]
root "test ! -e /data/adb/modules/$MOD"
root "touch /data/user/0/$PKG/.magisk-smoke-test"
adb push "$ZIP" /data/local/tmp/galaxywatch-fix.zip
root "magisk --install-module /data/local/tmp/galaxywatch-fix.zip"
for i in 1 2 3; do
  boot
  adb shell getenforce | grep -q Enforcing
  DUMP="$(adb shell dumpsys package "$PKG")"
  grep -q 'android.permission.BLUETOOTH_PRIVILEGED: granted=true' <<< "$DUMP"
  grep -q 'PRIVILEGED' <<< "$(grep -A 5 'privateFlags=' <<< "$DUMP")"
  root "test -f /data/user/0/$PKG/.magisk-smoke-test"
done
# Try to restore an ordinary installed copy before disabling the overlay.
adb install --no-incremental -r "$APK"
adb shell pm path "$PKG" | grep -q '^package:/data/app/'
root "touch /data/adb/modules/$MOD/disable"
boot
adb shell pm path "$PKG" | grep -q '^package:/data/app/'
AFTER="$(adb shell dumpsys package "$PKG" | grep -m1 'userId=\|appId=' | tr -d '\r')"
[[ "$BEFORE" == "$AFTER" ]]
root "test -f /data/user/0/$PKG/.magisk-smoke-test"
root "rm /data/user/0/$PKG/.magisk-smoke-test"
root "touch /data/adb/modules/$MOD/remove"
boot
echo "Emulator smoke test passed."
