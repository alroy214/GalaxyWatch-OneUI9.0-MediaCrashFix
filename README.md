# Galaxy Watch OneUI 9.0 Media Crash Fix

Experimental Magisk module for Samsung Watch Manager on non-Samsung Android devices. Not affiliated with Samsung.

## Problem

Watch Manager (com.samsung.wearable.watchuniteplugin), version 2.2.17.26103051 (126103051), can crash repeatedly when media routing calls BluetoothDevice.getIdentityAddressWithType without BLUETOOTH_PRIVILEGED.

## Design

The module copies the existing, unmodified APK locally into a systemless privileged app overlay. It generates a same-partition permission allowlist from the device's permission definitions, grants BLUETOOTH_PRIVILEGED and denies other requested Android-platform privileged permissions. System-app status may independently grant additional permissions, particularly OEM-defined or preinstalled permissions. No Samsung APK, personal logs or device data are distributed.

## Status: experimental / emulator only

Physical devices are intentionally blocked by the installer until boot and rollback tests pass. The target is API 37 with Magisk, SELinux Enforcing and privileged-permission enforcement enabled. Samsung devices are excluded. Split APKs and other app versions are unsupported.

The CI workflow validates the allowlist generator, shell syntax and ZIP packaging. It does NOT prove Android boot safety. The separate emulator test requires a disposable API 37 emulator with working Magisk and a legally obtained original Watch Manager APK compatible with the emulator architecture. A physical watch is not required.

## Emulator validation

Take a snapshot before testing. Set ANDROID_SERIAL to the emulator's ADB serial, then run:

    bash tests/emulator-smoke.sh /path/to/original.apk /path/to/module.zip

The script attempts three real reboots and checks package flags, Bluetooth permission, SELinux, app data and rollback. It refuses physical devices. If any check fails, restore the snapshot. An emulator pass is not a guarantee of Pixel compatibility.

## Rollback warning

Android may discard the original data-partition APK when the same package is added to the system partition. Simply removing the module could therefore cause package or app-data loss. Retain the original APK externally and validate the reinstall/disable sequence in the emulator first. Do not clear Watch Manager data, unpair the watch or reset the watch. No physical-device installation is supported by this experimental version.

## References

- https://source.android.com/docs/core/permissions/perms-allowlist
- https://topjohnwu.github.io/Magisk/guides.html
