"""Make transparent game sprites from the owner-provided mascot images, without redrawing them.

    python3 -I tools/make_cutouts.py

claude-clawd.png: crops the Claw'd crab out of the welcome screen (dropping the caption) and keys out the
ivory background. openai-dot.png, grokbot-mascot-ref.png, muse-jollybot-avatar.png: key out the background. Pixels are never moved or resampled.
Only background is made transparent, and anti-aliased edge pixels are un-mixed from the background color.
Only background connected to the image border is removed, so nothing inside a mascot is cut out.
"""
import sys
from collections import deque
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "assets" / "logos"
DST = ROOT / "assets" / "derived"


def border_flood(img, is_bg):
    w, h = img.size
    px = img.load()
    seen = bytearray(w * h)
    q = deque()
    for x in range(w):
        q.append((x, 0)); q.append((x, h - 1))
    for y in range(h):
        q.append((0, y)); q.append((w - 1, y))
    while q:
        x, y = q.popleft()
        if x < 0 or y < 0 or x >= w or y >= h or seen[y * w + x]:
            continue
        if not is_bg(px[x, y]):
            continue
        seen[y * w + x] = 1
        q.extend(((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))
    return seen


def cutout(img, bg, solid_dist, flood_dist):
    """Alpha from distance to the background color, but only near border-connected background."""
    img = img.convert("RGB")
    w, h = img.size
    px = img.load()
    dist = lambda p: max(abs(p[0] - bg[0]), abs(p[1] - bg[1]), abs(p[2] - bg[2]))
    flood = border_flood(img, lambda p: dist(p) <= flood_dist)
    # pixels within 2 px of the flooded background form the soft edge band
    band = bytearray(w * h)
    for y in range(h):
        for x in range(w):
            if flood[y * w + x]:
                for dy in (-2, -1, 0, 1, 2):
                    for dx in (-2, -1, 0, 1, 2):
                        xx, yy = x + dx, y + dy
                        if 0 <= xx < w and 0 <= yy < h:
                            band[yy * w + xx] = 1
    out = Image.new("RGBA", (w, h))
    op = out.load()
    for y in range(h):
        for x in range(w):
            p = px[x, y]
            i = y * w + x
            if flood[i]:
                op[x, y] = (p[0], p[1], p[2], 0)
            elif band[i]:
                a = min(1.0, dist(p) / solid_dist)
                if a <= 0.02:
                    op[x, y] = (p[0], p[1], p[2], 0)
                else:
                    # un-mix: p = a*c + (1-a)*bg  ->  c = (p - (1-a)*bg) / a
                    c = tuple(max(0, min(255, round((p[k] - (1 - a) * bg[k]) / a))) for k in range(3))
                    op[x, y] = (c[0], c[1], c[2], round(a * 255))
            else:
                op[x, y] = (p[0], p[1], p[2], 255)
    return out


def trim(img, margin=4):
    bbox = img.getchannel("A").point(lambda a: 255 if a > 8 else 0).getbbox()
    l, t, r, b = bbox
    return img.crop((max(0, l - margin), max(0, t - margin), min(img.width, r + margin), min(img.height, b + margin)))


def main() -> int:
    DST.mkdir(parents=True, exist_ok=True)
    clawd = Image.open(SRC / "claude-clawd.png").convert("RGB")
    bg = clawd.getpixel((2, 2))
    # the crab sits above the "Welcome, Claw'd" caption; keep only that region
    crab = clawd.crop((40, 190, 295, 380))
    c = trim(cutout(crab, bg, solid_dist=150, flood_dist=10))
    c.save(DST / "claude-clawd-cutout.png")
    print("claude-clawd-cutout.png", c.size)

    grok = Image.open(SRC / "grokbot-mascot-ref.png").convert("RGB")
    g = trim(cutout(grok, grok.getpixel((0, 0)), solid_dist=90, flood_dist=12), margin=2)
    g.save(DST / "grokbot-mascot-cutout.png")
    print("grokbot-mascot-cutout.png", g.size)

    jolly = Image.open(SRC / "muse-jollybot-avatar.png").convert("RGB")
    j = trim(cutout(jolly, jolly.getpixel((2, 2)), solid_dist=40, flood_dist=10), margin=2)
    j.save(DST / "muse-jollybot-cutout.png")
    print("muse-jollybot-cutout.png", j.size)

    dot = Image.open(SRC / "openai-dot.png").convert("RGB")
    d = trim(cutout(dot, (255, 255, 255), solid_dist=200, flood_dist=24))
    d.save(DST / "openai-dot-cutout.png")
    print("openai-dot-cutout.png", d.size)
    return 0


if __name__ == "__main__":
    sys.exit(main())
