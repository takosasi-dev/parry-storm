# 敵・ボス・背景の台本が使う共通の部品(render.py は _ で始まる物を描かない)。骨は使わず、部品を空の物(empty)の木にぶら下げて鍵を打つ。
# 敵とボスは「体の円の中心 = 足元の点(pivot)= 原点」で組み、体の大きさを当たりの円の半径(px)/ 60 m にそろえる(絵は当たりに合わせる)。
# 動きごとの見せ分け(予兆の光る目・撃つ時の火・砲身だけのコマ)は hide_render の鍵で行う。写し元: knock-chain の art_src/_parts.py(コミット dfbf861)の Puppet。
import math

import bmesh
import bpy
from mathutils import Vector

from palette import PALETTE as P

PX_PER_SCREEN_M = 60.0  # 画面の 1 m = 60 px(render.py は 2 倍の 120 px で描く)


def m_of(px):
    """画面の px(当たりの半径など)を m にする。"""
    return px / PX_PER_SCREEN_M


def dark(hexcol, k=0.78):
    h = hexcol.lstrip("#")
    return "#" + "".join(f"{min(255, round(int(h[i:i + 2], 16) * k)):02X}" for i in (0, 2, 4))


def blend(a, b, t):
    ha, hb = a.lstrip("#"), b.lstrip("#")
    return "#" + "".join(f"{round(int(ha[i:i + 2], 16) * (1 - t) + int(hb[i:i + 2], 16) * t):02X}" for i in (0, 2, 4))


class Puppet:
    """部品の木。group は空の物、part は形。位置は世界の (x, y, z) で渡す(木の親からの位置に直して置く)。
    pose(frame, {名前: {"off": (dx, dy, dz), "rot": (度 x, y, z), "scale": (sx, sy, sz)}}) で、全部の物に鍵を打つ(書かない物は休みの形)。
    show(名前, [(始め, 終わり), ...]) の範囲の外では描かない(hide_render の鍵。pose のたびに打つ)。"""

    def __init__(self, kit):
        self.kit = kit
        self.objs = {}
        self.world = {}
        self.rest = {}
        self.ranges = {}
        self.group("root", (0, 0, 0), None)

    def _place(self, name, obj, loc, parent):
        base = self.world[parent] if parent else (0.0, 0.0, 0.0)
        obj.location = (loc[0] - base[0], loc[1] - base[1], loc[2] - base[2])
        if parent:
            obj.parent = self.objs[parent]
        obj.rotation_mode = "XYZ"
        self.objs[name] = obj
        self.world[name] = tuple(loc)
        self.rest[name] = (tuple(obj.location), tuple(obj.rotation_euler), tuple(obj.scale))
        return obj

    def group(self, name, loc, parent="root"):
        e = bpy.data.objects.new(name, None)
        bpy.context.scene.collection.objects.link(e)
        return self._place(name, e, loc, parent)

    def part(self, kind, name, size, loc, col, parent="root", line=P["line"], rot=(0, 0, 0)):
        """kind: render.py の shape の ball・box・cyl に、cone(size = (根元の半径, 長さ)。先は +Z)を足した物。"""
        if kind == "cone":
            obj = self._cone(name, size, col, line)
            obj.rotation_euler = [math.radians(a) for a in rot]
        else:
            obj = self.kit.shape(kind, name, size, (0, 0, 0), col, line=line, rot=rot)
        return self._place(name, obj, loc, parent)

    def _cone(self, name, size, col, line):
        me = bpy.data.meshes.new(name)
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=20, radius1=size[0], radius2=0.0, depth=size[1])
        bmesh.ops.translate(bm, vec=Vector((0, 0, size[1] / 2)), verts=bm.verts)  # 根元を原点に
        bm.to_mesh(me)
        bm.free()
        obj = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(obj)
        for p in obj.data.polygons:
            p.use_smooth = True
        obj.data.materials.append(self.kit.toon(col))
        if line:
            self.kit.outline(obj, line)
        return obj

    def show(self, name, ranges):
        self.ranges[name] = list(ranges)

    def pose(self, frame, spec=None):
        spec = spec or {}
        for name, obj in self.objs.items():
            loc0, rot0, sc0 = self.rest[name]
            s = spec.get(name, {})
            off = s.get("off", (0, 0, 0))
            obj.location = (loc0[0] + off[0], loc0[1] + off[1], loc0[2] + off[2])
            rot = s.get("rot")
            obj.rotation_euler = [math.radians(a) for a in rot] if rot is not None else rot0
            obj.scale = s.get("scale", sc0)
            obj.keyframe_insert("location", frame=frame)
            obj.keyframe_insert("rotation_euler", frame=frame)
            obj.keyframe_insert("scale", frame=frame)
            if name in self.ranges:
                obj.hide_render = not any(a <= frame <= b for a, b in self.ranges[name])
                obj.keyframe_insert("hide_render", frame=frame)


