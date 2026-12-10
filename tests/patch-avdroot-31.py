"""Adapt pinned avdroot v0.1.1 to the official Magisk 31.1 stub removal.
Only used in disposable CI. No changes to Magisk binaries or APK.
"""
from pathlib import Path
import sys

root = Path(sys.argv[1]) / "internal/magisk"

def edit(name, old, new):
    p = root / name
    s = p.read_text()
    if s.count(old) != 1:
        raise RuntimeError(f"Unexpected upstream source: {name}")
    p.write_text(s.replace(old, new))

edit("payload.go", '\tfor _, a := range assets {\n', '\tfor _, a := range assets {\n\t\tif a.path == "assets/stub.apk" && p.VersionCode >= 31100 && !hasEntry(zr, a.path) { continue }\n')
edit("patch.go", '\ta.AddFile(0o644, "overlay.d/sbin/stub.xz", stubXZ)', '\tif len(p.Stub) != 0 { a.AddFile(0o644, "overlay.d/sbin/stub.xz", stubXZ) }')
edit("env.go", '\tfor _, name := range envAssets {\n', '\tfor _, name := range envAssets {\n\t\tif name == "assets/stub.apk" && !hasEntry(zr, name) {\n\t\t\tuf, err := readZipFile(zr, "assets/util_functions.sh"); if err != nil { return nil, err }\n\t\t\tm := reMagiskVerCode.FindSubmatch(uf); var code int; if m != nil { fmt.Sscanf(string(m[1]), "%d", &code) }; if code >= 31100 { continue }\n\t\t}\n')

# ChromeOS signing utilities are not needed for this disposable Android AVD.
edit("env.go", '\tfor _, name := range envChromeOS {\n', '\tfor _, name := range envChromeOS {\n\t\tif !hasEntry(zr, "assets/chromeos/"+name) { continue }\n')
