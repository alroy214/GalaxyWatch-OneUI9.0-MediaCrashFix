# Invoked by the Magisk module installer.
PKG=com.samsung.wearable.watchuniteplugin
EXPECTED_VERSION=126103051

[ "$BOOTMODE" = true ] || abort "Install only from a booted Android system."
[ "$(getprop ro.build.version.sdk)" = 37 ] || abort "Only API 37 has been targeted."
[ "$(magisk -v | cut -d: -f1)" = 31.1 ] || abort "Only Magisk 31.1 is supported."
[ "$(getprop ro.control_privapp_permissions)" = enforce ] || abort "Privileged permission enforcement must be active."
[ "$(getenforce)" = Enforcing ] || abort "SELinux must be Enforcing."
[ "$(getprop ro.product.manufacturer | tr '[:upper:]' '[:lower:]')" != samsung ] || abort "Samsung devices do not need this module."
if [ "$(getprop ro.kernel.qemu)" != 1 ]; then
  [ "$(getprop ro.product.brand)" = google ] || abort "Only Google Pixel and test emulators are supported."
fi

DUMP="$MODPATH/package.tmp"
PERMS="$MODPATH/permissions.tmp"
dumpsys package "$PKG" > "$DUMP" || abort "Cannot inspect Watch Manager."
dumpsys package permissions > "$PERMS" || abort "Cannot inspect Android permissions."
grep -Eq "^[[:space:]]*versionCode=$EXPECTED_VERSION([[:space:]]|$)" "$DUMP" || abort "Unsupported Watch Manager version."
PATHS="$(pm path "$PKG")"
[ "$(printf '%s\n' "$PATHS" | grep -c '^package:')" = 1 ] || abort "Missing package or split APKs; unsupported."
APK="${PATHS#package:}"
case "$APK" in /data/app/*/base.apk) ;; *) abort "Expected a user-installed base.apk." ;; esac
[ -f "$APK" ] || abort "APK unavailable."
DEST="$MODPATH/system/priv-app/GalaxyWatchManager"
XML="$MODPATH/system/etc/permissions/privapp-galaxywatch-media-fix.xml"
mkdir -p "$DEST" "${XML%/*}" || abort "Cannot create module directories."
awk -f "$MODPATH/permissions.awk" "$PERMS" "$DUMP" > "$XML" || abort "Cannot derive permission allowlist."
cp "$APK" "$DEST/base.apk" || abort "Cannot copy original APK."
cmp "$APK" "$DEST/base.apk" || abort "APK verification failed."
if [ -d "${APK%/*}/lib" ]; then
  cp -R "${APK%/*}/lib" "$DEST/lib" || abort "Cannot copy native libraries."
fi
rm -f "$DUMP" "$PERMS"
set_perm_recursive "$MODPATH/system" 0 0 0755 0644
ui_print "- V1 systemless module staged."
ui_print "- Keep a separate backup of the original APK. Read rollback instructions before rebooting."
