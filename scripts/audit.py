import json, os, re, subprocess, sys
from collections import Counter
from pathlib import Path

edges = dict(wire="", core="wire", ffi="wire core", gateway="wire", cli="wire core adapter-kit adapter-claude adapter-agy")
edges.update({"adapter-kit": "wire", "adapter-claude": "wire adapter-kit", "adapter-agy": "wire adapter-kit"})
external = {"wire": {"serde", "serde_json", "sha2"}, "gateway": {"axum", "tokio", "hyper", "hyper-util"}}
allowed = set("MIT Apache-2.0 ISC BSD-2-Clause BSD-3-Clause BSD-4-Clause 0BSD Unlicense CC0-1.0".split())


def lines():
    counts, bridge = Counter(), 0
    for root, dirs, files in os.walk("."):
        base = Path(root)
        dirs[:] = [d for d in dirs if str(base / d) not in {
            ".git", ".tools", ".build", "target", "ios/Parley.xcodeproj", "mac/ParleyMac.xcodeproj", "ios/ParleyCore.xcframework"}]
        if any((base / d).is_symlink() for d in dirs + files):
            sys.exit(f"unsafe link under {base}")
        for f in files:
            p = base / f
            if p.suffix == ".md" or str(p) in {".gitignore", "Cargo.lock"} or f == ".DS_Store":
                continue
            if p.parent == Path("tools/render_previews") and f in {"Marks.swift", "Render.swift", "render.sh"}:
                continue
            if p.suffix == ".png" and (p.parent in {Path("docs/previews", d) for d in ("icons", "main", "variants", "groupchat", "native", "simple")} or str(p) == "ios/App/Assets.xcassets/AppIcon.appiconset/AppIcon.png"):
                data = p.read_bytes()
                if not data.startswith(b"\x89PNG\r\n\x1a\n") or not data.endswith(b"IEND\xaeB`\x82"):
                    sys.exit(f"invalid PNG {p}")
                continue
            comments = ("#",) if p.suffix in {".py", ".sh", ".yml", ".toml"} else ("//",)
            n = sum(bool(s.strip()) and not s.lstrip().startswith(comments) for s in p.read_text().splitlines())
            counts["/".join(p.parts[:2]) if p.parts[0] in {"ios", "crates", "mac"} else p.parts[0]] += n
            if p.parts[0] == "include" or f == "Bridge.swift" or ("parley-ffi" in p.parts and p.suffix == ".rs"):
                bridge += n
    for name, count in sorted(counts.items()):
        print(f"{name:30} {count:4}")
    ui = counts["ios/App"] + counts["ios/Share"] + counts["mac/App"]
    engine = sum(counts.values()) - ui
    limits = {"non-UI": (engine, 6037), "UI": (ui, 9116), "bridge": (bridge, 160),
              "core": (counts["crates/parley-core"], 2000)}
    for path, count in counts.items():
        if path.startswith("crates/parley-adapter-"):
            limits[path] = (count, 400)
    print(" | ".join(f"{name} {count}/{limit}" for name, (count, limit) in limits.items()), flush=True)
    if any(count > limit for count, limit in limits.values()):
        sys.exit("line budget exceeded")


def license_ok(expr):
    tokens = re.findall(r"[\w.+-]+|[^\s]", expr or "")
    operand, depth = True, 0
    for t in tokens:
        if operand and t == "(":
            depth += 1
        elif not operand and t == ")" and depth:
            depth -= 1
        elif (operand and t in allowed) or (not operand and t in {"AND", "OR", "/"}):
            operand = not operand
        else:
            return False
    return not operand and depth == 0


def audit(meta):
    members = set(meta["workspace_members"])
    names = {p["name"] for p in meta["packages"] if p["id"] in members}
    if names != {"parley-" + n for n in edges} or len(members) != len(names):
        sys.exit("workspace mismatch")
    rows = []
    for p in meta["packages"]:
        name, version, license_id = p["name"], p["version"], p["license"]
        if p["id"] not in members:
            selected = license_id
            if (name, version, license_id) == ("ryu", "1.0.23", "Apache-2.0 OR BSL-1.0"):
                notice = Path(p["manifest_path"]).with_name("LICENSE-APACHE").read_text()
                if "Version 2.0, January 2004" not in notice:
                    sys.exit("Apache license missing")
                selected = "Apache-2.0"
            if (name, version, license_id) == ("wasi", "0.11.1+wasi-snapshot-preview1", "Apache-2.0 WITH LLVM-exception OR Apache-2.0 OR MIT"):
                if "Permission is hereby granted" not in Path(p["manifest_path"]).with_name("LICENSE-MIT").read_text():
                    sys.exit("MIT license missing")
                selected = "MIT"
            if name in names or not license_ok(selected):
                sys.exit(f"rejected {name} {version} {license_id}")
            rows.append(f"| {name} | {version} | {license_id} | {selected} |")
            continue
        key = name.removeprefix("parley-")
        if Path(p["manifest_path"]).resolve() != Path("crates", name, "Cargo.toml").resolve():
            sys.exit(f"unexpected workspace path: {name}")
        for d in p["dependencies"]:
            dest = d["name"]
            if key == "gateway" and d.get("kind") == "dev" and (dest == "tower" or (
                dest == "parley-core" and d.get("path") == str(Path("crates/parley-core").resolve()))):
                continue
            if dest in names:
                if dest.removeprefix("parley-") in edges[key].split() and d.get("path") == str(Path("crates", dest).resolve()):
                    continue
            elif dest in external.get(key, set()) and not d.get("path"):
                continue
            sys.exit(f"forbidden {name} -> {dest}")
    return sorted(rows)


if __name__ == "__main__":
    lines()
    try:
        subprocess.run(["xcrun", "clang-format", "--dry-run", "--Werror", "include/parley_ffi.h", "tests/bridge_double.c"], check=True)
        subprocess.run(["cargo", "fmt", "--all", "--check"], check=True)
        subprocess.run(["rustfmt", "--edition", "2021", "--check", *map(str, sorted(Path("crates/parley-cli/src").glob("*_entry.rs")))], check=True)
        subprocess.run(["xcrun", "swift-format", "lint", "--strict", "--recursive", "ios", "tests"], check=True)
        rows = audit(json.loads(subprocess.check_output(["cargo", "metadata", "--offline", "--locked", "--format-version=1"])))
    except (FileNotFoundError, subprocess.CalledProcessError) as err:
        sys.exit(f"INCOMPLETE: {err}")
    header = f"# Third-party licenses\n\nCargo metadata, {len(rows)} external packages.\n\n| Crate | Version | SPDX | Used under |\n|---|---|---|---|\n"
    Path("THIRD_PARTY_LICENSES.md").write_text(header + "".join(row + "\n" for row in rows))
    print(f"Dependency graph and {len(rows)} external licenses passed")
