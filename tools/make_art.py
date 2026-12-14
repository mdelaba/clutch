#!/usr/bin/env python3
"""Writes every Clutch sprite as SVG into assets/art/. Pure stdlib; rerun after edits, then
`godot --headless --import`.

Dragon parts share one 512x512 canvas so they stack at the same origin. Parts meant to be
tinted (body, belly, bat wings) are drawn in white and greys; the game multiplies them by the
dragon's colour, so the dark outline stays dark and the greys become shading.
"""
import math
import os
import sys

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "assets", "art")
os.makedirs(OUT, exist_ok=True)
INK = "#2b1d2e"
W = 512


def svg(name, body, w=W, h=W, defs=""):
    with open(os.path.join(OUT, name + ".svg"), "w") as f:
        f.write(f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">'
                f'<defs>{defs}</defs>{body}</svg>\n')


def shade(gid, c0="#ffffff", c1="#c9c9c9", cx="40%", cy="30%", r="75%"):
    return (f'<radialGradient id="{gid}" cx="{cx}" cy="{cy}" r="{r}">'
            f'<stop offset="0" stop-color="{c0}"/><stop offset="1" stop-color="{c1}"/></radialGradient>')


def lin(gid, stops, x1=0, y1=0, x2=0, y2=1):
    s = "".join(f'<stop offset="{o}" stop-color="{c}" stop-opacity="{a}"/>' for o, c, a in stops)
    return f'<linearGradient id="{gid}" x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}">{s}</linearGradient>'


def outlined(shapes, fill, sw=12):
    """Draw shapes twice: thick ink strokes first, fills on top, so the union gets one clean outline."""
    a = "".join(s.replace("/>", f' fill="{INK}" stroke="{INK}" stroke-width="{sw}" stroke-linejoin="round"/>') for s in shapes)
    b = "".join(s.replace("/>", f' fill="{fill}"/>') for s in shapes)
    return a + b


def star(cx, cy, r1, r2, n=5, rot=-90):
    pts = []
    for i in range(n * 2):
        r = r1 if i % 2 == 0 else r2
        a = math.radians(rot + i * 180 / n)
        pts.append(f"{cx + r * math.cos(a):.1f},{cy + r * math.sin(a):.1f}")
    return " ".join(pts)


# ---------------------------------------------------------------- dragon (facing right, feet on y=466)
# Lean and fierce: S-neck, wedge head with a slit eye and teeth, spines, claws, big wings.
TORSO = '<path d="M140,322 C150,272 232,256 302,262 C350,266 378,292 380,330 C382,372 336,394 272,392 C210,390 160,382 140,352 Z"/>'
NECK = '<path d="M296,282 C322,232 340,190 374,160 L410,182 C382,208 366,252 362,300 Z"/>'
HEAD = '<path d="M370,152 C378,128 410,120 434,130 L488,148 C498,152 498,168 486,172 L456,180 L472,188 C452,200 420,202 398,194 C380,187 368,172 370,152 Z"/>'
TAIL = '<path d="M150,318 C104,316 76,342 62,382 C52,410 36,424 14,420 L28,446 C62,446 84,428 96,400 C108,372 130,356 162,356 Z"/>'
SPADE = '<polygon points="2,432 22,398 44,428 20,462"/>'
HIND = '<path d="M158,326 C200,316 232,346 224,384 L208,420 L232,450 L248,466 L196,466 L184,440 L174,400 C156,384 146,356 158,326 Z"/>'
FORE = '<path d="M296,318 C328,316 344,342 334,374 L328,430 L350,456 L360,466 L312,466 L306,440 L298,380 C286,360 284,334 296,318 Z"/>'
FAR = ['<path d="M190,335 C225,330 248,358 240,392 L226,425 L250,452 L262,466 L214,466 L204,440 L196,400 C182,385 178,355 190,335 Z"/>',
       '<path d="M318,325 C345,325 356,350 348,380 L344,432 L364,456 L372,466 L328,466 L322,440 L316,385 C306,365 306,340 318,325 Z"/>']
SPINE_LINE = [(384, 128), (366, 168), (350, 196), (336, 224), (322, 252), (296, 262), (268, 258), (240, 260), (212, 266),
              (184, 276), (156, 300), (128, 318), (104, 330), (84, 350), (70, 374), (60, 398)]
BODY_SHADE = shade("bs", "#ffffff", "#9e9e9e", "55%", "35%", "75%")


