# 区域 4 のボス 嵐の目(boss_4): 大きな目の球と、まわりを回る 3 本の腕。ゆっくり宙を往復し、弾 5 種を全部使う。体の球の半径 = 当たりの半径 60 px。右(+X)を向く。
# 待機は腕が回り続ける(1 周の 1/3 で繰り返しの頭に戻る)。予兆は腕を外へ広げて腕の先と目が予兆の黄に光る。
# 撃った直後は腕を縮め、傷は傾き、倒れると腕がちぎれて球が落ちる。砲身は無い(弾は球の真ん中から出る)。
import math

import _parts as K
from palette import PALETTE as P

NAMES = ["idle", "windup", "attack", "hurt", "down"]


def build(kit):
    R = K.m_of(60.0)
    col = P["b4"]
    arm = P["b4_arm"]
    pp = K.Puppet(kit)
    body = K.body_ranges(NAMES)
    warn = K.only(NAMES, ["windup", "attack"])
    calm = K.only(NAMES, ["idle", "hurt", "down"])
    parts, tips, tips_w = [], [], []
    pp.group("arms", (0, 0.25, 0))
    for i in range(3):
        g = f"arm{i}"
        pp.group(g, (0, 0.25, 0), "arms")
        base = 120 * i
        pp.objs[g].rotation_euler = (0, math.radians(-base), 0)
        pp.rest[g] = (pp.rest[g][0], tuple(pp.objs[g].rotation_euler), pp.rest[g][2])
        for j in range(4):  # 弧を 4 つの板で(半径 1.42R、40 度ぶん)
            a = math.radians(-12 * j)
            x, z = math.cos(a) * R * 1.42, math.sin(a) * R * 1.42
            n = f"arm{i}_{j}"
            w = 0.3 - 0.04 * j
            pp.part("box", n, (0.34, 0.2, w), (x, 0.25, z), K.dark(arm, 1.0 - 0.06 * j), g, rot=(0, -math.degrees(a) - 90, 0))
            parts.append(n)
        a = math.radians(-48)
        tip = (math.cos(a) * R * 1.42, 0.2, math.sin(a) * R * 1.42)
        pp.part("ball", f"tip{i}", (0.1, 0.1, 0.1), tip, K.dark(P["e_trim"], 0.8), g)
        pp.part("ball", f"tip{i}w", (0.13, 0.13, 0.13), tip, P["warn"], g, line=None)
        tips.append(f"tip{i}")
        tips_w.append(f"tip{i}w")
        pp.part("box", f"strut{i}", (R * 0.65, 0.12, 0.1), (R * 1.1, 0.25, 0), arm, g)
        parts.append(f"strut{i}")
    pp.group("core", (0, 0, 0))
    pp.part("ball", "orb", (R, R * 0.92, R), (0, 0, 0), col, "core")
    pp.part("ball", "socket", (R * 0.58, R * 0.3, R * 0.58), (R * 0.1, -R * 0.75, 0.0), K.dark(col, 0.65), "core")
    K.lens(pp, "eye", (R * 0.14, -R * 1.0, 0.02), 0.24, "core", rot=(90, 0, 0), ranges_normal=calm, ranges_warn=warn)
    pp.part("cyl", "ring", (R * 1.02, R * 0.12), (0, 0, R * 0.55), K.dark(col, 0.8), "core")
    pp.part("cyl", "ring2", (R * 1.02, R * 0.12), (0, 0, -R * 0.55), K.dark(col, 0.8), "core")
    parts += ["orb", "socket", "eye_rim", "ring", "ring2"]
    K.show_all(pp, parts, body)
    K.show_all(pp, tips, calm)
    K.show_all(pp, tips_w, warn)

    for f, turn, dz in ((1, 0, 0.0), (3, 30, 0.02), (5, 60, 0.0), (7, 90, -0.02), (9, 120, 0.0)):
        pp.pose(f, {"arms": {"rot": (0, -turn, 0)}, "core": {"off": (0, 0, dz)}})
    for i, f in enumerate((21, 23, 25, 27, 29)):
        k = i / 4
        s = 1 + 0.18 * k
        pp.pose(f, {"arms": {"rot": (0, -10 * k, 0), "scale": (s, 1, s)}, "core": {"scale": (1 + 0.04 * k, 1, 1 + 0.04 * k)}})
    for f, k in ((31, 1.0), (33, 0.5), (35, 0.0)):
        s = 1 - 0.12 * k
        pp.pose(f, {"arms": {"rot": (0, -30 * k, 0), "scale": (s, 1, s)}, "core": {"off": (-0.06 * k, 0, 0)}})
    for f, k in ((41, 1.0), (43, 0.6), (45, 0.2)):
        pp.pose(f, {"core": {"rot": (0, -15 * k, 0), "off": (-0.08 * k, 0, 0), "scale": (1 + 0.04 * k, 1, 1 - 0.05 * k)},
                    "arms": {"rot": (0, 12 * k, 0)}})
    for i, f in enumerate((51, 53, 55, 57, 59)):
        k = i / 4
        s = 1 + 0.2 * k
        pp.pose(f, {"arms": {"rot": (0, 60 * k, 0), "scale": (s, 1, s), "off": (0, 0, -0.15 * k)},
                    "core": {"off": (-0.1 * k, 0, -0.5 * k * k), "rot": (0, -50 * k, 0)}})
    return K.info(NAMES, (480, 480))
