# -*- coding: utf-8 -*-
"""Generates hand-drawn PNG art for the Momo Express 'order counter' UI.
Run: python -X utf8 gen_ui_art.py  -> writes into D:\\Godot\\momo-express\\assets\\ui
All coordinates below are in DESIGN pixels (1152x648 canvas); S is the supersample
factor baked into the textures so they stay crisp on wider screens."""
import io, math, os, random
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "ui"))
os.makedirs(OUT, exist_ok=True)

S = 2.0  # texture pixels per design pixel

INK = (27, 23, 20, 255)
INK_SOFT = (27, 23, 20, 190)
CREAM = (244, 234, 212, 255)
CREAM_LIGHT = (250, 243, 226, 255)
CREAM_DARK = (226, 209, 174, 255)
PAPER_SHADE = (196, 172, 128, 255)
RED = (192, 58, 38, 255)
BLUE = (30, 92, 132, 255)
WOOD_TOP = (180, 133, 88, 255)
WOOD_MID = (140, 99, 62, 255)
WOOD_DARK = (101, 69, 43, 255)
WOOD_SEAM = (58, 38, 24, 255)
WOOD_GRAIN = (120, 82, 50, 150)
METAL = (74, 88, 98, 255)
METAL_DARK = (48, 56, 64, 255)


def lerp(a, b, t):
    return a + (b - a) * t


def P(p):
    return (p[0] * S, p[1] * S)


def px(v):
    return v * S


def new_img(w_d, h_d, pad_d=0.0):
    w = int(round((w_d + pad_d * 2) * S))
    h = int(round((h_d + pad_d * 2) * S))
    return Image.new("RGBA", (w, h), (0, 0, 0, 0))


def save(img, name):
    path = os.path.join(OUT, name)
    img.save(path, "PNG", optimize=True)
    print("wrote", name, img.size)


class AlphaDraw:
    """ImageDraw wrapper that alpha-composites translucent fills and strokes.

    PIL's ImageDraw writes raw RGBA values into an RGBA image instead of blending
    them (so a fill with alpha 46 punches a near-transparent hole). Translucent
    draws are routed through a transparent overlay which is composited onto the
    target before any opaque draw and when flush() is called.
    """

    def __init__(self, img):
        self.img = img
        self._direct = ImageDraw.Draw(img)
        self._overlay = None
        self._overlay_draw = None

    def flush(self):
        if self._overlay is not None:
            self.img.alpha_composite(self._overlay)
            self._overlay = None
            self._overlay_draw = None

    @staticmethod
    def _alpha(color):
        if isinstance(color, (tuple, list)) and len(color) >= 4:
            return color[3]
        return 255

    def __getattr__(self, name):
        direct_method = getattr(self._direct, name)

        def call(*args, **kwargs):
            alphas = [self._alpha(kwargs.get("fill")), self._alpha(kwargs.get("outline"))]
            if min(alphas) < 255:
                if min(alphas) <= 0:
                    # Explicit transparent draw (used to punch holes): draw raw.
                    self.flush()
                    direct_method(*args, **kwargs)
                    return
                if self._overlay is None:
                    self._overlay = Image.new("RGBA", self.img.size, (0, 0, 0, 0))
                    self._overlay_draw = ImageDraw.Draw(self._overlay)
                getattr(self._overlay_draw, name)(*args, **kwargs)
                return
            self.flush()
            direct_method(*args, **kwargs)

        return call


def dist(a, b):
    return math.hypot(b[0] - a[0], b[1] - a[1])


def drop_poly(rng, w, h, edges, chamfer=0.0):
    """Build a wobbly slip outline. edges: dict top/right/bottom/left in
    {'cut','torn','rough'}; chamfer cuts the top-right corner a little."""
    def edge(p0, p1, kind, reversed_idx=False):
        length = dist(p0, p1)
        if kind == "cut":
            big, small, step = 1.0, 0.22, 9.0
        elif kind == "torn":
            big, small, step = 2.6, 2.2, 4.2
        else:
            big, small, step = 1.6, 1.3, 5.0
        n = max(2, int(length / step))
        dx, dy = (p1[0] - p0[0]) / length, (p1[1] - p0[1]) / length
        nx, ny = -dy, dx
        ph = rng.uniform(0, 6.28)
        fr = rng.uniform(0.035, 0.075)
        pts = []
        for i in range(n + 1):
            t = i / n
            off = math.sin(t * length * fr * 6.28 + ph) * big
            if 0 < i < n:
                off += rng.uniform(-small, small)
            else:
                off = 0.0
            pts.append((p0[0] + dx * length * t + nx * off, p0[1] + dy * length * t + ny * off))
        return pts

    pts = []
    if chamfer > 0:
        top = edge((0, 0), (w - chamfer, 0), edges.get("top", "cut"))
        pts += top
        diag = edge((w - chamfer, 0), (w, chamfer), "cut")
        pts += diag[1:]
    else:
        pts += edge((0, 0), (w, 0), edges.get("top", "cut"))
    pts += edge((w, chamfer if chamfer > 0 else 0), (w, h), edges.get("right", "cut"))[1:]
    pts += edge((w, h), (0, h), edges.get("bottom", "torn"))[1:]
    pts += edge((0, h), (0, 0), edges.get("left", "cut"))[1:-1]
    return pts


def poly_fill(draw, pts, fill):
    draw.polygon([P(p) for p in pts], fill=fill)


def poly_stroke(draw, pts, color, width=1.2, closed=True, jitter=0.0, rng=None):
    pp = []
    for p in pts:
        if jitter and rng:
            pp.append((p[0] + rng.uniform(-jitter, jitter), p[1] + rng.uniform(-jitter, jitter)))
        else:
            pp.append(p)
    if closed:
        pp = pp + [pp[0]]
    xy = [P(p) for p in pp]
    w = max(1, int(round(px(width))))
    draw.line(xy, fill=color, width=w, joint="curve")
    r = w / 2.0
    for q in xy:
        draw.ellipse([q[0] - r, q[1] - r, q[0] + r, q[1] + r], fill=color)


def wobbly_line(rng, p0, p1, amp=1.2, step=6.0, width=2.0, color=INK, passes=1, taper_ends=False):
    """Return list of strokes (each a list of design points) for a hand stroke."""
    strokes = []
    length = dist(p0, p1)
    dx, dy = (p1[0] - p0[0]) / max(length, 1e-6), (p1[1] - p0[1]) / max(length, 1e-6)
    nx, ny = -dy, dx
    for _ in range(passes):
        n = max(2, int(length / step))
        ph = rng.uniform(0, 6.28)
        ph2 = rng.uniform(0, 6.28)
        pts = []
        for i in range(n + 1):
            t = i / n
            off = math.sin(t * length * 0.05 + ph) * amp + math.sin(t * length * 0.13 + ph2) * amp * 0.4
            if taper_ends:
                off *= math.sin(t * math.pi) ** 0.5
            if 0 < i < n:
                off += rng.uniform(-amp * 0.22, amp * 0.22)
            pts.append((p0[0] + dx * length * t + nx * off, p0[1] + dy * length * t + ny * off))
        strokes.append(pts)
    return strokes


