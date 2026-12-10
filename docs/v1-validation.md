# V1 release acceptance

No stable release or physical-device installation until all applicable gates pass. The owner's daily-use Pixel is not a QA device.

| Gate | Evidence required |
| --- | --- |
| Static CI | Passing tests and installable ZIP |
| API 37 / Magisk 31.0 synthetic fixture | Passed original smoke test, run [48457245105](https://github.com/alroy214/GalaxyWatch-OneUI9.0-MediaCrashFix/actions/runs/48457245105); strengthened test must also pass |
| API 37 / Magisk 31.1 synthetic fixture | Passing matrix job with actual 31.1 verified |
| Permissions | Missing target at baseline, granted after installation, no new denied platform privileges, absent after removal; SELinux and enforcement intact |
| Real Watch Manager | Samsung-signed original APK (version 126103051) on disposable compatible ARM Android 17, repeat all relevant boot and data checks; retain original outside module |
| App upgrade | Install newer signed Watch Manager build, verify package identity, privileges, app data and restore path; document supported version range |
| Real media crash | Reproduce original Bluetooth SecurityException on dedicated compatible hardware, then verify absence after fix during media playback and controls |
| Pairing and recovery | Preserve pairing, app data and watch/eSIM configuration on dedicated test hardware; validate rollback without reset |
| Release | All gates recorded with actual evidence; versioned ZIP, checksum, install and recovery docs |

## Constraints

Public CI uses only a synthetic APK, no Samsung binaries, credentials or private device data. The real Watch Manager APK contains ARM native libraries. A passing x86_64 fixture test is not evidence of real Samsung compatibility. Use a separate authorized disposable ARM environment or dedicated test hardware for original APK validation. Do not use the owner's daily phone as a substitute.

For each run record the exact build, Magisk version, Android build fingerprint, expected and observed results, and diagnostics (redacted). A missing environment or device is a blocked gate, not a pass.
