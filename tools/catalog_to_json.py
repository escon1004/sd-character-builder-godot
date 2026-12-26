"""Turns the Unity ModuleCatalog.asset into catalog.json and copies the textures and pictures it names.
python tools/catalog_to_json.py <Unity Assets/CharacterBuilder> <addon folder>
Unity is left-handed: x of every position is turned round here, so the game code needs no exceptions."""
import json, re, shutil, sys
from pathlib import Path
import yaml

src, out = Path(sys.argv[1]), Path(sys.argv[2])
SLOTS = "HairBase HairFront HairBack HairTail Eyes Mouth Blush EarSide EarTop Horn Wing EyeBrow Tail HairTie Inner Shoes HairSide HairExtra Upper Lower Hands Hat HandLeft HandRight Back Waist".split()
NOT_YET = ("Hat_10_Ballistic", "Hat_11_Ballistic")      # come down over the ears, which this version cannot cut off yet
LEAVE_OUT = ("Modern_21_", "Modern_22_", "Modern_23_", "Ears_13_Headset", "HairTie_02", *NOT_YET)          # not for release

files = {}
for m in src.rglob("*.meta"):
    g = re.search(r"^guid: (\w+)", m.read_text(encoding="utf-8", errors="ignore"), re.M)
    if g: files[g[1]] = m.with_suffix("")

text = (src / "ModuleCatalog.asset").read_text(encoding="utf-8")
cat = yaml.load(text[text.index("MonoBehaviour:"):], yaml.BaseLoader)["MonoBehaviour"]      # BaseLoader: long hex stays text

def asset(ref):
    g = ref.get("guid") if isinstance(ref, dict) else None
    if not g: return None
    if g not in files: raise SystemExit("no file for guid " + g)
    return files[g]
def num(x): return round(float(x), 6) + 0.0
def vec(v, flip=True): return [(-num(v["x"]) if flip else num(v["x"])) + 0.0, num(v["y"]), num(v["z"])] + ([num(v["w"])] if "w" in v else [])
def color(c): return [num(c[k]) for k in "rgba"]
def model(ref): f = asset(ref); return f.stem if f else ""
def copy(f, folder):
    if not f: return ""
    (out / folder).mkdir(parents=True, exist_ok=True)
    shutil.copyfile(f, out / folder / f.name)
    return folder + "/" + f.name
def texture(ref): return copy(asset(ref), "textures")
def thumb(ref): return copy(asset(ref), "thumbnails")

def module(m, slot):
    o = {"id": m["id"], "label": m["label"], "model": model(m["prefab"]), "thumbnail": thumb(m["thumbnail"])}
    if model(m["malePrefab"]): o["male_model"] = model(m["malePrefab"]); o["male_thumbnail"] = thumb(m["maleThumbnail"])
    if m["fits"]: o["fits"] = {f["hair"]: model(f["prefab"]) for f in m["fits"]}
    for k, n in (("maleOnly", "male_only"), ("femaleOnly", "female_only"), ("canTuck", "can_tuck"), ("fullBody", "full_body"), ("glows", "glows")):
        if m[k] == "1": o[n] = True
    for k, n in (("footPitch", "foot_pitch"), ("lift", "lift"), ("hideBelow", "hide_below"), ("hem", "hem"), ("tuckTop", "tuck_top"), ("grow", "grow")):
        if num(m[k]): o[n] = num(m[k])
    if m["hides"]: o["hides"] = [[num(z[k]) for k in ("sideMin", "sideMax", "bottom", "top")] for z in m["hides"]]
    if m["colorNames"]: o["color_names"] = {c["material"]: c["label"] for c in m["colorNames"]}
    if m["hideModules"]: o["hide_modules"] = [n for n in m["hideModules"] if not n.startswith(LEAVE_OUT)]
    if slot == "Hat":
        o["hair_above"] = vec(m["hairAbove"]); o["pivot"] = vec(m["pivot"])
        r = m["room"]
        if num(r["side"]): o["room"] = {k: vec(v) if k == "center" else num(v) for k, v in r.items()}
    if slot in SLOTS[22:]:
        t = m["gearTurn"]
        o["gear_move"] = vec(m["gearMove"]); o["gear_turn"] = [num(t["x"]), -num(t["y"]) + 0.0, -num(t["z"]) + 0.0]
        if m["motionsOf"]: o["motions_of"] = m["motionsOf"]
    if m["covers"].strip(): o["unity_covers"] = len(m["covers"].strip()) // 8      # only a check for the converter
    return o

def support(m):      # where the free hand goes on a gun
    t = m["supportTurn"]
    return {"support_move": vec(m["supportMove"]), "support_turn": [num(t["x"]), -num(t["y"]) + 0.0, -num(t["z"]) + 0.0]} if m["twoHands"] == "1" else {}

slots = []
for s in cat["slots"]:
    if int(s["id"]) >= len(SLOTS): print("unknown slot left out:", s["label"]); continue
    name = SLOTS[int(s["id"])]
    mods = [module(m, name) for m in s["modules"] if not m["id"].startswith(LEAVE_OUT)]
    if not mods: print("empty slot left out:", name); continue
    def start(index):      # the number of the same part after others were left out
        i = int(index)
        return -1 if i < 0 else next(k for k, m in enumerate(mods) if m["id"] == s["modules"][i]["id"])
    slots.append({"id": name, "label": s["label"], "optional": s["optional"] == "1", "default": start(s["defaultIndex"]), "male_default": start(s["maleDefaultIndex"]), "modules": mods})

result = {
    "body": model(cat["body"]),
    "slots": slots,
    "irises": [{"label": i["label"], "texture": texture(i["texture"]), "swatch": color(i["swatch"])} for i in cat["irises"]],
    "pupils": [{"id": p["id"], "label": p["label"], "textures": [texture(t) for t in p["textures"]]} for p in cat["pupils"]],
    "textures": {t["material"]: texture(t["texture"]) for t in cat["textures"]},
    "motions": [{"id": m["id"], "label": m["label"], "group": m["group"], "fight": m["fight"] == "1", "item": m["item"] or "", "other": m["other"] or "", "hand": SLOTS[int(m["hand"])], **support(m), "flap_time": num(m["flapTime"]), "flap_angle": num(m["flapAngle"])} for m in cat["motions"]],
}
# What convert_models.py found out stays, so that only new parts need converting.
if (out / "catalog.json").exists():
    before = json.loads((out / "catalog.json").read_text(encoding="utf-8"))
    old = {m["id"]: m for s in before["slots"] for m in s["modules"]}
    items = {m["id"] for s in slots if s["id"] in SLOTS[22:] for m in s["modules"]}
    result["item_parts"] = {k: v for k, v in before.get("item_parts", {}).items() if k in items}
    for s in slots:
        for m in s["modules"]:
            if m["id"] in old and "unity_covers" not in old[m["id"]]:
                m.pop("unity_covers", None)
                if "covers" in old[m["id"]]: m["covers"] = old[m["id"]]["covers"]
(out / "catalog.json").write_text(json.dumps(result, ensure_ascii=False, indent=1), encoding="utf-8")
print(result["body"], {s["id"]: len(s["modules"]) for s in slots}, sum(len(s["modules"]) for s in slots), result["textures"])
print("defaults", {s["id"]: s["modules"][s["default"]]["id"] if s["default"] >= 0 else None for s in slots})