def draw_stroke(draw, pts, width, color):
    xy = [P(p) for p in pts]
    w = max(1, int(round(px(width))))
    draw.line(xy, fill=color, width=w, joint="curve")
    r = w / 2.0
    for q in (xy[0], xy[-1]):
        draw.ellipse([q[0] - r, q[1] - r, q[0] + r, q[1] + r], fill=color)


def grain_on_paper(img, mask, rng, fibers=160, specks=220):
    """Composite paper fibers and specks clipped to mask (L image)."""
    w, h = img.size
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for _ in range(fibers):
        x = rng.uniform(0, w)
        y = rng.uniform(0, h)
        a = rng.uniform(0, math.pi)
        l = rng.uniform(2, 9) * S / 2
        if rng.random() < 0.5:
            col = (255, 250, 236, rng.randint(24, 60))
        else:
            col = (150, 120, 78, rng.randint(14, 36))
        d.line([(x, y), (x + math.cos(a) * l, y + math.sin(a) * l)], fill=col, width=max(1, int(S * 0.4)))
    for _ in range(specks):
        x = rng.uniform(0, w)
        y = rng.uniform(0, h)
        r = rng.uniform(0.35, 1.15) * S
        col = (rng.randint(70, 110), rng.randint(52, 80), rng.randint(34, 54), rng.randint(14, 42))
        d.ellipse([x - r, y - r, x + r, y + r], fill=col)
    # clip to mask
    la = layer.split()[3]
    from PIL import ImageChops
    clipped = ImageChops.multiply(la, mask)
    layer.putalpha(clipped)
    img.alpha_composite(layer)


def draw_tape_layer(rng, w_d=76, h_d=26):
    img = new_img(w_d, h_d)
    d = AlphaDraw(img)
    # ragged-ended tape strip
    pts = []
    n = 8
    for i in range(n + 1):
        t = i / n
        y = lerp(1.5, h_d - 1.5, t)
        pts.append((rng.uniform(0.5, 4.5), y))
    for i in range(n + 1):
        t = i / n
        y = lerp(h_d - 1.5, 1.5, t)
        pts.append((w_d - rng.uniform(0.5, 4.5), y))
    fill = (236, 217, 168, 208)
    poly_fill(d, pts, fill)
    poly_stroke(d, pts, (168, 138, 86, 150), 0.9)
    # fibres & crease lines along the tape
    for _ in range(9):
        y = rng.uniform(4, h_d - 4)
        x0 = rng.uniform(3, w_d * 0.5)
        x1 = min(w_d - 3, x0 + rng.uniform(12, 42))
        col = (255, 248, 226, rng.randint(30, 70)) if rng.random() < 0.5 else (150, 120, 72, rng.randint(24, 54))
        d.line([P((x0, y)), P((x1, y + rng.uniform(-1.5, 1.5)))], fill=col, width=max(1, int(px(0.7))))
    # slightly brighter strip
    d.line([P((6, 4)), P((w_d - 6, 4.2))], fill=(255, 250, 234, 70), width=max(1, int(px(1.2))))
    d.flush()
    return img


def paste_tape(img, rng, cx, cy, w_d=64, h_d=22, angle_deg=0.0):
    tape = draw_tape_layer(rng, w_d, h_d)
    if angle_deg:
        tape = tape.rotate(-angle_deg, resample=Image.BICUBIC, expand=True)
    x = int(round(px(cx) - tape.size[0] / 2))
    y = int(round(px(cy) - tape.size[1] / 2))
    img.alpha_composite(tape, (max(0, x), max(0, y)))


def make_slip(name, w, h, seed, edges=None, chamfer=0.0, shadow=(4.5, 5.0, 44),
              tape_specs=None, folds=0, base=CREAM, grain=1.0):
    rng = random.Random(seed)
    edges = edges or {"top": "cut", "right": "cut", "bottom": "torn", "left": "cut"}
    pad = 12.0
    W = int(round((w + pad * 2) * S))
    H = int(round((h + pad * 2) * S))
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = AlphaDraw(img)
    ox, oy = pad, pad
    poly = [(x + ox, y + oy) for (x, y) in drop_poly(rng, w, h, edges, chamfer)]

    # flat offset shadow
    if shadow:
        sdx, sdy, salpha = shadow
        spoly = [(x + sdx, y + sdy) for (x, y) in poly]
        poly_fill(d, spoly, (30, 24, 20, salpha))

    # paper fill (two wobbly passes to give cut-paper thickness)
    poly_fill(d, poly, base)

    # mask for grain
    mask = Image.new("L", (W, H), 0)
    ImageDraw.Draw(mask).polygon([P(p) for p in poly], fill=255)
    if grain > 0:
        grain_on_paper(img, mask, rng, fibers=int(130 * w * h / (430 * 318) * grain) + 30,
                       specks=int(190 * w * h / (430 * 318) * grain) + 40)

    # slightly darker edge line + lighter inner fibre edge
    d.flush()
    d = AlphaDraw(img)
    poly_stroke(d, poly, (120, 94, 62, 96), 1.0, closed=True, jitter=0.35, rng=rng)

    # dog-ear fold
    if chamfer > 0:
        fold = [(w - chamfer + ox, 0 + oy), (w - chamfer + ox, chamfer + oy), (w + ox, chamfer + oy)]
        poly_fill(d, fold, (214, 194, 154, 255))
        poly_stroke(d, fold, (120, 94, 62, 140), 0.9)

    # faint creases
    for _ in range(folds):
        x = rng.uniform(w * 0.2, w * 0.8) + ox
        y0 = oy + rng.uniform(4, h * 0.3)
        y1 = oy + rng.uniform(h * 0.6, h - 4)
        col = (150, 122, 84, 46)
        for pts in wobbly_line(rng, (x, y0), (x + rng.uniform(-4, 4), y1), amp=0.8, step=8, color=col):
            d.line([P(p) for p in pts], fill=col, width=max(1, int(round(px(0.8)))))

    if tape_specs:
        d.flush()
        for (tx, ty, tw, th, ang) in tape_specs:
            paste_tape(img, rng, tx + ox, ty + oy, tw, th, ang)
    d.flush()
    # NOTE: pad 12 is baked into texture; Godot draws these at their base size + pad.
    save(img, name)


# ---------------------------------------------------------------------------
# 1. Paper slips (all padded by 12 design px; Godot knows PAD=12)
# ---------------------------------------------------------------------------

