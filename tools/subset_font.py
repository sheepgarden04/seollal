#!/usr/bin/env python3
"""게임에 넣을 한글 글꼴을 만든다 (Noto Sans KR, SIL OFL 1.1 — art/fonts/OFL.txt).

원본 가변 글꼴(약 10MB)에서 굵기 500만 뽑고, KS X 1001 한글 2350자 + 영문·기호 + 게임 데이터·코드에
실제로 쓰인 글자만 남겨 약 0.5MB로 줄인다. 대사에 새 글자가 들어가면 다시 실행한다
(tests/run_tests.gd가 빠진 글자를 찾아 준다).

    pip install fonttools
    curl -L -o /tmp/NotoSansKR.ttf "https://raw.githubusercontent.com/google/fonts/main/ofl/notosanskr/NotoSansKR%5Bwght%5D.ttf"
    python3 tools/subset_font.py /tmp/NotoSansKR.ttf
"""
import glob
import os
import sys

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "art", "fonts", "NotoSansKR-Medium.ttf")


def wanted_chars():
    chars = set(chr(c) for c in range(0x20, 0x7F))
    for hi in range(0xB0, 0xC9):
        for lo in range(0xA1, 0xFF):
            try:
                chars.add(bytes([hi, lo]).decode("euc-kr"))
            except UnicodeDecodeError:
                pass
    chars.update(chr(c) for c in range(0x3131, 0x3164))   # 호환 자모
    chars.update("…·「」『』■□▸×—–‘’“”○●△▲▽▼→←↑↓※")
    for f in glob.glob(os.path.join(ROOT, "data", "*.json")) + glob.glob(os.path.join(ROOT, "**", "*.gd"), recursive=True):
        with open(f, encoding="utf-8") as fh:
            chars.update(fh.read())
    return {c for c in chars if c.isprintable()}


def main(src):
    font = instancer.instantiateVariableFont(TTFont(src), {"wght": 500})
    opts = subset.Options()
    opts.layout_features = ["*"]
    opts.name_IDs = ["*"]
    opts.notdef_outline = True
    sub = subset.Subsetter(opts)
    sub.populate(text="".join(wanted_chars()))
    sub.subset(font)
    font.save(OUT)
    print("saved", OUT, os.path.getsize(OUT))


if __name__ == "__main__":
    main(sys.argv[1])
