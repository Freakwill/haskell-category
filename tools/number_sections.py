#!/usr/bin/env python3
"""Number chapter headings as <chapter>.<section>[.<subsection>] and rebuild TOCs.

The manuscript keeps chapter numbers inside the heading text ("## 4.3 ..."), so
that mdBook, GitHub and the LaTeX builder all show the same numbers. Editors and
extensions (VSCode "Markdown All in One: Add/update section numbers", "Markdown
TOC" numbering) restart at 1 per file and mangle such headings; this script
restores the convention. It is idempotent: run it after any accidental
renumbering.

Usage: python3 tools/number_sections.py [--check]

--check reports differences without writing.
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path
from urllib.parse import quote

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "src"

NUMBER_RE = re.compile(r"^\d+(?:\.\d+)*\.?\s+")
SKIP_TITLES = {"参考文献"}  # kept unnumbered; the LaTeX builder sets it anyway


def slug(text: str) -> str:
    """GitHub/mdBook anchor for a heading."""
    t = re.sub(r"\s+", "-", text.strip().lower())
    t = re.sub(r"[^\w\u4e00-\u9fff-]", "", t)
    return quote(t, safe="-")


def strip_number(text: str) -> str:
    return NUMBER_RE.sub("", text.strip())


def rebuild_toc(lines: list[str]) -> list[str]:
    start = next((i for i, ln in enumerate(lines) if ln.startswith("<!-- TOC")), None)
    if start is None:
        return lines
    end = next((i for i, ln in enumerate(lines) if ln.strip() == "<!-- /TOC -->"), None)
    if end is None:
        return lines
    heads, fence = [], False
    for ln in lines:
        if ln.lstrip().startswith("```"):
            fence = not fence
            continue
        if fence:
            continue
        m = re.match(r"^(##|###)\s+(.*)$", ln)
        if m:
            heads.append((len(m.group(1)) - 2, m.group(2).strip()))
    toc = ["<!-- TOC depthfrom:2 -->", ""]
    toc += ["  " * lvl + f"- [{text}](#{slug(text)})" for lvl, text in heads]
    toc += ["", "<!-- /TOC -->"]
    return lines[:start] + toc + lines[end + 1:]


def number_file(path: Path, n: int, check: bool) -> tuple[int, int, bool]:
    lines = path.read_text(encoding="utf-8").split("\n")
    out, fence = [], False
    sec = sub = 0
    total_sub = 0
    changed = False
    for ln in lines:
        if ln.lstrip().startswith("```"):
            fence = not fence
            out.append(ln)
            continue
        if fence:
            out.append(ln)
            continue
        m = re.match(r"^(##|###)\s+(.*)$", ln)
        if not m:
            out.append(ln)
            continue
        level, text = len(m.group(1)), strip_number(m.group(2))
        if text in SKIP_TITLES or (text.split() and text.split()[0] in SKIP_TITLES):
            new = f"{'#' * level} {text}"
        elif level == 2:
            sec += 1
            sub = 0
            new = f"## {n}.{sec} {text}"
        else:
            if sec == 0:  # subsection before any section: keep as-is
                new = f"### {text}"
            else:
                sub += 1
                total_sub += 1
                new = f"### {n}.{sec}.{sub} {text}"
        if new != ln:
            changed = True
        out.append(new)
    out = rebuild_toc(out)
    if changed and not check:
        path.write_text("\n".join(out), encoding="utf-8")
    return sec, total_sub, changed


def main() -> None:
    check = "--check" in sys.argv
    meta = json.loads((ROOT / "book.meta.json").read_text(encoding="utf-8"))
    problems = 0
    for ch in meta["structure"]["chapters"]:
        path = SRC / ch["file"]
        if not path.exists():
            continue
        n = ch["n"]
        sec, sub, changed = number_file(path, n, check)
        flag = ""
        if changed:
            problems += 1
            flag = "  <-- 需要重编号" if check else "  (已重编)"
        print(f"ch{n:02d} {path.name}: {sec} 节 / {sub} 小节{flag}")
        first = next((l for l in path.read_text(encoding="utf-8").split("\n") if l.startswith("## ")), ""
                     )
        if first and not first[3:].startswith(f"{n}."):
            print(f"  ! 第一节不是 {n}.x: {first}")
    print(f"\n{'待修复' if check else '已处理'} {problems} 个文件")


if __name__ == "__main__":
    main()