def build_slips():
    make_slip("paper_main.png", 430, 318, 11,
              {"top": "cut", "right": "rough", "bottom": "torn", "left": "cut"},
              chamfer=26, shadow=(6, 6, 46), folds=2)
    make_slip("paper_diff.png", 420, 140, 12,
              {"top": "cut", "right": "rough", "bottom": "torn", "left": "cut"},
              shadow=(5, 5, 42), folds=1)
    make_slip("paper_play.png", 286, 84, 13,
              {"top": "cut", "right": "torn", "bottom": "torn", "left": "rough"},
              chamfer=14, shadow=(5, 5.5, 52), folds=0)
    make_slip("paper_choice.png", 112, 48, 14,
              {"top": "rough", "right": "torn", "bottom": "rough", "left": "torn"},
              shadow=(2.5, 3, 38), folds=0, grain=0.7)
    make_slip("paper_feat_a.png", 200, 40, 15,
              {"top": "cut", "right": "torn", "bottom": "cut", "left": "torn"},
              shadow=(2.5, 3, 38), grain=0.7)
    make_slip("paper_feat_b.png", 200, 40, 16,
              {"top": "rough", "right": "cut", "bottom": "cut", "left": "torn"},
              shadow=(2.5, 3, 38), grain=0.7)
    make_slip("paper_feat_c.png", 200, 40, 17,
              {"top": "cut", "right": "torn", "bottom": "torn", "left": "cut"},
              shadow=(2.5, 3, 38), grain=0.7)
    make_slip("paper_tag.png", 150, 42, 18,
              {"top": "rough", "right": "torn", "bottom": "rough", "left": "torn"},
              shadow=(3, 3.5, 46), grain=0.7)
    make_slip("paper_hint.png", 320, 40, 19,
              {"top": "cut", "right": "torn", "bottom": "cut", "left": "torn"},
              shadow=(3, 3.5, 42), grain=0.7)
    make_slip("paper_hud_you.png", 256, 118, 21,
              {"top": "cut", "right": "torn", "bottom": "torn", "left": "cut"},
              shadow=(4, 4.5, 40), folds=1, grain=0.85,
              tape_specs=[(26, 2, 54, 20, -22)])
    make_slip("paper_hud_rival.png", 232, 108, 22,
              {"top": "cut", "right": "cut", "bottom": "torn", "left": "torn"},
              shadow=(4, 4.5, 40), folds=1, grain=0.85,
              tape_specs=[(206, 2, 54, 20, 20)])
    make_slip("paper_hud_order.png", 212, 172, 23,
              {"top": "cut", "right": "rough", "bottom": "torn", "left": "cut"},
              chamfer=18, shadow=(4, 4.5, 42), folds=1, grain=0.9,
              tape_specs=[(104, 1, 62, 20, 3)])
    make_slip("paper_hud_prompt.png", 476, 58, 24,
              {"top": "cut", "right": "torn", "bottom": "cut", "left": "torn"},
              shadow=(3.5, 4, 40), grain=0.8,
              tape_specs=[(238, 1, 66, 19, -2)])
    make_slip("paper_hud_toast.png", 540, 52, 25,
              {"top": "cut", "right": "torn", "bottom": "cut", "left": "torn"},
              shadow=(3.5, 4, 42), folds=1, grain=0.8)
    make_slip("paper_hud_controls.png", 276, 34, 26,
              {"top": "cut", "right": "torn", "bottom": "cut", "left": "torn"},
              shadow=(2.5, 3, 38), grain=0.7)
    make_slip("paper_hud_chip.png", 150, 38, 27,
              {"top": "rough", "right": "torn", "bottom": "rough", "left": "torn"},
              shadow=(2.5, 3, 40), grain=0.7)
    make_slip("paper_hud_map.png", 172, 152, 31,
              {"top": "cut", "right": "rough", "bottom": "torn", "left": "cut"},
              chamfer=14, shadow=(3.5, 4, 42), folds=1, grain=0.85)
    make_slip("paper_hud_pause.png", 86, 36, 30,
              {"top": "cut", "right": "torn", "bottom": "rough", "left": "torn"},
              shadow=(2.5, 3, 42), grain=0.7)
    make_slip("paper_clock_tag.png", 92, 38, 28,
              {"top": "cut", "right": "torn", "bottom": "cut", "left": "torn"},
              shadow=(3, 3.5, 44), grain=0.7)
    make_slip("paper_panel.png", 420, 340, 29,
              {"top": "cut", "right": "rough", "bottom": "torn", "left": "rough"},
              chamfer=22, shadow=(7, 8, 50), folds=2)
    make_slip("paper_settings.png", 420, 520, 33,
              {"top": "cut", "right": "rough", "bottom": "torn", "left": "rough"},
              chamfer=22, shadow=(7, 8, 50), folds=3)
    make_slip("paper_button.png", 176, 46, 32,
              {"top": "cut", "right": "torn", "bottom": "rough", "left": "torn"},
              shadow=(3, 3.5, 42), grain=0.8)
    make_slip("paper_receipt.png", 540, 500, 33,
              {"top": "cut", "right": "rough", "bottom": "torn", "left": "cut"},
              chamfer=18, shadow=(7, 8, 52), folds=1, grain=0.9)


# ---------------------------------------------------------------------------
# 2. Tape standalone (not strictly needed if baked, kept for other uses)
# ---------------------------------------------------------------------------

def build_tape():
    rng = random.Random(31)
    img = draw_tape_layer(rng, 76, 26)
    save(img, "tape.png")


# ---------------------------------------------------------------------------
# 3. Painted tin signboard (590 x 236 design)
# ---------------------------------------------------------------------------

def rough_poly(rng, pts, amp=1.4, step=14.0):
    """Subdivide a closed polygon and jitter along each segment."""
    out = []
    n = len(pts)
    for i in range(n):
        a, b = pts[i], pts[(i + 1) % n]
        L = dist(a, b)
        segs = max(1, int(L / step))
        dx, dy = (b[0] - a[0]) / L, (b[1] - a[1]) / L
        nx, ny = -dy, dx
        ph = rng.uniform(0, 6.28)
        for j in range(segs):
            t = j / segs
            off = math.sin(t * L * 0.05 + ph) * amp * 0.5 + rng.uniform(-amp * 0.35, amp * 0.35)
            out.append((a[0] + dx * L * t + nx * off, a[1] + dy * L * t + ny * off))
    return out


def blob(cx, cy, rx, ry, rng, points=14, rough=0.22):
    pts = []
    for i in range(points):
        a = i / points * math.tau
        rr = 1.0 + rng.uniform(-rough, rough)
        pts.append((cx + math.cos(a) * rx * rr, cy + math.sin(a) * ry * rr))
    return pts


