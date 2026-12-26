"""Turns the FBX parts into GLB files for Godot, one Blender run for all.
blender -b --factory-startup -P tools/convert_models.py -- <Unity Modules folder> <addon folder> [starts of the names to convert ...]
Every part ends up skinned to the shared skeleton with its points in the modelled pose (T-pose, metres),
also the ones that hung on the head bone. Eyes are split into eyes, eyes for males and eyebrows; tied hair into hair and tie.
The skin gets its point numbers in UV2 (x), so "covers" in catalog.json survives the import."""
import bpy, bmesh, json, sys
import numpy as np
from pathlib import Path
from mathutils import Matrix, Vector

args = sys.argv[sys.argv.index("--") + 1:]
src, addon = map(Path, args[:2])
only = tuple(args[2:])
out = addon / "models"; out.mkdir(exist_ok=True)
cat = json.loads((addon / "catalog.json").read_text(encoding="utf-8"))
LASH, BROW_HEIGHT, REACH, MARGIN = "EyeBrowAndlash", 0.79, 0.025, 0.003
report = {}
places = {}      # where each mesh of the file has its origin, in Godot's directions
AXES = Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, -1, 0, 0), (0, 0, 0, 1)))

def load(name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.wm.fbx_import(filepath=str(src / (name + ".fbx")))
    rig = next((o for o in bpy.data.objects if o.type == "ARMATURE"), None)
    if rig is None:      # things to hold: one bone at the point that is held
        rig = bpy.data.objects.new("Item", bpy.data.armatures.new("Item"))
        bpy.context.collection.objects.link(rig); bpy.context.view_layer.objects.active = rig
        bpy.ops.object.mode_set(mode="EDIT"); b = rig.data.edit_bones.new("Held"); b.tail = (0, 0.05, 0); bpy.ops.object.mode_set(mode="OBJECT")
        for o in bpy.data.objects:
            if o.type == "MESH": o.vertex_groups.new(name="Held").add(range(len(o.data.vertices)), 1.0, "REPLACE")
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    bpy.context.view_layer.update()
    places.clear()
    for o in meshes:
        p, q = (AXES @ o.matrix_world).to_translation(), (AXES @ o.matrix_world).to_quaternion()
        places[o.name] = [round(x, 6) + 0.0 for x in (*p, q.x, q.y, q.z, q.w)]
    for o in meshes:
        world = o.matrix_world.copy()
        bone = o.parent_bone if o.parent_type == "BONE" else None
        before = normals(o) @ np.array(world.to_3x3().normalized()).T
        o.parent = None
        o.data.transform(world, shape_keys=True)
        o.matrix_world.identity()
        o.data.update()
        if np.abs(normals(o) - before).max() > 0.02:
            o.data.normals_split_custom_set([Vector(n) for n in before])
            print("normals set again:", name, o.name, np.abs(normals(o) - before).max())
        if bone:
            o.vertex_groups.new(name=bone).add(range(len(o.data.vertices)), 1.0, "REPLACE")
        for m in list(o.modifiers): o.modifiers.remove(m)
        o.modifiers.new("Skin", "ARMATURE").object = rig
    rig.parent = None
    assert np.allclose(np.array(rig.matrix_world), np.eye(4), atol=1e-5), name
    for o in meshes: o.parent = rig
    for o in [o for o in bpy.data.objects if o.type == "EMPTY"]: bpy.data.objects.remove(o)
    return rig, meshes

def normals(o):
    n = np.empty(len(o.data.loops) * 3, np.float32); o.data.corner_normals.foreach_get("vector", n); return n.reshape(-1, 3).astype(float)
def points(o):
    v = np.empty(len(o.data.vertices) * 3, np.float32); o.data.vertices.foreach_get("co", v); return v.reshape(-1, 3).astype(float)
def triangles(o):
    o.data.calc_loop_triangles(); return np.array([t.vertices[:] for t in o.data.loop_triangles])

def save(name, rig, meshes):
    for o in bpy.data.objects: o.select_set(o == rig or o in meshes)
    bpy.ops.export_scene.gltf(filepath=str(out / (name + ".glb")), export_format="GLB", use_selection=True, export_yup=True,
        export_animations=False, export_skins=True, export_influence_nb=4, export_all_influences=False, export_def_bones=False,
        export_morph=True, export_morph_normal=True, export_tangents=False, export_image_format="NONE", export_materials="EXPORT")
    report[name] = sum(len(triangles(o)) for o in meshes)

def subset(o, name, keep):
    """Copy with only the marked faces; corner normals stay as they were."""
    c = o.copy(); c.data = o.data.copy(); c.name = c.data.name = name
    bpy.context.collection.objects.link(c)
    n = normals(o); kept = np.concatenate([n[p.loop_start:p.loop_start + p.loop_total] for p in o.data.polygons if keep[p.index]])
    b = bmesh.new(); b.from_mesh(c.data); b.faces.ensure_lookup_table()
    bmesh.ops.delete(b, geom=[f for f in b.faces if not keep[f.index]], context="FACES")
    b.to_mesh(c.data); b.free(); c.data.update()
    if len(c.data.loops) == len(kept) and np.abs(normals(c) - kept).max() > 0.02: c.data.normals_split_custom_set([Vector(x) for x in kept])
    return c

def split_eyes(name):
    rig, (o,) = load(name)
    group = list(range(len(o.data.vertices))); at = {}
    def root(i):
        while group[i] != i: group[i] = group[group[i]]; i = group[i]
        return i
    for i, v in enumerate(o.data.vertices): group[i] = at.setdefault(tuple(round(x, 6) for x in v.co), i)
    for p in o.data.polygons:
        for a in p.vertices: group[root(a)] = root(p.vertices[0])
    p3 = points(o); roots = np.array([root(i) for i in range(len(p3))])
    lash = {i for i, m in enumerate(o.data.materials) if m.name.startswith(LASH)}
    brow, point = {}, {}
    for r in set(roots):
        q = p3[roots == r]; size = np.ptp(q, axis=0)      # Blender: z is up
        brow[r] = q[:, 2].mean() > BROW_HEIGHT
        point[r] = not brow[r] and size[0] < 0.04 and size[2] < size[0] * 1.6
    face = [(p.material_index in lash, roots[p.vertices[0]]) for p in o.data.polygons]
    is_brow = [l and brow[r] for l, r in face]; is_point = [l and point[r] for l, r in face]
    if not any(is_brow) or not any(is_point): print("WARNING no eyebrow or lash point:", name)
    male, brows = name + "_Male", "Brows" + name[name.index("_"):]
    parts = [subset(o, name + "_", [not b for b in is_brow]), subset(o, male, [not (b or q) for b, q in zip(is_brow, is_point)]), subset(o, brows, is_brow)]
    for m in range(len(parts[2].data.materials)):
        if m in lash: parts[2].data.materials[m] = parts[2].data.materials[m].copy(); parts[2].data.materials[m].name = "EyeBrow"
    for part, n in zip(parts, (name, male, brows)): save(n, rig, [part])

def split_tie(name):
    rig, (o,) = load(name)
    tie = [o.data.materials[p.material_index].name.startswith("HairTie") for p in o.data.polygons]
    if not any(tie): save(name, rig, [o]); return
    a, b = subset(o, name + "_", [not t for t in tie]), subset(o, "HairTie_01_" + name, tie)
    save(name, rig, [a]); save("HairTie_01_" + name, rig, [b])

# ---- skin under clothes, the same rules as SkinCover.cs
def cover_find(skin, normal, skin_tris, cloth, tris):
    edges = {}
    key = {}; ids = [key.setdefault(tuple(np.round(p * 1e5).astype(int)), i) for i, p in enumerate(cloth)]
    for t in tris:
        for a, b in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0])):
            e = tuple(sorted((ids[a], ids[b]))); edges[e] = edges.get(e, 0) + 1
    border = np.array([e for e, n in edges.items() if n == 1], int).reshape(-1, 2); start = cloth[border[:, 0]]; along = cloth[border[:, 1]] - start
    def to_edge(p):
        k = np.clip(((p - start) * along).sum(1) / (along ** 2).sum(1), 0, 1)
        return np.sqrt(((p - start - along * k[:, None]) ** 2).sum(1)).min() if len(start) else np.inf
    a, e1, e2 = cloth[tris[:, 0]], cloth[tris[:, 1]] - cloth[tris[:, 0]], cloth[tris[:, 2]] - cloth[tris[:, 0]]
    def under(p, d):
        h = np.cross(d, e2); det = (e1 * h).sum(1); ok = np.abs(det) > 1e-12; det = np.where(ok, det, 1)
        s = p - d * 0.001 - a; q = np.cross(s, e1)
        u, v, t = (s * h).sum(1) / det, (q @ d) / det, (e2 * q).sum(1) / det
        return (ok & (u >= -.001) & (v >= -.001) & (u + v <= 1.001) & (t >= 0) & (t <= REACH)).any()
    found = {i for i, (p, d) in enumerate(zip(skin, normal)) if under(p, d) and to_edge(p) > MARGIN}
    # A triangle can lie across a bay of the edge although its three corners are under the cloth: one of them stays, or there would be a hole.
    for f in skin_tris:
        if not found.issuperset(f.tolist()): continue
        for x, y in ((x / 8, y / 8) for x in range(9) for y in range(9 - x)):
            w = np.array([x, y, 1 - x - y]); d = w @ normal[f]
            if not under(w @ skin[f], d / np.linalg.norm(d)): found.discard(int(min(f, key=lambda k: to_edge(skin[k])))); break
    return sorted(found)

