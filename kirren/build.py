# /// script
# requires-python = ">=3.12"
# dependencies = ["fonttools==4.69.1", "skia-pathops==0.9.2", "numpy==2.5.5", "scipy==1.18.1", "pillow==13.0.0", "uharfbuzz==0.57.0"]
# ///
"""Makes everything of Kirren, the language of the shards, out of the strokes below. The language itself stands in README.md beside this file.

uv run kirren/build.py

game/assets/kirren/Kirren.ttf   the font. Type Kirren in Latin letters, "rag mulu": the font itself puts every word together into one glyph
game/assets/kirren/gate.png     the words on the gate of the red land: how far each point lies inside a stroke (128 = its edge)
game/assets/kirren/spoken.png   the word that the hands push into a God Shard, alone and whole, made the same way
game/assets/kirren/tak.png      the word that the player throws, the same
game/assets/kirren/rin.png, rag.png   the two words that call the storm, the same
game/assets/kirren/sen.png, lir.png, gar.png, ren.png, tur.png, hos.png   with those above, the words that keep watch round the player (game/words/ward.gd), the same
kirren/signs.svg                the table of signs for README.md
It also checks that every word in README.md can be spoken, stands there only once, and becomes exactly one glyph in the font.
"""

import re, sys
from pathlib import Path
import numpy as np
import pathops
import uharfbuzz as hb
from fontTools.feaLib.builder import addOpenTypeFeaturesFromString
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.cu2quPen import Cu2QuPen
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.svgLib.path import parse_path
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "game/assets/kirren"

# A glyph is 100 wide and 200 high, y grows downwards. Every stroke stands here once, for the upper half and the right side.
UPPER = "M42 3 L58 9 L54.5 74 L50 80 L45.5 74Z"
LOWER = "M50 118 L54.5 124 L56 184 L50 199 L44 184 L45.5 124Z"
WHOLE = "M42 3 L58 9 L55 100 L56 184 L50 199 L44 184 L45 100Z"  # the unbroken spine: the God. Numbers stand on it too
FORMS = {
    "blade": "M53 16 Q70 40 95 57 Q68 51 53 38Z",
    "bow": "M53 18 Q93 18 91 47 Q88 74 53 76 Q76 66 77 47 Q77 28 53 26Z",
    "horn": "M53 74 Q88 72 91 12 Q74 54 53 56Z",
    "branch": "M53 22 L88 14 L80 25 L53 33Z M53 50 L88 42 L80 53 L53 61Z",
}
SOUNDS = {"blade": "ptk", "bow": "mng", "horn": "vsh", "branch": "wlr"}  # lips: left, tongue: right, throat: both sides
RING = "M50 81 A18 18 0 1 0 50 117 A18 18 0 1 0 50 81Z M50 87 A12 12 0 1 1 50 111 A12 12 0 1 1 50 87Z"
VOWELS = {
    "a": "M24 112 L70 84 L78 86 L32 114Z",
    "e": "M50 82 L64 99 L50 116 L36 99Z",
    "i": "M34 84 L41 99 L34 114 L27 99Z M66 84 L73 99 L66 114 L59 99Z",
    "o": RING,
    "u": "M26 86 Q50 134 74 86 Q50 112 26 86Z",
}
BAR = "M53 0 L90 -7 L82 4 L53 11Z"
FOOT = "M20 196 L80 190 L84 198 L24 204Z"
STOP = "M14 187 L82 182 L86 188 L18 193Z M30 200 L68 197 L71 202 L33 205Z"
WIDE, GAP = 116, 56  # from one word to the next; what a space adds
CONSONANTS = {c: (form, side) for form, all_ in SOUNDS.items() for c, side in zip(all_, "lrb")}
WORD = re.compile(r"([ptkmngvshwlr]?)([aeiou])([ptkmngvshwlr]?)([aeiou]{0,2})")

RIGHT, LEFT = (1, 0, 0, 1, 0, 0), (-1, 0, 0, 1, 100, 0)


def then(a, b):  # first a, then b
    return (
        a[0] * b[0] + a[1] * b[2],
        a[0] * b[1] + a[1] * b[3],
        a[2] * b[0] + a[3] * b[2],
        a[2] * b[1] + a[3] * b[3],
        a[4] * b[0] + a[5] * b[2] + b[4],
        a[4] * b[1] + a[5] * b[3] + b[5],
    )