def build_tin_sign():
    rng = random.Random(41)
    w, h = 590, 236
    pad = 16
    img = Image.new("RGBA", (int((w + pad * 2) * S), int((h + pad * 2) * S)), (0, 0, 0, 0))
    d = AlphaDraw(img)
    ox, oy = pad, pad
    # slightly bent tin: corners not perfectly square
    base_pts = [(ox + 4, oy + 6), (ox + w * 0.5, oy + 1), (ox + w - 4, oy + 7),
                (ox + w - 1, oy + h * 0.5), (ox + w - 5, oy + h - 5),
                (ox + w * 0.5, oy + h - 1), (ox + 5, oy + h - 6), (ox + 1, oy + h * 0.5)]
    tin = rough_poly(rng, base_pts, amp=1.7, step=16.0)
    # shadow
    poly_fill(d, [(x + 6.5, y + 7.5) for (x, y) in tin], (28, 23, 20, 50))
    # metal undercoat (visible where paint chips)
    poly_fill(d, tin, METAL)
    # painted face, inset a bit and chipped at edges
    face = rough_poly(rng, [(ox + 7, oy + 9), (ox + w - 8, oy + 10), (ox + w - 9, oy + h - 9), (ox + 8, oy + h - 8)], amp=1.5, step=14.0)
    poly_fill(d, face, (246, 238, 219, 255))
    # chipped patches near corners / edges showing metal
    for (cx, cy, rx, ry) in [(ox + 10, oy + 10, 14, 9), (ox + w - 12, oy + 12, 12, 8),
                             (ox + 12, oy + h - 14, 16, 7), (ox + w - 14, oy + h - 10, 14, 9),
                             (ox + w * 0.52, oy + 4, 22, 5), (ox + 4, oy + h * 0.55, 6, 14)]:
        chip = blob(cx, cy, rx, ry, rng, points=12, rough=0.35)
        poly_fill(d, chip, METAL)
        poly_fill(d, blob(cx + rng.uniform(-2, 2), cy + rng.uniform(-1, 1), rx * 0.55, ry * 0.5, rng, 10, 0.35), METAL_DARK)
    # dark ink outline of the tin
    poly_stroke(d, tin, INK, 3.2, closed=True, jitter=0.3, rng=rng)
    # hand-painted double border: thick blue, thin red
    for inset, width, col, passes in [(16, 5.2, BLUE, 2), (28, 2.2, RED, 2)]:
        border = rough_poly(rng, [(ox + inset, oy + inset + 1), (ox + w - inset - 1, oy + inset),
                                  (ox + w - inset, oy + h - inset - 1), (ox + inset + 1, oy + h - inset)], amp=1.0, step=10.0)
        for k in range(passes):
            poly_stroke(d, border, (col[0], col[1], col[2], 255 if k == 0 else 205), width if k == 0 else width * 0.55,
                        closed=True, jitter=0.5 + k * 0.4, rng=rng)
    # small painted corner diamonds (red) inside the blue border
    for (cx, cy) in [(ox + 44, oy + 43), (ox + w - 45, oy + 44), (ox + 45, oy + h - 44), (ox + w - 46, oy + h - 44)]:
        dpts = [(cx, cy - 8), (cx + 8, cy), (cx, cy + 8), (cx - 8, cy)]
        poly_fill(d, dpts, RED)
        poly_stroke(d, dpts, RED, 1.0)
    # dry-brush scratches & specks over the paint
    for _ in range(26):
        x = rng.uniform(ox + 30, ox + w - 30)
        y = rng.uniform(oy + 30, oy + h - 30)
        l = rng.uniform(6, 26)
        a = rng.uniform(-0.5, 0.5)
        col = (rng.randint(232, 248), rng.randint(222, 238), rng.randint(198, 216), rng.randint(70, 130))
        d.line([P((x, y)), P((x + math.cos(a) * l, y + math.sin(a) * l))], fill=col, width=max(1, int(px(0.9))))
    # painted starbursts / spice dashes either side of where the title sits
    for sx in (ox + 62, ox + w - 62):
        sy = oy + h * 0.5
        for k in range(6):
            a = k / 6 * math.tau + 0.3
            p0 = (sx + math.cos(a) * 6, sy + math.sin(a) * 6)
            p1 = (sx + math.cos(a) * 15, sy + math.sin(a) * 15)
            draw_stroke(d, wobbly_line(rng, p0, p1, amp=0.6, step=4, color=RED)[0], 2.6, RED)
    # rivets / nail heads in the four corners
    for (cx, cy) in [(ox + 19, oy + 20), (ox + w - 20, oy + 21), (ox + 20, oy + h - 20), (ox + w - 21, oy + h - 19)]:
        r = 4.6
        d.ellipse([px(cx - r), px(cy - r), px(cx + r), px(cy + r)], fill=CREAM_LIGHT, outline=INK, width=max(1, int(px(2.2))))
        d.ellipse([px(cx - r * 0.35), px(cy - r * 0.35), px(cx + r * 0.35), px(cy + r * 0.35)], fill=INK)
    d.flush()
    save(img, "tin_sign.png")


# ---------------------------------------------------------------------------
# 4. Wall plaster + wooden counter
# ---------------------------------------------------------------------------
def build_wall():
    rng = random.Random(51)
    # 1.5x resolution is plenty for a soft plaster wall
    scale = 1.5
    W, H = int(1152 * scale), int(648 * scale)
    img = Image.new("RGBA", (W, H), (241, 229, 204, 255))
    d = AlphaDraw(img)

    def Q(x, y):
        return (x * scale, y * scale)

    # large lime-wash mottles (flat patches, low alpha)
    tones = [(247, 238, 219), (233, 219, 190), (238, 224, 196), (244, 234, 212), (229, 214, 184)]
    for _ in range(46):
        cx, cy = rng.uniform(-40, 1192), rng.uniform(-40, 688)
        rx, ry = rng.uniform(60, 240), rng.uniform(40, 160)
        pts = blob(cx, cy, rx, ry, rng, points=18, rough=0.30)
        col = rng.choice(tones)
        a = rng.randint(46, 92)
        d.polygon([Q(x, y) for (x, y) in pts], fill=(col[0], col[1], col[2], a))
    # long faint brush sweeps
    for _ in range(38):
        x = rng.uniform(-60, 1152)
        y = rng.uniform(0, 648)
        l = rng.uniform(120, 420)
        ang = rng.uniform(-0.18, 0.18)
        p0 = (x, y)
        p1 = (x + math.cos(ang) * l, y + math.sin(ang) * l)
        pts = wobbly_line(rng, p0, p1, amp=1.6, step=22)[0]
        col = (rng.choice([(250, 243, 227), (228, 212, 181), (244, 234, 214)]) + (rng.randint(26, 54),))
        d.line([Q(*p) for p in pts], fill=col, width=int(rng.uniform(2, 7) * scale), joint="curve")
    # plaster specks
    for _ in range(1800):
        x, y = rng.uniform(0, 1152), rng.uniform(0, 648)
        r = rng.uniform(0.35, 1.2) * scale
        q = Q(x, y)
        col = (rng.randint(96, 150), rng.randint(74, 112), rng.randint(46, 78), rng.randint(10, 36))
        d.ellipse([q[0] - r, q[1] - r, q[0] + r, q[1] + r], fill=col)
    # a few hairline cracks
    for _ in range(7):
        x, y = rng.uniform(0, 1152), rng.uniform(0, 560)
        pts = [(x, y)]
        ang = rng.uniform(0, math.tau)
        for _i in range(rng.randint(5, 12)):
            ang += rng.uniform(-0.7, 0.7)
            l = rng.uniform(5, 16)
            x += math.cos(ang) * l
            y += math.sin(ang) * l
            pts.append((x, y))
        d.line([Q(*p) for p in pts], fill=(130, 104, 72, 70), width=max(1, int(scale * 0.8)), joint="curve")
    d.flush()
    save(img, "wall_plaster.png")


