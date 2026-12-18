#!/usr/bin/env python3
"""Verify the shipped upstream source, sole bridge adaptation, and plugin wiring.

No network, Quickshell installation, or desktop session is required.
"""
import hashlib
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
VENDOR = ROOT / "vendor/ii"
errors = []


def check(condition, message):
    if not condition:
        errors.append(message)


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def inside(base, relative):
    path = base / relative
    check(path.resolve().is_relative_to(base.resolve()), f"Path escapes source tree: {relative}")
    return path


provenance = json.loads((ROOT / "provenance/upstream.json").read_text())
originals = provenance["originalFiles"]
patch_file = ROOT / "provenance/integration-patches.json"
patches = json.loads(patch_file.read_text()) if patch_file.is_file() else {}
extension_file = ROOT / "provenance/extensions.json"
extensions = json.loads(extension_file.read_text()) if extension_file.is_file() else {}
adapted = {"shell.qml", *patches}
check(re.fullmatch(r"[a-f0-9]{40}", provenance["revision"]), "Invalid upstream revision")
check(re.fullmatch(r"[a-f0-9]{40}", provenance["shapes"]["revision"]), "Invalid shapes revision")
check(set(provenance.get("adaptedFiles", [])) == adapted,
      "Adapted files must exactly match the entrypoint and documented integration patches")
for relative, metadata in patches.items():
    check(relative in originals, f"Patch references untracked file: {relative}")
    check(metadata.get("originalSha256") == originals.get(relative), f"Patch original hash differs: {relative}")
    check(bool(metadata.get("reason", "").strip()), f"Patch has no reason: {relative}")
for relative, expected in originals.items():
    path = inside(VENDOR, relative)
    check(path.is_file(), f"Missing upstream file: {relative}")
    if relative == "shell.qml":
        check(digest(ROOT / "provenance/shell.upstream.qml") == expected,
              "Archived original shell.qml does not match upstream hash")
        if path.is_file():
            check(path.read_bytes() == (ROOT / "provenance/entrypoint.qml").read_bytes(),
                  "Adapted shell.qml differs from reviewed entrypoint.qml")
    elif path.is_file():
        check(digest(path) == patches.get(relative, {}).get("sha256", expected),
              f"Modified upstream file not matching recorded integration patch: {relative}")
for relative, metadata in extensions.items():
    check(relative not in originals, f"Extension silently replaces base upstream source: {relative}")
    check(bool(metadata.get("repository")) and bool(metadata.get("sourcePath")), f"Extension lacks source: {relative}")
    check(bool(re.fullmatch(r"[a-f0-9]{40}", metadata.get("revision", ""))), f"Extension lacks pinned revision: {relative}")
    path = inside(VENDOR, relative)
    check(path.is_file() and digest(path) == metadata.get("sha256"), f"Extension differs from recorded original source: {relative}")
mounts = {"modules/nativeClockBridge": "native/clock", "modules/nativeWorldClocks": "native/worldClocks", "modules/nativeMediaBridge": "native/mpris", "modules/nativeWorkspacesBridge": "native/workspaces"}
adapter_inventory = set()
for relative, target in mounts.items():
    mount = VENDOR / relative
    check(mount.is_dir() and not mount.is_symlink(), f"Native namespace must be a packaged directory: {relative}")
    for source in (ROOT / target).rglob("*"):
        if not source.is_file() or "__pycache__" in source.parts or source.suffix == ".pyc":
            continue
        name = source.relative_to(ROOT / target)
        packaged = mount / name
        adapter_inventory.add((Path(relative) / name).as_posix())
        check(packaged.is_file() and not packaged.is_symlink() and digest(packaged) == digest(source),
              f"Packaged native adapter differs from canonical source: {relative}/{name}")
for path in VENDOR.rglob("*"):
    if path.is_symlink():
        check(False, f"Plugin distribution cannot contain vendor symlinks: {path}")
actual = {p.relative_to(VENDOR).as_posix() for p in VENDOR.rglob("*") if p.is_file()}
expected_inventory = set(originals) | set(extensions) | adapter_inventory
check(actual == expected_inventory, f"Vendor inventory differs: extra={sorted(actual - expected_inventory)}; missing={sorted(expected_inventory - actual)}")

imports = 0
for path in VENDOR.rglob("*.qml"):
    for reference in re.findall(r'^\s*import\s+["\']([^"\']+)["\']', path.read_text(), re.MULTILINE):
        if reference.startswith(("/", "qrc:", "file:", "http:", "https:")):
            continue
        imports += 1
        check((path.parent / reference).exists(),
              f"Missing relative QML import in {path.relative_to(ROOT)}: {reference}")

manifest = json.loads((ROOT / "manifest.json").read_text())
for kind, relative in manifest["entryPoints"].items():
    check(inside(ROOT, relative).is_file(), f"Missing {kind} entrypoint: {relative}")
check((ROOT / "bin/ii-control-center").is_file(), "Missing runtime launcher")
icon = json.loads((ROOT / "provenance/icon.json").read_text())
icon_path = inside(ROOT, icon["path"])
check(icon_path.is_file() and digest(icon_path) == icon["sha256"], "Previous plugin icon bytes changed")
previous_icon = ROOT.parent / "omarchy-ii-control-center" / icon["path"]
if previous_icon.is_file():
    check(previous_icon.read_bytes() == icon_path.read_bytes(), "Icon differs from previous local plugin")

if errors:
    print("FAIL:\n" + "\n".join(f"- {message}" for message in errors), file=sys.stderr)
    sys.exit(1)
print(f"PASS: {len(originals)} base upstream files and {len(extensions)} original fork extensions verified; {len(adapted)} documented integration adaptations; "
      f"{imports} relative imports resolve; manifest entrypoints and original icon verified.")
