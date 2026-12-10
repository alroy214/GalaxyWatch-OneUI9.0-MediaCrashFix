#!/usr/bin/env bash
# Requires a disposable API 37 emulator with Magisk and a synthetic fixture or the original Watch Manager APK.
# This script intentionally refuses physical devices. Take an emulator snapshot first.
set -euo pipefail
: "${ANDROID_SERIAL:?Set ANDROID_SERIAL to the disposable emulator serial}"
APK="${1:?Path to original Watch Manager APK}"
ZIP="${2:?Path to experimental module ZIP}"
UPGRADE_APK="${3:-}"
UPGRADE_VERSION="${4:-}"
PKG=com.samsung.wearable.watchuniteplugin
MOD=galaxywatch_media_crash_fix
# Keep redirection and compound commands inside the remote root shell.
root() { adb shell "su -c '$1'"; }
TARGET=android.permission.BLUETOOTH_PRIVILEGED
permission_granted() { grep -Eq "^[[:space:]]*$1: granted=true([,[:space:]]|$)" <<< "$2"; }
stable_framework() {
  local sf ss
  sf="$(adb shell pidof surfaceflinger | tr -d '\r')"; ss="$(adb shell pidof system_server | tr -d '\r')"
  [[ -n "$sf" && -n "$ss" ]]
  for attempt in 1 2 3; do
    sleep 5
    [[ "$(adb shell pidof surfaceflinger | tr -d '\r')" == "$sf" ]]
    [[ "$(adb shell pidof system_server | tr -d '\r')" == "$ss" ]]
    adb shell pm path android | grep -q '^package:'
  done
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
BASE_DUMP="$(adb shell dumpsys package "$PKG")"
if permission_granted "$TARGET" "$BASE_DUMP"; then echo "Target permission already granted at baseline"; exit 1; fi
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
CE_DIR="/data/user/$USER_ID/$PKG"
root "test -d $CE_DIR"
MARKER="watchfix-data-integrity-$(date +%s)"
root "echo $MARKER > $DATA_DIR/.magisk-smoke-test; echo $MARKER > $CE_DIR/.magisk-smoke-test"
check_data() {
  [[ "$(root "cat $DATA_DIR/.magisk-smoke-test" | tr -d '\r')" == "$MARKER" ]]
  [[ "$(root "cat $CE_DIR/.magisk-smoke-test" | tr -d '\r')" == "$MARKER" ]]
}
check_data
adb push "$ZIP" /data/local/tmp/galaxywatch-fix.zip
root "magisk --install-module /data/local/tmp/galaxywatch-fix.zip"
for i in 1 2 3; do
  echo "Checking module boot $i/3"
  boot
  stable_framework
  adb shell getenforce | grep -q Enforcing
  DUMP="$(adb shell dumpsys package "$PKG")"
  permission_granted "$TARGET" "$DUMP"
  [[ "$(adb shell getprop ro.control_privapp_permissions | tr -d '\r')" == enforce ]]
  XML="$(root "cat /system/etc/permissions/privapp-galaxywatch-media-fix.xml")"
  DENIED="$(sed -n 's/.*<deny-permission name="\([^"]*\)".*/\1/p' <<< "$XML")"
  [[ -n "$DENIED" ]]
  while IFS= read -r p; do
    if permission_granted "$p" "$DUMP" && ! permission_granted "$p" "$BASE_DUMP"; then
      echo "Unexpected newly granted permission: $p"; exit 1
    fi
  done <<< "$DENIED"
  grep -q 'PRIVILEGED' <<< "$(grep -A 5 'privateFlags=' <<< "$DUMP")"
  check_data
done
# Exercise a real signed application upgrade while the original overlay is active.
if [[ -n "$UPGRADE_APK" ]]; then
  [[ "$UPGRADE_VERSION" =~ ^[0-9]+$ ]]
  echo "Testing signed Watch Manager upgrade to $UPGRADE_VERSION"
  adb install --no-incremental --user "$USER_ID" -r "$UPGRADE_APK"
  boot
  stable_framework
  DUMP="$(adb shell dumpsys package "$PKG")"
  grep -Eq "^[[:space:]]*versionCode=$UPGRADE_VERSION([[:space:]]|$)" <<< "$DUMP"
  [[ "$(grep -m1 'userId=\|appId=' <<< "$DUMP" | tr -d '\r')" == "$BEFORE" ]]
  adb shell getenforce | grep -q Enforcing
  [[ "$(adb shell getprop ro.control_privapp_permissions | tr -d '\r')" == enforce ]]
  check_data
  APK="$UPGRADE_APK"
  echo "Upgrade boot passed; validating rollback with the newer signed APK."
fi
# Try to restore an ordinary installed copy before disabling the overlay.
adb install --no-incremental --user "$USER_ID" -r "$APK"
adb shell pm path --user "$USER_ID" "$PKG" | grep -q '^package:/data/app/'
root "touch /data/adb/modules/$MOD/disable"
boot
adb shell pm path --user "$USER_ID" "$PKG" | grep -q '^package:/data/app/'
AFTER="$(adb shell dumpsys package "$PKG" | grep -m1 'userId=\|appId=' | tr -d '\r')"
[[ "$BEFORE" == "$AFTER" ]]
check_data
root "touch /data/adb/modules/$MOD/remove"
boot
stable_framework
adb shell pm path --user "$USER_ID" "$PKG" | grep -q '^package:/data/app/'
FINAL_DUMP="$(adb shell dumpsys package "$PKG")"
if permission_granted "$TARGET" "$FINAL_DUMP"; then echo "Privilege unexpectedly retained after removal"; exit 1; fi
check_data
root "test ! -e /data/adb/modules/$MOD"
root "rm $DATA_DIR/.magisk-smoke-test $CE_DIR/.magisk-smoke-test"
echo "Emulator smoke test passed."
