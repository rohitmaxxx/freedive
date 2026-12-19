#!/usr/bin/env python3
"""Fail if the upstream product name or owner leaks back into Freedive.

Freedive is based on Freefall (NOTICE.md). The upstream name may appear only
where attribution requires it. Everything else says Freedive, so a pulled-in
upstream change that was not run through scripts/rebrand/rebrand.py is caught
here. Run from the repository root; exit status 1 lists the offending lines.
"""

from __future__ import annotations

import re
import subprocess
import sys

UPSTREAM = re.compile("free" + "fall", re.IGNORECASE)
UPSTREAM_OWNER = "walid" + "boulanouar"

# Files allowed to name the upstream project (attribution, provenance, this check).
ALLOWED_FILES = {
    "LICENSE",
    "NOTICE.md",
    "scripts/check_brand.py",
    "CHANGELOG.md",
    "docs/features/feature-parity-report.md",  # compares against the original by design
}
ALLOWED_PREFIXES = ("scripts/rebrand/", "docs/decisions/")
# Lines anywhere that state the provenance plainly are fine.
ALLOWED_LINE = re.compile(
    r"(based on|copy of|fork of|derived from|imported from|from upstream) .{0,60}"
    + UPSTREAM.pattern
    + r"|"
    + UPSTREAM.pattern
    + r" (\(MIT|v0\.3\.0|contributors)|github\.com/"
    + UPSTREAM_OWNER
    + "/"
    + UPSTREAM.pattern,
    re.IGNORECASE,
)


def main() -> int:
    files = (
        subprocess.run(
            ["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard"], check=True, capture_output=True
        )
        .stdout.decode()
        .split("\0")
    )
    bad: list[str] = []
    for rel in filter(None, files):
        if rel in ALLOWED_FILES or rel.startswith(ALLOWED_PREFIXES):
            continue
        if UPSTREAM.search(rel):
            bad.append(f"{rel}: path")
        try:
            text = open(rel, encoding="utf-8").read()
        except (UnicodeDecodeError, FileNotFoundError, IsADirectoryError):
            continue
        for n, line in enumerate(text.splitlines(), 1):
            if (UPSTREAM.search(line) or UPSTREAM_OWNER in line) and not ALLOWED_LINE.search(line):
                bad.append(f"{rel}:{n}: {line.strip()[:120]}")
    if bad:
        print("brand check: the upstream name appears outside attribution:")
        print("\n".join("  " + b for b in bad[:50]))
        if len(bad) > 50:
            print(f"  ... and {len(bad) - 50} more")
        return 1
    print("brand check: ok")
    return 0


if __name__ == "__main__":
    sys.exit(main())
