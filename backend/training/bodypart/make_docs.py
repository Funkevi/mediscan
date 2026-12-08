"""Synthetic greyscale documents/screens as 'not an X-ray' examples."""
import random, sys, os
from PIL import Image, ImageDraw, ImageFont
out = sys.argv[1]; os.makedirs(out, exist_ok=True); rng = random.Random(0)
words = "haemoglobin glucose cholesterol report patient result range normal units date method test serum plasma total count ratio".split()
for i in range(120):
    w, h = rng.choice([(800, 1100), (1100, 800), (900, 900), (1200, 700)])
    bg = rng.randint(200, 255) if i % 4 else rng.randint(0, 50)
    im = Image.new("L", (w, h), bg); d = ImageDraw.Draw(im)
    fg = 255 - bg if abs(255 - 2 * bg) > 60 else 0
    f = ImageFont.load_default(size=rng.randint(14, 30))
    y = rng.randint(10, 60)
    while y < h - 30:
        x = rng.randint(10, 60); line = " ".join(rng.choice(words) for _ in range(rng.randint(2, 8)))
        if rng.random() < .5: line += f"   {rng.uniform(0, 300):.1f}   {rng.randint(1, 50)} - {rng.randint(60, 400)}"
        d.text((x, y), line, fill=fg, font=f); y += rng.randint(22, 48)
        if rng.random() < .1: d.line((0, y, w, y), fill=fg, width=2); y += 10
    im.save(os.path.join(out, f"doc_{i:03d}.png"))
print("ok")