def arms(c, low=False):  # the strokes of a consonant: path and where it goes
    form, side = CONSONANTS[c]
    flip = (1, 0, 0, -1, 0, 200) if low else RIGHT
    return [(FORMS[form], then(s, flip)) for s, k in ((RIGHT, "rb"), (LEFT, "lb")) if side in k]


def ending(v, place):  # below the foot: the same sign, smaller
    return [(VOWELS[v], (0.75, 0, 0, 0.75, 12.5, 149 + 34 * place))]


def word(w):  # all strokes of one word
    m = WORD.fullmatch(w)
    if not m:
        sys.exit(f'"{w}" is not a word of Kirren')
    first, vowel, last, ends = m.groups()
    out = [(UPPER, RIGHT), (LOWER, RIGHT), (VOWELS[vowel], RIGHT)]
    out += arms(first) if first else []
    out += arms(last, True) if last else []
    return out + [s for i, v in enumerate(ends) for s in ending(v, i)]


def number(n):  # a bar on the left counts 1, on the right 3
    out = [(WHOLE, RIGHT), (FOOT, RIGHT)]
    out += [(BAR, (1, 0, 0, 1, 0, 45 + 48 * i)) for i in range(n // 3)]
    return out + [(BAR, (-1, 0, 0, 1, 100, 45 + 48 * i)) for i in range(n % 3)]


def outline(strokes, by=RIGHT):  # one clean outline without overlaps
    all_ = pathops.OpBuilder(fix_winding=True, keep_starting_points=False)
    for d, t in strokes:
        one = pathops.Path()
        parse_path(d, TransformPen(one.getPen(), then(t, by)))
        one.simplify(fix_winding=True)
        all_.add(one, pathops.PathOp.UNION)
    return all_.resolve()


# ---------------------------------------------------------------- the font
def font():
    S = 4  # units of the font for one unit of the drawing: a glyph is 800 high, its foot on the line
    glyphs, wide = {}, {}

    def put(name, strokes, advance, left=0):
        pen = TTGlyphPen(None)
        outline(strokes, (S, 0, 0, -S, left * S, 200 * S)).draw(Cu2QuPen(pen, 0.5, reverse_direction=False))
        glyphs[name], wide[name] = pen.glyph(), advance * S

    put(".notdef", [("M50 60 L80 120 L50 180 L20 120Z M50 80 L30 120 L50 160 L70 120Z", RIGHT)], WIDE)
    put("space", [], GAP)
    put("god", [(WHOLE, RIGHT)], WIDE)
    put("stop", [(STOP, RIGHT)], WIDE)
    names = {" ": "space", "\u00a0": "space", "*": "god", ".": "stop"}
    # The vowel carries both halves of the spine and the width of the word. The first sound lies under it without a width of its own,
    # the last sound and the endings step back over it.
    for c in CONSONANTS:
        put(c, [(UPPER, RIGHT), *arms(c)], WIDE)
        put(c + ".top", arms(c), 0)
        put(c + ".low", arms(c, True), 0, -WIDE)
        names[c] = names[c.upper()] = c
    for v in VOWELS:
        put(v, [(UPPER, RIGHT), (LOWER, RIGHT), (VOWELS[v], RIGHT)], WIDE)
        put(v + ".end", ending(v, 0), 0, -WIDE)
        put(v + ".end2", ending(v, 1), 0, -WIDE)
        names[v] = names[v.upper()] = v
    for n in range(9):
        put(f"n{n}", number(n), WIDE)
        names[str(n)] = f"n{n}"

    fb = FontBuilder(1000, isTTF=True)
    fb.setupGlyphOrder(list(glyphs))
    fb.setupCharacterMap({ord(k): v for k, v in names.items()})
    fb.setupGlyf(glyphs)
    table = fb.font["glyf"]
    fb.setupHorizontalMetrics({n: (w, getattr(table[n], "xMin", 0)) for n, w in wide.items()})
    up, down = 820, 290  # two endings reach 272 below the line
    fb.setupHorizontalHeader(ascent=up, descent=-down)
    fb.setupNameTable(
        dict(
            familyName="Kirren",
            styleName="Regular",
            uniqueFontIdentifier="Windhalos Kirren 1.0",
            fullName="Kirren",
            psName="Kirren-Regular",
        )
        | dict(version="Version 1.000", copyright="Made for the game Windhalos")
    )
    fb.setupOS2(sTypoAscender=up, sTypoDescender=-down, sTypoLineGap=0, usWinAscent=up, usWinDescent=down, sxHeight=800, sCapHeight=800)
    fb.setupPost()
    fb.font["head"].created = fb.font["head"].modified = 3849984000  # always the same file
    fb.font.recalcTimestamp = False

    def group(names_, tail=""):
        return "[" + " ".join(n + tail for n in names_) + "]"

    C, V, low = group(CONSONANTS), group(VOWELS), group(CONSONANTS, ".low")
    ends, ends2 = group(VOWELS, ".end"), group(VOWELS, ".end2")
    addOpenTypeFeaturesFromString(
        fb.font,
        f"""
        languagesystem DFLT dflt;
        languagesystem latn dflt;
        feature ccmp {{
            lookup last {{ sub {V} {C}' by {group(CONSONANTS, ".low")}; }} last;
            lookup first {{ sub {C}' {V} by {group(CONSONANTS, ".top")}; }} first;
            lookup second {{ sub {V} {V} {V}' by {ends2}; sub {low} {V} {V}' by {ends2}; }} second;
            lookup one {{ sub [{V[1:-1]} {low[1:-1]}] {V}' by {ends}; }} one;
        }} ccmp;
        """,
    )
    fb.save(OUT / "Kirren.ttf")


def shaped(text):  # what a program that shows the font makes of a text: glyph names, width
    f = hb.Font(hb.Face(hb.Blob.from_file_path(str(OUT / "Kirren.ttf"))))
    b = hb.Buffer()
    b.add_str(text)
    b.guess_segment_properties()
    hb.shape(f, b)
    return [f.glyph_to_string(i.codepoint) for i in b.glyph_infos], sum(p.x_advance for p in b.glyph_positions)


def expected(w):
    first, vowel, last, ends = WORD.fullmatch(w).groups()
    return [c + t for c, t in ((first, ".top"), (vowel, ""), (last, ".low")) if c] + [v + (".end", ".end2")[i] for i, v in enumerate(ends)]


# ---------------------------------------------------------------- the words on the gate
# The front of ruin_gate, metres from its own middle: x from, height from, x to, height to. The same four numbers stand in game/village.gd.
GATE = (-3.3, 1.5, 3.3, 5.1)
DOT = 0.005  # metres
DEEP = 0.08  # metres from the edge of a stroke that the picture can tell
# Each leg has three courses of stone and each word three parts: every part stands on a stone of its own, and the break of the word is a joint of the wall.
CARVED = [  # word, then for its upper half, its vowel, its lower half with the endings: middle x, middle height, metres for one unit of the drawing
    ("rag", (-1.90, 4.55, 0.0098), (-1.98, 3.45, 0.0150), (-2.06, 2.20, 0.0098)),
    ("mulu", (1.78, 4.58, 0.0098), (1.92, 3.48, 0.0150), (2.02, 2.21, 0.0095)),
]


def parts(w):  # upper half, vowel, lower half: strokes, and the height of its middle in the drawing
    first, vowel, last, ends = WORD.fullmatch(w).groups()
    foot = [s for i, v in enumerate(ends) for s in ending(v, i)]
    low = [(LOWER, RIGHT), *(arms(last, True) if last else []), *foot]
    return ([(UPPER, RIGHT), *(arms(first) if first else [])], 41), ([(VOWELS[vowel], RIGHT)], 99), (low, 158 + 18 * len(ends))


def gate():
    wide, high = round((GATE[2] - GATE[0]) / DOT), round((GATE[3] - GATE[1]) / DOT)
    fine = 4
    img = Image.new("L", (wide * fine, high * fine))
    draw = ImageDraw.Draw(img)
    for text, *places in CARVED:
        for (strokes, middle), (x, y, size) in zip(parts(text), places):
            for stroke in strokes:  # one after the other: they overlap, and a hole only ever lies inside one stroke
                for ring, hole in rings(outline([stroke])):
                    at = [(x + (px - 50) * size, y - (py - middle) * size) for px, py in ring]
                    draw.polygon([((u - GATE[0]) / DOT * fine, (GATE[3] - v) / DOT * fine) for u, v in at], fill=0 if hole else 255)
    inside = np.asarray(img) > 127
    far = distance_transform_edt(inside) - distance_transform_edt(~inside)
    far = far.reshape(high, fine, wide, fine).mean((1, 3)) * DOT / fine
    Image.fromarray(np.clip(128 + far / DEEP * 127, 0, 255).round().astype(np.uint8)).save(OUT / "gate.png", optimize=True)


# The word of the ritual. The gate says that Wrath does not sleep, and the hands answer: sleep!
SPOKEN = {
    "mul": "spoken.png",
    "tak": "tak.png",
    "take": "take.png",
    "taki": "taki.png",
    "taku": "taku.png",
    "rin": "rin.png",
    "rag": "rag.png",
    "mor": "mor.png",
    "mulu": "mulu.png",
    "sen": "sen.png",
    "lir": "lir.png",
    "gar": "gar.png",
    "ren": "ren.png",
    "tur": "tur.png",
    "hos": "hos.png",
    "hom": "hom.png",
}  # the word of the ritual, those the player throws (game/words/words.gd), and the one on the back of every hand (game/hom/)
AROUND = (
    20  # units of the drawing left free on each side: 140 wide, 240 high. game/ritual/god_shard.gd and word.gdshader know these numbers
)
REACH = 16  # units from the edge of a stroke that the picture can tell


def spoken(text, file):
    dots, fine = 2, 4
    wide, high = (100 + 2 * AROUND) * dots, (200 + 2 * AROUND) * dots
    img = Image.new("L", (wide * fine, high * fine))
    draw = ImageDraw.Draw(img)
    all_ = [r for stroke in word(text) for r in rings(outline([stroke]))]
    size = min(1, 200 / max(y for ring, _ in all_ for _, y in ring))  # an ending hangs below the foot: the whole word becomes smaller
    left = 50 * (1 - size)
    for ring, hole in all_:
        draw.polygon(
            [((x * size + left + AROUND) * dots * fine, (y * size + AROUND) * dots * fine) for x, y in ring], fill=0 if hole else 255
        )
    inside = np.asarray(img) > 127
    far = distance_transform_edt(inside) - distance_transform_edt(~inside)
    far = far.reshape(high, fine, wide, fine).mean((1, 3)) / (dots * fine)
    Image.fromarray(np.clip(128 + far / REACH * 127, 0, 255).round().astype(np.uint8)).save(OUT / file, optimize=True)


def rings(path):  # every closed line as points, and whether it is a hole
    out = []
    for contour in path.contours:
        pts = []
        for verb, p in contour.segments:
            if verb in ("moveTo", "lineTo"):
                pts.append(p[0])
            elif verb == "qCurveTo":
                q = [pts[-1], *p]
                mids = [q[0]] + [((q[i][0] + q[i + 1][0]) / 2, (q[i][1] + q[i + 1][1]) / 2) for i in range(1, len(q) - 2)] + [q[-1]]
                for a, c, b in zip(mids, q[1:-1], mids[1:]):
                    for t in np.linspace(0, 1, 17)[1:]:
                        pts.append(tuple((1 - t) ** 2 * a[k] + 2 * t * (1 - t) * c[k] + t * t * b[k] for k in (0, 1)))
            elif verb == "curveTo":
                a, b, c, d = pts[-1], *p
                for t in np.linspace(0, 1, 17)[1:]:
                    s = 1 - t
                    pts.append(tuple(s**3 * a[k] + 3 * s * s * t * b[k] + 3 * s * t * t * c[k] + t**3 * d[k] for k in (0, 1)))
        out.append(pts)
    area = [abs(sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(r, r[1:] + r[:1]))) for r in out]
    ring = len(out) == 2 and nested(out)
    order = sorted(range(len(out)), key=lambda i: -area[i])
    return [(out[i], ring and k == 1) for k, i in enumerate(order)]


def nested(two):  # is one line inside the other?
    box = [(min(p[0] for p in r), max(p[0] for p in r), min(p[1] for p in r), max(p[1] for p in r)) for r in two]
    a, b = sorted(box, key=lambda q: q[0] - q[1])
    return a[0] < b[0] and b[1] < a[1] and a[2] < b[2] and b[3] < a[3]


# ---------------------------------------------------------------- the table of signs
def signs():
    out = []

    def show(strokes, x, y, k):
        pen = SVGPathPen(None, ntos=lambda v: f"{v:.1f}".rstrip("0").rstrip("."))
        outline(strokes, (k, 0, 0, k, x, y)).draw(pen)
        out.append(f'<path d="{pen.getCommands()}"/>')

    def say(text, x, y, size=15, anchor="middle", soft=False):
        out.append(f'<text x="{x}" y="{y}" font-size="{size}" text-anchor="{anchor}"{' opacity=".65"' if soft else ""}>{text}</text>')

    for i, side in enumerate(("lips, left", "tongue, right", "throat, both")):
        say(side, 190 + 90 * i, 34, 13, soft=True)
    for j, (form, all_) in enumerate(SOUNDS.items()):
        y = 48 + 84 * j
        say(form, 40, y + 32, 14, "start", True)
        for i, c in enumerate(all_):
            show([(UPPER, RIGHT), *arms(c)], 162 + 90 * i, y, 0.56)
            say(c, 190 + 90 * i, y + 62)
    for j, (v, m) in enumerate(zip(VOWELS, ("done", "many", "to come", "of", "not"))):
        y = 48 + 66 * j
        show([(VOWELS[v], RIGHT)], 500, y - 40, 0.7)
        say(v, 590, y + 35)
        say(f"below the foot: {m}", 616, y + 35, 14, "start", True)
    for n in range(9):
        show(number(n), 40 + 82 * n, 410, 0.36)
        say(n, 58 + 82 * n, 506)
    body = "\n".join(out)
    (HERE / "signs.svg").write_text(
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 800 530" font-family="sans-serif" fill="#eadfc4">\n'
        f'<rect width="800" height="530" rx="12" fill="#1a2023"/>\n{body}\n</svg>\n',
        encoding="utf-8",
        newline="\n",
    )


def area(strokes):  # how much the strokes cover together: measured dot by dot, and by their clean outline
    img = Image.new("L", (1000, 2800))
    for s in strokes:
        for ring, hole in rings(outline([s])):
            ImageDraw.Draw(img).polygon([(x * 10, y * 10) for x, y in ring], fill=0 if hole else 255)
    return np.count_nonzero(img) / 100, abs(outline(strokes).area)


def check():
    text = (HERE / "README.md").read_text(encoding="utf-8")
    words = re.findall(r"^\| `([a-z]+)` \|", text.split("## Dictionary")[1], re.M)
    double = {w for w in words if words.count(w) > 1}
    wrong = [w for w in words if not WORD.fullmatch(w) or WORD.fullmatch(w)[4]]
    # every possible word, with every ending
    cons, ends = ["", *CONSONANTS], ["", *VOWELS, *(a + b for a in VOWELS for b in VOWELS)]
    bad, n = [], 0
    for w in (a + v + b + e for a in cons for v in VOWELS for b in cons for e in ends):
        if WORD.fullmatch(w)[4] != w[len(w) - len(WORD.fullmatch(w)[4]) :] or len(w) > 6:
            continue
        n += 1
        got, wide = shaped(w)
        if got != expected(w) or wide != WIDE * 4:
            bad.append((w, got))
    shapes = {c: [(UPPER, RIGHT), *arms(c)] for c in CONSONANTS} | {str(i): number(i) for i in range(9)}
    shapes |= {v: word(v) for v in VOWELS} | {c + " low": arms(c, True) for c in CONSONANTS} | {c + " top": arms(c) for c in CONSONANTS}
    filled = [n for n, q in shapes.items() for a, b in [area(q)] if abs(a - b) > 0.05 * a]
    print(f"{len(shapes)} signs measured, {len(filled)} with a wrong outline {filled}")
    print(f"{len(words)} words in README.md, {len(double)} double, {len(wrong)} impossible {sorted(double) + wrong}")
    print(f"{n} spellings tried in the font, {len(bad)} wrong {bad[:3]}")
    return not (double or wrong or bad or filled)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    font()
    gate()
    for text, file in SPOKEN.items():
        spoken(text, file)
    signs()
    sys.exit(0 if check() else 1)
