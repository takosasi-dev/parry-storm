# 区域 2 のボス 霧の渡り鳥(boss_2): 霧の中を左右に渡る機械の鳥。羽ばたきながら宙を往復し、分かれる弾・大玉・赤を混ぜて撃つ。
# 体の円の半径 = 当たりの半径 50 px。右(+X)を向く(往復の向きで左右を返す)。待機は羽ばたき。予兆は両の羽を高く上げて止め、くちばしを開き、目と胸の灯が予兆の黄に光る。
# 撃った直後は羽を打ち下ろし、傷は傾き、倒れると羽をたたんで落ちる。砲身は無い(弾は胴の真ん中から出る)。
import _parts as K
from palette import PALETTE as P

NAMES = ["idle", "windup", "attack", "hurt", "down"]


def build(kit):
    R = K.m_of(50.0)
    col = P["b2"]
    wing = P["b2_wing"]
    pp = K.Puppet(kit)
    body = K.body_ranges(NAMES)
    warn = K.only(NAMES, ["windup", "attack"])
    calm = K.only(NAMES, ["idle", "hurt", "down"])
    parts = []
    # 奥の羽(先に作る。暗い)
    for side, y, k in (("f", 0.35, 0.78), ("n", -0.5, 1.0)):
        g = f"wing_{side}"
        pp.group(g, (-R * 0.1, y, R * 0.3))
        pp.part("box", f"{g}_a", (R * 1.25, 0.08, R * 0.5), (-R * 0.7, y, R * 0.3), K.dark(wing, k), g)
        pp.part("box", f"{g}_b", (R * 0.9, 0.06, R * 0.32), (-R * 1.45, y, R * 0.42), K.dark(wing, k * 0.9), g, rot=(0, -14, 0))
        pp.part("box", f"{g}_c", (R * 0.6, 0.05, R * 0.18), (-R * 1.15, y - 0.02, R * 0.05), K.dark(col, k * 0.9), g, rot=(0, 10, 0))
        parts += [f"{g}_a", f"{g}_b", f"{g}_c"]
        if side == "f":
            pp.group("torso", (0, 0, 0))
            pp.part("ball", "hull", (R * 1.15, R * 0.75, R * 0.78), (0, 0, 0), col, "torso")
            pp.part("ball", "chest", (R * 0.6, R * 0.35, R * 0.5), (R * 0.45, -R * 0.45, -R * 0.15), K.dark(col, 0.8), "torso")
            pp.part("cone", "tail", (R * 0.35, R * 0.9), (-R * 0.95, 0, -R * 0.05), K.dark(wing, 0.9), "torso", rot=(0, -100, 0))
            pp.group("head", (R * 0.95, 0, R * 0.35), "torso")
            pp.part("ball", "skull", (R * 0.38, R * 0.34, R * 0.36), (R * 1.0, 0, R * 0.38), col, "head")
            pp.part("cone", "beak", (R * 0.16, R * 0.55), (R * 1.28, -0.02, R * 0.38), P["e_trim"], "head", rot=(0, 95, 0))
            pp.group("jaw", (R * 1.2, -0.02, R * 0.3), "head")
            pp.part("cone", "beak_low", (R * 0.1, R * 0.4), (R * 1.22, -0.02, R * 0.3), K.dark(P["e_trim"], 0.8), "jaw", rot=(0, 100, 0))
            K.lens(pp, "eye", (R * 1.12, -R * 0.28, R * 0.48), 0.08, "head", rot=(90, 0, 0), ranges_normal=calm, ranges_warn=warn)
            pp.part("ball", "lamp", (0.08, 0.05, 0.08), (R * 0.55, -R * 0.78, -R * 0.1), K.dark(P["e_trim"], 0.8), "torso", line=None)
            pp.part("ball", "lamp_w", (0.1, 0.06, 0.1), (R * 0.55, -R * 0.78, -R * 0.1), P["warn"], "torso", line=None)
            for c, x in (("a", 0.15), ("b", -0.15)):
                pp.part("box", f"claw_{c}", (0.08, 0.08, 0.22), (x, -0.1 if c == "a" else 0.1, -R * 0.8), P["e_dark"], "torso", rot=(0, 25, 0))
                parts.append(f"claw_{c}")
            parts += ["hull", "chest", "tail", "skull", "beak", "beak_low", "eye_rim"]
    K.show_all(pp, parts, body)
    pp.show("lamp", calm)
    pp.show("lamp_w", warn)

    def flap(a):
        return {"wing_n": {"rot": (0, a, 0)}, "wing_f": {"rot": (0, a - 8, 0)}}

    for f, a, dz in ((1, 30, -0.03), (3, 0, 0.0), (5, -28, 0.04), (7, 0, 0.0), (9, 30, -0.03)):
        pp.pose(f, {**flap(a), "torso": {"off": (0, 0, dz)}})
    for i, f in enumerate((21, 23, 25, 27, 29)):
        k = i / 4
        pp.pose(f, {**flap(30 + 25 * k), "jaw": {"rot": (0, 25 * k, 0)}, "torso": {"rot": (0, -6 * k, 0), "off": (0, 0, -0.04 * k)}})
    for f, k in ((31, 1.0), (33, 0.5), (35, 0.0)):
        pp.pose(f, {**flap(-35 * k), "jaw": {"rot": (0, 25 * k, 0)}, "torso": {"off": (0, 0, 0.06 * k)}})
    for f, k in ((41, 1.0), (43, 0.6), (45, 0.2)):
        pp.pose(f, {**flap(10), "torso": {"rot": (0, 18 * k, 0), "off": (-0.08 * k, 0, 0)}, "head": {"rot": (0, -15 * k, 0)}})
    for i, f in enumerate((51, 53, 55, 57, 59)):
        k = i / 4
        pp.pose(f, {**flap(-20 - 30 * k), "torso": {"rot": (0, 55 * k, 0), "off": (-0.1 * k, 0, -0.5 * k * k)},
                    "wing_n": {"rot": (0, -50 * k, 0), "off": (0, 0, -0.5 * k * k)}, "wing_f": {"rot": (0, -60 * k, 0), "off": (0, 0, -0.5 * k * k)},
                    "head": {"rot": (0, 30 * k, 0)}})
    return K.info(NAMES, (480, 480))
