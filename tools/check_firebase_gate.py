#!/usr/bin/env python3
"""Fails when Firebase singleton instances are used outside the one gateway.

Firebase is initialized only after the first screen is visible. Any
`FirebaseFirestore.instance`, `FirebaseAuth.instance` or
`FirebaseCrashlytics.instance` read in `initState`, `build` or a provider
constructor before that moment throws and replaces the UI with the error
fallback.

Allowed files:
  * lib/core/startup/backend.dart - the single gateway (nullable accessors,
    readiness checks and the Crashlytics queue);
  * lib/features/auth/data/firebase_auth_repository.dart - resolves the
    instances lazily on first member use, never in the constructor;
  * lib/features/sync/data/sync_scheduler.dart - runs in the background
    Workmanager isolate, which calls Firebase.initializeApp() itself first.
"""

from __future__ import annotations

import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SCANNED = [ROOT / "lib"]

ALLOWED_FILES = {
    ROOT / "lib" / "core" / "startup" / "backend.dart",
    ROOT / "lib" / "features" / "auth" / "data" / "firebase_auth_repository.dart",
    ROOT / "lib" / "features" / "sync" / "data" / "sync_scheduler.dart",
}

# Matches FirebaseFirestore.instance, FirebaseAuth.instance,
# FirebaseCrashlytics.instance, FirebaseStorage.instance and similar.
PATTERN = re.compile(r"\bFirebase[A-Za-z0-9_]*\s*\.\s*instance\b")


def main() -> int:
    violations: list[str] = []
    for base in SCANNED:
        for path in sorted(base.rglob("*.dart")):
            if path in ALLOWED_FILES:
                continue
            try:
                lines = path.read_text(encoding="utf-8").splitlines()
            except OSError as error:
                violations.append(f"{path.relative_to(ROOT)}: cannot read ({error})")
                continue
            for number, line in enumerate(lines, 1):
                stripped = line.lstrip()
                if stripped.startswith("//"):
                    continue
                match = PATTERN.search(line)
                if match is None:
                    continue
                rel = path.relative_to(ROOT).as_posix()
                violations.append(f"{rel}:{number}: {match.group(0)}")

    if violations:
        print("Firebase.instance is used outside the gateway:")
        for item in violations:
            print(f"  {item}")
        print("")
        print("Use Backend.firestoreOrNull / Backend.firestore / Backend.authOrNull")
        print("from lib/core/startup/backend.dart, and wait for backendReadyProvider")
        print("before subscribing.")
        return 1

    print("Firebase gate OK: no Firebase.instance outside the allowed files.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
