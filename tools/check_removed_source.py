#!/usr/bin/env python3
"""Fails when a removed catalogue identifier reappears in the repository.

The one-time migration module and the old public config file are the only
allowed places: the migration needs the old ids to purge their caches and
notification baselines, and already-installed app versions still read the old
public config. Everything else (code, tests, workflows, l10n, assets, docs)
must stay free of the removed source ids and class names.
"""

from __future__ import annotations

import pathlib
import sys

ROOT = pathlib.Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else (
    pathlib.Path(__file__).resolve().parent.parent
)

# Built from parts so this file does not trip its own guard.
REMOVED_IDS = [
    "cartoon" + "-tg",
    "cartoon" + "-sp",
    "arabic" + "-toons",
]
REMOVED_CLASSES = [
    "Cartoon" + "Catalogue",
    "Cartoon" + "Source",
    "ArabicToons" + "Source",
    "Cartoony" + "Crypto",
]
REMOVED_FILES = [
    "catalogue" + "_tg.json",
    "catalogue" + "_sp.json",
    "cartoon" + "_source.dart",
    "cartoon" + "_crypto.dart",
    "arabic_toons" + "_source.dart",
]
REMOVED_HOSTS = [
    # The main catalogue was restored as a live source; its old mirror and the
    # removed Arabic-toons host stay blocked.
    "carateen" + ".tv",
    "arabic-toons" + ".com",
]
REMOVED_LABELS = [
    "كرتون أيام " + "زمان",
    "كرتون " + "زمان",
    "أنمي " + "مدبلج",
]

PATTERNS = (
    [(pattern, "removed source id") for pattern in REMOVED_IDS]
    + [(pattern, "removed adapter class") for pattern in REMOVED_CLASSES]
    + [(pattern, "removed cache file") for pattern in REMOVED_FILES]
    + [(pattern, "removed source host") for pattern in REMOVED_HOSTS]
    + [(pattern, "removed label") for pattern in REMOVED_LABELS]
    + [
        ("'ctg:'", "removed id prefix"),
        ('"ctg:"', "removed id prefix"),
        ("'csp:'", "removed id prefix"),
        ('"csp:"', "removed id prefix"),
    ]
)

ALLOWED = {
    "config/sources.json",
    "lib/core/settings/removed_source_migration.dart",
    "tools/check_removed_source.py",
}

TEXT_SUFFIXES = {".dart", ".py", ".yml", ".yaml", ".json", ".arb", ".md", ".xml", ".gradle", ".kts", ".sh"}
SKIP_DIRS = {".git", ".dart_tool", "build", "node_modules", ".idea", ".gradle"}


def main() -> int:
    failures: list[str] = []
    for path in sorted(ROOT.rglob("*")):
        if not path.is_file() or path.suffix not in TEXT_SUFFIXES:
            continue
        rel = path.relative_to(ROOT).as_posix()
        if rel in ALLOWED or any(part in SKIP_DIRS for part in path.parts):
            continue
        try:
            text = path.read_text(encoding="utf-8")
        except (UnicodeDecodeError, OSError):
            continue
        for pattern, label in PATTERNS:
            if pattern in text:
                failures.append(f"{rel}: {label} ({pattern})")
    if failures:
        print("Removed-source guard failed:")
        for failure in failures:
            print("  " + failure)
        print(f"\n{len(failures)} issue(s). Remove the old source identifier or update the allowlist with a reason.")
        return 1
    print("Removed-source guard passed: no removed source identifiers.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
