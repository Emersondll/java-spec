#!/usr/bin/env python3
"""Rebuilds java-spec.skill from the files in this repository.

Usage:  python3 package.py
The same input gives the same bytes, so an unchanged spec leaves no git diff.
"""
import pathlib
import zipfile

ROOT = pathlib.Path(__file__).resolve().parent
OUTPUT = ROOT / "java-spec.skill"
TOP_LEVEL = ["LICENSE", "README.md", "SKILL.md"]
FOLDERS = ["agents", "references", "scripts"]

files = [ROOT / name for name in TOP_LEVEL]
for folder in FOLDERS:
    files += [p for p in (ROOT / folder).rglob("*") if p.is_file() and "__pycache__" not in p.parts]

with zipfile.ZipFile(OUTPUT, "w", zipfile.ZIP_DEFLATED) as archive:
    for path in sorted(files):
        entry = zipfile.ZipInfo(f"java-spec/{path.relative_to(ROOT).as_posix()}")
        entry.compress_type = zipfile.ZIP_DEFLATED
        entry.external_attr = 0o644 << 16
        archive.writestr(entry, path.read_bytes())

print(f"{OUTPUT.name}: {len(files)} files")
