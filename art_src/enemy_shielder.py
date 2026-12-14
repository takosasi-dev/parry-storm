# 盾持ち(shielder): 前に大きな盾を構えた 2 本脚の機械。往復し、白い弾を撃つ。前(向いている側)から来た返した弾は盾で打ち返す(D-9)。
# 体力 2。体の球の半径 = 当たりの半径 26 px、床は中心の 54 px 下。右(+X)を向き、盾は前の面(画面の左右反転で向きに付いてくる)。
# 歩くは脚を交互に振る。予兆は盾を少し開いて胸の目と肩の灯が予兆の黄に光る。傷は後ろへ傾き(後ろから当たった時)、倒れると盾を落として崩れる。
import _parts as K
from palette import PALETTE as P

NAMES = ["idle", "walk", "windup", "attack", "hurt", "down"]


def build(kit):
    R = K.m_of(26.0)
    floor = -K.m_of(54.0)
    col = P["e_slate"]
    pp = K.Puppet(kit)
    body = K.body_ranges(NAMES)
    leg_parts = K.legs(pp, col, -R * 0.5, floor, spread=0.22, width=0.13)
    pp.group("torso", (0, 0, 0))
    pp.part("ball", "hull", (R * 0.95, R * 0.9, R * 1.0), (-0.03, 0, 0), col, "torso")
    pp.part("box", "helm", (R * 0.9, R * 0.8, R * 0.5), (-0.02, 0, R * 0.75), K.dark(col, 0.8), "torso")
    pp.part("ball", "lamp", (0.055, 0.055, 0.055), (-R * 0.5, -R * 0.5, R * 0.95), K.dark(col, 0.6), "torso", line=None)
    pp.part("ball", "lamp_warn", (0.07, 0.07, 0.07), (-R * 0.5, -R * 0.5, R * 0.95), P["warn"], "torso", line=None)
    K.lens(pp, "eye", (R * 0.35, -R * 0.75, R * 0.35), 0.075, "torso", rot=(90, 0, 0),
           ranges_normal=K.only(NAMES, ["idle", "walk", "hurt", "down"]), ranges_warn=K.only(NAMES, ["windup", "attack"]))
    # 盾は前(+X)の面を手前へ 50 度向けた板(真横の画でも面が見える)。子の部品は盾の中での位置で回る
    pp.group("shield", (R * 1.15, -0.25, 0), "torso")
    pp.objs["shield"].rotation_euler = (0, 0, -0.87)
    pp.rest["shield"] = (pp.rest["shield"][0], (0, 0, -0.87), pp.rest["shield"][2])
    sx, sy = R * 1.15, -0.25
    pp.part("box", "plate", (0.12, 0.66, 1.08), (sx, sy, 0.0), P["e_shield"], "shield")
    pp.part("box", "rim", (0.08, 0.72, 0.12), (sx + 0.04, sy, 0.52), K.dark(P["e_shield"], 0.7), "shield")
    pp.part("box", "rim2", (0.08, 0.72, 0.12), (sx + 0.04, sy, -0.52), K.dark(P["e_shield"], 0.7), "shield")
    pp.part("ball", "boss", (0.08, 0.16, 0.16), (sx + 0.07, sy, 0.0), K.dark(P["e_shield"], 0.8), "shield")
    K.show_all(pp, [*leg_parts, "hull", "helm", "eye_rim", "plate", "rim", "rim2", "boss"], body)
    pp.show("lamp", K.only(NAMES, ["idle", "walk", "hurt", "down"]))
    pp.show("lamp_warn", K.only(NAMES, ["windup", "attack"]))

    for f, dz in ((1, 0.0), (5, -0.012), (9, 0.0)):
        pp.pose(f, {"torso": {"off": (0, 0, dz)}})
    for f, s, dz in ((11, 1, 0.0), (13, 0, 0.025), (15, -1, 0.0), (17, 0, 0.025), (19, 1, 0.0)):
        pp.pose(f, {"torso": {"off": (0, 0, dz)}, "leg_n": {"rot": (0, 20 * s, 0), "off": (0, 0, dz)},
                    "leg_f": {"rot": (0, -20 * s, 0), "off": (0, 0, dz)}, "shield": {"rot": (0, 2 * s, -50)}})
    for i, f in enumerate((21, 23, 25, 27, 29)):
        k = i / 4
        pp.pose(f, {"torso": {"off": (0, 0, -0.04 * k)}, "shield": {"off": (0.04 * k, 0, 0.05 * k), "rot": (0, -12 * k, -50)},
                    "leg_n": {"off": (0, 0, -0.04 * k), "scale": (1, 1, 1 - 0.06 * k)}, "leg_f": {"off": (0, 0, -0.04 * k), "scale": (1, 1, 1 - 0.06 * k)}})
    for f, k in ((31, 1.0), (33, 0.5), (35, 0.0)):
        pp.pose(f, {"torso": {"off": (-0.05 * k, 0, 0.02 * k)}, "shield": {"rot": (0, -12 * k, -50)}})
    for f, k in ((41, 1.0), (43, 0.6), (45, 0.2)):
        pp.pose(f, {"torso": {"rot": (0, 16 * k, 0), "off": (0.04 * k, 0, 0)}, "leg_f": {"rot": (0, 10 * k, 0)}})
    for i, f in enumerate((51, 53, 55, 57, 59)):
        k = i / 4
        pp.pose(f, {"torso": {"off": (-0.2 * k, 0, -0.42 * k), "rot": (0, -60 * k, 0)},
                    "shield": {"off": (0.25 * k, 0, -0.2 * k), "rot": (0, 75 * k, -50)},
                    "leg_n": {"rot": (0, -50 * k, 0)}, "leg_f": {"rot": (0, 45 * k, 0)}})
    return K.info(NAMES, (288, 288))
