// The few parts of the UnityEngine the motion sources use, so that they run without Unity and count exactly the same way.
using System;
using System.Collections.Generic;
using System.Linq;

namespace UnityEditor { }

namespace UnityEngine
{
    public static class Mathf
    {
        public const float PI = MathF.PI, Deg2Rad = PI / 180, Rad2Deg = 180 / PI;
        public static float Sin(float x) => MathF.Sin(x); public static float Cos(float x) => MathF.Cos(x); public static float Atan2(float y, float x) => MathF.Atan2(y, x);
        public static float Sqrt(float x) => MathF.Sqrt(x); public static float Pow(float a, float b) => MathF.Pow(a, b);
        public static float Abs(float x) => MathF.Abs(x); public static int Abs(int x) => Math.Abs(x);
        public static float Min(float a, float b) => a < b ? a : b; public static int Min(int a, int b) => a < b ? a : b;
        public static float Max(float a, float b) => a > b ? a : b; public static int Max(int a, int b) => a > b ? a : b;
        public static float Min(params float[] a) => a.Min(); public static float Max(params float[] a) => a.Max();
        public static float Clamp(float x, float a, float b) => x < a ? a : x > b ? b : x; public static int Clamp(int x, int a, int b) => x < a ? a : x > b ? b : x;
        public static float Clamp01(float x) => Clamp(x, 0, 1);
        public static float Lerp(float a, float b, float k) => a + (b - a) * Clamp01(k);
        public static float InverseLerp(float a, float b, float x) => a != b ? Clamp01((x - a) / (b - a)) : 0;
        public static float Floor(float x) => MathF.Floor(x);
        public static float Repeat(float x, float n) => Clamp(x - Floor(x / n) * n, 0, n);
        public static float DeltaAngle(float a, float b) { float d = Repeat(b - a, 360); return d > 180 ? d - 360 : d; }
        public static float SmoothStep(float a, float b, float k) { k = Clamp01(k); k = -2 * k * k * k + 3 * k * k; return b * k + a * (1 - k); }
        public static int RoundToInt(float x) => (int)Math.Round((double)x);
        public static float Sign(float x) => x >= 0 ? 1 : -1;
    }

    public struct Vector2
    {
        public float x, y; public Vector2(float x, float y) { this.x = x; this.y = y; }
        public float magnitude => MathF.Sqrt(x * x + y * y);
    }

