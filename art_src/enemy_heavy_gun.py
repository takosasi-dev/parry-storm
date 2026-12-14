# 重砲(heavy_gun): 履帯の上の低く広い砲座。動かず、重い弾(見切りでだけ返せる)を撃つ。体力 2。体の球の半径 = 当たりの半径 30 px、床は中心の 60 px 下。右(+X)を向く。
# 予兆は砲座ごと沈んで背の排気口を開き、目と排気口が予兆の黄に光る。撃った直後は大きく後ろへ下がり、倒れると砲塔が外れて履帯の上に落ちる。
# 太い砲身は砲身のコマ(画面が自分の方へ回す)。
import _parts as K
from palette import PALETTE as P

NAMES = ["idle", "windup", "attack", "hurt", "down", "gun", "gun_warn", "gun_fire"]


def build(kit):
    R = K.m_of(30.0)
    floor = -K.m_of(60.0)
    col = P["e_bronze"]
    pp = K.Puppet(kit)
    body = K.body_ranges(NAMES)
    pp.group("track", (0, 0, 0))
    pp.part("box", "tread", (1.3, 0.62, 0.3), (0, 0.04, floor + 0.15), P["e_dark"], "track")
    wheels = []
    for i, x in enumerate((-0.45, -0.15, 0.15, 0.45)):
        pp.part("cyl", f"wheel{i}", (0.1, 0.08), (x, -0.3, floor + 0.15), K.dark(P["e_dark"], 0.7), "track", rot=(90, 0, 0))
        wheels.append(f"wheel{i}")
    pp.part("box", "deck", (1.05, 0.56, 0.22), (0, 0.04, floor + 0.38), K.dark(col, 0.8), "track")
    pp.group("head", (0, 0, 0))
    pp.part("ball", "dome", (R * 1.05, R * 0.95, R * 0.88), (0, 0, 0), col, "head")
    pp.part("box", "brow", (R * 1.3, R * 0.7, R * 0.3), (R * 0.2, -R * 0.35, R * 0.45), K.dark(col, 0.85), "head")
    pp.group("vent", (-R * 0.8, 0.1, R * 0.3), "head")
    pp.part("box", "vent_lid", (0.2, 0.36, 0.08), (-R * 0.85, 0.1, R * 0.6), P["e_trim"], "vent")
    pp.part("box", "vent_hot", (0.16, 0.3, 0.05), (-R * 0.85, 0.1, R * 0.55), P["warn"], "head", line=None)
    K.lens(pp, "eye", (R * 0.55, -R * 0.72, R * 0.05), 0.09, "head", rot=(90, 0, 0),
           ranges_normal=K.only(NAMES, ["idle", "hurt", "down"]), ranges_warn=K.only(NAMES, ["windup", "attack"]))
    K.show_all(pp, ["tread", *wheels, "deck", "dome", "brow", "vent_lid", "eye_rim"], body)
    pp.show("vent_hot", K.only(NAMES, ["windup", "attack"]))
    K.gun_parts(pp, NAMES, 0.78, 0.16, col)

    for f, dz in ((1, 0.0), (5, -0.01), (9, 0.0)):
        pp.pose(f, {"head": {"off": (0, 0, dz)}})
    for i, f in enumerate((21, 23, 25, 27, 29)):
        k = i / 4
        pp.pose(f, {"head": {"off": (0, 0, -0.06 * k), "scale": (1 + 0.04 * k, 1, 1 - 0.05 * k)}, "vent": {"rot": (0, -60 * k, 0)}})
    for f, k in ((31, 1.0), (33, 0.55), (35, 0.15)):
        pp.pose(f, {"head": {"off": (-0.12 * k, 0, 0.03 * k), "rot": (0, -8 * k, 0)}, "track": {"off": (-0.04 * k, 0, 0)},
                    "vent": {"rot": (0, -60 * k, 0)}})
    for f, k in ((41, 1.0), (43, 0.6), (45, 0.2)):
        pp.pose(f, {"head": {"off": (-0.05 * k, 0, 0.02 * k), "rot": (0, -14 * k, 0), "scale": (1 + 0.05 * k, 1, 1 - 0.07 * k)}})
    for i, f in enumerate((51, 53, 55, 57, 59)):
        k = i / 4
        pp.pose(f, {"head": {"off": (-0.3 * k, 0, -0.2 * k), "rot": (0, -70 * k, 0)}, "vent": {"rot": (0, -90 * k, 0)},
                    "track": {"scale": (1, 1, 1 - 0.15 * k)}})
    for f in (61, 63, 65):
        pp.pose(f)
    return K.info(NAMES, (320, 288))
