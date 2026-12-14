# 分裂機(splitter): 宙に浮く菱形の機械。上下に揺れながら、分かれる弾を撃つ。体の半径 = 当たりの半径 22 px(宙に浮くので床は無い)。右(+X)を向く。
# 待機は左右の羽を小さくはばたかせ、頭の回し羽が回る。予兆は羽を大きく広げ、胴の帯と目が予兆の黄に光る。
# 撃った直後は上へ跳ね、傷は傾き、倒れると羽が外れて下へ落ちる。砲身は無い(弾は胴の真ん中から出る)。
import _parts as K
from palette import PALETTE as P

NAMES = ["idle", "windup", "attack", "hurt", "down"]


def build(kit):
    R = K.m_of(22.0)
    col = P["e_violet"]
    pp = K.Puppet(kit)
    body = K.body_ranges(NAMES)
    pp.group("core", (0, 0, 0))
    pp.part("cone", "top", (R * 0.95, R * 1.15), (0, 0, 0), col, "core")
    pp.part("cone", "bottom", (R * 0.95, R * 1.15), (0, 0, 0), K.dark(col, 0.8), "core", rot=(180, 0, 0))
    pp.part("cyl", "band", (R * 1.0, 0.12), (0, 0, 0), K.dark(col, 0.65), "core")
    pp.part("cyl", "band_warn", (R * 1.04, 0.1), (0, 0, 0), P["warn"], "core", line=None)
    pp.part("box", "mast", (0.04, 0.04, 0.18), (0, 0, R * 1.2), P["e_dark"], "core")
    pp.group("rotor", (0, 0, R * 1.32), "core")
    pp.part("box", "blade", (0.46, 0.06, 0.03), (0, 0, R * 1.32), P["e_trim"], "rotor")
    wings = []
    for side, x in (("b", -1), ("f", 1)):
        pp.group(f"wing_{side}", (x * R * 0.8, 0.05, 0.02), "core")
        pp.part("box", f"wing_{side}_p", (0.32, 0.05, 0.16), (x * (R * 0.8 + 0.15), 0.05, 0.02), K.dark(col, 0.9), f"wing_{side}")
        wings.append(f"wing_{side}_p")
    K.lens(pp, "eye", (R * 0.3, -R * 0.72, R * 0.18), 0.075, "core", rot=(90, 0, 0),
           ranges_normal=K.only(NAMES, ["idle", "hurt", "down"]), ranges_warn=K.only(NAMES, ["windup", "attack"]))
    K.show_all(pp, ["top", "bottom", "band", "mast", "blade", *wings, "eye_rim"], body)
    pp.show("band_warn", K.only(NAMES, ["windup", "attack"]))

    for f, a, spin in ((1, 0, 0), (3, 10, 45), (5, 0, 90), (7, -10, 135), (9, 0, 180)):
        pp.pose(f, {"wing_f": {"rot": (0, -a, 0)}, "wing_b": {"rot": (0, a, 0)}, "rotor": {"rot": (0, 0, spin)}})
    for i, f in enumerate((21, 23, 25, 27, 29)):
        k = i / 4
        pp.pose(f, {"wing_f": {"rot": (0, -40 * k, 0)}, "wing_b": {"rot": (0, 40 * k, 0)}, "core": {"scale": (1 + 0.06 * k, 1, 1 - 0.04 * k)},
                    "rotor": {"rot": (0, 0, 90 * i)}})
    for f, k in ((31, 1.0), (33, 0.5), (35, 0.0)):
        pp.pose(f, {"core": {"off": (-0.03 * k, 0, 0.06 * k)}, "wing_f": {"rot": (0, -40 * k, 0)}, "wing_b": {"rot": (0, 40 * k, 0)}})
    for f, k in ((41, 1.0), (43, 0.6), (45, 0.2)):
        pp.pose(f, {"core": {"rot": (0, -25 * k, 0), "off": (-0.04 * k, 0, 0)}, "wing_f": {"rot": (0, 25 * k, 0)}})
    for i, f in enumerate((51, 53, 55, 57, 59)):
        k = i / 4
        pp.pose(f, {"core": {"off": (-0.1 * k, 0, -0.5 * k * k), "rot": (0, -120 * k, 0)},
                    "wing_f": {"off": (0.25 * k, 0, -0.3 * k), "rot": (0, 60 * k, 0)}, "wing_b": {"off": (-0.25 * k, 0, -0.2 * k), "rot": (0, -50 * k, 0)}})
    return K.info(NAMES, (256, 256))
