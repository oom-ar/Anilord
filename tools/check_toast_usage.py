#!/usr/bin/env python3
"""Fails when a toast bypasses the one AppToast service.

Checked in lib/:
  * no raw SnackBar, ScaffoldMessenger, MaterialBanner or Fluttertoast calls;
  * no direct toastification use;
  * no raw string literal passed as the toast message.

The facade and the message catalog are the only allowed owners.
"""

from __future__ import annotations

import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SCANNED = ROOT / "lib"
ALLOWED = {
    ROOT / "lib" / "core" / "widgets" / "app_toast.dart",
    ROOT / "lib" / "core" / "widgets" / "toast_messages.dart",
}

RULES = [
    ("raw SnackBar", re.compile(r"\bSnackBar\b|\bshowSnackBar\b")),
    ("raw ScaffoldMessenger", re.compile(r"\bScaffoldMessenger\b")),
    ("raw MaterialBanner", re.compile(r"\bMaterialBanner\b")),
    ("raw Fluttertoast", re.compile(r"\bFluttertoast\b")),
    ("direct toastification", re.compile(r"toastification", re.IGNORECASE)),
    (
        "raw toast string",
        re.compile(
            r"AppToast\.(?:show|success|error|info|warning|undo|afterDismiss)\(\s*"
            r"(?:context\s*,\s*)?[\"']"
        ),
    ),
]


def main() -> int:
    failures: list[str] = []
    for path in sorted(SCANNED.rglob("*.dart")):
        if path in ALLOWED or "l10n" in path.relative_to(ROOT).parts:
            continue
        text = path.read_text(encoding="utf-8")
        for number, line in enumerate(text.splitlines(), 1):
            stripped = line.strip()
            if stripped.startswith("//"):
                continue
            for label, pattern in RULES:
                if pattern.search(line):
                    rel = path.relative_to(ROOT).as_posix()
                    failures.append(f"{rel}:{number}: {label}: {stripped}")
    if failures:
        print("Toast-usage guard failed:")
        for failure in failures:
            print("  " + failure)
        print(
            "\nAll toasts go through AppToast with a ToastMessage catalog key. "
            "Remove raw SnackBar/ScaffoldMessenger/toastification calls."
        )
        return 1
    print("Toast-usage guard passed: all toasts use the AppToast facade.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