def spines():
    out = []
    for i in range(1, len(SPINE_LINE) - 1):
        (x0, y0), (x1, y1), (x2, y2) = SPINE_LINE[i - 1], SPINE_LINE[i], SPINE_LINE[i + 1]
        tx, ty = x0 - x2, y0 - y2
        ln = math.hypot(tx, ty)
        tx, ty = tx / ln, ty / ln
        nx, ny = ty, -tx                       # left of the direction head->tail = up/out
        if ny > 0:
            nx, ny = -nx, -ny
        h = 30 - abs(i - 6) * 1.6
        b = 10
        tip = (x1 + nx * h + tx * 8, y1 + ny * h + ty * 8)
        out.append(f'<polygon points="{x1 - tx * b:.0f},{y1 - ty * b:.0f} {tip[0]:.0f},{tip[1]:.0f} {x1 + tx * b:.0f},{y1 + ty * b:.0f}"/>')
    return out


def claws():
    s = ""
    for x in (248, 360, 262, 372):
        s += f'<path d="M{x - 6},{462} q 12,-2 14,8 q -8,-4 -14,-2 z" fill="{INK}"/>'
    return s


def blotches():
    pts = [(214, 300, 20, 12, -10), (262, 286, 14, 9, 5), (176, 330, 13, 9, -25), (318, 296, 12, 8, 30), (248, 330, 10, 7, 0),
           (346, 236, 10, 7, -55), (360, 205, 8, 6, -55), (118, 340, 11, 7, -30), (86, 372, 8, 6, -55), (204, 410, 8, 6, 60),
           (318, 400, 7, 5, 80), (414, 142, 7, 5, 10)]
    return "".join(f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" transform="rotate({r} {x} {y})" fill="#6e6e6e"/>' for x, y, rx, ry, r in pts)


def bands():
    s = ""
    for x in (180, 214, 248, 282, 314):
        y = 264 if x > 200 else 278
        s += f'<path d="M{x - 10},{y - 4} L{x + 10},{y - 4} L{x + 2},{y + 46} L{x - 12},{y + 40} Z" fill="#6a6a6a"/>'
    for x, y in ((352, 200), (340, 228), (326, 256)):
        s += f'<path d="M{x - 6},{y - 12} L{x + 14},{y - 4} L{x - 12},{y + 22} L{x - 22},{y + 10} Z" fill="#6a6a6a"/>'
    for x, y in ((126, 322), (98, 340), (78, 366)):
        s += f'<path d="M{x},{y - 10} L{x + 14},{y - 4} L{x + 2},{y + 24} L{x - 12},{y + 18} Z" fill="#6a6a6a"/>'
    return s


def body(variant):
    far = outlined(FAR, "url(#fl)", 12)
    main = [TAIL, SPADE, HIND, FORE, TORSO, NECK, HEAD]
    sp = spines()
    strokes = "".join(s.replace("/>", f' fill="{INK}" stroke="{INK}" stroke-width="12" stroke-linejoin="round"/>') for s in main + sp)
    fills = "".join(s.replace("/>", ' fill="#8a8a8a"/>') for s in sp)
    fills += "".join(s.replace("/>", ' fill="url(#bs)"/>') for s in main)
    pat = {"plain": "", "spots": blotches(), "bands": bands(), "stars": ""}[variant]
    # muscle and joint lines
    lines = (f'<path d="M190,340 C206,350 214,368 210,384" stroke="{INK}" stroke-opacity="0.35" stroke-width="4" fill="none"/>'
             f'<path d="M306,330 C318,340 322,356 318,372" stroke="{INK}" stroke-opacity="0.35" stroke-width="4" fill="none"/>')
    svg(f"body_{variant}", far + strokes + fills + pat + lines + claws(), defs=BODY_SHADE + shade("fl", "#9a9a9a", "#5e5e5e", "50%", "30%", "80%"))


def belly():
    band = '<path d="M168,364 C200,386 300,394 346,374 C364,364 374,346 376,330 C360,354 320,370 270,372 C220,374 190,366 168,364 Z"/>'
    throat = '<path d="M364,300 C368,262 382,226 404,196 L418,194 C396,226 382,264 378,302 Z"/>'
    jaw = '<path d="M402,192 C420,198 446,196 466,188 L470,190 C450,202 420,204 400,196 Z"/>'
    s = "".join(p.replace("/>", f' fill="#ffffff" stroke="{INK}" stroke-opacity="0.45" stroke-width="3"/>') for p in (band, throat, jaw))
    for i in range(7):
        x = 200 + i * 24
        s += f'<path d="M{x},{370 + (6 if 1 < i < 6 else 0)} l -2,16" stroke="{INK}" stroke-opacity="0.35" stroke-width="3"/>'
    for i in range(4):
        y = 214 + i * 22
        s += f'<path d="M{400 - i * 8},{y} l 12,4" stroke="{INK}" stroke-opacity="0.35" stroke-width="3"/>'
    svg("belly", s)


def stars_overlay():
    pts = [(214, 296, 9), (262, 284, 6), (180, 330, 6), (318, 300, 7), (248, 330, 5), (346, 230, 6), (120, 338, 6), (88, 370, 5),
           (284, 316, 4), (196, 306, 4), (412, 146, 4)]
    glow = "".join(f'<circle cx="{x}" cy="{y}" r="{r * 2.6}" fill="url(#sg)"/>' for x, y, r in pts)
    st = "".join(f'<polygon points="{star(x, y, r * 1.6, r * 0.35, 4, -90)}" fill="#fff8d0"/>' for x, y, r in pts)
    lines = '<path d="M214,296 L262,284 L318,300 M214,296 L180,330 M262,284 L284,316" stroke="#fff0b0" stroke-opacity="0.35" stroke-width="2" fill="none"/>'
    svg("stars", glow + lines + st, defs='<radialGradient id="sg"><stop offset="0" stop-color="#ffe9a0" stop-opacity="0.8"/><stop offset="1" stop-color="#ffe9a0" stop-opacity="0"/></radialGradient>')


def face():
    s = f'<path d="M486,172 L456,180 L412,186" stroke="{INK}" stroke-width="5" fill="none" stroke-linecap="round"/>'
    for x in (474, 462, 450, 436):
        s += f'<polygon points="{x - 5},{176 + (474 - x) * 0.12:.0f} {x + 5},{174 + (474 - x) * 0.12:.0f} {x},{188 + (474 - x) * 0.12:.0f}" fill="#fff8e8" stroke="{INK}" stroke-width="2"/>'
    s += f'<path d="M474,152 q 8,-2 12,2" stroke="{INK}" stroke-width="5" fill="none" stroke-linecap="round"/>'   # nostril
    s += f'<path d="M406,138 C420,132 440,134 452,142" stroke="{INK}" stroke-width="7" fill="none" stroke-linecap="round"/>'  # brow
    svg("face", s)


def eye():
    s = (f'<path d="M414,150 Q428,138 444,148 Q428,160 414,150 Z" fill="url(#ey)" stroke="{INK}" stroke-width="4"/>'
         f'<ellipse cx="430" cy="149" rx="2.6" ry="8" fill="{INK}"/>')
    svg("eye", s, defs=shade("ey", "#fff6a0", "#f0a010", "50%", "50%", "60%"))


# ---------------------------------------------------------------- horns (from the back of the skull)
def horns():
    bone = shade("hb", "#fff8e8", "#b8a682", "30%", "20%", "90%")
    short = outlined(['<path d="M378,146 C368,126 352,116 334,116 C348,128 356,140 360,154 Z"/>',
                      '<path d="M394,134 C386,112 370,100 352,96 C366,110 374,124 378,140 Z"/>'], "url(#hb)", 9)
    svg("horns_short", short, defs=bone)
    long = outlined(['<path d="M374,150 C350,120 316,98 270,92 C310,110 338,132 356,160 Z"/>',
                     '<path d="M390,136 C372,104 344,74 298,58 C334,84 360,112 372,146 Z"/>'], "url(#hb)", 9)
    long += f'<path d="M330,110 l6,8 M310,100 l5,8 M346,94 l6,7 M324,80 l5,7" stroke="{INK}" stroke-opacity="0.4" stroke-width="3"/>'
    svg("horns_long", long, defs=bone)
    # ram: a thick spiral curling back and down around the ear
    pts = []
    for i in range(46):
        k = i / 45
        a = math.radians(-60 - k * 400)
        r = 40 - k * 30
        pts.append((352 + r * math.cos(a), 152 + r * math.sin(a)))
    pts = [(384, 140)] + pts
    d = "M" + " L".join(f"{x:.1f},{y:.1f}" for x, y in pts)
    ram = f'<path d="{d}" stroke="{INK}" stroke-width="28" fill="none" stroke-linecap="round" stroke-linejoin="round"/>'
    ram += f'<path d="{d}" stroke="url(#hr)" stroke-width="18" fill="none" stroke-linecap="round" stroke-linejoin="round"/>'
    for x, y in pts[4:40:5]:
        ram += f'<circle cx="{x:.0f}" cy="{y:.0f}" r="3" fill="{INK}" opacity="0.35"/>'
    svg("horns_ram", ram, defs='<linearGradient id="hr" gradientUnits="userSpaceOnUse" x1="320" y1="110" x2="380" y2="190">'
        '<stop offset="0" stop-color="#fff8e8"/><stop offset="1" stop-color="#b8a682"/></linearGradient>')
    cry = shade("hc", "#e8ffff", "#2aa8e0", "30%", "20%", "90%")
    glow = '<radialGradient id="cg"><stop offset="0" stop-color="#9ff8ff" stop-opacity="0.6"/><stop offset="1" stop-color="#9ff8ff" stop-opacity="0"/></radialGradient>'
    crystal = '<ellipse cx="340" cy="110" rx="90" ry="70" fill="url(#cg)"/>'
    crystal += outlined(['<polygon points="372,150 330,120 282,104 322,96 362,118"/>',
                         '<polygon points="388,138 360,96 322,52 368,70 392,116"/>',
                         '<polygon points="400,132 396,98 384,70 412,90 414,124"/>'], "url(#hc)", 8)
    crystal += '<path d="M286,104 L368,140 M326,56 L384,128 M386,74 L404,126" stroke="#ffffff" stroke-opacity="0.75" stroke-width="3"/>'
    svg("horns_crystal", crystal, defs=cry + glow)


# ---------------------------------------------------------------- wings (behind the body; pivot = shoulder (300,262))
S, E, R = (300, 262), (262, 170), (212, 108)
T1, T2, T3, B = (96, 36), (52, 128), (84, 218), (196, 286)


def membrane():
    return (f'<path d="M{S[0]},{S[1]} L{E[0]},{E[1]} L{R[0]},{R[1]} L{T1[0]},{T1[1]} Q120,96 {T2[0]},{T2[1]} '
            f'Q112,156 {T3[0]},{T3[1]} Q160,214 {B[0]},{B[1]} Z"/>')


def wings():
    bones = "".join(f'<path d="M{a[0]},{a[1]} L{b[0]},{b[1]}" stroke="{INK}" stroke-width="{w}" stroke-linecap="round"/>'
                    for a, b, w in [(S, E, 11), (E, R, 10), (R, T1, 6), (R, T2, 6), (R, T3, 6)])
    thumb = f'<path d="M{R[0]},{R[1]} l 10,-22 l 4,10 z" fill="{INK}"/>'
    leather = outlined([membrane()], "url(#wb)", 10) + bones + thumb
    leather += "".join(f'<path d="M{R[0]},{R[1]} Q{(R[0] + x) / 2 + 6},{(R[1] + y) / 2 + 10} {x},{y}" stroke="{INK}" stroke-opacity="0.18" stroke-width="3" fill="none"/>'
                       for x, y in [(70, 80), (66, 176), (140, 250)])
    svg("wing_leather", leather, defs=shade("wb", "#d8d8d8", "#707070", "80%", "80%", "90%"))
    # feathered: long primaries fanned from the wrist, coverts along the arm
    shapes = []
    for i in range(8):
        k = i / 7
        ang = math.radians(-125 - k * 90)          # fan from up-left to left-down
        ln = 175 - abs(k - 0.35) * 70
        bx, by = R[0] + (E[0] - R[0]) * k * 0.9, R[1] + (E[1] - R[1]) * k * 0.9
        if math.sin(ang) < 0:
            ln = min(ln, (by - 12) / -math.sin(ang))   # stay inside the canvas
        tx, ty = bx + ln * math.cos(ang), by + ln * math.sin(ang)
        px, py = -math.sin(ang) * 15, math.cos(ang) * 15
        shapes.append(f'<path d="M{bx:.0f},{by:.0f} Q{(bx + tx) / 2 + px:.0f},{(by + ty) / 2 + py:.0f} {tx:.0f},{ty:.0f} '
                      f'Q{(bx + tx) / 2 - px:.0f},{(by + ty) / 2 - py:.0f} {bx:.0f},{by:.0f} Z"/>')
    coverts = '<path d="M300,262 L262,170 L212,108 C190,130 186,170 200,210 C220,250 260,270 300,262 Z"/>'
    feather = outlined(shapes, "url(#wf)", 8) + outlined([coverts], "url(#wf2)", 9)
    for i in range(5):
        k = i / 4
        x, y = 212 + (300 - 212) * k, 108 + (262 - 108) * k
        feather += f'<path d="M{x:.0f},{y:.0f} q -26,10 -30,34" stroke="{INK}" stroke-opacity="0.3" stroke-width="3" fill="none"/>'
    svg("wing_feather", feather, defs=shade("wf", "#ffffff", "#b0aaa0", "90%", "90%", "100%") + shade("wf2", "#ffffff", "#c8c2b8", "60%", "60%", "80%"))
    # gossamer: two long veined dragonfly wings, translucent
    def dfly(ang, ln, wd, gid):
        a = math.radians(ang)
        tx, ty = S[0] + ln * math.cos(a), S[1] + ln * math.sin(a)
        px, py = -math.sin(a) * wd, math.cos(a) * wd
        path = (f'M{S[0]},{S[1]} C{S[0] + px * 0.4:.0f},{S[1] + py * 0.4:.0f} {tx + px:.0f},{ty + py:.0f} {tx:.0f},{ty:.0f} '
                f'C{tx - px * 0.8:.0f},{ty - py * 0.8:.0f} {S[0] - px * 0.6:.0f},{S[1] - py * 0.6:.0f} {S[0]},{S[1]} Z')
        out = f'<path d="{path}" fill="url(#{gid})" stroke="{INK}" stroke-width="6"/>'
        for j in range(1, 7):
            k = j / 7
            cx, cy = S[0] + (tx - S[0]) * k, S[1] + (ty - S[1]) * k
            out += f'<path d="M{cx + px * 0.55:.0f},{cy + py * 0.55:.0f} L{cx - px * 0.5:.0f},{cy - py * 0.5:.0f}" stroke="{INK}" stroke-opacity="0.3" stroke-width="2"/>'
        out += f'<path d="M{S[0]},{S[1]} L{tx:.0f},{ty:.0f}" stroke="{INK}" stroke-opacity="0.45" stroke-width="3"/>'
        return out
    gos = dfly(-150, 250, 34, "g1") + dfly(-175, 225, 30, "g2")
    svg("wing_gossamer", gos, defs=lin("g1", [(0, "#c8f4ff", 0.55), (1, "#b49cff", 0.5)], 1, 1, 0, 0) +
        lin("g2", [(0, "#c8fff0", 0.55), (1, "#7fd8ff", 0.5)], 1, 1, 0, 0))
    # flame: the leather silhouette made of fire
    tongues = ""
    for (x, y) in [(T2[0], T2[1]), (T3[0], T3[1]), (120, 100), (100, 180), (70, 60)]:
        tongues += f'<path d="M{x},{y} q -24,-10 -30,-34 q 18,14 36,10 z" fill="url(#wl)" stroke="{INK}" stroke-width="5"/>'
    flame = tongues + outlined([membrane()], "url(#wl)", 10)
    flame += membrane().replace("/>", ' fill="#fff0a0" opacity="0.55" transform="translate(210 150) scale(0.55) translate(-210 -150)"/>')
    flame += "".join(f'<path d="M{a[0]},{a[1]} L{b[0]},{b[1]}" stroke="#7a1a08" stroke-width="{w}" stroke-linecap="round"/>'
                     for a, b, w in [(S, E, 9), (E, R, 8)])
    svg("wing_flame", flame, defs=lin("wl", [(0, "#ffe14a", 1), (0.5, "#ff7a1a", 1), (1, "#c8200c", 1)], 1, 1, 0, 0))


# ---------------------------------------------------------------- eggs
def eggs():
    egg = '<path d="M128,20 C180,20 220,110 220,165 C220,215 180,245 128,245 C76,245 36,215 36,165 C36,110 76,20 128,20 Z"/>'
    body = outlined([egg], "url(#eg)", 10)
    body += '<ellipse cx="100" cy="85" rx="14" ry="24" fill="#ffffff" opacity="0.8" transform="rotate(20 100 85)"/>'
    spots = "".join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="#9a9a9a"/>' for x, y, r in [(150, 120, 14), (95, 170, 11), (160, 195, 9), (120, 60, 7), (180, 160, 7)])
    svg("egg", body + spots, 256, 256, shade("eg", "#ffffff", "#c8c8c8", "40%", "30%", "80%"))
    cracks = [
        "M128,60 l-12,22 l14,10 l-10,20",
        "M128,60 l-12,22 l14,10 l-10,20 M70,130 l22,8 l-6,16 l20,6 M190,140 l-18,12 l8,14",
        "M128,60 l-12,22 l14,10 l-10,20 l12,14 M70,130 l22,8 l-6,16 l20,6 l10,-8 M190,140 l-18,12 l8,14 l-14,10 M60,190 l24,-6 l10,12 l16,-4",
    ]
    for i, c in enumerate(cracks):
        svg(f"crack{i + 1}", f'<path d="{c}" stroke="{INK}" stroke-width="6" fill="none" stroke-linejoin="round" stroke-linecap="round"/>', 256, 256)
    svg("shell", outlined(['<path d="M40,160 L60,130 L80,150 L100,120 L128,150 L150,118 L175,148 L195,125 L220,160 C220,215 180,245 128,245 C76,245 36,215 40,160 Z"/>'], "url(#eg)", 10),
        256, 256, shade("eg", "#ffffff", "#c8c8c8", "40%", "30%", "80%"))
    svg("glow", '<circle cx="128" cy="128" r="128" fill="url(#gl)"/>', 256, 256,
        '<radialGradient id="gl"><stop offset="0" stop-color="#ffffff" stop-opacity="0.9"/><stop offset="0.4" stop-color="#ffffff" stop-opacity="0.35"/><stop offset="1" stop-color="#ffffff" stop-opacity="0"/></radialGradient>')
    svg("sparkle", f'<polygon points="{star(64, 64, 62, 14, 4, -90)}" fill="#ffffff"/>', 128, 128)
    svg("heart", f'<path d="M64,112 C20,80 4,56 8,36 C12,14 40,6 64,30 C88,6 116,14 120,36 C124,56 108,80 64,112 Z" fill="#ff5a8a" stroke="{INK}" stroke-width="8"/>'
        '<ellipse cx="38" cy="38" rx="10" ry="7" fill="#ffffff" opacity="0.7"/>', 128, 128)


# ---------------------------------------------------------------- scene
def scene():
    # sky backdrop
    hills = ('<path d="M0,620 C200,540 380,600 560,560 C760,515 950,590 1150,545 C1330,505 1480,560 1600,530 L1600,900 L0,900 Z" fill="#b8e6c9"/>'
             '<path d="M0,700 C220,640 420,690 640,660 C860,630 1060,690 1300,650 C1450,625 1540,650 1600,640 L1600,900 L0,900 Z" fill="#9fd9b5"/>')
    sun = '<circle cx="1380" cy="120" r="160" fill="url(#sun)"/><circle cx="1380" cy="120" r="62" fill="#fff6c8"/>'
    svg("sky", f'<rect width="1600" height="900" fill="url(#sky)"/>{sun}{hills}', 1600, 900,
        lin("sky", [(0, "#5ec8f2", 1), (0.6, "#a6e4fa", 1), (1, "#e6f8ff", 1)]) +
        '<radialGradient id="sun"><stop offset="0" stop-color="#fff2a8" stop-opacity="0.9"/><stop offset="1" stop-color="#fff2a8" stop-opacity="0"/></radialGradient>')
    cloud = '<path d="M40,110 C10,110 0,80 25,68 C20,40 55,25 80,42 C95,10 150,8 165,40 C190,25 225,40 220,70 C250,75 250,110 220,110 Z" fill="#ffffff"/>'
    svg("cloud", cloud + '<path d="M40,110 L220,110" stroke="#dbeef8" stroke-width="8"/>', 260, 130)
    # one island plot: grass top with a fence, rocky underside
    rock = '<path d="M14,96 C60,260 120,300 130,330 C140,300 200,260 246,96 Z"/>'
    top = '<ellipse cx="130" cy="96" rx="122" ry="58"/>'
    plot = outlined([rock], "url(#rk)", 10)
    plot += '<path d="M40,150 L60,200 M200,140 L185,215 M110,190 L130,280 M150,160 L160,230" stroke="#7a5a44" stroke-width="6" opacity="0.5"/>'
    plot += outlined([top], "url(#gr)", 10)
    for x, y in ((50, 82), (90, 70), (170, 76), (205, 96), (120, 118), (70, 120)):
        plot += f'<path d="M{x},{y} l4,-10 l4,10 l4,-8 l3,8" stroke="#4e9e3a" stroke-width="3" fill="none"/>'
    svg("plot", plot, 260, 340, shade("gr", "#a5e86a", "#5fb83e", "45%", "35%", "70%") + lin("rk", [(0, "#b0866a", 1), (1, "#6e4c3a", 1)]))
    fence = ""
    for i in range(9):
        a = math.radians(200 + i * 17.5)
        x, y = 130 + 118 * math.cos(a), 96 + 54 * math.sin(a)
        fence += f'<rect x="{x - 6:.0f}" y="{y - 30:.0f}" width="12" height="34" rx="4" fill="#c8915a" stroke="{INK}" stroke-width="4"/>'
    fence += f'<path d="M14,84 C60,30 200,30 246,84" stroke="{INK}" stroke-width="12" fill="none"/><path d="M14,84 C60,30 200,30 246,84" stroke="#d9a066" stroke-width="6" fill="none"/>'
    svg("fence", fence, 260, 340)
    # empty plot ghost
    ghost = f'<ellipse cx="130" cy="96" rx="122" ry="58" fill="#ffffff" fill-opacity="0.25" stroke="#ffffff" stroke-width="6" stroke-dasharray="18 12"/>'
    svg("plot_ghost", ghost, 260, 340)
    # nest
    nest = outlined(['<ellipse cx="200" cy="150" rx="190" ry="70"/>'], "url(#ns)", 10)
    nest += '<ellipse cx="200" cy="132" rx="150" ry="42" fill="#7a4a28"/>'
    for i in range(26):
        a = math.radians(i * 360 / 26)
        x, y = 200 + 165 * math.cos(a), 150 + 52 * math.sin(a)
        nest += f'<path d="M{x - 30:.0f},{y + 6:.0f} q 30,-16 60,0" stroke="#f2cf7a" stroke-width="7" fill="none" stroke-linecap="round"/>'
    svg("nest", nest, 400, 240, shade("ns", "#e8b85a", "#a87228", "50%", "30%", "70%"))
    # incubator: base + glass dome
    inc = outlined(['<rect x="30" y="200" width="196" height="56" rx="18"/>'], "url(#ib)", 10)
    inc += '<rect x="60" y="216" width="40" height="24" rx="8" fill="#ff6a3a" stroke="#2b1d2e" stroke-width="5"/>'
    inc += '<circle cx="190" cy="228" r="10" fill="#7ae86a" stroke="#2b1d2e" stroke-width="5"/>'
    svg("incubator", inc, 256, 270, lin("ib", [(0, "#9aa7c7", 1), (1, "#5a6688", 1)]))
    dome = f'<path d="M42,204 C42,70 214,70 214,204 Z" fill="#cdefff" fill-opacity="0.28" stroke="{INK}" stroke-width="9"/>'
    dome += '<path d="M72,170 C72,120 100,96 128,92" stroke="#ffffff" stroke-width="10" fill="none" stroke-linecap="round" opacity="0.8"/>'
    svg("dome", dome, 256, 270)
    # coin
    coin = (f'<circle cx="64" cy="64" r="56" fill="url(#cn)" stroke="{INK}" stroke-width="8"/>'
            '<circle cx="64" cy="64" r="38" fill="none" stroke="#c88a12" stroke-width="6"/>'
            '<path d="M58,40 l12,0 l0,48 l-12,0 z" fill="#c88a12"/>')
    svg("coin", coin, 128, 128, shade("cn", "#fff3a0", "#f0b020", "35%", "30%", "75%"))


# ---------------------------------------------------------------- trait icons for the UI (96x96)
def icons():
    def ic(name, inner, defs=""):
        svg("icon_" + name, inner, 96, 96, defs)
    for name, c in [("red", "#c8352c"), ("blue", "#2f6fc0"), ("gold", "#e0a82a")]:
        ic(name, f'<circle cx="48" cy="48" r="38" fill="{c}" stroke="{INK}" stroke-width="7"/><ellipse cx="36" cy="34" rx="10" ry="7" fill="#fff" opacity="0.6"/>')
    ic("prism", f'<circle cx="48" cy="48" r="38" fill="url(#pr)" stroke="{INK}" stroke-width="7"/><ellipse cx="36" cy="34" rx="10" ry="7" fill="#fff" opacity="0.7"/>',
       lin("pr", [(0, "#ff5a5a", 1), (0.25, "#ffd84a", 1), (0.5, "#5ae87a", 1), (0.75, "#5aaaff", 1), (1, "#c77dff", 1)], 0, 0, 1, 1))
    bone = f'fill="#f2e6cc" stroke="{INK}" stroke-width="6" stroke-linejoin="round"'
    bone = f'fill="#f2e6cc" stroke="{INK}" stroke-width="6" stroke-linejoin="round"'
    ic("short", f'<path d="M34,78 C30,56 20,44 6,40 C22,38 40,48 50,74 Z" {bone}/><path d="M60,74 C58,52 50,38 38,30 C54,30 70,44 76,70 Z" {bone}/>')
    ic("long", f'<path d="M40,86 C36,56 24,30 4,10 C32,20 54,48 58,84 Z" {bone}/><path d="M66,80 C66,52 62,30 50,6 C76,22 88,50 84,80 Z" {bone}/>')
    pts = []
    for i in range(40):
        k = i / 39
        a = math.radians(-40 - k * 400)
        r = 34 - k * 26
        pts.append((48 + r * math.cos(a), 50 + r * math.sin(a)))
    d = "M" + " L".join(f"{x:.1f},{y:.1f}" for x, y in pts)
    ic("ram", f'<path d="{d}" stroke="{INK}" stroke-width="20" fill="none" stroke-linecap="round"/><path d="{d}" stroke="#f2e6cc" stroke-width="12" fill="none" stroke-linecap="round"/>')
    ic("crystal", f'<polygon points="24,82 16,46 30,14 44,46 40,82" fill="#7ff0ff" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>'
                  f'<polygon points="50,82 52,40 68,10 82,42 74,82" fill="#b8f8ff" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>')
    ic("leather", f'<path d="M88,80 L74,44 L56,26 L10,8 Q34,30 6,46 Q30,58 14,80 Q52,72 88,80 Z" fill="#8a6a70" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>'
                  f'<path d="M56,26 L10,8 M56,26 L6,46 M56,26 L14,80" stroke="{INK}" stroke-width="4"/>')
    ic("feather", f'<path d="M84,86 C34,72 8,40 16,8 C50,18 78,42 84,86 Z" fill="#f2eee4" stroke="{INK}" stroke-width="6"/><path d="M84,86 C62,60 40,38 20,12" stroke="{INK}" stroke-width="4" fill="none"/>'
                  f'<path d="M40,40 l-14,6 M54,52 l-16,8 M64,66 l-14,8" stroke="{INK}" stroke-width="3" opacity="0.5"/>')
    ic("gossamer", f'<path d="M86,70 C60,64 20,44 8,24 C30,22 70,44 86,70 Z" fill="#c8f4ff" stroke="{INK}" stroke-width="5"/>'
                   f'<path d="M86,74 C56,74 18,72 6,58 C28,50 66,62 86,74 Z" fill="#c4b4ff" stroke="{INK}" stroke-width="5"/>'
                   f'<path d="M30,30 l-4,10 M50,40 l-4,12 M30,62 l2,-10 M54,66 l2,-10" stroke="{INK}" stroke-width="2" opacity="0.5"/>')
    ic("flame", f'<path d="M48,90 C20,88 12,62 26,44 C28,58 36,60 38,52 C34,34 44,16 58,8 C54,26 72,34 74,52 C78,44 80,40 78,34 C90,50 88,88 48,90 Z" fill="url(#fl)" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>',
       lin("fl", [(0, "#ffe14a", 1), (1, "#ff5a1a", 1)], 0, 0, 0, 1))
    base = f'<rect x="8" y="8" width="80" height="80" rx="16" fill="#b8a8c8" stroke="{INK}" stroke-width="6"/>'
    ic("plain", base)
    ic("spots", base + "".join(f'<ellipse cx="{x}" cy="{y}" rx="{r}" ry="{r * 0.65:.0f}" transform="rotate(-20 {x} {y})" fill="#5a4a6a"/>' for x, y, r in [(32, 34, 12), (62, 40, 9), (44, 64, 10), (70, 68, 7)]))
    ic("bands", base + "".join(f'<path d="M{x - 8},12 L{x + 8},12 L{x + 2},84 L{x - 10},80 Z" fill="#5a4a6a"/>' for x in (26, 50, 74)))
    ic("stars", f'<rect x="8" y="8" width="80" height="80" rx="22" fill="#3a2a6a" stroke="{INK}" stroke-width="6"/>' +
       "".join(f'<polygon points="{star(x, y, r, r * 0.45)}" fill="#ffe46b"/>' for x, y, r in [(34, 34, 14), (64, 58, 12), (36, 68, 7)]))
    ic("unknown", f'<circle cx="48" cy="48" r="38" fill="#ffffff" fill-opacity="0.6" stroke="{INK}" stroke-width="6" stroke-dasharray="10 7"/>')


for v in ("plain", "spots", "bands", "stars"):
    body(v)
belly()
stars_overlay()
face()
eye()
horns()
wings()
eggs()
scene()
icons()
print("wrote", len([f for f in os.listdir(OUT) if f.endswith(".svg")]), "svgs to", OUT)
