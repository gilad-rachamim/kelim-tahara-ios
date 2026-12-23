"""אייקון: טיפת פנינה ואדוות מים על ירוק-מרווה. שימוש: python tools/icon.py"""
from pathlib import Path
from PIL import Image, ImageDraw
S = 4
W = 1024 * S
im = Image.new("RGB", (W, W))
d = ImageDraw.Draw(im)
for y in range(W):
    t = y / W
    d.line([(0, y), (W, y)], fill=tuple(int(a + (b - a) * t) for a, b in zip((122, 158, 132), (58, 94, 76))))
pearl = (250, 247, 240)
def ell(cx, cy, rx, ry, **kw):
    d.ellipse([(cx - rx) * S, (cy - ry) * S, (cx + rx) * S, (cy + ry) * S], **kw)
for rx, width, col in ((430, 26, (176, 204, 184)), (300, 34, (214, 230, 216)), (170, 42, pearl)):
    ell(512, 700, rx, rx * 0.36, outline=col, width=width * S)
d.polygon([(512 * S, 130 * S), (642 * S, 388 * S), (382 * S, 388 * S)], fill=pearl)
ell(512, 455, 149, 149, fill=pearl)
ell(462, 440, 30, 46, fill=(214, 230, 216))
im.resize((1024, 1024), Image.LANCZOS).save(Path(__file__).resolve().parent.parent / "Assets.xcassets/AppIcon.appiconset/icon.png")