def build_wood():
    rng = random.Random(61)
    w, h = 1152, 206
    pad = 8
    img = Image.new("RGBA", (int((w + pad * 2) * S), int((h + pad * 2) * S)), (0, 0, 0, 0))
    d = AlphaDraw(img)
    ox, oy = pad, pad
    top_h = 72.0
    lip_h = 14.0
    # top silhouette with hand-cut wavy top edge
    edge = []
    n = 60
    for i in range(n + 1):
        t = i / n
        x = ox + t * w
        y = oy + 1.5 + math.sin(t * 23.0) * 1.2 + rng.uniform(-0.8, 0.8)
        edge.append((x, y))
    right = ox + w
    body = edge + [(right, oy + h), (ox, oy + h)]
    # shadow cast on the wall above? none (counter is on the floor of the scene). Fill:
    poly_fill(d, body, WOOD_MID)
    # top surface
    top = edge + [(right, oy + top_h + 1), (ox, oy + top_h - 1)]
    poly_fill(d, top, WOOD_TOP)
    # top surface planks: two long seams + grain
    for sy in (oy + 24, oy + 48):
        for pts in wobbly_line(rng, (ox, sy), (ox + w, sy + rng.uniform(-2, 2)), amp=1.2, step=26):
            draw_stroke(d, pts, 1.4, (110, 74, 44, 170))
    for _ in range(70):
        x = rng.uniform(ox, ox + w - 80)
        y = rng.uniform(oy + 6, oy + top_h - 6)
        l = rng.uniform(40, 220)
        pts = wobbly_line(rng, (x, y), (x + l, y + rng.uniform(-2.5, 2.5)), amp=1.3, step=16)[0]
        draw_stroke(d, pts, rng.uniform(0.8, 1.8), (rng.choice([(116, 78, 46), (204, 160, 110), (150, 106, 66)]) + (rng.randint(70, 130),)))
    # front lip
    lip = [(ox, oy + top_h - 1), (right, oy + top_h + 1), (right, oy + top_h + lip_h + 1), (ox, oy + top_h + lip_h - 1)]
    poly_fill(d, lip, WOOD_MID)
    # dark under-lip shadow
    sh = [(ox, oy + top_h + lip_h - 1), (right, oy + top_h + lip_h + 1), (right, oy + top_h + lip_h + 9), (ox, oy + top_h + lip_h + 8)]
    poly_fill(d, sh, (38, 25, 16, 180))
    # front face planks
    f0 = oy + top_h + lip_h
    poly_fill(d, [(ox, f0), (right, f0 + 1), (right, oy + h), (ox, oy + h)], WOOD_DARK)
    seams = [0, 168, 344, 512, 690, 862, 1024, 1152]
    for i, sx in enumerate(seams):
        if i == 0:
            continue
        x0 = ox + sx
        for pts in wobbly_line(rng, (x0, f0), (x0 + rng.uniform(-8, 8), oy + h), amp=1.4, step=20):
            draw_stroke(d, pts, 3.0, (40, 26, 16, 235))
        # highlight on the right side of the seam
        draw_stroke(d, wobbly_line(rng, (x0 + 3.5, f0 + 3), (x0 + 3.5 + rng.uniform(-6, 6), oy + h), amp=1.2, step=20)[0], 1.0, (126, 88, 56, 130))
        # nail heads near the lip
        ny = f0 + 15
        d.ellipse([px(x0 - 9 - 2.2), px(ny - 2.2), px(x0 - 9 + 2.2), px(ny + 2.2)], fill=(34, 24, 18, 255))
        d.ellipse([px(x0 + 9 - 2.2), px(ny - 2.2), px(x0 + 9 + 2.2), px(ny + 2.2)], fill=(34, 24, 18, 255))
    # front grain
    for _ in range(90):
        x = rng.uniform(ox + 4, ox + w - 120)
        y = rng.uniform(f0 + 8, oy + h - 6)
        l = rng.uniform(30, 170)
        pts = wobbly_line(rng, (x, y), (x + l, y + rng.uniform(-4, 4)), amp=1.8, step=16)[0]
        col = rng.choice([(64, 42, 26), (128, 90, 58), (46, 30, 18)])
        draw_stroke(d, pts, rng.uniform(0.8, 2.0), col + (rng.randint(60, 130),))
    # knots
    for _ in range(6):
        kx, ky = rng.uniform(ox + 40, ox + w - 40), rng.uniform(f0 + 22, oy + h - 24)
        for r in (4.2, 8.0, 12.0):
            ring = blob(kx, ky, r * 1.35, r * 0.8, rng, points=10, rough=0.14)
            poly_stroke(d, ring, (40, 26, 16, 150), 1.3, closed=True)
        d.ellipse([px(kx - 2.4), px(ky - 2.0), px(kx + 2.4), px(ky + 2.0)], fill=(40, 26, 16, 200))
    # thick ink outline: top edge and lip edge
    draw_stroke(d, edge, 2.8, INK)
    for pts in wobbly_line(rng, (ox, oy + top_h), (right, oy + top_h + 1), amp=1.2, step=24):
        draw_stroke(d, pts, 3.0, INK)
    for pts in wobbly_line(rng, (ox, oy + f0), (right, oy + f0 + 1), amp=1.2, step=24):
        draw_stroke(d, pts, 2.6, INK)
    d.flush()
    save(img, "wood_counter.png")


# ---------------------------------------------------------------------------
# 5. Icons: steamers, momo, clock face, arrow, stamps, cooldown? 
# ---------------------------------------------------------------------------
def build_steamer_icons():
    w, h = 40, 32
    # --- full (ink stamp silhouette with cut bands + red knob) ---
    img = Image.new("RGBA", (int(w * S), int(h * S)), (0, 0, 0, 0))
    d = AlphaDraw(img)
    # feet/base
    d.rounded_rectangle([px(6), px(26), px(34), px(30.5)], radius=px(2.0), fill=INK)
    # body trapezoid
    body = [(7.5, 9), (32.5, 9), (34.5, 27), (5.5, 27)]
    poly_fill(d, rough_poly(random.Random(3), body, amp=0.5, step=6.0), INK)
    # cream weave bands (cut-out look)
    for by in (14.5, 20.5):
        pts = wobbly_line(random.Random(int(by * 10)), (7, by), (33, by), amp=0.5, step=5)[0]
        draw_stroke(d, pts, 1.6, CREAM_LIGHT)
    # vertical weave stitches on bands
    for bx in (12, 17.5, 23, 28):
        d.line([px(bx), px(12.6), px(bx), px(16.4)], fill=CREAM_LIGHT, width=max(1, int(px(0.9))))
    # lid dome
    d.pieslice([px(3.5), px(1.0), px(36.5), px(17.5)], 180, 360, fill=INK)
    d.rounded_rectangle([px(5.2), px(8.4), px(34.8), px(11.2)], radius=px(1.2), fill=INK)
    # lid highlight / weave cut
    d.arc([px(8.5), px(3.4), px(31.5), px(13.5)], 200, 340, fill=CREAM_LIGHT, width=max(1, int(px(1.3))))
    # red knob
    d.ellipse([px(17.4), px(0.2), px(22.6), px(4.6)], fill=RED)
    d.flush()
    save(img, "steamer_full.png")

    # --- empty (outline only) ---
    img = Image.new("RGBA", (int(w * S), int(h * S)), (0, 0, 0, 0))
    d = AlphaDraw(img)
    rng = random.Random(4)
    col = (27, 23, 20, 150)
    body = [(8, 9), (32, 9), (34, 28), (6, 28)]
    poly_stroke(d, rough_poly(rng, body, amp=0.4, step=6.0), col, 1.7, closed=True)
    # weave bands
    for by in (15.0, 21.5):
        for pts in wobbly_line(rng, (7.5, by), (32.5, by), amp=0.5, step=5, color=col):
            draw_stroke(d, pts, 1.2, col)
    # lid arc
    lid = [(4, 9.5), (8, 4.8), (20, 2.6), (32, 4.8), (36, 9.5)]
    poly_stroke(d, lid, col, 1.7, closed=False)
    d.line([px(7), px(9.5), px(33), px(9.5)], fill=col, width=max(1, int(px(1.6))))
    # knob small ring
    d.arc([px(17.2), px(0.4), px(22.8), px(5.2)], 0, 360, fill=col, width=max(1, int(px(1.5))))
    d.line([px(16), px(28), px(16), px(30.5)], fill=col, width=max(1, int(px(1.4))))
    d.line([px(24), px(28), px(24), px(30.5)], fill=col, width=max(1, int(px(1.4))))
    d.flush()
    save(img, "steamer_empty.png")