def cover_below(skin, tris, height):
    return sorted({int(i) for t in tris if skin[t, 2].min() < height for i in t})

rig, meshes = load(cat["body"])
torso = next(o for o in meshes if o.name == "RoundBody")
skin, skin_tris = points(torso), triangles(torso)
vn = np.empty(len(skin) * 3, np.float32); torso.data.vertex_normals.foreach_get("vector", vn); skin_n = vn.reshape(-1, 3).astype(float)
for o in meshes:
    while len(o.data.uv_layers) < 1: o.data.uv_layers.new(name="UVMap")
uv = torso.data.uv_layers.new(name="PointNumber")
for l in torso.data.loops: uv.data[l.index].uv = (l.vertex_index, 0)
if not only: save(cat["body"], rig, meshes)
bones = {b.name: np.array(b.matrix_local) for b in rig.data.bones}

names = {cat["body"]}
for slot in cat["slots"]:
    for m in slot["modules"]:
        name = m["id"]
        if slot["id"] in ("EyeBrow", "HairTie"): continue
        if name in names or only and not name.startswith(only): continue
        names.add(name)
        if slot["id"] == "Eyes": split_eyes(name); continue
        if slot["id"] == "HairTail": split_tie(name); continue
        rig, meshes = load(name)
        if "Held" in rig.data.bones:      # parts of an item that motions can move, like a magazine or a bowstring
            moving = {n: p for n, p in places.items() if n != name or n == "Gear_16_Arrow"}
            cat.setdefault("item_parts", {}).pop(name, None)
            if moving: cat["item_parts"][name] = moving
        for b in rig.data.bones:
            if b.name != "Held" and b.name in bones and np.abs(np.array(b.matrix_local) - bones[b.name]).max() > 2e-3: print("WARNING other rest pose:", name, b.name)
        if slot["id"] == "Inner": m["covers"] = cover_find(skin, skin_n, skin_tris, points(meshes[0]), triangles(meshes[0]))
        if slot["id"] == "Shoes" and m.get("hide_below"): m["covers"] = cover_below(skin, skin_tris, m["hide_below"])
        if len(meshes) != 1 and "Held" not in rig.data.bones: print("meshes:", name, [o.name for o in meshes])
        save(name, rig, meshes)
for slot in cat["slots"]:
    for m in slot["modules"]:
        if m.pop("unity_covers", None) is not None or m.get("covers"): print("covers", m["id"], len(m.get("covers", [])))
wanted = {n for s in cat["slots"] for m in s["modules"] for n in [m["model"], m.get("male_model", ""), *m.get("fits", {}).values()] if n}
print("missing models:", sorted(wanted - set(report) - {f.stem for f in out.glob("*.glb")}))
(addon / "catalog.json").write_text(json.dumps(cat, ensure_ascii=False, indent=1), encoding="utf-8")
print("DONE", len(report), "models")
