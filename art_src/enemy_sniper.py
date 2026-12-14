# 狙撃手(sniper): 三脚に載った細身の砲。動かず、照準の線を長く出してから速い白い弾を撃つ。体の球の半径 = 当たりの半径 22 px、床は中心の 54 px 下。右(+X)を向く。
# 予兆は身を低くして狙いの目が予兆の黄に光る(画面は自分へ伸びる照準の線も出す)。撃った直後は後ろへ跳ね、倒れると三脚が開いて崩れる。
# 長い砲身と照準器は砲身のコマ(画面が自分の方へ回す)。
import math

import _parts as K
from palette import PALETTE as P

NAMES = ["idle", "windup", "attack", "hurt", "down", "gun", "gun_warn", "gun_fire"]


def build(kit):
    R = K.m_of(22.0)
    floor = -K.m_of(54.0)
    col = P["e_khaki"]
    pp = K.Puppet(kit)
    body = K.body_ranges(NAMES)
    legs = []
    for i, (x, y) in enumerate(((-0.32, 0.12), (0.3, 0.12), (0.02, -0.2))):
        n = f"leg{i}"
        pp.group(f"{n}_g", (0, 0, -R * 0.4))
        length = ((x * x) + (floor + R * 0.4) ** 2) ** 0.5
        ang = math.degrees(math.atan2(x, -(floor + R * 0.4)))
        pp.part("cyl", n, (0.035, length), (x / 2, y / 2, (floor - R * 0.4) / 2), K.dark(P["e_dark"], 0.9 if y < 0 else 0.75), f"{n}_g",
                rot=(0, -ang, 0))
        legs.append(n)
    pp.group("head", (0, 0, 0))
    pp.part("ball", "hull", (R * 0.95, R * 0.8, R * 0.75), (0, 0, 0), col, "head")
    pp.part("box", "cap", (R * 1.2, R * 0.7, R * 0.3), (-R * 0.1, 0, R * 0.55), K.dark(col, 0.8), "head")
    K.lens(pp, "eye", (R * 0.45, -R * 0.6, R * 0.1), 0.07, "head", rot=(90, 0, 0),
           ranges_normal=K.only(NAMES, ["idle", "hurt", "down"]), ranges_warn=K.only(NAMES, ["windup", "attack"]))
    K.show_all(pp, [*legs, "hull", "cap", "eye_rim"], body)
    pp.part("box", "scope", (0.32, 0.07, 0.08), (0.3, -0.06, 0.14), P["e_dark"], "root")
    pp.part("ball", "scope_lens", (0.03, 0.04, 0.04), (0.47, -0.06, 0.14), P["e_trim"], "root", line=None)
    K.gun_parts(pp, NAMES, 0.95, 0.055, col, extra=("scope", "scope_lens"))

    for f, dz in ((1, 0.0), (5, -0.01), (9, 0.0)):
        pp.pose(f, {"head": {"off": (0, 0, dz)}})
    for i, f in enumerate((21, 23, 25, 27, 29)):
        k = i / 4
        pp.pose(f, {"head": {"off": (-0.02 * k, 0, -0.06 * k), "scale": (1 + 0.04 * k, 1, 1 - 0.06 * k)}})
    for f, k in ((31, 1.0), (33, 0.5), (35, 0.0)):
        pp.pose(f, {"head": {"off": (-0.08 * k, 0, 0.03 * k), "rot": (0, -10 * k, 0)}})
    for f, k in ((41, 1.0), (43, 0.6), (45, 0.2)):
        pp.pose(f, {"head": {"rot": (0, -20 * k, 0), "off": (-0.04 * k, 0, 0)}})
    for i, f in enumerate((51, 53, 55, 57, 59)):
        k = i / 4
        pp.pose(f, {"head": {"off": (-0.15 * k, 0, -0.55 * k), "rot": (0, -80 * k, 0)},
                    "leg0_g": {"rot": (0, 35 * k, 0), "off": (0, 0, -0.3 * k)}, "leg1_g": {"rot": (0, -35 * k, 0), "off": (0, 0, -0.3 * k)},
                    "leg2_g": {"rot": (0, 10 * k, 0), "off": (0, 0, -0.3 * k)}})
    for f in (61, 63, 65):
        pp.pose(f)
    return K.info(NAMES, (320, 288))
