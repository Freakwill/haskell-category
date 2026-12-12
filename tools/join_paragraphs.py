#!/usr/bin/env python3
"""Join hard-wrapped paragraphs into one line per paragraph.

The manuscript keeps one paragraph per line: mdBook/HTML renders an intra-
paragraph line break as a space, which shows up as gaps between Chinese
characters. Code blocks, tables, headings, block quotes, display math and list
items are left alone; list items keep their continuation indentation only when
they start a new block.

Usage: python3 tools/join_paragraphs.py [--check]
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LIST_RE = re.compile(r"^(\s*)([-*+]|\d+\.)\s+")
STRUCT_RE = re.compile(r"^(#{1,6}\s|\||>|```|~~~|\$\$|<!--|-->)")
TOK = re.compile(r"`[^`]*`|\$[^$]*\$|\[[^\]]*\]\([^)]*\)|<[^>]*>")
LEFT = re.compile(r"(?<=[一-鿿])(?=[A-Za-z0-9`])")
RIGHT = re.compile(r"(?<=[A-Za-z0-9`])(?=[一-鿿])")
SECT = re.compile(r"(?<=[0-9A-Za-z.])§")


def fix_prose(seg: str) -> str:
    """Space at CJK/ASCII boundaries (book style: '使用 Haskell')."""
    return SECT.sub(" §", RIGHT.sub(" ", LEFT.sub(" ", seg)))


def fix_line(ln: str) -> str:
    parts, last = [], 0
    for m in TOK.finditer(ln):
        parts.append(fix_prose(ln[last:m.start()]))
        parts.append(m.group(0))
        last = m.end()
    parts.append(fix_prose(ln[last:]))
    return "".join(parts)


def join_blocks(lines):
    out, i, n = [], 0, len(lines)
    in_fence = False
    while i < n:
        ln = lines[i]
        if ln.lstrip().startswith(("```", "~~~")):
            in_fence = not in_fence
            out.append(ln)
            i += 1
            continue
        if in_fence or not ln.strip() or STRUCT_RE.match(ln):
            out.append(ln)
            i += 1
            continue
        block = [ln]
        i += 1
        while i < n:
            nxt = lines[i]
            if not nxt.strip() or STRUCT_RE.match(nxt) or LIST_RE.match(nxt):
                break
            block.append(nxt)
            i += 1
        joined = block[0].rstrip()
        for cont in block[1:]:
            c = cont.strip()
            if not c:
                continue
            prev = joined[-1]
            sep = " " if (prev.isascii() and (prev.isalnum() or prev in ")`$]")
                          and c[0].isascii() and (c[0].isalnum() or c[0] in "`$(")) else ""
            joined += sep + c
        out.append(joined)
    return [fix_line(ln) if not ln.lstrip().startswith("```") else ln for ln in out]


def main() -> None:
    check = "--check" in sys.argv
    bad = 0
    for p in sorted((ROOT / "src").glob("*.md")):
        orig = p.read_text(encoding="utf-8").split("\n")
        new = join_blocks(orig)
        if new != orig:
            bad += 1
            print(f"{p.name}: {'需要合并' if check else '已合并'}")
            if not check:
                p.write_text("\n".join(new), encoding="utf-8")
    print(f"{bad} 个文件待处理" if check else "完成")
    if check and bad:
        sys.exit(1)


if __name__ == "__main__":
    main()
