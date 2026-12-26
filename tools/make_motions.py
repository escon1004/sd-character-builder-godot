"""Makes the motions from the sources of the Unity version, without Unity, and hands them to make_motions.gd.
python tools/make_motions.py <Unity Assets/CharacterBuilder> <addon folder> <folder for temporary files> [start of the names]
godot --headless --path . --script tools/make_motions.gd -- <folder for temporary files>
Poses, reach of the limbs and moving parts are counted by the same code in both versions (needs the .NET SDK).
Unity is left-handed: x is turned round on the way in here and on the way out in make_motions.gd."""
import json, shutil, struct, subprocess, sys
from pathlib import Path
import numpy as np

unity, addon, work = map(Path, sys.argv[1:4])
code = work / "code"; shutil.rmtree(code, ignore_errors=True); code.mkdir(parents=True)
for f in (Path(__file__).parent / "motions").iterdir():
    if f.suffix in (".cs", ".csproj"): shutil.copy(f, code)
for n in ("MotionLife", "MotionWork", "MotionFights"): shutil.copy(unity / "Editor" / (n + ".cs"), code)
shutil.copy(unity / "Scripts" / "GearPose.cs", code)
# Poses and reach stay; what writes Unity's own clips goes.
s = (unity / "Editor" / "MotionMaker.cs").read_text(encoding="utf-8-sig")
def cut(a, b, end=""):
    global s
    i = s.index(a); j = s.index(b, i) if b else len(s); s = s[:i] + end + s[j:]
cut("/// <summary>Curves for the moved parts, once for each hand.", "const int RollStep", "}\n        ")
cut("/// <summary>A curve through all values", "", "}\n}\n")
(code / "MotionMaker.cs").write_text(s, encoding="utf-8")

def glb(name):
    b = (addon / "models" / (name + ".glb")).read_bytes(); n = struct.unpack("<I", b[12:16])[0]
    return json.loads(b[20:20 + n]), b[28 + n:]
j, blob = glb("Body_Smooth")
def read(i):
    a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; k = {"SCALAR": 1, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]]
    return np.frombuffer(blob, {5121: "u1", 5123: "<u2", 5126: "<f4"}[a["componentType"]], a["count"] * k, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, k)
up = {c: i for i, x in enumerate(j["nodes"]) for c in x.get("children", [])}
names = [x["name"] for x in j["nodes"]]
order = []
def walk(i):
    order.append(i)
    for c in j["nodes"][i].get("children", []): walk(c)
walk(names.index("Hips"))
def place(i):
    t, q = j["nodes"][i].get("translation", [0, 0, 0]), j["nodes"][i].get("rotation", [0, 0, 0, 1])
    return [-t[0], t[1], t[2], q[0], -q[1], -q[2], q[3]]
torso = j["nodes"][names.index("RoundBody")]; a = j["meshes"][torso["mesh"]]["primitives"][0]["attributes"]; skin = j["skins"][torso["skin"]]["joints"]
to = {n: k for k, n in enumerate(order)}
cat = json.loads((addon / "catalog.json").read_text(encoding="utf-8")); items = {}
for slot in cat["slots"]:
    if slot["id"] not in ("HandLeft", "HandRight"): continue
    for m in slot["modules"]:
        (mx, my, mz), (x, y, z) = m["gear_move"], m["gear_turn"]
        parts = {n: [-p[0], p[1], p[2], p[3], -p[4], -p[5], p[6]] for n, p in cat["item_parts"].get(m["id"], {}).items()}
        items[slot["id"] + "/" + m["id"]] = {"move": [-mx, my, mz], "turn": [x, -y, -z], "parts": parts}
data = {"bones": [{"name": names[i], "parent": to.get(up.get(i), -1), "rest": place(i)} for i in order],
    "points": (read(a["POSITION"]) * [-1, 1, 1]).ravel().tolist(), "weights": read(a["WEIGHTS_0"]).ravel().tolist(),
    "joints": [to[skin[k]] for k in read(a["JOINTS_0"]).ravel()], "items": items}
(work / "rig.json").write_text(json.dumps(data), encoding="utf-8")
subprocess.run(["dotnet", "run", "-c", "Release", "--project", str(code), "--", str(work / "rig.json"), str(work / "motions.json"), *sys.argv[4:5]], check=True)

made = json.loads((work / "motions.json").read_text(encoding="utf-8"))

