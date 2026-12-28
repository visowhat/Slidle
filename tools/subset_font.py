"""Check the bundled UI font; rebuild only when --build is supplied.

    python -m pip install fonttools==4.65.0
    python tools/subset_font.py
    python tools/subset_font.py --build /path/to/NotoSansCJKsc-Regular.otf

Source: notofonts/noto-cjk, Sans/OTF/SimplifiedChinese, v2.004.
Keep the full source outside res:// and ship assets/fonts/OFL-1.1.txt.
"""

import argparse
import hashlib
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont


ROOT = Path(__file__).resolve().parents[1]
FONT = ROOT / "assets/fonts/SlidleUI.otf"
SOURCE_SHA256 = "2c76254f6fc379fddfce0a7e84fb5385bb135d3e399294f6eeb6680d0365b74b"
FAMILY = "Slidle UI"
POSTSCRIPT = "SlidleUI-Regular"


def common_text():
    # GB 2312 symbol/full-width rows, followed by 3,755 first-level Hanzi.
    rows = (0xA1, 0xA3, *range(0xB0, 0xD8))
    chars = set(map(chr, range(32, 127)))
    for row in rows:
        for col in range(0xA1, 0xFF):
            chars.update(bytes([row, col]).decode("gb2312", errors="ignore"))
    chars.update(" ·•–—‘’“”…～×÷±√∞≥≤≠≈￥¥→←↑↓↔↕★☆♥♡○●✓▶◀▲▼◆◇§℃＂＇－～「」『』")
    return chars


def ui_text():
    paths = [ROOT / "project.godot"]
    for pattern in ("scripts/**/*.gd", "scenes/**/*.tscn", "web/**/*.html"):
        paths.extend(ROOT.glob(pattern))
    return {
        c for path in paths for c in path.read_text(encoding="utf-8-sig")
        if c.isprintable()
    }


def check_coverage(font, chars):
    cmap = font.getBestCmap()
    missing = sorted(c for c in chars if ord(c) not in cmap)
    if missing:
        preview = " ".join(f"{c} (U+{ord(c):04X})" for c in missing[:40])
        raise SystemExit(f"{len(missing)} characters missing: {preview}")


def build(source, required):
    if hashlib.sha256(source.read_bytes()).hexdigest() != SOURCE_SHA256:
        raise SystemExit("Expected the full Noto Sans CJK SC Regular v2.004 OTF.")
    with TTFont(source, recalcTimestamp=False) as font:
        check_coverage(font, required)
        options = subset.Options()
        options.name_IDs = ["*"]
        options.name_languages = ["*"]
        # Use SC outlines directly, without alternate regional or vertical glyphs.
        options.layout_features = ["kern", "liga"]
        options.drop_tables += ["BASE", "vhea", "vmtx", "VORG"]
        subsetter = subset.Subsetter(options=options)
        subsetter.populate(unicodes=sorted(map(ord, required)))
        subsetter.subset(font)

        names = font["name"]
        for entry in names.names:
            if entry.nameID in (1, 4, 16):
                entry.string = FAMILY if entry.nameID != 4 else FAMILY + " Regular"
            elif entry.nameID == 3:
                entry.string = "2.004;Slidle;" + POSTSCRIPT
            elif entry.nameID == 6:
                entry.string = POSTSCRIPT
            elif entry.nameID == 13:
                entry.string = FONT.with_name("OFL-1.1.txt").read_text(encoding="utf-8")

        cff = font["CFF "].cff
        cff.fontNames[0] = POSTSCRIPT
        top = cff.topDictIndex[0]
        top.FamilyName = FAMILY
        top.FullName = FAMILY + " Regular"
        for fd in top.FDArray:
            fd.FontName = fd.FontName.replace("NotoSansCJKsc-Regular", POSTSCRIPT)
        font.save(FONT)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build", type=Path, metavar="SOURCE_OTF")
    args = parser.parse_args()
    ui = ui_text()
    required = ui | common_text()
    if args.build:
        build(args.build, required)
    with TTFont(FONT) as font:
        check_coverage(font, ui)
        check_coverage(font, required)
        print(f"{FONT.name}: {len(ui)} UI characters, {len(required)} total, "
              f"{FONT.stat().st_size:,} bytes; no missing glyphs.")


if __name__ == "__main__":
    main()