def build_momo_icon():
    w, h = 34, 26
    img = Image.new("RGBA", (int(w * S), int(h * S)), (0, 0, 0, 0))
    d = AlphaDraw(img)
    rng = random.Random(6)
    # dumpling silhouette
    pts = [(3, 20), (4.5, 13), (9, 7), (15, 4), (20, 3.6), (25, 5.8), (29.5, 11), (31, 17.5), (29, 22), (24, 23.5), (10, 23.5), (4.5, 22.5)]
    poly_fill(d, rough_poly(rng, pts, amp=0.6, step=5), (248, 240, 220, 255))
    poly_stroke(d, pts, INK, 2.0, closed=True, jitter=0.25, rng=rng)
    # pleats
    for (a, b) in [((9, 8.5), (13.5, 15)), ((14, 5.2), (15.5, 14)), ((19, 4.4), (18, 13.5)), ((24, 6.3), (21, 14)), ((28, 10.2), (23.5, 15.5))]:
        draw_stroke(d, wobbly_line(rng, a, b, amp=0.4, step=4)[0], 1.3, INK)
    # base pinch
    draw_stroke(d, wobbly_line(rng, (7, 21.5), (28, 21.8), amp=0.5, step=6)[0], 1.6, INK)
    d.flush()
    save(img, "momo_icon.png")


def ellipse_pts(rng, cx, cy, rx, ry, n=56, wob=0.8):
    pts = []
    ph = rng.uniform(0, 6.28)
    for i in range(n + 1):
        a = i / n * math.tau
        k = 1.0 + (math.sin(a * 3 + ph) * wob + rng.uniform(-0.25, 0.25)) / max(rx, 1.0)
        pts.append((cx + math.cos(a) * rx * k, cy + math.sin(a) * ry * k))
    return pts


def ellipse_stroke(d, rng, cx, cy, rx, ry, width, color):
    pts = ellipse_pts(rng, cx, cy, rx, ry, 64, 0.5)
    d.line([P(p) for p in pts], fill=color, width=max(1, int(round(px(width)))), joint="curve")


def build_clock_face():
    # design 128 x 146 ; face centre (64, 80) radius 51
    w, h = 128, 146
    img = Image.new("RGBA", (int(w * S), int(h * S)), (0, 0, 0, 0))
    d = AlphaDraw(img)
    rng = random.Random(8)
    cx, cy, r = 64.0, 80.0, 50.0
    # flat shadow
    d.ellipse([px(cx - r + 4), px(cy - r + 5), px(cx + r + 4), px(cy + r + 5)], fill=(26, 22, 18, 46))
    d.ellipse([px(cx - 12 + 4), px(4 + 5), px(cx + 12 + 4), px(28 + 5)], fill=(26, 22, 18, 46))
    # feet
    for sx in (-25, 25):
        foot = [(cx + sx - 9, cy + r - 6), (cx + sx + 9, cy + r - 6), (cx + sx + 6, cy + r + 14), (cx + sx - 6, cy + r + 14)]
        poly_fill(d, rough_poly(rng, foot, amp=0.7, step=6), INK)
    # top ring handle
    d.ellipse([px(cx - 13), px(3), px(cx + 13), px(29)], fill=INK)
    d.ellipse([px(cx - 6.5), px(9.5), px(cx + 6.5), px(22.5)], fill=(0, 0, 0, 0))
    d.ellipse([px(cx - 10), px(19), px(cx + 10), px(35)], fill=INK)
    # outer ink rim + cream face
    d.ellipse([px(cx - r), px(cy - r), px(cx + r), px(cy + r)], fill=INK)
    d.ellipse([px(cx - r + 5), px(cy - r + 5), px(cx + r - 5), px(cy + r - 5)], fill=(250, 243, 227, 255))
    # thin hand-drawn double ring
    ellipse_stroke(d, rng, cx, cy, r - 11.5, r - 11.5, 1.3, (27, 23, 20, 95))
    # hour ticks
    for i in range(12):
        a = i / 12 * math.tau
        major = i % 3 == 0
        r0 = r - 8.5
        r1 = r - (17.5 if major else 14.5)
        p0 = (cx + math.sin(a) * r0, cy - math.cos(a) * r0)
        p1 = (cx + math.sin(a) * r1, cy - math.cos(a) * r1)
        col = RED if major else (27, 23, 20, 215)
        draw_stroke(d, wobbly_line(rng, p0, p1, amp=0.25, step=4)[0], 4.0 if major else 2.2, col)
    # center pin
    d.ellipse([px(cx - 2.6), px(cy - 2.6), px(cx + 2.6), px(cy + 2.6)], fill=INK)
    d.flush()
    save(img, "clock_face.png")


def draw_ellipse_stroke(d, rng, cx, cy, r, width, color):
    pts = []
    n = 48
    ph = rng.uniform(0, 6.28)
    for i in range(n + 1):
        a = i / n * math.tau
        rr = r + math.sin(a * 3 + ph) * 0.8 + rng.uniform(-0.25, 0.25)
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
    d.line([P(p) for p in pts], fill=color, width=max(1, int(round(px(width)))), joint="curve")


def build_arrow():
    # hand-drawn brush arrow pointing up; white stencil so Godot can tint it
    w, h = 64, 78
    img = Image.new("RGBA", (int(w * S), int(h * S)), (0, 0, 0, 0))
    d = AlphaDraw(img)
    rng = random.Random(10)
    col = (255, 255, 255, 255)
    # bold shaft, slightly narrowing toward the head
    shaft = [(23.5, 74.0), (27.0, 76.0), (37.0, 76.0), (40.0, 73.0), (37.5, 36.0), (26.0, 36.0)]
    poly_fill(d, rough_poly(rng, shaft, amp=0.8, step=7.0), col)
    # broad uneven head with barbs
    head = [(32.0, 4.0), (61.0, 41.0), (60.0, 43.5), (43.5, 38.5), (41.5, 36.5), (22.0, 36.5),
            (20.0, 38.5), (4.0, 43.5), (3.0, 41.0)]
    poly_fill(d, rough_poly(rng, head, amp=1.0, step=6.0), col)
    # dry-brush streaks cut into the paint (paper shows through)
    hole = Image.new("RGBA", img.size, (0, 0, 0, 0))
    hd = ImageDraw.Draw(hole)
    for (x, y0, y1) in [(28.5, 44, 70), (35.5, 48, 66), (31.0, 52, 60)]:
        hd.line([P((x, y0)), P((x + rng.uniform(-0.8, 0.8), y1))], fill=(255, 255, 255, 255), width=max(1, int(px(1.0))))
    from PIL import ImageChops
    aa = img.split()[3]
    ha = hole.split()[3]
    img.putalpha(ImageChops.subtract(aa, ha))
    d.flush()
    save(img, "arrow_hand.png")


