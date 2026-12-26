// Runs the motions of the Unity version and writes how every bone and every moving part of an item is turned.
using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.Json;
using UnityEngine;

namespace SDCharacterBuilder.EditorTools
{
    static partial class MotionMaker
    {
        const float Smooth = 40;      // samples in a second for the body

        static float[] Numbers(JsonElement e) => e.EnumerateArray().Select(x => x.GetSingle()).ToArray();
        static Vector3 V(float[] f, int i = 0) => new Vector3(f[i], f[i + 1], f[i + 2]);
        static Quaternion R(float[] f, int i = 3) => new Quaternion(f[i], f[i + 1], f[i + 2], f[i + 3]);
        static float[] List(Vector3 p, Quaternion q) => new[] { p.x, p.y, p.z, q.x, q.y, q.z, q.w };

        static void Main(string[] args)
        {
            var data = JsonDocument.Parse(File.ReadAllText(args[0])).RootElement; var only = args.Length > 2 ? args[2] : "";
            var items = new Dictionary<string, ModuleCatalog.Module>();
            foreach (var x in data.GetProperty("items").EnumerateObject())
            {
                var m = new ModuleCatalog.Module { id = x.Name.Split('/')[1], gearMove = V(Numbers(x.Value.GetProperty("move"))), gearTurn = V(Numbers(x.Value.GetProperty("turn"))), prefab = new GameObject(x.Name.Split('/')[1]) };
                foreach (var p in x.Value.GetProperty("parts").EnumerateObject()) { var g = new GameObject(p.Name); g.Add(new Renderer()); var at = Numbers(p.Value); g.transform.SetParent(m.prefab.transform, false); g.transform.localPosition = V(at); g.transform.localRotation = R(at); }
                items[x.Name] = m;
            }
            var all = InOrder().Where(x => x.m.name.StartsWith(only)).ToList(); var made = new object[all.Count];
            System.Threading.Tasks.Parallel.For(0, all.Count, new System.Threading.Tasks.ParallelOptions { MaxDegreeOfParallelism = 4 }, i => made[i] = One(all[i].m, all[i].fight, all[i].group, data, items));
            File.WriteAllText(args[1], JsonSerializer.Serialize(made));
            Console.WriteLine("Motions made: " + made.Length);
        }

        static object One(Motion m, bool fight, string group, JsonElement data, Dictionary<string, ModuleCatalog.Module> items)
        {
            var body = new GameObject("Body"); var list = new List<Transform>();
            foreach (var b in data.GetProperty("bones").EnumerateArray())
            {
                int up = b.GetProperty("parent").GetInt32(); var g = new GameObject(b.GetProperty("name").GetString()); g.transform.SetParent(up < 0 ? body.transform : list[up], false);
                var at = Numbers(b.GetProperty("rest")); g.transform.localPosition = V(at); g.transform.localRotation = R(at); list.Add(g.transform);
            }
            var points = Numbers(data.GetProperty("points")); var joints = data.GetProperty("joints").EnumerateArray().Select(x => x.GetInt32()).ToArray(); var weights = Numbers(data.GetProperty("weights")); int count = points.Length / 3;
            var skin = new SkinnedMeshRenderer { joints = joints, weights = weights, bones = list.ToArray(), binds = list.Select(b => b.worldToLocalMatrix).ToArray(), sharedMesh = new Mesh { vertices = Enumerable.Range(0, count).Select(i => V(points, i * 3)).ToArray(),
                boneWeights = Enumerable.Range(0, count).Select(i => new BoneWeight { boneIndex0 = joints[i * 4 + Enumerable.Range(0, 4).OrderByDescending(j => weights[i * 4 + j]).First()] }).ToArray() } };
            var holder = new GameObject("RoundBody"); holder.Add(skin); holder.transform.SetParent(body.transform, false);

            var rig = new Rig(body); var bones = list.ToDictionary(t => t.name); var places = GearPose.Places(body.transform, bones, Hang);
            SlotId hand = m.left ? SlotId.HandLeft : SlotId.HandRight, free = m.left ? SlotId.HandRight : SlotId.HandLeft;
            Quaternion TurnOf(SlotId slot) => Quaternion.Euler(items[slot + "/" + (slot == hand && m.item != "" ? m.item : slot == free && m.other != "" ? m.other : slot == SlotId.HandLeft ? "Gear_02_Shield" : "Gear_01_Sword")].gearTurn);
            Quaternion GraspAt(float roll) => Rig.Beside(TurnOf(hand), m.left ? 1 : -1, roll);

