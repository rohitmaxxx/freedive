#!/usr/bin/env python3
"""Rebrand a Freefall source tree as Freedive, in place, deterministically.

Freedive started as a copy of Freefall (MIT). This tool is the record of how
the brand was changed, and the way to bring a later upstream Freefall change
across: copy the upstream files in, run this tool, review the diff.

What it does, in order:
1. Upstream owner URLs become the Freedive repo (see REPO below).
2. Every spelling of the brand word, in any letter case, is mapped letter by
   letter onto "freedive" with the same case pattern, so "Freefall" becomes
   "Freedive", "FREEFALL_" becomes "FREEDIVE_" and the deliberately mixed-case
   test inputs ("FrEefall") keep their shape. Both words have 8 letters, so
   column alignment and byte offsets in fixtures do not move.
3. Paths containing the brand word are renamed with `git mv` (history kept).

It never touches binary files, LICENSE (the original copyright notice must
stay as written) or this directory. Run it from the repository root:

    python3 scripts/rebrand/rebrand.py            # dry run: counts only
    python3 scripts/rebrand/rebrand.py --apply

Design notes: docs/decisions/0002-rebrand-by-deterministic-rename.md
"""

from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
from pathlib import Path

UPSTREAM_OWNER = "walidboulanouar"
UPSTREAM_WORD = "freefall"
OWNER = "rohitmaxxx"
WORD = "freedive"
REPO = f"{OWNER}/{WORD}"

# Order matters: the most specific URL forms first.
PAGES = f"https://{OWNER}.github.io/{WORD}/"
URL_RULES: list[tuple[str, str]] = [
    # Upstream's own domain is not Freedive's: point at the GitHub Pages site,
    # never at a lookalike domain nobody here owns.
    (f"https://{UPSTREAM_WORD}.run/alternatives/openai-skydive", PAGES + "best-openai-skydive-alternatives/"),
    (f"https://{UPSTREAM_WORD}.run/vs/openai-skydive", PAGES + f"{WORD}-vs-openai-skydive/"),
    (f"https://{UPSTREAM_WORD}.run/vs/opensky", PAGES + f"{WORD}-vs-opensky/"),
    (f"https://{UPSTREAM_WORD}.run/install.sh", PAGES + "install.sh"),
    (f"https://{UPSTREAM_WORD}.run/", PAGES),
    (f"https://{UPSTREAM_WORD}.run", PAGES.rstrip("/")),
    (f"{UPSTREAM_OWNER}.github.io/{UPSTREAM_WORD}", f"{OWNER}.github.io/{WORD}"),
    (f"{UPSTREAM_OWNER}/{UPSTREAM_WORD}", REPO),
    (f"@{UPSTREAM_OWNER}", f"@{OWNER}"),
]

SKIP_FILES = {"LICENSE", "NOTICE.md"}
SKIP_DIRS = ("scripts/rebrand/",)

WORD_RE = re.compile(UPSTREAM_WORD, re.IGNORECASE)
# The safety gate's tests type the agent's own name with shell quoting inside
# it ("fr''eefall") to prove obfuscation is seen through. Letters may be
# separated by quotes or backslashes; the separators are kept as they are.
OBFUSCATED_RE = re.compile(r"""[\\'"]*""".join(UPSTREAM_WORD), re.IGNORECASE)
# Fixture files whose streamed sessions split text into chunks, so the word
# can straddle two chunks (["... Free", "fall ..."]).
SESSION_FIXTURES = ("clients/brain/lines/tests/fixtures/lines_cases.json",)


def same_case(match: re.Match[str]) -> str:
    src = match.group(0)
    out, letters = [], iter(WORD)
    for ch in src:
        if ch.isalpha():
            new = next(letters)
            out.append(new.upper() if ch.isupper() else new)
        else:
            out.append(ch)
    return "".join(out)


def rebrand_text(text: str) -> str:
    for old, new in URL_RULES:
        text = text.replace(old, new)
    return OBFUSCATED_RE.sub(same_case, text)


def rebrand_sessions(text: str) -> str:
    """Rewrite the word across chunk boundaries of streamed "feed" sessions.

    Both words have 8 letters, so the joined text is rebranded and cut again
    at the same offsets: every chunk keeps its length.
    """
    data = json.loads(text)

    def walk(node: object) -> None:
        if isinstance(node, dict):
            for v in node.values():
                walk(v)
        elif isinstance(node, list):
            feeds = [
                op
                for op in node
                if isinstance(op, list) and len(op) == 2 and op[0] == "feed" and isinstance(op[1], str)
            ]
            if feeds:
                joined = "".join(op[1] for op in feeds)
                new = rebrand_text(joined)
                if new != joined:
                    i = 0
                    for op in feeds:
                        n = len(op[1])
                        op[1] = new[i : i + n]
                        i += n
            for v in node:
                walk(v)

    walk(data)
    out = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
    return out + "\n" if text.endswith("\n") else out


def tracked_files(root: Path) -> list[str]:
    out = subprocess.run(["git", "ls-files", "-z"], cwd=root, check=True, capture_output=True).stdout
    return [p for p in out.decode().split("\0") if p]


def is_text(data: bytes) -> bool:
    if b"\0" in data:
        return False
    try:
        data.decode("utf-8")
    except UnicodeDecodeError:
        return False
    return True


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--apply", action="store_true", help="write the changes (default: dry run)")
    args = ap.parse_args()
    root = Path.cwd()
    if not (root / ".git").exists():
        print("run from the repository root", file=sys.stderr)
        return 2

    files = [f for f in tracked_files(root) if f not in SKIP_FILES and not f.startswith(SKIP_DIRS)]
    changed = 0
    for rel in files:
        path = root / rel
        data = path.read_bytes()
        if not is_text(data):
            continue
        text = data.decode("utf-8")
        new = rebrand_text(text)
        if rel in SESSION_FIXTURES:
            new = rebrand_sessions(new)
        if new != text:
            changed += 1
            if args.apply:
                path.write_bytes(new.encode("utf-8"))

    moves = []
    for rel in files:
        new_rel = WORD_RE.sub(same_case, rel)
        if new_rel != rel:
            moves.append((rel, new_rel))
    if args.apply:
        for old, new in moves:
            (root / new).parent.mkdir(parents=True, exist_ok=True)
            subprocess.run(["git", "mv", "-k", old, new], cwd=root, check=True)
        # Directories emptied by the moves.
        for d in sorted({p.parent for p, _ in ((root / o, n) for o, n in moves)}, key=lambda p: -len(p.parts)):
            while d != root and d.exists() and not any(d.iterdir()):
                d.rmdir()
                d = d.parent

    left = []
    if args.apply:
        for rel in tracked_files(root):
            if rel in SKIP_FILES or rel.startswith(SKIP_DIRS):
                continue
            data = (root / rel).read_bytes()
            if is_text(data) and (WORD_RE.search(data.decode()) or UPSTREAM_OWNER in data.decode()):
                left.append(rel)
    print(f"content: {changed} files {'rewritten' if args.apply else 'would change'}")
    print(f"paths:   {len(moves)} {'moved' if args.apply else 'would move'}")
    if args.apply:
        print(f"left:    {len(left)} files still mention the upstream name or owner")
        for rel in left[:20]:
            print("  ", rel)
    return 0


if __name__ == "__main__":
    sys.exit(main())
