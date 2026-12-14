# 区域 3 のボス 砂の城塞(boss_3): 床に据わる砂岩の砦。重い弾と、照準の長い速い白い弾を撃つ。体の円の半径 = 当たりの半径 64 px、床は中心の 120 px 下。
# 右(+X)を向く。砦の土台は床まで届く(当たりは体の円だけ)。予兆は狭間と窓と真ん中の目が予兆の黄に光り、胸壁がせり上がる。
# 撃った直後は全体が後ろへ揺れ、傷は崩れかけて傾き、倒れると上の砦が崩れ落ちる。2 本の砲身は砲身のコマ(画面が自分の方へ回す)。
import math

import _parts as K
from palette import PALETTE as P

NAMES = ["idle", "windup", "attack", "hurt", "down", "gun", "gun_warn", "gun_fire"]


def build(kit):
    R = K.m_of(64.0)
    floor = -K.m_of(120.0)
    col = P["b3"]
    dk = P["b3_dark"]
    pp = K.Puppet(kit)
    body = K.body_ranges(NAMES)
    warn = K.only(NAMES, ["windup", "attack"])
    calm = K.only(NAMES, ["idle", "hurt", "down"])
    parts = []
    pp.group("base", (0, 0, floor))
    h = -R * 0.3 - floor
    pp.part("box", "plinth", (R * 2.5, 1.1, h), (0, 0.15, floor + h / 2), K.dark(col, 0.85), "base")
    pp.part("box", "foot", (R * 2.7, 1.2, 0.2), (0, 0.15, floor + 0.1), dk, "base")
    parts += ["plinth", "foot"]
    wins, wins_w = [], []
    for i, x in enumerate((-0.8, -0.3, 0.3, 0.8)):
        at = (x * R, -0.42, floor + h * 0.55)
        pp.part("box", f"win{i}", (0.14, 0.05, 0.26), at, P["e_lens"], "base", line=None)
        pp.part("box", f"win{i}w", (0.15, 0.05, 0.27), at, P["warn"], "base", line=None)
        wins.append(f"win{i}")
        wins_w.append(f"win{i}w")
    pp.group("keep", (0, 0, 0))
    pp.part("box", "tower", (R * 1.75, 0.9, R * 1.2), (0, 0.1, R * 0.15), col, "keep")
    pp.group("crown", (0, 0, R * 0.8), "keep")
    for i in range(5):
        x = (-0.7 + 0.35 * i) * R
        pp.part("box", f"merlon{i}", (R * 0.22, 0.85, R * 0.28), (x, 0.1, R * 0.86), K.dark(col, 0.92), "crown")
        parts.append(f"merlon{i}")
    for side, x in (("a", -1), ("b", 1)):
        pp.part("cyl", f"turret_{side}", (R * 0.28, R * 1.35), (x * R * 1.05, 0.2, R * 0.05), K.dark(col, 0.88), "keep")
        pp.part("cone", f"roof_{side}", (R * 0.34, R * 0.42), (x * R * 1.05, 0.2, R * 0.72), dk, "keep")
        parts += [f"turret_{side}", f"roof_{side}"]
    pp.part("ball", "core", (R * 0.62, R * 0.4, R * 0.62), (0, -R * 0.35, 0), K.dark(col, 0.78), "keep")
    K.lens(pp, "eye", (R * 0.1, -R * 0.72, R * 0.05), 0.2, "keep", rot=(90, 0, 0), ranges_normal=calm, ranges_warn=warn)
    parts += ["tower", "core", "eye_rim"]
    K.show_all(pp, parts, body)
    K.show_all(pp, wins, calm)
    K.show_all(pp, wins_w, warn)
    # 2 本の砲身(自分の方の ±0.22 ラジアン)
    pp.group("gun", (0, 0, 0))
    guns = []
    for i, a in enumerate((0.22, -0.22)):
        g = f"g{i}"
        pp.group(g, (0, 0, 0), "gun")
        rot = (0, -math.degrees(a), 0)
        pp.objs[g].rotation_euler = [math.radians(v) for v in rot]
        pp.rest[g] = (pp.rest[g][0], tuple(pp.objs[g].rotation_euler), pp.rest[g][2])
        pp.part("cyl", f"barrel{i}", (0.15, R * 1.05), (R * 1.05, -0.5 - 0.1 * i, 0), K.dark(col, 0.6), g, rot=(0, 90, 0))
        pp.part("cyl", f"muzzle{i}", (0.2, 0.14), (R * 1.6, -0.5 - 0.1 * i, 0), dk, g, rot=(0, 90, 0))
        pp.part("ball", f"glow{i}", (0.15, 0.15, 0.15), (R * 1.6 + 0.1, -0.6 - 0.1 * i, 0), P["warn"], g, line=None)
        pp.part("cone", f"flash{i}", (0.18, 0.45), (R * 1.6 + 0.08, -0.6 - 0.1 * i, 0), P["warn"], g, rot=(0, 90, 0))
        guns += [f"barrel{i}", f"muzzle{i}"]
        pp.show(f"glow{i}", K.only(NAMES, ["gun_warn"]))
        pp.show(f"flash{i}", K.only(NAMES, ["gun_fire"]))
    K.show_all(pp, guns, K.only(NAMES, K.GUNS))

    for f, dz in ((1, 0.0), (5, -0.01), (9, 0.0)):
        pp.pose(f, {"keep": {"off": (0, 0, dz)}})
    for i, f in enumerate((21, 23, 25, 27, 29)):
        k = i / 4
        pp.pose(f, {"crown": {"off": (0, 0, 0.12 * k)}, "keep": {"off": (0, 0, -0.03 * k), "scale": (1 + 0.02 * k, 1, 1 - 0.02 * k)}})
    for f, k in ((31, 1.0), (33, 0.5), (35, 0.0)):
        pp.pose(f, {"keep": {"off": (-0.08 * k, 0, 0.03 * k), "rot": (0, -4 * k, 0)}, "crown": {"off": (0, 0, 0.12 * k)}})
    for f, k in ((41, 1.0), (43, 0.6), (45, 0.2)):
        pp.pose(f, {"keep": {"rot": (0, -8 * k, 0), "off": (-0.06 * k, 0, -0.03 * k)}, "crown": {"off": (-0.05 * k, 0, 0), "rot": (0, 10 * k, 0)}})
    for i, f in enumerate((51, 53, 55, 57, 59)):
        k = i / 4
        pp.pose(f, {"keep": {"off": (-0.3 * k, 0, -1.4 * k * k), "rot": (0, -35 * k, 0)},
                    "crown": {"off": (0.5 * k, 0, -0.4 * k), "rot": (0, 50 * k, 0)}, "base": {"scale": (1 + 0.05 * k, 1, 1 - 0.3 * k)}})
    for f in (61, 63, 65):
        pp.pose(f)
    return K.info(NAMES, (512, 512))