# What the free hand does was worked out twice, here and in Unity: a good test that both count the same.
def turned(x, y, z):
    x, y, z = np.radians([x, y, z]) / 2; a = lambda i, h: np.insert(np.eye(3)[i] * np.sin(h), 3, np.cos(h))
    def mul(p, q): return np.append(p[3] * q[:3] + q[3] * p[:3] + np.cross(p[:3], q[:3]), p[3] * q[3] - p[:3] @ q[:3])
    return mul(mul(a(1, y), a(0, x)), a(2, z))
bad = 0; by_id = {m["id"]: m for m in made}
for m in cat["motions"]:
    n = by_id.get(m["id"])
    if not n: continue
    ok = (n["label"], n["group"], n["fight"], n["item"], n["other"], n["hand"], n["steady"]) == (m["label"], m["group"], m["fight"], m["item"], m["other"], m["hand"], "support_move" in m)
    if ok and n["steady"]:
        a, b, c = m["support_turn"]
        ok = np.allclose([-m["support_move"][0], *m["support_move"][1:]], n["support"][:3], atol=1e-3) and abs(turned(a, -b, -c) @ n["support"][3:]) > 0.9999
    if not ok: bad += 1; print("NOT AS IN THE CATALOG:", m["id"], {k: n[k] for k in ("group", "item", "other", "hand", "steady")})
print("motions", len(made), "of", len(cat["motions"]), "differences", bad)

# ---- only the points a straight way between them needs
def between(v, a, b, turns):
    k = np.linspace(0, 1, b - a + 1)[:, None]
    if not turns: return v[a] * (1 - k) + v[b] * k
    d = v[a] @ v[b]; end = v[b] if d >= 0 else -v[b]; d = abs(d)      # the game takes the shorter way
    if d > 0.9999: r = v[a] * (1 - k) + end * k
    else: h = np.arccos(d); r = (np.sin((1 - k) * h) * v[a] + np.sin(k * h) * end) / np.sin(h)
    return r / np.linalg.norm(r, axis=1, keepdims=True)
def points(v, error, turns=False):
    if turns:
        for i in range(1, len(v)):
            if v[i] @ v[i - 1] < 0: v[i] = -v[i]
    def off(x, y): return 2 * np.degrees(np.arccos(np.minimum(np.abs((x * y).sum(1)), 1))) if turns else np.abs(x - y).max(1)
    if off(v, np.repeat(v[:1], len(v), 0)).max() < error * 0.5: return [0]
    used, todo = {0, len(v) - 1}, [(0, len(v) - 1)]
    while todo:
        a, b = todo.pop()
        if b - a < 2: continue
        d = off(v[a:b + 1], between(v, a, b, turns)); i = a + int(d.argmax())
        if d.max() > error: used.add(i); todo += [(a, i), (i, b)]
    return sorted(used)
def track(v, length, error, turns=False):
    v = v * ([1, -1, -1, 1] if turns else [-1, 1, 1] if error < 0.005 else [1, 1, 1]); used = points(v, error, turns); n = len(v) - 1
    return [[round(length * f / n, 5) for f in used], [[round(float(x), 6) + 0.0 for x in v[f]] for f in used]]
out = []
for m in made:
    f = np.array(m["frames"]).reshape(len(m["frames"]), -1, 7); bones, parts = {}, {}
    for i, b in enumerate(data["bones"]):
        if np.abs(f[:, i] - np.array(b["rest"])).max() < 1e-5: continue
        bones[b["name"]] = track(f[:, i, 3:], m["length"], 0.25, True)
        if b["name"] == "Hips": hips = track(f[:, i, :3], m["length"], 0.0004)
    for who, moved in m["moved"].items():
        for name, v in moved.items():
            v = np.array(v); a = [track(v[:, :3], m["length"], 0.0004), track(v[:, 3:7], m["length"], 0.25, True), track(v[:, 7:], m["length"], 0.01)]
            rest = np.array(items["HandRight/" + m[who]]["parts"][name])
            if all(len(x[0]) == 1 for x in a) and np.allclose(v[0], [*rest, 1, 1, 1], atol=1e-4): continue      # never moves
            parts.setdefault(who, {})[name] = a
    out.append({"id": m["id"], "length": m["length"], "loop": m["loop"], "hips": hips, "bones": bones, "parts": parts})
(work / "tracks.json").write_text(json.dumps(out), encoding="utf-8")
print("points", sum(len(t[0]) for m in out for t in m["bones"].values()), "with moving parts:", [m["id"] for m in out if m["parts"]])
