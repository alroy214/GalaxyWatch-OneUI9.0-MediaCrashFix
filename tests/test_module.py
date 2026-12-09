import subprocess
import tempfile
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MODULE = ROOT / "module"
TARGET = "android.permission.BLUETOOTH_PRIVILEGED"
DENIED = "android.permission.INSTALL_PACKAGES"

def definition(name, owner="android", prot="signature|privileged"):
    return f"  Permission [{name}] (1):\n    sourcePackage={owner}\n    uid=1000 gids=[] type=0 prot={prot}\n"

class ModuleTests(unittest.TestCase):
    def generate(self, requested, definitions):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d)
            (p / "defs").write_text(definitions)
            (p / "pkg").write_text("    requested permissions:\n" + "".join(f"      {name}\n" for name in requested) + "    install permissions:\n")
            return subprocess.run(["awk", "-f", str(MODULE / "permissions.awk"), str(p / "defs"), str(p / "pkg")], capture_output=True, text=True)

    def test_minimal_allowlist(self):
        r = self.generate([TARGET, DENIED, "android.permission.INTERNET"], definition(TARGET) + definition(DENIED) + definition("android.permission.INTERNET", prot="normal"))
        self.assertEqual(r.returncode, 0, r.stderr)
        package = ET.fromstring(r.stdout).find("privapp-permissions")
        self.assertEqual([x.attrib["name"] for x in package.findall("permission")], [TARGET])
        self.assertEqual([x.attrib["name"] for x in package.findall("deny-permission")], [DENIED])

    def test_missing_target_fails_closed(self):
        r = self.generate([DENIED], definition(TARGET) + definition(DENIED))
        self.assertNotEqual(r.returncode, 0)
        self.assertEqual(r.stdout, "")

    def test_unrequested_permissions_not_granted(self):
        r = self.generate([TARGET], definition(TARGET) + definition(DENIED))
        self.assertEqual(r.returncode, 0)
        self.assertNotIn(DENIED, r.stdout)

    def test_shell_syntax(self):
        subprocess.run(["sh", "-n", str(MODULE / "customize.sh")], check=True)

if __name__ == "__main__":
    unittest.main()
