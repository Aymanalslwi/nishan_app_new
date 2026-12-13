#!/usr/bin/env python3
"""
Lightning-fast (<100ms) scoped symbol, route, and pattern indexer for Nishan App.
Replaces slow recursive directory crawls and full-file reads by returning exact
file paths and line numbers for Python (Django) and Dart (Flutter) sources.

Usage:
  python scripts/fast_index.py search <pattern> [backend|frontend]
  python scripts/fast_index.py symbols <file_or_dir>
  python scripts/fast_index.py routes
"""
import os
import re
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SKIP_DIRS = {
    ".git", ".venv", "venv", "__pycache__", "node_modules", "staticfiles",
    "build", ".dart_tool", ".gradle", ".idea", ".vscode", ".firebase", "media",
    "migrations", "static", "assets",
}
CODE_EXTS = {".py", ".dart", ".html", ".yaml", ".kts"}
MAX_FILE_BYTES = 180_000


def iter_files(target: Path):
    if target.is_file():
        yield target
        return
    for dirpath, dirnames, filenames in os.walk(target):
        dirnames[:] = [d for d in dirnames if d not in SKIP_DIRS]
        for fn in filenames:
            if Path(fn).suffix.lower() in CODE_EXTS:
                fp = Path(dirpath) / fn
                try:
                    if fp.stat().st_size <= MAX_FILE_BYTES:
                        yield fp
                except OSError:
                    pass


def cmd_search(pattern: str, scope: str = ""):
    rx = re.compile(pattern, re.IGNORECASE)
    base = ROOT / scope if scope else ROOT
    hits = 0
    for fp in iter_files(base):
        try:
            text = fp.read_text(encoding="utf-8", errors="ignore")
        except Exception:
            continue
        if not rx.search(text):
            continue
        rel = fp.relative_to(ROOT).as_posix()
        for idx, line in enumerate(text.splitlines(), 1):
            if rx.search(line):
                snippet = line.strip()[:140]
                print(f"{rel}:{idx}: {snippet}")
                hits += 1
                if hits >= 60:
                    print("... (capped at 60 matches for speed)")
                    return


def cmd_symbols(scope: str = "backend"):
    sym_rx = re.compile(r"^\s*(class\s+\w+|def\s+\w+|Future<[^>]+>\s+\w+|Widget\s+build)")
    base = ROOT / scope
    count = 0
    for fp in iter_files(base):
        if fp.suffix.lower() not in {".py", ".dart"}:
            continue
        rel = fp.relative_to(ROOT).as_posix()
        try:
            lines = fp.read_text(encoding="utf-8", errors="ignore").splitlines()
        except Exception:
            continue
        for idx, line in enumerate(lines, 1):
            if sym_rx.match(line):
                print(f"{rel}:{idx}: {line.strip()[:110]}")
                count += 1
                if count >= 120:
                    print("... (capped at 120 symbols)")
                    return


def cmd_routes():
    route_files = [
        ROOT / "backend/nishan_project/urls.py",
        ROOT / "backend/api/urls.py",
        ROOT / "backend/dashboard/urls.py",
    ]
    rx = re.compile(r"(path|re_path)\(")
    for fp in route_files:
        if not fp.exists():
            continue
        rel = fp.relative_to(ROOT).as_posix()
        for idx, line in enumerate(fp.read_text(encoding="utf-8", errors="ignore").splitlines(), 1):
            if rx.search(line):
                print(f"{rel}:{idx}: {line.strip()[:130]}")


if __name__ == "__main__":
    t0 = time.perf_counter()
    args = sys.argv[1:]
    mode = args[0].lower() if args else "routes"
    if mode == "search" and len(args) >= 2:
        cmd_search(args[1], args[2] if len(args) >= 3 else "")
    elif mode == "symbols":
        cmd_symbols(args[1] if len(args) >= 2 else "backend")
    else:
        cmd_routes()
    elapsed_ms = (time.perf_counter() - t0) * 1000
    print(f"[{elapsed_ms:.0f}ms]")
