#!/usr/bin/env python3
"""Lightweight repository consistency checks for CI.

No third-party dependencies. Fails when issue templates/docs drift back to
stale repository links, stale versions, or the removed public security form.
"""
from __future__ import annotations

import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
ERRORS: list[str] = []


def read(path: pathlib.Path) -> str:
    return path.read_text(encoding="utf-8", errors="replace")


def check(condition: bool, message: str) -> None:
    if not condition:
        ERRORS.append(message)


# 1. No old repository links in contributor-facing files.
scan_roots = [ROOT / ".github", ROOT / "README.md", ROOT / "docs", ROOT / "shared"]
for root in scan_roots:
    files = [root] if root.is_file() else list(root.rglob("*"))
    for path in files:
        if not path.is_file():
            continue
        if path.suffix.lower() not in {".md", ".yml", ".yaml", ".sh", ".dart"}:
            continue
        text = read(path)
        if "abir2afridi/CubicLM" in text:
            ERRORS.append(f"old repository link in {path.relative_to(ROOT)}")

# 2. No stale v1.1.x version strings inside .github.
for path in (ROOT / ".github").rglob("*"):
    if path.is_file() and path.suffix.lower() in {".md", ".yml", ".yaml", ".sh"}:
        text = read(path)
        for stale in ("v1.1.0", "v1.0.5", "1.1.0+6"):
            if stale in text:
                ERRORS.append(f"stale version {stale} in {path.relative_to(ROOT)}")

# 3. Issue template hygiene.
templates = ROOT / ".github" / "ISSUE_TEMPLATE"
check(templates.is_dir(), "missing .github/ISSUE_TEMPLATE")
check((templates / "config.yml").is_file(), "missing issue template config.yml")
check(
    not (templates / "06-security-advisory.yml").exists(),
    "public security issue form must not exist; use config.yml private advisory link",
)
config = read(templates / "config.yml")
check("blank_issues_enabled: false" in config, "blank issues should stay disabled")
check("security/advisories/new" in config, "config.yml must link private security advisories")
for required in (
    "01-bug-report.yml",
    "02-feature-request.yml",
    "04-performance.yml",
    "09-mobile-bug.yml",
    "10-regression.yml",
    "11-model-runtime.yml",
    "12-build-failure.yml",
):
    check((templates / required).is_file(), f"missing issue template {required}")

# 4. Feature request area list should cover current Toolkit areas.
feature = read(templates / "02-feature-request.yml")
for area in (
    "CubicDocuments Converter",
    "CubicDevice Info",
    "CubicAI Text Detector & Humanizer",
    "CubicSlide Maker",
    "CubicAgent Workspace",
):
    check(area in feature, f"feature request area missing: {area}")

# 5. Performance template should ask for AI-specific context.
perf = read(templates / "04-performance.yml")
for field in ("model-backend", "model-name", "context-length"):
    check(field in perf, f"performance template missing field: {field}")

if ERRORS:
    print("Repository consistency check failed:")
    for error in ERRORS:
        print(f"  - {error}")
    sys.exit(1)

print("Repository consistency check passed.")
