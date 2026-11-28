#!/usr/bin/env python3
"""Flat-colour dusk landscape. Solid fills only: no gradients, no transparency."""
import math
import random

W, H = 1920, 1080
HORIZON = 720
SUN_X, SUN_Y, SUN_R = 1230, 470, 175 * 0.95

random.seed(7)
out = []


def poly(points, fill):
    pts = " ".join(f"{x:.1f},{y:.1f}" for x, y in points)
    out.append(f'<polygon points="{pts}" fill="{fill}"/>')


def circle(x, y, r, fill):
    out.append(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{r:.1f}" fill="{fill}"/>')


def pill(x, y, w, h, fill):
    out.append(f'<rect x="{x:.1f}" y="{y:.1f}" width="{w:.1f}" height="{h:.1f}" '
               f'rx="{h / 2:.1f}" fill="{fill}"/>')


def ridge(anchors, rough, fill):
    """Mountain line through the anchors, jagged by midpoint displacement."""
    pts = anchors
    amp = rough
    for _ in range(5):
        nxt = []
        for (x1, y1), (x2, y2) in zip(pts, pts[1:]):
            nxt += [(x1, y1), ((x1 + x2) / 2, (y1 + y2) / 2 + random.uniform(-amp, amp))]
        nxt.append(pts[-1])
        pts, amp = nxt, amp * 0.55
    pts = [(x, min(y, HORIZON)) for x, y in pts]
    poly(pts + [(W, HORIZON), (0, HORIZON)], fill)


def pine(x, base, h, fill):
    w = h * 0.42
    tiers = 6
    left = []
    for i in range(1, tiers + 1):
        y = base - h + h * 0.92 * i / tiers
        half = w / 2 * (i / tiers) ** 0.8
        left += [(x - half, y), (x - half * 0.45, y - h * 0.035)]
    left = left[:-1]
    right = [(2 * x - px, py) for px, py in reversed(left)]
    poly([(x, base - h)] + left + [(x, base - h * 0.08)] + right, fill)
    out.append(f'<rect x="{x - h * 0.018:.1f}" y="{base - h * 0.12:.1f}" '
               f'width="{h * 0.036:.1f}" height="{h * 0.14:.1f}" fill="{fill}"/>')


out.append(f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">')

# Sky: stacked wavy bands, dark at the top, warm at the horizon
sky = ["#14163a", "#1f1d4a", "#332459", "#4e2a66", "#72316c",
       "#9a3b6b", "#c14c64", "#df665c", "#f08a5d"]
tops = [0, 120, 215, 300, 375, 445, 510, 575, 640]
out.append(f'<rect width="{W}" height="{H}" fill="{sky[0]}"/>')
for i, (top, col) in enumerate(zip(tops[1:], sky[1:])):
    pts = [(x, top + 14 * math.sin(x / 260 + i * 1.7) + 6 * math.sin(x / 97 + i))
           for x in range(0, W + 41, 40)]
    poly(pts + [(W, HORIZON), (0, HORIZON)], col)

# Stars
for _ in range(190):
    x, y = random.uniform(0, W), random.uniform(0, 330) ** 1.0
    if random.random() > y / 360:
        circle(x, y, random.choice([0.8, 1.0, 1.0, 1.4, 1.9]),
               random.choice(["#fdf3e1", "#cfc4ee", "#a99bd6"]))
for x, y, s in [(250, 130, 11), (690, 72, 8), (1640, 150, 13), (1030, 190, 7)]:
    k = s * 0.18
    poly([(x, y - s), (x + k, y - k), (x + s, y), (x + k, y + k),
          (x, y + s), (x - k, y + k), (x - s, y), (x - k, y - k)], "#fdf3e1")

# Sun with two solid halo rings
circle(SUN_X, SUN_Y, SUN_R + 70 * 0.95, "#c8506a")
circle(SUN_X, SUN_Y, SUN_R + 35 * 0.95, "#e9735f")
circle(SUN_X, SUN_Y, SUN_R, "#ffd08a")

# Birds
for x, y, s in [(800, 380, 17), (852, 355, 12), (885, 397, 10), (760, 338, 8)]:
    out.append(f'<path d="M{x - s},{y} Q{x - s / 2},{y - s * .6} {x},{y} '
               f'Q{x + s / 2},{y - s * .6} {x + s},{y}" fill="none" stroke="#2b1d45" '
               f'stroke-width="{s * .18:.1f}" stroke-linecap="round"/>')

# Mountains, far to near: sharp summits
ridge([(0, 610), (120, 575), (290, 465), (420, 580), (520, 640), (690, 545), (790, 600), (930, 665),
       (1120, 668), (1330, 630), (1480, 560), (1640, 450), (1760, 560), (1830, 540), (1920, 600)], 16, "#9c4570")
ridge([(0, 540), (110, 600), (230, 645), (390, 610), (500, 540), (640, 650), (780, 695), (900, 640),
       (1040, 690), (1270, 700), (1450, 655), (1560, 680), (1800, 590), (1920, 545)], 14, "#6d3266")
ridge([(0, 650), (180, 615), (320, 580), (470, 665), (640, 705), (960, 719), (1330, 716), (1500, 680),
       (1620, 625), (1710, 665), (1920, 640)], 10, "#432555")

# Lake
out.append(f'<rect y="{HORIZON}" width="{W}" height="{H - HORIZON}" fill="#2d1f4e"/>')
for y, h, c in [(HORIZON, 46, "#5a2d60"), (HORIZON + 46, 60, "#432758")]:
    out.append(f'<rect y="{y}" width="{W}" height="{h}" fill="{c}"/>')

# Sun reflection: broken horizontal strokes
y, i = HORIZON + 8, 0
while y < H - 40:
    t = (y - HORIZON) / (H - HORIZON)
    span = SUN_R * 1.9 * (1 - 0.8 * t) * random.uniform(0.75, 1.1)
    h = 4 + 5 * t
    col = "#ffd08a" if t < 0.3 else "#f08a5d" if t < 0.6 else "#c14c64"
    x = SUN_X - span / 2 + random.uniform(-18, 18)
    end = x + span
    while x < end - 12:
        seg = min(random.uniform(30, 150), end - x)
        pill(x, y, seg, h, col)
        x += seg + random.uniform(10, 34)
    y += h + 8 + 8 * t
    i += 1

# Scattered ripples
for _ in range(90):
    y = random.uniform(HORIZON + 12, H - 30)
    x, w = random.uniform(-40, W), random.uniform(25, 130)
    if x < SUN_X + 200 and x + w > SUN_X - 200:
        continue  # keep the sun's reflection clean
    pill(x, y, w, 3,
         random.choice(["#4e2a66", "#6d3266", "#5a2d60"]))

# Foreground shores
SHORE = "#0e0b22"
poly([(0, 830), (90, 845), (210, 905), (330, 935), (470, 1000), (650, 1030), (780, H), (0, H)], SHORE)
poly([(W, 800), (1840, 825), (1750, 890), (1640, 925), (1540, 990), (1390, 1035), (1280, H), (W, H)], SHORE)

# Pines
for x, base, h in [(30, 860, 330), (105, 872, 250), (170, 905, 185), (240, 925, 235),
                   (320, 945, 135), (395, 975, 105), (65, 960, 270), (470, 1010, 70),
                   (1895, 850, 360), (1815, 860, 245), (1745, 905, 290), (1665, 930, 165),
                   (1590, 965, 120), (1850, 970, 260), (1500, 1015, 75)]:
    pine(x, base, h, SHORE)

out.append("</svg>")
with open("wallpaper.svg", "w") as f:
    f.write("\n".join(out))
