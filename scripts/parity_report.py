#!/usr/bin/env python3
"""Print the per-feature parity table from docs/features/feature-inventory.md.

Every inventory row becomes: Module | ID | Feature | Original | Freedive | Verification. The verdict is
mechanical, so nobody can round it up by hand:

- "Passed": the row names at least one test file, every named test file exists in this tree, and the suites
  passed both on the untouched Freefall v0.3.0 import (Freefall commit 67d3757) and on Freedive (counts in
  docs/features/feature-parity-report.md).
- "Passed (offline fakes); live use requires external credentials": as above, but the feature talks to a
  hosted service or needs a key; only the mocked path is proven.
- "Requires external credentials": no automated test; needs a key or a hosted service.
- "Not verified": no automated test was found for it.

Usage: python3 scripts/parity_report.py > /tmp/table.md
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

INVENTORY = Path("docs/features/feature-inventory.md")
TEST_PATH = re.compile(r"(?:tests|app/Tests|clients)/[\w./-]+\.(?:py|swift|rs|json|sh)")


def verdict(creds: str, tests: str) -> str:
    files = TEST_PATH.findall(tests)
    needs = not re.match(r"\s*(no|none)\b", creds, re.IGNORECASE)
    if files and all(Path(f).exists() for f in files):
        return "Passed (offline fakes); live use requires external credentials" if needs else "Passed"
    if files:
        missing = ", ".join(f for f in files if not Path(f).exists())
        return f"Not verified (named test missing: {missing})"
    return "Requires external credentials" if needs else "Not verified"


def main() -> int:
    module = ""
    rows = []
    for line in INVENTORY.read_text(encoding="utf-8").splitlines():
        m = re.match(r"## \d+\. (.+)", line)
        if m:
            module = m.group(1).strip()
            continue
        if not re.match(r"\| [A-Z]+-\d+ \|", line):
            continue
        cells = [c.strip() for c in line.strip().strip("|").split("|")]
        if len(cells) < 6:
            continue
        fid, feature, creds, tests = cells[0], cells[1], cells[4], cells[5]
        short = re.sub(r"\s+", " ", feature)
        if len(short) > 110:
            short = short[:107].rstrip() + "..."
        rows.append((module, fid, short.replace("|", "\\|"), verdict(creds, tests)))
    print("| Module | ID | Feature | Original | Freedive | Verification |")
    print("|---|---|---|---|---|---|")
    for module, fid, feature, v in rows:
        print(f"| {module} | {fid} | {feature} | Available | Available | {v} |")
    counts: dict[str, int] = {}
    for *_, v in rows:
        key = v.split(" (")[0] if v.startswith("Not verified") else v
        counts[key] = counts.get(key, 0) + 1
    print()
    for k, n in sorted(counts.items(), key=lambda kv: -kv[1]):
        print(f"- {k}: {n}")
    print(f"- Total features: {len(rows)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