def build_stamps():
    rng = random.Random(12)
    # ring stamp 124 x 124 design, white stencil
    w = h = 124
    img = Image.new("RGBA", (int(w * S), int(h * S)), (0, 0, 0, 0))
    d = AlphaDraw(img)
    col = (255, 255, 255, 255)
    draw_ellipse_stroke(d, rng, 62, 62, 54, 5.4, col)
    draw_ellipse_stroke(d, rng, 62, 62, 45.5, 2.2, col)
    # little stars between the rings top & bottom
    for ang in (-1.57, 1.57):
        for i in range(5):
            a = ang + (i - 2) * 0.11
            x, y = 62 + math.cos(a) * 49.8, 62 + math.sin(a) * 49.8
            d.ellipse([px(x - 1.4), px(y - 1.4), px(x + 1.4), px(y + 1.4)], fill=col)
    # chipped ink gaps: erase a few small arcs by drawing transparent wedges? use alpha holes
    hole = Image.new("RGBA", img.size, (0, 0, 0, 0))
    hd = ImageDraw.Draw(hole)
    for _ in range(12):
        a = rng.uniform(0, math.tau)
        r = rng.uniform(50, 58)
        x, y = 62 + math.cos(a) * r, 62 + math.sin(a) * r
        rr = rng.uniform(0.8, 2.6)
        hd.ellipse([px(x - rr), px(y - rr * 0.6), px(x + rr), px(y + rr * 0.6)], fill=(255, 255, 255, 255))
    a = img.split()[3]
    ha = hole.split()[3]
    from PIL import ImageChops
    img.putalpha(ImageChops.subtract(a, ha))
    d.flush()
    save(img, "stamp_ring.png")

    # check stamp 66 x 50 design, white stencil
    img = Image.new("RGBA", (int(66 * S), int(50 * S)), (0, 0, 0, 0))
    d = AlphaDraw(img)
    # thick check: two tapered brush polygons
    p1 = [(6, 25), (11, 19), (25, 34), (23, 39)]
    p2 = [(22, 37), (28, 31), (59, 5), (62, 11), (33, 45)]
    poly_fill(d, rough_poly(rng, p1, amp=0.7, step=5), col)
    poly_fill(d, rough_poly(rng, p2, amp=0.8, step=6), col)
    d.flush()
    save(img, "stamp_check.png")


