# 歩く兵(walker): 2 本脚の小さな機械。区画の中を往復し、白と赤の弾を撃つ。体の球の半径 = 当たりの半径 24 px、床は中心の 54 px 下。右(+X)を向く。
# 歩くは脚を交互に振って上下に揺れる。予兆は膝を曲げて構え、頭の目と肩の灯が予兆の黄に光る。撃った直後は後ろへ跳ね、倒れると脚が折れて転がる。
# 腕の砲は砲身のコマ(画面が自分の方へ回す)。
import _parts as K
from palette import PALETTE as P

NAMES = ["idle", "walk", "windup", "attack", "hurt", "down", "gun", "gun_warn", "gun_fire"]


def build(kit):
    R = K.m_of(24.0)
    floor = -K.m_of(54.0)
    col = P["e_olive"]
    pp = K.Puppet(kit)
    body = K.body_ranges(NAMES)
    leg_parts = K.legs(pp, col, -R * 0.55, floor)
    pp.group("torso", (0, 0, 0))
    pp.part("ball", "hull", (R * 1.0, R * 0.85, R * 0.92), (0, 0, 0), col, "torso")
    pp.part("box", "plate", (R * 1.1, R * 0.5, R * 0.5), (-R * 0.15, -R * 0.55, -R * 0.2), K.dark(col, 0.82), "torso")
    pp.part("box", "pack", (R * 0.7, R * 0.9, R * 0.9), (-R * 0.85, 0.05, R * 0.1), P["e_dark"], "torso")
    pp.part("ball", "lamp", (0.06, 0.06, 0.06), (-R * 0.55, -R * 0.4, R * 0.85), K.dark(col, 0.6), "torso", line=None)
    pp.part("ball", "lamp_warn", (0.075, 0.075, 0.075), (-R * 0.55, -R * 0.4, R * 0.85), P["warn"], "torso", line=None)
    K.lens(pp, "eye", (R * 0.6, -R * 0.6, R * 0.25), 0.085, "torso", rot=(90, 0, 0),
           ranges_normal=K.only(NAMES, ["idle", "walk", "hurt", "down"]), ranges_warn=K.only(NAMES, ["windup", "attack"]))
    K.show_all(pp, [*leg_parts, "hull", "plate", "pack", "eye_rim"], body)
    pp.show("lamp", K.only(NAMES, ["idle", "walk", "hurt", "down"]))
    pp.show("lamp_warn", K.only(NAMES, ["windup", "attack"]))
    K.gun_parts(pp, NAMES, 0.5, 0.08, col)

    for f, dz in ((1, 0.0), (5, -0.015), (9, 0.0)):
        pp.pose(f, {"torso": {"off": (0, 0, dz)}})
    for f, s, dz in ((11, 1, 0.0), (13, 0, 0.03), (15, -1, 0.0), (17, 0, 0.03), (19, 1, 0.0)):
        pp.pose(f, {"torso": {"off": (0, 0, dz), "rot": (0, 4, 0)}, "leg_n": {"rot": (0, 24 * s, 0), "off": (0, 0, dz)},
                    "leg_f": {"rot": (0, -24 * s, 0), "off": (0, 0, dz)}})
    for i, f in enumerate((21, 23, 25, 27, 29)):
        k = i / 4
        pp.pose(f, {"torso": {"off": (-0.03 * k, 0, -0.08 * k), "rot": (0, -8 * k, 0)},
                    "leg_n": {"rot": (0, -14 * k, 0), "off": (0, 0, -0.06 * k), "scale": (1, 1, 1 - 0.08 * k)},
                    "leg_f": {"rot": (0, 10 * k, 0), "off": (0, 0, -0.06 * k), "scale": (1, 1, 1 - 0.08 * k)}})
    for f, k in ((31, 1.0), (33, 0.5), (35, 0.0)):
        pp.pose(f, {"torso": {"off": (-0.07 * k, 0, 0.02 * k), "rot": (0, -12 * k, 0)}, "leg_n": {"rot": (0, -8 * k, 0)}})
    for f, k in ((41, 1.0), (43, 0.6), (45, 0.2)):
        pp.pose(f, {"torso": {"off": (-0.06 * k, 0, 0.0), "rot": (0, -22 * k, 0), "scale": (1 + 0.06 * k, 1, 1 - 0.08 * k)},
                    "leg_n": {"rot": (0, 12 * k, 0)}, "leg_f": {"rot": (0, -10 * k, 0)}})
    for i, f in enumerate((51, 53, 55, 57, 59)):
        k = i / 4
        pp.pose(f, {"torso": {"off": (-0.25 * k, 0, (floor + R * 0.95) * k), "rot": (0, -95 * k, 0)},
                    "leg_n": {"rot": (0, -60 * k, 0), "off": (-0.05 * k, 0, -0.05 * k)}, "leg_f": {"rot": (0, 50 * k, 0)}})
    for f in (61, 63, 65):
        pp.pose(f)
    return K.info(NAMES, (288, 288))
