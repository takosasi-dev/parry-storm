# 大玉使い(orb_mage): 衣をまとった機械の術者。ゆっくり往復し、大玉を撃つ。体力 2。体の円の半径 = 当たりの半径 26 px、床は中心の 60 px 下。右(+X)を向く。
# 歩くは衣と杖を揺らす。予兆は杖を掲げ、杖の先の玉と頭巾の中の目が予兆の黄に光って膨らむ(手元の玉は普段は暗い。橙の大玉の弾と見違えない)。
# 撃った直後は杖を前へ突き出し、倒れると衣がしぼんで杖が倒れる。砲身は無い(弾は体の真ん中から出る)。
import _parts as K
from palette import PALETTE as P

NAMES = ["idle", "walk", "windup", "attack", "hurt", "down"]


def build(kit):
    R = K.m_of(26.0)
    floor = -K.m_of(60.0)
    col = P["e_mauve"]
    pp = K.Puppet(kit)
    body = K.body_ranges(NAMES)
    pp.group("robe", (0, 0, floor))
    pp.part("cone", "skirt", (0.46, 1.2), (0, 0.05, floor), K.dark(col, 0.85), "robe")
    pp.group("upper", (0, 0, 0))
    pp.part("ball", "cape", (R * 0.95, R * 0.8, R * 0.7), (-0.02, 0.02, 0.02), col, "upper")
    pp.part("ball", "hood", (0.22, 0.21, 0.24), (0.02, 0, 0.36), K.dark(col, 0.7), "upper")
    pp.part("ball", "face", (0.12, 0.08, 0.14), (0.1, -0.13, 0.34), P["e_lens"], "upper", line=None)
    pp.part("ball", "eye", (0.035, 0.03, 0.035), (0.14, -0.2, 0.36), K.dark(P["e_trim"], 0.9), "upper", line=None)
    pp.part("ball", "eye_warn", (0.045, 0.04, 0.045), (0.14, -0.2, 0.36), P["warn"], "upper", line=None)
    pp.group("staff", (0.34, -0.18, -0.1), "upper")
    pp.part("cyl", "pole", (0.03, 1.15), (0.34, -0.18, -0.35), P["e_dark"], "staff")
    pp.part("ball", "hand", (0.07, 0.07, 0.07), (0.3, -0.2, -0.1), K.dark(col, 0.9), "staff")
    pp.part("cyl", "cage", (0.13, 0.05), (0.34, -0.18, 0.2), P["e_trim"], "staff")
    pp.part("ball", "orb", (0.1, 0.1, 0.1), (0.34, -0.18, 0.31), K.dark(col, 0.55), "staff")
    pp.part("ball", "orb_warn", (0.12, 0.12, 0.12), (0.34, -0.18, 0.31), P["warn"], "staff")
    K.show_all(pp, ["skirt", "cape", "hood", "face", "pole", "hand", "cage"], body)
    pp.show("eye", K.only(NAMES, ["idle", "walk", "hurt", "down"]))
    pp.show("orb", K.only(NAMES, ["idle", "walk", "hurt", "down"]))
    pp.show("eye_warn", K.only(NAMES, ["windup", "attack"]))
    pp.show("orb_warn", K.only(NAMES, ["windup", "attack"]))

    for f, dz in ((1, 0.0), (5, -0.015), (9, 0.0)):
        pp.pose(f, {"upper": {"off": (0, 0, dz)}, "robe": {"scale": (1 + abs(dz), 1, 1 - abs(dz))}})
    for f, s in ((11, 1), (13, 0), (15, -1), (17, 0), (19, 1)):
        pp.pose(f, {"robe": {"rot": (0, 3 * s, 0)}, "upper": {"rot": (0, -3 * s, 0), "off": (0, 0, 0.01 * abs(s))},
                    "staff": {"rot": (0, 6 * s, 0)}})
    for i, f in enumerate((21, 23, 25, 27, 29)):
        k = i / 4
        g = 1 + 0.5 * k
        pp.pose(f, {"staff": {"off": (-0.05 * k, 0, 0.25 * k), "rot": (0, -10 * k, 0)}, "orb_warn": {"scale": (g, g, g)},
                    "upper": {"rot": (0, -6 * k, 0)}})
    for f, k in ((31, 1.0), (33, 0.5), (35, 0.0)):
        pp.pose(f, {"staff": {"off": (0.12 * k, 0, 0.1 * k), "rot": (0, 35 * k, 0)}, "upper": {"rot": (0, 8 * k, 0)}})
    for f, k in ((41, 1.0), (43, 0.6), (45, 0.2)):
        pp.pose(f, {"upper": {"rot": (0, -18 * k, 0), "off": (-0.05 * k, 0, 0)}, "staff": {"rot": (0, -15 * k, 0)}})
    for i, f in enumerate((51, 53, 55, 57, 59)):
        k = i / 4
        pp.pose(f, {"robe": {"scale": (1 + 0.3 * k, 1, 1 - 0.65 * k)}, "upper": {"off": (-0.05 * k, 0, -0.7 * k), "rot": (0, -30 * k, 0)},
                    "staff": {"rot": (0, 80 * k, 0), "off": (0.1 * k, 0, -0.2 * k)}})
    return K.info(NAMES, (288, 288))