# ---------------------------------------------------------------------------
# 6. Counter props: steamer stack + momo plate
# ---------------------------------------------------------------------------
def build_counter_art():
    rng = random.Random(71)
    # --- steamer stack 200 x 300 design (transparent) ---
    w, h = 200, 300
    img = Image.new("RGBA", (int(w * S), int(h * S)), (0, 0, 0, 0))
    d = AlphaDraw(img)
    cx = 100.0

    def Q(x, y):
        return (px(x), px(y))

    def tier(y_top, y_bot, half_top, half_bot, fill, band_seed, strap=True):
        r2 = random.Random(band_seed)
        left = [(cx - half_bot, y_bot - 8), (cx - half_bot + 3, y_bot), (cx - half_top + 2, y_top + 6), (cx - half_top, y_top + 14), (cx - half_top + 3, y_top)]
        right = [(cx + half_top - 2, y_top), (cx + half_top, y_top + 14), (cx + half_top - 2, y_top + 6), (cx + half_bot - 3, y_bot), (cx + half_bot, y_bot - 8)]
        body = left + right
        # shadow strip on lower body
        poly_fill(d, [(cx - half_bot + 2, y_bot - 12), (cx + half_bot - 2, y_bot - 12), (cx + half_bot - 4, y_bot - 2), (cx - half_bot + 4, y_bot - 2)], CREAM_DARK)
        poly_fill(d, rough_poly(r2, body, amp=1.1, step=14), fill)
        # weave bands
        for by in (y_top + 15, y_bot - 14):
            pts = wobbly_line(r2, (cx - half_top + 3, by), (cx + half_top - 3, by + r2.uniform(-1.5, 1.5)), amp=1.4, step=12)[0]
            draw_stroke(d, pts, 2.0, (176, 148, 104, 255))
            pts2 = wobbly_line(r2, (cx - half_top + 4, by + 3.5), (cx + half_top - 4, by + 3.5), amp=1.4, step=12)[0]
            draw_stroke(d, pts2, 1.0, (176, 148, 104, 170))
        # vertical weave ticks
        for k in range(-5, 6):
            bx = cx + k * (half_top * 0.17)
            for (ya, yb) in ((y_top + 6, y_top + 14), (y_bot - 14, y_bot - 4)):
                draw_stroke(d, wobbly_line(r2, (bx, ya), (bx + r2.uniform(-0.8, 0.8), yb), amp=0.4, step=4)[0], 1.1, (160, 132, 90, 190))
        # outline (double pass, slightly wobbly)
        poly_stroke(d, body, INK, 3.0, closed=True, jitter=0.35, rng=r2)
        poly_stroke(d, body, INK, 1.4, closed=True, jitter=1.1, rng=r2)
        # shadow hatch lines on the right side
        for k in range(4):
            yy = y_top + 22 + k * 10
            draw_stroke(d, [(cx + half_top - 14, yy), (cx + half_top - 4, yy + 3)], 1.0, (27, 23, 20, 100))

    # flat ink shadow on counter
    d.ellipse([px(cx - 92), px(286), px(cx + 96), px(299)], fill=(24, 20, 17, 80))
    # tray / base
    tray = [(cx - 86, 266), (cx + 86, 266), (cx + 80, 288), (cx - 80, 288)]
    poly_fill(d, rough_poly(random.Random(72), tray, amp=1.0, step=16), (156, 120, 78, 255))
    poly_stroke(d, tray, INK, 3.0, closed=True, jitter=0.4, rng=rng)
    draw_stroke(d, wobbly_line(rng, (cx - 76, 279), (cx + 76, 279), amp=1.2, step=14)[0], 1.8, (110, 84, 54, 220))
    # three bamboo tiers, slightly shrinking upward
    tier(200, 266, 80, 86, CREAM, 73)
    tier(136, 204, 83, 89, CREAM, 74)
    tier(74, 140, 86, 92, CREAM, 75)
    # lid on top
    rl = random.Random(76)
    lid = [(cx - 88, 74), (cx - 82, 58), (cx - 46, 42), (cx, 37), (cx + 46, 42), (cx + 82, 58), (cx + 88, 74)]
    poly_fill(d, lid, (240, 227, 200, 255))
    poly_fill(d, [(cx - 70, 70), (cx + 70, 70), (cx + 78, 62), (cx + 40, 48), (cx, 44), (cx - 40, 48), (cx - 78, 62)], (226, 209, 174, 255))
    poly_stroke(d, lid, INK, 3.0, closed=True, jitter=0.4, rng=rl)
    draw_stroke(d, wobbly_line(rl, (cx - 82, 68), (cx + 82, 68), amp=1.4, step=12)[0], 2.2, (158, 128, 86, 255))
    for k in range(-4, 5):
        bx = cx + k * 16
        draw_stroke(d, wobbly_line(rl, (bx, 62), (bx * 0.82 + cx * 0.18, 47), amp=0.5, step=5)[0], 1.1, (150, 122, 82, 180))
    # lid knob (ink + red wrap)
    d.ellipse([px(cx - 15), px(27), px(cx + 15), px(44)], fill=INK)
    d.ellipse([px(cx - 10), px(30.5), px(cx + 10), px(40.5)], fill=RED)
    draw_stroke(d, wobbly_line(rl, (cx - 6, 33), (cx + 5, 33), amp=0.4, step=4)[0], 1.6, (240, 220, 200, 200))
    # red cloth straps tied around the stack with a bow on the right
    sx = cx + 46
    strap_pts = [(sx - 5, 76), (sx - 3, 140), (sx - 4, 204), (sx - 2, 266), (sx + 8, 266), (sx + 6, 204), (sx + 7, 140), (sx + 5, 76)]
    poly_fill(d, rough_poly(rl, strap_pts, amp=1.0, step=18), RED)
    poly_stroke(d, strap_pts, INK, 2.2, closed=True, jitter=0.3, rng=rl)
    # bow
    for (ox, oy, flip) in [(-22, 8, -1), (-22, -8, 1)]:
        bx, by = sx + 2, 150
        loop = [(bx, by), (bx + 18, by + oy), (bx + 26 * 1.0, by + oy * 0.3), (bx + 20, by), (bx + 26, by - oy * 0.3), (bx + 12, by + oy * 0.6)]
        poly_fill(d, rough_poly(rl, loop, amp=0.9, step=6), RED)
        poly_stroke(d, loop, INK, 2.0, closed=True, jitter=0.3, rng=rl)
    # steam curls rising from the lid
    for (dx, top, s) in [(-34, 6, 1.0), (-4, -2, 1.15), (28, 8, 0.95)]:
        pts = []
        base = (cx + dx, 34)
        for t in range(0, 26):
            u = t / 25
            yy = lerp(base[1], top + 6, u)
            xx = base[0] + math.sin(u * 3.4 + s * 2.0) * 11 * s
            pts.append((xx, yy))
        draw_stroke(d, pts, 5.2, (250, 243, 226, 215))
        draw_stroke(d, pts, 2.2, (27, 23, 20, 170))
    # a small blue painted band emblem on the middle tier
    d.ellipse([px(cx - 16), px(160), px(cx + 16), px(188)], fill=BLUE)
    d.ellipse([px(cx - 12), px(163), px(cx + 12), px(184)], outline=(244, 234, 212, 255), width=max(1, int(px(1.8))))
    d.flush()
    save(img, "steamer_stack_art.png")

    # --- plate of momos 220 x 110 design ---
    rng = random.Random(81)
    w, h = 220, 112
    img = Image.new("RGBA", (int(w * S), int(h * S)), (0, 0, 0, 0))
    d = AlphaDraw(img)
    cx, cy = 104.0, 70.0
    # shadow
    d.ellipse([px(cx - 94 + 3), px(cy - 24 + 6), px(cx + 94 + 3), px(cy + 24 + 6)], fill=(24, 20, 17, 78))
    # blue enamel plate with cream rim
    d.ellipse([px(cx - 94), px(cy - 26), px(cx + 94), px(cy + 26)], fill=INK)
    d.ellipse([px(cx - 90), px(cy - 22), px(cx + 90), px(cy + 22)], fill=CREAM_LIGHT)
    d.ellipse([px(cx - 74), px(cy - 15), px(cx + 74), px(cy + 16)], fill=BLUE)
    d.ellipse([px(cx - 70), px(cy - 12), px(cx + 70), px(cy + 14)], fill=(38, 104, 146, 255))
    # rim enamel wear ticks
    for _ in range(16):
        a = rng.uniform(0, math.tau)
        if math.sin(a) > 0.25:
            continue
        x, y = cx + math.cos(a) * 88, cy + math.sin(a) * 24.5
        d.ellipse([px(x - 1.6), px(y - 0.8), px(x + 1.6), px(y + 0.8)], fill=(27, 23, 20, 150))
    ellipse_stroke(d, rng, cx, cy, 88, 24.5, 1.4, (27, 23, 20, 130))
    ellipse_stroke(d, rng, cx, cy + 0.5, 73, 15.0, 1.6, (236, 224, 200, 120))
    for _ in range(14):
        a = rng.uniform(0, math.tau)
        rr = rng.uniform(40, 90)
        x, y = cx + math.cos(a) * rr, cy + math.sin(a) * rr * 0.27
        d.ellipse([px(x - 1.2), px(y - 0.9), px(x + 1.2), px(y + 0.9)], fill=(244, 234, 212, 200))
    # four momos on the plate
    momo_positions = [(58, 58, -0.12, 0.92), (100, 52, 0.05, 1.06), (144, 60, 0.14, 0.95), (80, 68, 0.0, 0.86), (124, 70, 0.03, 0.82)]
    for idx, (mx, my, rot, sc) in enumerate(momo_positions):
        mr = random.Random(90 + idx)
        # momo body: pleated bun
        pts = []
        for i in range(15):
            a = i / 15 * math.tau
            rx = 24 * sc * (1.0 + (0.12 if math.sin(a) < 0 else -0.06))
            ry = 14 * sc
            x = mx + math.cos(a) * rx
            y = my + math.sin(a) * ry
            # pull the top into a little knot
            if math.sin(a) < -0.75:
                y -= 3.5 * sc
            pts.append((x, y))
        poly_fill(d, rough_poly(mr, pts, amp=0.7, step=6), (249, 242, 224, 255))
        poly_stroke(d, pts, INK, 2.2, closed=True, jitter=0.3, rng=mr)
        # pleats converging to the knot
        kx, ky = mx + 1.5, my - 8 * sc
        for k in range(7):
            ang = -2.7 + k * 0.42
            p0 = (kx, ky)
            p1 = (mx + math.cos(ang) * 20 * sc, my + math.sin(ang) * 10.5 * sc + 1.5)
            draw_stroke(d, wobbly_line(mr, p0, p1, amp=0.45, step=4)[0], 1.25, INK)
        # knot dot
        d.ellipse([px(kx - 2.0), px(ky - 1.8), px(kx + 2.0), px(ky + 1.8)], fill=INK)
        # shading hatching on lower right
        for k in range(3):
            draw_stroke(d, [(mx + 7 + k * 4 * sc, my + 4 + k * 1.6), (mx + 13 + k * 4 * sc, my + 7 + k * 1.2)], 1.1, (27, 23, 20, 120))
    # red chutney bowl at the right front of the plate
    bx, by = 176.0, 84.0
    d.ellipse([px(bx - 25), px(by - 13), px(bx + 25), px(by + 16)], fill=INK)
    d.ellipse([px(bx - 22), px(by - 11), px(bx + 22), px(by + 13)], fill=CREAM_LIGHT)
    d.ellipse([px(bx - 18), px(by - 8), px(bx + 18), px(by + 9)], fill=RED)
    d.ellipse([px(bx - 13), px(by - 5), px(bx + 13), px(by + 6)], fill=(168, 44, 28, 255))
    ellipse_stroke(d, rng, bx, by + 1, 21.5, 12.0, 1.2, (27, 23, 20, 150))
    # coriander specks
    for _ in range(7):
        x, y = bx + rng.uniform(-11, 11), by + rng.uniform(-4, 4)
        d.ellipse([px(x - 1.3), px(y - 0.9), px(x + 1.3), px(y + 0.9)], fill=(244, 234, 212, 230))
    d.flush()
    save(img, "plate_momos_art.png")


if __name__ == "__main__":
    build_slips()
    build_tape()
    build_tin_sign()
    build_wall()
    build_wood()
    build_steamer_icons()
    build_momo_icon()
    build_clock_face()
    build_arrow()
    build_stamps()
    build_counter_art()
    print("done")
