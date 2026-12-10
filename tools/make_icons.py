"""Génère les icônes du jeu à partir du rendu de la voiture (store/car_render.png)."""
import math, os
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
car = Image.open(os.path.join(ROOT, "store/car_render.png")).convert("RGBA")
car = car.crop(car.getbbox())

def background(size):
    s = size
    img = Image.new("RGBA", (s, s))
    px = img.load()
    c1 = (255, 138, 30); c2 = (196, 36, 18)
    for y in range(s):
        for x in range(s):
            t = (x * 0.35 + y * 0.65) / s
            px[x, y] = tuple(int(c1[i] + (c2[i] - c1[i]) * t) for i in range(3)) + (255,)
    d = ImageDraw.Draw(img)
    # Route sinueuse
    pts = []
    for i in range(0, 101):
        t = i / 100
        x = s * (-0.1 + 1.2 * t)
        y = s * (0.78 - 0.45 * t + 0.10 * math.sin(t * math.pi * 2.2))
        pts.append((x, y))
    d.line(pts, fill=(120, 60, 25, 255), width=int(s * 0.30))
    d.line(pts, fill=(232, 196, 140, 255), width=int(s * 0.25))
    # Traces de pneus
    off = s * 0.045
    for k in (-1, 1):
        d.line([(x, y + k * off) for x, y in pts], fill=(205, 165, 110, 255), width=max(2, int(s * 0.02)))
    return img

def compose(size, car_scale=0.86, with_bg=True, dust=True):
    s = size
    img = background(s) if with_bg else Image.new("RGBA", (s, s), (0, 0, 0, 0))
    if dust:
        layer = Image.new("RGBA", (s, s), (0, 0, 0, 0))
        dd = ImageDraw.Draw(layer)
        for i, (cx, cy, r) in enumerate([(0.18, 0.62, 0.16), (0.08, 0.55, 0.12), (0.27, 0.70, 0.10)]):
            dd.ellipse([s * (cx - r), s * (cy - r), s * (cx + r), s * (cy + r)], fill=(255, 245, 230, 150))
        layer = layer.filter(ImageFilter.GaussianBlur(s * 0.02))
        img = Image.alpha_composite(img, layer)
    cw = int(s * car_scale)
    ch = int(car.height * cw / car.width)
    c = car.resize((cw, ch), Image.LANCZOS)
    # Ombre
    shadow = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    cx = (s - cw) // 2 + int(s * 0.03)
    cy = int(s * 0.5 - ch * 0.42)
    sd.ellipse([cx + cw * 0.05, cy + ch * 0.78, cx + cw * 0.95, cy + ch * 1.02], fill=(0, 0, 0, 110))
    shadow = shadow.filter(ImageFilter.GaussianBlur(s * 0.02))
    img = Image.alpha_composite(img, shadow)
    img.alpha_composite(c, (cx, cy))
    return img

out = os.path.join(ROOT, "assets")
os.makedirs(out, exist_ok=True)
big = compose(1024)
big.convert("RGB").resize((512, 512), Image.LANCZOS).save(os.path.join(ROOT, "store/icone_512.png"))
big.resize((192, 192), Image.LANCZOS).save(os.path.join(out, "icon_192.png"))
big.resize((256, 256), Image.LANCZOS).save(os.path.join(ROOT, "icon.png"))
# Icône adaptative Android : fond + premier plan (zone sûre = 66 % au centre)
background(432).save(os.path.join(out, "icon_background_432.png"))
fg = compose(432, car_scale=0.62, with_bg=False, dust=False)
fg.save(os.path.join(out, "icon_foreground_432.png"))
print("icônes générées")