# 動きの鍵の範囲(Blender のコマ。描き出しは 2 コマ送り = 12 fps)。敵の台本はこの中から使う物を選ぶ。
# idle・walk は繰り返し。windup は予兆の進み(画面が残り tick で選ぶ)、attack は撃った直後、hurt は傷を受けた時、down は倒れる。
# gun・gun_warn・gun_fire は砲身だけの 1 コマ(画面が自分の方へ回して体の上に描く。予兆の間は口が光り、撃った直後は火)。
ANIMS = {
    "idle": (1, 9),
    "walk": (11, 19),
    "windup": (21, 29),
    "attack": (31, 35),
    "hurt": (41, 45),
    "down": (51, 59),
    "gun": (61, 61),
    "gun_warn": (63, 63),
    "gun_fire": (65, 65),
}
LOOPS = {"idle", "walk"}
BODY = ("idle", "walk", "windup", "attack", "hurt", "down")
GUNS = ("gun", "gun_warn", "gun_fire")


def anim_table(names):
    """render.py に渡す動きの表(繰り返す動きの end は鍵の最後の 1 つ前 = 繰り返しの頭と同じコマを描かない)。"""
    out = {}
    for n in names:
        a, b = ANIMS[n]
        if a == b:
            out[n] = {"start": a, "end": a, "step": 1, "loop": False}
        else:
            out[n] = {"start": a, "end": b - 1 if n in LOOPS else b, "step": 2, "loop": n in LOOPS}
    return out


def body_ranges(names):
    """体の部品を見せる範囲(砲身だけのコマでは体を隠す)。"""
    return [ANIMS[n] for n in names if n in BODY]


def only(names, picks):
    return [ANIMS[n] for n in names if n in picks]


def show_all(pp, objs, ranges):
    for n in objs:
        pp.show(n, ranges)


def gun_parts(pp, names, length, radius, col, y=-0.06, at=(0.0, 0.0), extra=()):
    """砲身(体の中心 at から +X へ length m)と口・予兆の光・撃った火。砲身のコマ(gun・gun_warn・gun_fire)だけで見せる。
    extra は砲身に足す部品の名前(同じ範囲で見せる)。返り値は口の先の x。"""
    x0, z0 = at
    pp.group("gun", (x0, 0, z0))
    pp.part("cyl", "barrel", (radius, length), (x0 + length / 2, y, z0), dark(col, 0.72), "gun", rot=(0, 90, 0))
    tip = x0 + length
    pp.part("cyl", "muzzle", (radius * 1.35, 0.1), (tip, y, z0), P["e_dark"], "gun", rot=(0, 90, 0))
    pp.part("ball", "glow", (radius, radius, radius), (tip + 0.07, y - 0.06, z0), P["warn"], "gun", line=None)
    pp.part("cone", "flash", (radius * 1.2, radius * 3.0), (tip + 0.06, y - 0.06, z0), P["warn"], "gun", rot=(0, 90, 0))
    show_all(pp, ["barrel", "muzzle", *extra], only(names, GUNS))
    pp.show("glow", only(names, ["gun_warn"]))
    pp.show("flash", only(names, ["gun_fire"]))
    return tip


def legs(pp, col, hip_z, floor_z, spread=0.16, width=0.11):
    """2 本の脚(奥 f・手前 n)。group leg_f・leg_n を股で回す(rot の y。+ で足先が後ろ)。返り値は部品の名前。"""
    made = []
    for side, y, k in (("f", 0.16, 0.8), ("n", -0.16, 1.0)):
        x = -spread / 2 if side == "f" else spread / 2
        pp.group(f"leg_{side}", (x, y, hip_z))
        length = hip_z - floor_z - 0.08
        pp.part("box", f"shin_{side}", (width, width, length), (x, y, hip_z - length / 2), dark(col, 0.75 * k), f"leg_{side}")
        pp.part("box", f"foot_{side}", (0.26, 0.16, 0.1), (x + 0.05, y, floor_z + 0.05), dark(P["e_dark"], k), f"leg_{side}")
        made += [f"shin_{side}", f"foot_{side}"]
    return made


def info(names, size_px):
    """敵の台本の build が返す表(足元の点 = 体の円の中心 = 原点)。"""
    return {"size_px": size_px, "center_m": (0.0, 0.0), "pivot_m": (0.0, 0.0), "animations": anim_table(names)}


def lens(pp, name, at, r, parent, rot=(0, 0, 0), ranges_normal=(), ranges_warn=()):
    """丸い目(レンズ)。普段は暗いレンズに縁、予兆の範囲では warn の色の光る玉に替わる(名前 <name>・<name>_warn)。"""
    pp.part("cyl", name + "_rim", (r * 1.25, r * 0.5), at, P["e_trim"], parent, rot=rot)
    pp.part("ball", name, (r, r, r), at, P["e_lens"], parent, line=None)
    pp.show(name, list(ranges_normal))
    pp.part("ball", name + "_warn", (r * 1.08, r * 1.08, r * 1.08), at, P["warn"], parent, line=None)
    pp.show(name + "_warn", list(ranges_warn))
