#!/usr/bin/env python3
"""Fails when a splash/launch resource is missing a qualifier or falls back to black.

Checks:
  * values/colors.xml has a light (non-black) splash_background and
    values-night/colors.xml a dark one;
  * LaunchTheme and NormalTheme define windowBackground in values,
    values-night, values-v31 and values-night-v31;
  * Android 12+ qualifiers define windowSplashScreenBackground and
    windowSplashScreenAnimatedIcon, with no opaque icon background;
  * launch_background.xml exists in drawable, drawable-night, drawable-v21
    and drawable-night-v21 and references @color/splash_background;
  * the Flutter splash colours in lib/core/theme/app_colors.dart match the
    native splash colours.
"""

from __future__ import annotations

import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
RES = ROOT / "android" / "app" / "src" / "main" / "res"
FAILURES: list[str] = []


def read(path: pathlib.Path) -> str:
    if not path.exists():
        FAILURES.append(f"missing file: {path.relative_to(ROOT)}")
        return ""
    return path.read_text(encoding="utf-8")


def require(name: str, condition: bool, detail: str) -> None:
    if not condition:
        FAILURES.append(f"{name}: {detail}")


def color(name: str) -> str:
    text = read(RES / name)
    match = re.search(r'name="splash_background"[^>]*>([^<]+)<', text)
    return (match.group(1).strip().upper() if match else "")


def has_style_item(text: str, style: str, item: str) -> bool:
    block = re.search(rf'<style name="{style}"[^>]*>(.*?)</style>', text, re.S)
    return bool(block and item in block.group(1))


def main() -> int:
    light = color("values/colors.xml")
    dark = color("values-night/colors.xml")
    require("values/colors.xml", light == "#FFFFFF", f"splash_background is {light or 'missing'}, expected #FFFFFF")
    require("values-night/colors.xml", dark == "#000000", f"splash_background is {dark or 'missing'}, expected #000000")

    for qualifier in ("values", "values-night", "values-v31", "values-night-v31"):
        styles = read(RES / qualifier / "styles.xml")
        for style in ("LaunchTheme", "NormalTheme"):
            require(
                f"{qualifier}/styles.xml",
                has_style_item(styles, style, "android:windowBackground"),
                f"{style} has no explicit windowBackground",
            )
        if qualifier.startswith("values-v31") or qualifier == "values-night-v31":
            require(
                f"{qualifier}/styles.xml",
                has_style_item(styles, "LaunchTheme", "android:windowSplashScreenBackground"),
                "LaunchTheme has no windowSplashScreenBackground",
            )
            require(
                f"{qualifier}/styles.xml",
                has_style_item(styles, "LaunchTheme", "windowSplashScreenAnimatedIcon"),
                "LaunchTheme has no windowSplashScreenAnimatedIcon",
            )
            block = re.search(r'<style name="LaunchTheme"[^>]*>(.*?)</style>', styles, re.S)
            body = block.group(1) if block else ""
            opaque_icon = re.search(
                r'windowSplashScreenIconBackgroundColor">(?!@android:color/transparent)([^<]+)<',
                body,
            )
            require(
                f"{qualifier}/styles.xml",
                opaque_icon is None,
                f"splash icon background is opaque ({opaque_icon.group(1) if opaque_icon else ''})",
            )

    for qualifier in ("drawable", "drawable-night", "drawable-v21", "drawable-night-v21"):
        background = read(RES / qualifier / "launch_background.xml")
        require(
            f"{qualifier}/launch_background.xml",
            "@color/splash_background" in background,
            "does not reference @color/splash_background",
        )

    colors = read(ROOT / "lib" / "core" / "theme" / "app_colors.dart")
    require(
        "app_colors.dart",
        "splashLight = Color(0xFFFFFFFF)" in colors,
        "Flutter splashLight must match #FFFFFF",
    )
    require(
        "app_colors.dart",
        "splashDark = Color(0xFF000000)" in colors,
        "Flutter splashDark must match #000000",
    )

    if FAILURES:
        print("Android splash guard failed:")
        for failure in FAILURES:
            print("  " + failure)
        return 1
    print("Android splash guard passed: light/dark/v31 qualifiers and transparent icon background.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
