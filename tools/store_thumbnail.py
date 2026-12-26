"""Store thumbnail 1920x1080 from the pictures of store_characters.gd.
python tools/store_thumbnail.py <NotoSansKR-Bold.ttf>"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
STORE = ROOT / "store"
FONT = sys.argv[1]
W, H = 1920, 1080
FEET, GROUND = 1040, 930
# name, middle x, scale; the first ones are drawn behind
CAST = (("elf", 372, .53), ("hoodie", 1692, .55), ("knight", 712, .55), ("android", 1363, .55), ("school", 1035, .55))


def sticker(name, scale):
    p = Image.open(STORE / f"{name}.png").convert("RGBA")
    box = p.getbbox()
    assert box[0] > 0 and box[1] > 0 and box[2] < p.width and box[3] < p.height, f"{name} is cut off"
    middle = p.width / 2 * scale
    p = p.resize((round(p.width * scale), round(p.height * scale)), Image.LANCZOS)
    edge = p.getchannel("A").point(lambda a: 255 if a > 100 else 0).filter(ImageFilter.MaxFilter(13)).filter(ImageFilter.GaussianBlur(1))
    out = Image.new("RGBA", p.size, "white")
    out.putalpha(edge)
    out.alpha_composite(p)
    return out, middle, out.getbbox()[3]


def text(draw, y, words, size):
    font = ImageFont.truetype(FONT, size)
    draw.text((W / 2, y), words, font=font, fill="white", anchor="mm")


picture = Image.new("RGBA", (W, H), "#2e5bff")
draw = ImageDraw.Draw(picture)
draw.rectangle((0, GROUND, W, H), fill="#ffce3d")
draw.rectangle((0, GROUND - 3, W, GROUND + 3), fill="#141428")
text(draw, 140, "SD Character Builder", 172)
text(draw, 290, "Make chibi characters in Godot", 64)
for name, x, scale in CAST:
    p, middle, feet = sticker(name, scale)
    picture.alpha_composite(p.crop((max(0, round(middle - x)), 0, p.width, p.height)), (max(0, round(x - middle)), FEET - feet))
picture.convert("RGB").save(STORE / "thumbnail_1920x1080.webp", quality=95, method=6)
picture.convert("RGB").save(STORE / "thumbnail_1920x1080.png")
picture.convert("RGB").resize((320, 180), Image.LANCZOS).save(STORE / "_small.png")