            // The rolls of the hands are looked for on the frames of the Unity version.
            int n = Mathf.Max(6, Mathf.RoundToInt(m.length * Rate)); var frames = new Body[n + 1]; for (int f = 0; f <= n; f++) frames[f] = m.at(m.loop && f == n ? 0 : (float)f / n);
            RollMain(rig, frames, m, TurnOf); var rolls = Rolls(rig, frames, m, TurnOf);
            var start = frames[0]; bool steady = start.two || start.aims;
            foreach (var b in frames) steady &= b.let == 0 && (b.support - start.support).magnitude < 0.001f; foreach (var r in rolls) steady &= r == rolls[0];

            int fine = Mathf.Max(6, Mathf.RoundToInt(m.length * Smooth)); var turns = new float[fine + 1][]; float off = 0, bent = 0; rig.Deepest = rig.Left = 0;
            for (int f = 0; f <= fine; f++)
            {
                float u = (float)f / fine, x = u * n; int a = Mathf.Min((int)x, n - 1); float k = x - a; var p = m.at(m.loop && f == fine ? 0 : u);
                float Swing(float s, float t) => s + Mathf.DeltaAngle(s, t) * k;
                p.armR.roll = Mathf.Lerp(frames[a].armR.roll, frames[a + 1].armR.roll, k); p.armL.roll = Mathf.Lerp(frames[a].armL.roll, frames[a + 1].armL.roll, k);
                p.armR.swing = Swing(frames[a].armR.swing, frames[a + 1].armR.swing); p.armL.swing = Swing(frames[a].armL.swing, frames[a + 1].armL.swing);
                rig.Grasp = GraspAt(rolls[a] + (rolls[a + 1] - rolls[a]) * k); rig.Take(p, TurnOf);
                if (p.let == 0 && (start.two || start.aims)) off = Mathf.Max(off, rig.Off); if (m.item != "") bent = Mathf.Max(bent, rig.Strain(m.left ? "Left_" : "Right_"));
                turns[f] = list.SelectMany(b => List(b.localPosition, b.localRotation)).ToArray();
            }

            // Moving parts of the item go along with the body as the clip will show it.
            var moved = new Dictionary<string, object>();
            if (m.item != "")
            {
                Prop item = new Prop(items[hand + "/" + m.item], hand, places[hand]), other = m.other == "" ? null : new Prop(items[free + "/" + m.other], free, places[free]); int steps = Mathf.RoundToInt(m.length * Fine);
                for (int f = 0; f <= steps; f++)
                {
                    float u = (float)f / steps, x = u * fine; int a = Mathf.Min((int)x, fine - 1); for (int b = 0; b < list.Count; b++) { list[b].localPosition = Vector3.Lerp(V(turns[a], b * 7), V(turns[a + 1], b * 7), x - a); list[b].localRotation = Quaternion.Slerp(R(turns[a], b * 7 + 3), R(turns[a + 1], b * 7 + 3), x - a); }
                    item.Record(m.at(m.loop && f == steps ? 0 : u), other);
                }
                object Track(List<(Vector3 p, Quaternion r, Vector3 s)> l) => l.Select(x => List(x.p, x.r).Concat(new[] { x.s.x, x.s.y, x.s.z }).ToArray()).ToArray();
                moved["item"] = item.moved.ToDictionary(x => x.Key, x => Track(x.Value)); moved["other"] = other == null ? new Dictionary<string, object>() : other.moved.ToDictionary(x => x.Key, x => Track(x.Value));
            }
            if (off > 0.008f) Debug.Log("Hand off the item: " + m.name + " " + (off * 100).ToString("F1") + " cm"); if (bent > 2) Debug.Log("Hand bent: " + m.name + " " + bent.ToString("F1")); if (rig.Left > 0.001f) Debug.Log("Hand in head: " + m.name + " " + (rig.Left * 100).ToString("F1"));
            var lie = steady ? Given(start.supportTurn) ? start.supportTurn : GraspAt(rolls[0]) : Quaternion.identity; var move = steady ? start.support : Vector3.zero;
            return new { id = m.name, m.label, m.length, m.loop, fight, group, m.item, m.other, hand = hand.ToString(), steady, support = List(move, lie), flap = new[] { m.flap.x, m.flap.y }, frames = turns, moved };
        }
    }
}
