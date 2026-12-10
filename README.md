# Galaxy Watch OneUI 9.0 Media Crash Fix

Magisk module for Samsung Watch Manager on Google Pixel. Not affiliated with Samsung.

## Compatibility and scope

- Android 17 (API 37), Magisk **31.1**, SELinux Enforcing, privileged-permission enforcement enabled.
- Initial installation requires a single, user-installed Watch Manager APK, version **2.2.17.26103051 (126103051)**. Other initial versions and split APKs are rejected. Samsung devices are excluded.
- An update to **2.2.17.26111051 (126111051)** with the module active passed emulator boot and rollback tests. This does not establish initial-install support for that newer version or confirm continued Bluetooth privilege after the upgrade.
- Android 17 emulator with ARM native bridge passed the scoped boot-safety tests using both Samsung-signed APKs. Physical Pixel boot safety is not guaranteed; actual media-crash resolution and real watch pairing/eSIM preservation are not tested.

[Validation evidence](docs/v1-validation.md) | [Releases](../../releases)

## Design

Watch Manager may crash when calling BluetoothDevice.getIdentityAddressWithType without BLUETOOTH_PRIVILEGED. The module copies the installed, unmodified APK into a systemless privileged app overlay. It generates a same-partition permission allowlist, grants BLUETOOTH_PRIVILEGED and denies other requested Android-platform privileged permissions. System-app status may independently grant additional permissions, particularly OEM-defined or preinstalled permissions. No boot image edits, boot scripts, SELinux policy changes, Samsung binaries or personal data are included in the module.

## Before installation

1. Verify the supported versions and download the V1 ZIP and SHA-256 checksum from Releases. Verify the digest before installing.
2. Retain a separate copy of the currently installed original APK outside the module, and a current backup of important phone data. An APK backup is not a backup of pairing or app data. Keep a matching stock boot/init_boot image and an authorized ADB connection available for recovery.
3. Read the rollback instructions below. If you cannot recover the phone without wiping data, do not install.
4. Install the ZIP via Magisk > Modules > Install from storage. If installation rejects your environment, do not bypass the check. Reboot normally only after a successful installation.

## Rollback and boot recovery

Android can discard the user-partition APK after the same package is promoted into the system partition. Removing the module without restoring an ordinary installed APK may lose app data or pairing.

For a normal rollback, while the module is enabled and Android boots, reinstall the original Samsung-signed APK at the currently installed version (or a compatible newer version, never downgrade) with `adb install --no-incremental -r WatchManager.apk`. Confirm `adb shell pm path com.samsung.wearable.watchuniteplugin` reports a path under /data/app/. Disable the module in Magisk and reboot; verify the app and data before removing the module and rebooting again. The emulator preserved CE/DE test markers using this sequence, not real watch pairing data.

If Android does not boot, use Magisk Safe Mode to disable modules (see the [official Magisk FAQ](https://github.com/topjohnwu/Magisk/blob/master/docs/faq.md)). If an authorized ADB root shell is available, disable only this module with `adb shell su -c 'touch /data/adb/modules/galaxywatch_media_crash_fix/disable'` and reboot. Emergency recovery is not proven to preserve Watch Manager data. Do not clear app data, unpair, reset the watch, or wipe the phone as a routine rollback step.

## Emulator validation

On a disposable API 37 emulator with Magisk 31.1, set ANDROID_SERIAL and run:

    bash tests/emulator-smoke.sh /path/to/original.apk /path/to/module.zip /path/to/upgrade.apk 126111051

The optional upgrade arguments test the update path. The script refuses physical devices. Restore an emulator snapshot if any check fails.

## References

- https://source.android.com/docs/core/permissions/perms-allowlist
- https://topjohnwu.github.io/Magisk/guides.html
