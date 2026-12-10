# V1 release acceptance

Primary release goal: minimize bootloop and rollback risk on Android 17 with Magisk 31.1. The owner's daily-use Pixel is not a QA device. Emulator results cannot guarantee physical-device boot safety.

| Gate | Evidence / status |
| --- | --- |
| Static CI | Passed [48552580390](https://github.com/alroy214/GalaxyWatch-OneUI9.0-MediaCrashFix/actions/runs/48552580390) |
| API 37 / Magisk 31.1 synthetic fixture | Passed [48460735742](https://github.com/alroy214/GalaxyWatch-OneUI9.0-MediaCrashFix/actions/runs/48460735742) |
| Original signed Watch Manager 126103051 | Passed [48552580364](https://github.com/alroy214/GalaxyWatch-OneUI9.0-MediaCrashFix/actions/runs/48552580364) using Android 17 x86_64 with ARM native bridge |
| Boot stability and permissions | Three module-enabled boots, target permission granted, denied platform privileges checked, SELinux and enforcement intact; passed original APK smoke test |
| Rollback | CE/DE marker contents and package identity preserved during tested reinstall/disable/remove sequence; target permission absent after removal; passed original APK smoke test |
| App upgrade | Pending: verify boot and rollback behavior when the installed APK changes; document version restrictions |
| Release | Versioned ZIP, checksum, strict target checks and recovery instructions; no claim of zero bootloop risk |

## Scope

Testing the original media crash with a connected physical watch and validating pairing/eSIM behavior on hardware are explicitly outside the V1 release gate. The actual media-crash fix and preservation of real pairing data are not proven by emulator tests. Do not reset or unpair the watch, and do not use the owner's daily phone for development testing.

Public CI downloads a third-party-hosted Samsung APK only after checking its signature against the pinned signer and exact package/version. The downloaded hash is recorded; it differs from the APKMirror reference. No Samsung APK is redistributed. No personal device data is uploaded.

Physical installation remains blocked until the remaining scoped validation and release preparation are complete.
