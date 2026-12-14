# 砲台(turret): 床から伸びる柱の上の丸い砲塔。動かず、白い弾を撃つ。体の球の半径 = 当たりの半径 26 px、床は中心の 54 px 下。右(+X)を向く。
# 予兆は身を沈めて両脇の放熱板を開き、目が予兆の黄に光る。撃った直後は後ろへ跳ね、傷は後ろへ傾く、倒れると砲塔が外れて落ちる。
# 砲身は別のコマ(gun・gun_warn・gun_fire)で、画面が自分の方へ回して重ねる(弾の飛ぶ向きが読める)。
import _parts as K
from palette import PALETTE as P

NAMES = ["idle", "windup", "attack", "hurt", "down", "gun", "gun_warn", "gun_fire"]


def build(kit):
    R = K.m_of(26.0)
    floor = -K.m_of(54.0)
    col = P["e_steel"]
    pp = K.Puppet(kit)
    body = K.body_ranges(NAMES)
    pp.group("stand", (0, 0, 0))
    pp.part("box", "base", (0.78, 0.5, 0.14), (0, 0.05, floor + 0.07), P["e_dark"], "stand")
    pp.part("cyl", "column", (0.13, 0.62), (0, 0.05, floor + 0.38), K.dark(col, 0.8), "stand")
    pp.group("head", (0, 0, 0))
    pp.part("ball", "dome", (R, R * 0.92, R * 0.95), (0, 0, 0), col, "head")
    pp.part("cyl", "band", (R * 1.03, 0.1), (0, 0, -R * 0.25), K.dark(col, 0.85), "head")
    for side, x in (("b", -1), ("f", 1)):
        pp.group(f"fin_{side}", (x * R * 0.8, 0.0, R * 0.1), "head")
        pp.part("box", f"fin_{side}_p", (0.08, 0.3, 0.3), (x * R * 0.95, 0.0, R * 0.15), P["e_trim"], f"fin_{side}")
    pp.part("box", "antenna", (0.04, 0.04, 0.26), (-R * 0.35, 0.05, R * 1.0), P["e_dark"], "head")
    K.lens(pp, "eye", (R * 0.35, -R * 0.82, R * 0.12), 0.1, "head", rot=(90, 0, 0),
           ranges_normal=K.only(NAMES, ["idle", "hurt", "down"]), ranges_warn=K.only(NAMES, ["windup", "attack"]))
    for n in ("base", "column", "dome", "band", "fin_b_p", "fin_f_p", "antenna", "eye_rim"):
        pp.show(n, body)
    # 砲身(体の中心から +X へ)。砲身のコマだけで見せる
    pp.group("gun", (0, 0, 0))
    pp.part("cyl", "barrel", (0.1, 0.62), (0.36, -0.06, 0), K.dark(col, 0.72), "gun", rot=(0, 90, 0))
    pp.part("cyl", "muzzle", (0.135, 0.1), (0.68, -0.06, 0), P["e_dark"], "gun", rot=(0, 90, 0))
    pp.part("ball", "glow", (0.1, 0.1, 0.1), (0.75, -0.12, 0), P["warn"], "gun", line=None)
    pp.part("cone", "flash", (0.12, 0.3), (0.74, -0.12, 0), P["warn"], "gun", line=P["line"], rot=(0, 90, 0))
    for n in ("barrel", "muzzle"):
        pp.show(n, K.only(NAMES, K.GUNS))
    pp.show("glow", K.only(NAMES, ["gun_warn"]))
    pp.show("flash", K.only(NAMES, ["gun_fire"]))

    for f, dz in ((1, 0.0), (5, 0.012), (9, 0.0)):
        pp.pose(f, {"head": {"off": (0, 0, dz)}, "antenna": {"rot": (0, 6 * (dz / 0.012), 0)}})
    # 予兆: 身を沈めて放熱板を開いていく(残り tick で画面がコマを選ぶ)
    for i, f in enumerate((21, 23, 25, 27, 29)):
        k = i / 4
        pp.pose(f, {"head": {"off": (0, 0, -0.05 * k), "scale": (1 + 0.05 * k, 1, 1 - 0.05 * k)},
                    "fin_b": {"rot": (0, -50 * k, 0)}, "fin_f": {"rot": (0, 50 * k, 0)}})
    for f, k in ((31, 1.0), (33, 0.5), (35, 0.0)):
        pp.pose(f, {"head": {"off": (-0.06 * k, 0, 0.05 * k), "rot": (0, -10 * k, 0)}, "fin_b": {"rot": (0, -50 * k, 0)},
                    "fin_f": {"rot": (0, 50 * k, 0)}})
    for f, k in ((41, 1.0), (43, 0.6), (45, 0.2)):
        pp.pose(f, {"head": {"off": (-0.05 * k, 0, -0.02 * k), "rot": (0, -18 * k, 0), "scale": (1 + 0.06 * k, 1, 1 - 0.08 * k)}})
    for i, f in enumerate((51, 53, 55, 57, 59)):
        k = i / 4
        pp.pose(f, {"head": {"off": (-0.35 * k, 0, -0.55 * k * k + 0.15 * k), "rot": (0, -110 * k, 0)},
                    "stand": {"scale": (1, 1, 1 - 0.25 * k), "off": (0, 0, floor * 0.25 * k * 0.4)},
                    "fin_b": {"rot": (0, -70 * k, 0)}, "fin_f": {"rot": (0, 30 * k, 0)}})
    for f in (61, 63, 65):
        pp.pose(f)
    return K.info(NAMES, (288, 288))
