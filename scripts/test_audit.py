import tomllib, unittest
from pathlib import Path
from unittest.mock import patch
from audit import audit, license_ok, lines


class Governance(unittest.TestCase):
    def setUp(self):
        self.pkgs = {}
        for p in Path("crates").glob("*/Cargo.toml"):
            cfg = tomllib.loads(p.read_text())
            name = cfg["package"]["name"]
            deps = [dict(name=k, path=str((p.parent / v["path"]).resolve())) if isinstance(v, dict) and "path" in v else dict(name=k)
                    for k, v in cfg.get("dependencies", {}).items()]
            self.pkgs[name] = dict(id=name, name=name, manifest_path=str(p), version="0.1.0", license=None, dependencies=deps)
        self.meta = dict(workspace_members=list(self.pkgs), packages=list(self.pkgs.values()))

    def test_manifests(self):
        self.assertEqual(audit(self.meta), [])

    def test_bad_edges(self):
        for src, dest in [("core", "reqwest"), ("wire", "axum"), ("core", "parley-cli"), ("adapter-agy", "parley-adapter-claude")]:
            deps = self.pkgs["parley-" + src]["dependencies"]
            deps.append(dict(name=dest, path=str(Path("crates", dest).resolve())))
            self.assertRaises(SystemExit, audit, self.meta)
            deps.pop()

    @patch("builtins.print")
    def test_limits(self, _):
        for folder, file, maximum in [("include", "api.h", 160), ("tests", "sample.rs", 3000)]:
            with patch("os.walk", return_value=[(folder, [], [file])]), patch.object(Path, "read_text") as read:
                read.return_value = "// comment\n\n" + "x\n" * maximum
                lines()
                read.return_value += "y\n"
                self.assertRaises(SystemExit, lines)

    def test_licenses(self):
        for good in ["MIT", "Apache-2.0/MIT", "(MIT OR ISC) AND BSD-3-Clause", "CC0-1.0"]:
            self.assertTrue(license_ok(good))
        dep = dict(id="demo", name="demo", version="1")
        self.meta["packages"].append(dep)
        for bad in [None, "", "MIT-", "MPL-2.0", "GPL-3.0", "LGPL-2.1", "AGPL-3.0", "MIT OR unknown", "MIT OR", "(ISC"]:
            dep["license"] = bad
            self.assertRaises(SystemExit, audit, self.meta)


if __name__ == "__main__":
    unittest.main()