    public struct Vector3
    {
        public float x, y, z; public Vector3(float x, float y, float z) { this.x = x; this.y = y; this.z = z; }
        public Vector3(float x, float y) : this(x, y, 0) { }
        public float this[int i] => i == 0 ? x : i == 1 ? y : z;
        public static Vector3 zero => new Vector3(0, 0, 0); public static Vector3 one => new Vector3(1, 1, 1);
        public static Vector3 up => new Vector3(0, 1, 0); public static Vector3 down => new Vector3(0, -1, 0); public static Vector3 right => new Vector3(1, 0, 0);
        public static Vector3 left => new Vector3(-1, 0, 0); public static Vector3 forward => new Vector3(0, 0, 1); public static Vector3 back => new Vector3(0, 0, -1);
        public float sqrMagnitude => x * x + y * y + z * z; public float magnitude => MathF.Sqrt(sqrMagnitude);
        public Vector3 normalized { get { float m = magnitude; return m > 1e-5f ? this / m : zero; } }
        public void Normalize() => this = normalized;
        public static Vector3 operator +(Vector3 a, Vector3 b) => new Vector3(a.x + b.x, a.y + b.y, a.z + b.z);
        public static Vector3 operator -(Vector3 a, Vector3 b) => new Vector3(a.x - b.x, a.y - b.y, a.z - b.z);
        public static Vector3 operator -(Vector3 a) => new Vector3(-a.x, -a.y, -a.z);
        public static Vector3 operator *(Vector3 a, float k) => new Vector3(a.x * k, a.y * k, a.z * k);
        public static Vector3 operator *(float k, Vector3 a) => a * k;
        public static Vector3 operator /(Vector3 a, float k) => new Vector3(a.x / k, a.y / k, a.z / k);
        public static bool operator ==(Vector3 a, Vector3 b) => (a - b).sqrMagnitude < 1e-10f;
        public static bool operator !=(Vector3 a, Vector3 b) => !(a == b);
        public override bool Equals(object o) => o is Vector3 v && v.x == x && v.y == y && v.z == z; public override int GetHashCode() => HashCode.Combine(x, y, z);
        public static float Dot(Vector3 a, Vector3 b) => a.x * b.x + a.y * b.y + a.z * b.z;
        public static Vector3 Cross(Vector3 a, Vector3 b) => new Vector3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x);
        public static Vector3 Scale(Vector3 a, Vector3 b) => new Vector3(a.x * b.x, a.y * b.y, a.z * b.z);
        public static Vector3 Lerp(Vector3 a, Vector3 b, float k) => a + (b - a) * Mathf.Clamp01(k);
        public static float Angle(Vector3 a, Vector3 b) { float d = MathF.Sqrt(a.sqrMagnitude * b.sqrMagnitude); return d < 1e-15f ? 0 : MathF.Acos(Mathf.Clamp(Dot(a, b) / d, -1, 1)) * Mathf.Rad2Deg; }
        public static Vector3 ProjectOnPlane(Vector3 v, Vector3 n) { float s = n.sqrMagnitude; return s < 1e-12f ? v : v - n * (Dot(v, n) / s); }
        static Vector3 Across(Vector3 a) => Cross(a, MathF.Abs(a.y) < 0.9f * a.magnitude ? up : right).normalized;
        public static Vector3 Slerp(Vector3 a, Vector3 b, float k)
        {
            k = Mathf.Clamp01(k); float m = a.magnitude, n = b.magnitude; if (m < 1e-5f || n < 1e-5f) return Lerp(a, b, k);
            float angle = Angle(a, b); var axis = Cross(a, b); if (axis.sqrMagnitude < 1e-12f * m * m * n * n) { if (angle < 90) return Lerp(a, b, k); axis = Across(a); }
            return Quaternion.AngleAxis(angle * k, axis) * (a / m) * Mathf.Lerp(m, n, k);
        }
        public static Vector3 RotateTowards(Vector3 a, Vector3 b, float most, float grow)
        {
            float angle = Angle(a, b) * Mathf.Deg2Rad, m = a.magnitude; if (angle < 1e-6f || most <= 0) return a; var axis = Cross(a, b); if (axis.sqrMagnitude < 1e-14f) axis = Across(a);
            return Quaternion.AngleAxis(Mathf.Min(most, angle) * Mathf.Rad2Deg, axis) * a.normalized * m;
        }
    }

    public struct Vector4 { public float x, y, z, w; public static implicit operator Vector3(Vector4 v) => new Vector3(v.x, v.y, v.z); }

    public struct Quaternion
    {
        public float x, y, z, w; public Quaternion(float x, float y, float z, float w) { this.x = x; this.y = y; this.z = z; this.w = w; }
        public static Quaternion identity => new Quaternion(0, 0, 0, 1);
        public Quaternion normalized { get { float m = MathF.Sqrt(Dot(this, this)); return m < 1e-12f ? identity : new Quaternion(x / m, y / m, z / m, w / m); } }
        public static float Dot(Quaternion a, Quaternion b) => a.x * b.x + a.y * b.y + a.z * b.z + a.w * b.w;
        public static Quaternion Inverse(Quaternion q) => new Quaternion(-q.x, -q.y, -q.z, q.w);
        public static Quaternion operator *(Quaternion a, Quaternion b) => new Quaternion(a.w * b.x + a.x * b.w + a.y * b.z - a.z * b.y, a.w * b.y + a.y * b.w + a.z * b.x - a.x * b.z, a.w * b.z + a.z * b.w + a.x * b.y - a.y * b.x, a.w * b.w - a.x * b.x - a.y * b.y - a.z * b.z);
        public static Vector3 operator *(Quaternion q, Vector3 v) { var u = new Vector3(q.x, q.y, q.z); var t = Vector3.Cross(u, v) * 2; return v + t * q.w + Vector3.Cross(u, t); }
        public static Quaternion AngleAxis(float degrees, Vector3 axis)
        {
            float m = axis.magnitude; if (m < 1e-6f) return identity; float h = degrees * Mathf.Deg2Rad / 2, s = MathF.Sin(h) / m; return new Quaternion(axis.x * s, axis.y * s, axis.z * s, MathF.Cos(h));
        }
        public static Quaternion Euler(float x, float y, float z) => AngleAxis(y, Vector3.up) * AngleAxis(x, Vector3.right) * AngleAxis(z, Vector3.forward);
        public static Quaternion Euler(Vector3 v) => Euler(v.x, v.y, v.z);
        public static Quaternion LookRotation(Vector3 forward) => LookRotation(forward, Vector3.up);
        public static Quaternion LookRotation(Vector3 forward, Vector3 up)
        {
            if (forward.magnitude < 1e-6f) return identity;
            Vector3 f = forward.normalized, r = Vector3.Cross(up, f); if (r.magnitude < 1e-6f) return FromToRotation(Vector3.forward, f); r = r.normalized; var u = Vector3.Cross(f, r);
            float t = r.x + u.y + f.z; Quaternion q;
            if (t > 0) { float s = MathF.Sqrt(t + 1) * 2; q = new Quaternion((u.z - f.y) / s, (f.x - r.z) / s, (r.y - u.x) / s, s / 4); }
            else if (r.x > u.y && r.x > f.z) { float s = MathF.Sqrt(1 + r.x - u.y - f.z) * 2; q = new Quaternion(s / 4, (u.x + r.y) / s, (f.x + r.z) / s, (u.z - f.y) / s); }
            else if (u.y > f.z) { float s = MathF.Sqrt(1 + u.y - r.x - f.z) * 2; q = new Quaternion((u.x + r.y) / s, s / 4, (f.y + u.z) / s, (f.x - r.z) / s); }
            else { float s = MathF.Sqrt(1 + f.z - r.x - u.y) * 2; q = new Quaternion((f.x + r.z) / s, (f.y + u.z) / s, s / 4, (r.y - u.x) / s); }
            return q.normalized;
        }
        public static Quaternion FromToRotation(Vector3 a, Vector3 b)
        {
            var axis = Vector3.Cross(a, b); float angle = Vector3.Angle(a, b); if (axis.magnitude < 1e-7f * a.magnitude * b.magnitude || axis.magnitude == 0) { if (angle < 90) return identity; axis = Vector3.Cross(a, Vector3.right); if (axis.magnitude < 1e-3f * a.magnitude) axis = Vector3.Cross(a, Vector3.up); }
            return AngleAxis(angle, axis / axis.magnitude);
        }
        public static float Angle(Quaternion a, Quaternion b) { float d = Mathf.Min(MathF.Abs(Dot(a, b)), 1); return d > 0.999999f ? 0 : MathF.Acos(d) * 2 * Mathf.Rad2Deg; }
        public static Quaternion Slerp(Quaternion a, Quaternion b, float k)
        {
            k = Mathf.Clamp01(k); float d = Dot(a, b); if (d < 0) { b = new Quaternion(-b.x, -b.y, -b.z, -b.w); d = -d; } float p = 1 - k, q = k;
            if (d < 0.9995f) { float h = MathF.Acos(d), s = MathF.Sin(h); p = MathF.Sin(p * h) / s; q = MathF.Sin(q * h) / s; }
            return new Quaternion(a.x * p + b.x * q, a.y * p + b.y * q, a.z * p + b.z * q, a.w * p + b.w * q).normalized;
        }
        public static Quaternion RotateTowards(Quaternion a, Quaternion b, float degrees) { float n = Angle(a, b); return n == 0 ? b : Slerp(a, b, Mathf.Min(1, degrees / n)); }
    }

    public struct Pose { public Vector3 position; public Quaternion rotation; public Pose(Vector3 p, Quaternion r) { position = p; rotation = r; } }

    /// <summary>Place and direction only; nothing here is ever scaled.</summary>
    public struct Matrix4x4
    {
        Vector3 at; Quaternion turn;
        public static Matrix4x4 TRS(Vector3 p, Quaternion r, Vector3 s) => new Matrix4x4 { at = p, turn = r };
        public Quaternion rotation => turn; public Matrix4x4 inverse => new Matrix4x4 { turn = Quaternion.Inverse(turn), at = -(Quaternion.Inverse(turn) * at) };
        public static Matrix4x4 operator *(Matrix4x4 a, Matrix4x4 b) => new Matrix4x4 { at = a.at + a.turn * b.at, turn = a.turn * b.turn };
        public Vector3 MultiplyPoint3x4(Vector3 p) => at + turn * p;
        public Vector4 GetColumn(int i) => i == 3 ? new Vector4 { x = at.x, y = at.y, z = at.z, w = 1 } : throw new NotSupportedException();
    }

    public class Object { public string name = ""; public static implicit operator bool(Object o) => !(o is null);
        public static void DestroyImmediate(Object o) { if (o is GameObject g) g.transform.SetParent(null, false); }
        public static T Instantiate<T>(T o) where T : Object => o is GameObject g ? (T)(Object)g.Copy(null) : throw new NotSupportedException();
    }

    public class Component : Object
    {
        public GameObject gameObject; public Transform transform => gameObject.transform;
        public T[] GetComponentsInChildren<T>() where T : Component => gameObject.GetComponentsInChildren<T>();
    }

    public class Transform : Component
    {
        public new string name { get => gameObject.name; set => gameObject.name = value; }
        public Transform parent; public readonly List<Transform> children = new List<Transform>();
        public Vector3 localPosition, localScale = Vector3.one; public Quaternion localRotation = Quaternion.identity;
        public Vector3 lossyScale => Vector3.one;
        public Quaternion rotation { get => parent ? (parent.rotation * localRotation).normalized : localRotation; set => localRotation = (parent ? Quaternion.Inverse(parent.rotation) * value : value).normalized; }
        public Vector3 position { get => parent ? parent.TransformPoint(localPosition) : localPosition; set => localPosition = parent ? parent.InverseTransformPoint(value) : value; }
        public void SetPositionAndRotation(Vector3 p, Quaternion r) { position = p; rotation = r; }
        public Vector3 TransformPoint(Vector3 p) => position + rotation * p; public Vector3 InverseTransformPoint(Vector3 p) => Quaternion.Inverse(rotation) * (p - position);
        public Vector3 InverseTransformVector(Vector3 v) => Quaternion.Inverse(rotation) * v;
        public Matrix4x4 localToWorldMatrix => Matrix4x4.TRS(position, rotation, Vector3.one); public Matrix4x4 worldToLocalMatrix => localToWorldMatrix.inverse;
        public void SetParent(Transform to, bool stay) { var (p, r) = (position, rotation); parent?.children.Remove(this); parent = to; to?.children.Add(this); if (stay) SetPositionAndRotation(p, r); }
    }

    public class GameObject : Object
    {
        public readonly Transform transform; public readonly List<Component> parts = new List<Component>();
        public GameObject(string n) { name = n; transform = Add(new Transform()); }
        public T Add<T>(T c) where T : Component { c.gameObject = this; c.name = name; parts.Add(c); return c; }
        public T[] GetComponentsInChildren<T>() where T : Component { var l = new List<T>(); void Go(Transform t) { l.AddRange(t.gameObject.parts.OfType<T>()); foreach (var c in t.children) Go(c); } Go(transform); return l.ToArray(); }
        public GameObject Copy(Transform to)
        {
            var g = new GameObject(name); g.transform.SetParent(to, false); g.transform.localPosition = transform.localPosition; g.transform.localRotation = transform.localRotation; g.transform.localScale = transform.localScale;
            foreach (var c in parts) if (c is Renderer) g.Add(new Renderer()); foreach (var c in transform.children) c.gameObject.Copy(g.transform); return g;
        }
    }

    public class Renderer : Component { }
    public struct BoneWeight { public int boneIndex0; }
    public class Mesh : Object { public Vector3[] vertices; public int vertexCount => vertices.Length; public BoneWeight[] boneWeights; }

    public class SkinnedMeshRenderer : Renderer
    {
        public Mesh sharedMesh; public Transform[] bones; public int[] joints; public float[] weights; public Matrix4x4[] binds;
        public void BakeMesh(Mesh to, bool scale)
        {
            var m = bones.Select((b, i) => b ? b.localToWorldMatrix * binds[i] : default).ToArray(); var from = sharedMesh.vertices; to.vertices ??= new Vector3[from.Length];
            for (int i = 0; i < from.Length; i++) { var p = Vector3.zero; for (int j = i * 4; j < i * 4 + 4; j++) if (weights[j] > 0) p += m[joints[j]].MultiplyPoint3x4(from[i]) * weights[j]; to.vertices[i] = p; }
        }
    }

    public static class Debug { public static void Log(object o) => Console.WriteLine(o); public static void LogWarning(object o) => Console.WriteLine("WARNING " + o); public static void LogError(object o) => Console.WriteLine("ERROR " + o); }
}

namespace SDCharacterBuilder
{
    using UnityEngine;
    public enum SlotId { HandLeft, HandRight, Back, Waist }
    public class ModuleCatalog { public class Module { public string id; public GameObject prefab; public Vector3 gearMove, gearTurn; } }
    public static class MotionPlayer { public static Quaternion Flip(Quaternion q) => new Quaternion(q.x, -q.y, -q.z, q.w); }
}
namespace SDCharacterBuilder.EditorTools { static class ModuleSync { public const string Root = ""; } }
