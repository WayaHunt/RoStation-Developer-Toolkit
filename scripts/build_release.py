#!/usr/bin/env python3
"""Bundle local Studio extensions and build a deterministic source release ZIP."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import xml.etree.ElementTree as ET
import zipfile

ROOT = Path(__file__).resolve().parent.parent


def bundle():
    version = (ROOT / "VERSION").read_text(encoding="utf-8").strip()
    main = (ROOT / "studio" / "ToolkitMain.luau").read_text(encoding="utf-8")
    marker = "-- ROSTATION_EXTENSIONS"
    if main.count(marker) != 1:
        raise ValueError("Expected exactly one extension insertion marker")
    blocks = []
    for name in ("Builders.luau", "MotionEditor.luau"):
        content = (ROOT / "studio" / name).read_text(encoding="utf-8")
        blocks.append(f"-- BEGIN BUNDLED {name}\ndo\n    local mount = (function()\n{content}\n    end)()\n    mount(extensionContext)\nend\n-- END BUNDLED {name}")
    source = main.replace(marker, "\n".join(blocks))
    (ROOT / "Plugin.luau").write_text(source, encoding="utf-8")
    roblox = ET.Element("roblox", {"version": "4"})
    ET.SubElement(roblox, "External").text = "null"
    ET.SubElement(roblox, "External").text = "nil"
    item = ET.SubElement(roblox, "Item", {"class": "Script", "referent": "RBX00000000000000000000000000000001"})
    properties = ET.SubElement(item, "Properties")
    ET.SubElement(properties, "string", {"name": "Name"}).text = "RoStationToolkit"
    ET.SubElement(properties, "bool", {"name": "Disabled"}).text = "false"
    ET.SubElement(properties, "ProtectedString", {"name": "Source"}).text = source
    model = ROOT / "RoStation-Toolkit.rbxmx"
    ET.ElementTree(roblox).write(model, encoding="utf-8", xml_declaration=True)
    # Check exactly what was embedded, without claiming Studio execution.
    actual = ET.parse(model).find("./Item/Properties/ProtectedString[@name='Source']").text
    if actual != source:
        raise ValueError("Roblox XML source did not round-trip")
    return version, source


def package(output):
    version, source = bundle()
    output = output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    name = f"RoStation-Developer-Toolkit-v{version}"
    archive = output / (name + ".zip")
    excluded = {".git", ".venv", "__pycache__", "dist", ".pytest_cache"}
    files = []
    for path in sorted(ROOT.rglob("*")):
        if not path.is_file() or any(part in excluded for part in path.relative_to(ROOT).parts):
            continue
        if path.name.startswith(".env") or path.suffix in {".pyc", ".pyo", ".log", ".zip"}:
            continue
        files.append(path)
    hashes = {str(path.relative_to(ROOT)).replace("\\", "/"): hashlib.sha256(path.read_bytes()).hexdigest() for path in files}
    manifest = {"version": version, "sha256": hashes,
                "validation_note": "Checksums identify packaged bytes, not proof of Roblox Studio or live API execution."}
    with zipfile.ZipFile(archive, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for path in files:
            rel = str(path.relative_to(ROOT)).replace("\\", "/")
            info = zipfile.ZipInfo(name + "/" + rel, (2026, 11, 30, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = (0o100755 if path.suffix == ".sh" else 0o100644) << 16
            z.writestr(info, path.read_bytes())
        info = zipfile.ZipInfo(name + "/RELEASE_MANIFEST.json", (2026, 11, 30, 0, 0, 0))
        info.compress_type = zipfile.ZIP_DEFLATED
        z.writestr(info, json.dumps(manifest, ensure_ascii=False, indent=2) + "\n")
    with zipfile.ZipFile(archive) as z:
        if z.testzip() is not None:
            raise ValueError("Release archive integrity check failed")
        for path, digest in hashes.items():
            if hashlib.sha256(z.read(name + "/" + path)).hexdigest() != digest:
                raise ValueError("Archive content mismatch: " + path)
    return archive, len(files), len(source.encode("utf-8"))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bundle-only", action="store_true")
    parser.add_argument("--output", type=Path, default=ROOT / "dist")
    args = parser.parse_args()
    if args.bundle_only:
        version, source = bundle()
        print(f"Bundled v{version}: {len(source.encode('utf-8')):,} source bytes")
    else:
        archive, count, source_bytes = package(args.output)
        print(json.dumps({"archive": str(archive), "files": count, "source_bytes": source_bytes,
                          "archive_bytes": archive.stat().st_size}))


if __name__ == "__main__":
    main()
