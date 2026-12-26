"""Puts the check pictures side by side: python tools/sheets.py [Unity screenshot of the app]"""
import sys
from PIL import Image
crop = lambda i: i.crop((340, 40, 940, 720))
def row(name, pics):
    o = Image.new("RGB", (600 * len(pics), 680))
    for i, x in enumerate(pics): o.paste(x, (i * 600, 0))
    o.save(f"shots/{name}.png")
for k in "abc": row("sheet_" + k, [crop(Image.open(f"shots/{k}_{v}.png").convert("RGB")) for v in ("front", "side", "back")])
if len(sys.argv) > 1:
    u = Image.open(sys.argv[1]).convert("RGB"); s = u.width / 2576
    # Same height of the figure as in Godot, soles on the same line.
    k = 600 / (1250 - 160) * 0.99; u = u.crop((int(230 * s), int(130 * s), int(1330 * s), int(1290 * s))); u = u.resize((int(1100 * k), int(1160 * k)), Image.LANCZOS)
    o = Image.new("RGB", (600, 680), u.getpixel((3, 3))); o.paste(u, ((600 - u.width) // 2, 14)); row("unity_and_godot", [o, crop(Image.open("shots/c_front.png").convert("RGB"))])
