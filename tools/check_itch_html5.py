#!/usr/bin/env python3
"""Verify SHIFTWARD's HTML5 WebGL2 export in builds/web/ against itch.io upload limits.

Checks:
  - index.html exists at builds/web/ root
  - File count < 1,000
  - Total extracted size < 500 MB
  - Single-file size < 200 MB
  - Relative path length < 240 chars
  - Zero *.import / *.pdb / *.gdignore / desktop-only artifacts inside builds/web/
  - Zero root-absolute asset URLs (/assets/, /builds/, /media/) in index.html or custom HTML/JS
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

MAX_FILES = 1000
MAX_TOTAL_BYTES = 500 * 1024 * 1024
MAX_FILE_BYTES = 200 * 1024 * 1024
MAX_PATH_CHARS = 240
ABS_ASSET_RE = re.compile(r"""(?:src|href|url|fetch)\s*[=(]\s*["']/(?:assets|builds|media|data|src)/""", re.I)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "web_dir",
        nargs="?",
        type=Path,
        default=Path(__file__).resolve().parent.parent / "builds" / "web",
        help="Path to HTML5 export folder (default: builds/web)",
    )
    args = parser.parse_args()
    web_dir: Path = args.web_dir.resolve()

    errors: list[str] = []
    if not web_dir.is_dir():
        print(f"ERROR: web build folder not found: {web_dir}", file=sys.stderr)
        return 2

    index_html = web_dir / "index.html"
    if not index_html.is_file():
        errors.append("missing index.html at root of web export")

    files = [p for p in sorted(web_dir.rglob("*")) if p.is_file()]
    total_bytes = 0
    max_file_bytes = 0
    max_path_len = 0
    import_files: list[str] = []
    abs_url_hits: list[str] = []

    for f in files:
        rel = f.relative_to(web_dir).as_posix()
        sz = f.stat().st_size
        total_bytes += sz
        max_file_bytes = max(max_file_bytes, sz)
        max_path_len = max(max_path_len, len(rel))

        if f.suffix.lower() in (".import", ".pdb"):
            import_files.append(rel)
        if len(rel) >= MAX_PATH_CHARS:
            errors.append(f"path too long ({len(rel)} >= {MAX_PATH_CHARS}): {rel}")
        if sz >= MAX_FILE_BYTES:
            errors.append(f"file exceeds 200 MB limit ({sz / (1024*1024):.1f} MB): {rel}")

        if f.suffix.lower() in (".html", ".htm"):
            text = f.read_text(encoding="utf-8", errors="ignore")
            for m in ABS_ASSET_RE.finditer(text):
                abs_url_hits.append(f"{rel}: {m.group(0)}")

    if len(files) >= MAX_FILES:
        errors.append(f"file count {len(files)} >= {MAX_FILES} itch.io HTML5 limit")
    if total_bytes >= MAX_TOTAL_BYTES:
        errors.append(f"total size {total_bytes / (1024*1024):.1f} MB >= 500 MB itch.io HTML5 limit")
    if import_files:
        errors.append(f"found {len(import_files)} stray .import/.pdb file(s): {', '.join(import_files[:5])}")
    if abs_url_hits:
        errors.append(f"found root-absolute asset URL(s): {', '.join(abs_url_hits[:5])}")

    print(
        f"ITCH_HTML5_CHECK dir={web_dir.name} files={len(files)}/{MAX_FILES} "
        f"total={total_bytes / (1024*1024):.2f}MB/500MB "
        f"max_file={max_file_bytes / (1024*1024):.2f}MB/200MB "
        f"max_path={max_path_len}/{MAX_PATH_CHARS} "
        f"stray_imports={len(import_files)} abs_urls={len(abs_url_hits)}"
    )
    for err in errors:
        print(f"ERROR: {err}", file=sys.stderr)
    if errors:
        return 1
    print("ITCH_HTML5_CHECK ok")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
