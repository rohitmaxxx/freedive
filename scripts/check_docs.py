#!/usr/bin/env python3
"""Check that relative links in the Markdown docs point at files that exist.

Covers README, CLAUDE.md, AGENTS.md, constitution/, docs/, specs/, tasks/ and
.claude/. External links (http, mailto) and pure anchors are not fetched.
Run from the repository root; exit status 1 lists the broken links.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOTS = [
    "README.md",
    "CLAUDE.md",
    "AGENTS.md",
    "CONTRIBUTING.md",
    "SECURITY.md",
    "NOTICE.md",
    "CHANGELOG.md",
    "constitution",
    "docs",
    "specs",
    "tasks",
    ".claude",
]
LINK = re.compile(r"\[[^\]]*\]\(([^)\s]+)(?:\s+\"[^\"]*\")?\)")


def markdown_files() -> list[Path]:
    out: list[Path] = []
    for r in ROOTS:
        p = Path(r)
        if p.is_file():
            out.append(p)
        elif p.is_dir():
            out.extend(sorted(p.rglob("*.md")))
    return out


def main() -> int:
    broken = []
    files = markdown_files()
    for md in files:
        text = md.read_text(encoding="utf-8")
        text = re.sub(r"```.*?```", "", text, flags=re.S)  # links inside code blocks are examples
        for target in LINK.findall(text):
            if re.match(r"[a-z][a-z0-9+.-]*:", target) or target.startswith("#"):
                continue
            path = target.split("#", 1)[0]
            if not path:
                continue
            if not (md.parent / path).exists():
                broken.append(f"{md}: {target}")
    if broken:
        print("docs check: broken relative links:")
        print("\n".join("  " + b for b in broken))
        return 1
    print(f"docs check: ok ({len(files)} files)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
