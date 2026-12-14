# 区域 1 のボス 嵐の番人(boss_1): 宙に据わる丸い番兵。胴の帯と、上下の風見の羽。動かず、3 方向・5 方向の白・赤・重い・分かれる弾を撃つ。
# 体の球の半径 = 当たりの半径 56 px(balance の ENEMY_RADIUS)。右(+X)を向く。予兆は上下の羽を開き、大きな目と帯の灯が予兆の黄に光る。
# 撃った直後は後ろへ跳ね、傷は傾き、倒れると帯が外れて胴が落ちる。4 本の砲口は砲身のコマ(画面が自分の方へ回す。1 本が自分を指す)。
import _parts as K
from palette import PALETTE as P

NAMES = ["idle", "windup", "attack", "hurt", "down", "gun", "gun_warn", "gun_fire"]


def build(kit):
    R = K.m_of(56.0)
    col = P["b1"]
    pp = K.Puppet(kit)
    body = K.body_ranges(NAMES)
    warn = K.only(NAMES, ["windup", "attack"])
    calm = K.only(NAMES, ["idle", "hurt", "down"])
    pp.group("core", (0, 0, 0))
    pp.part("ball", "shell", (R, R * 0.92, R), (0, 0, 0), col, "core")
    pp.part("ball", "face", (R * 0.62, R * 0.3, R * 0.62), (R * 0.12, -R * 0.72, R * 0.05), K.dark(col, 0.7), "core")
    K.lens(pp, "eye", (R * 0.18, -R * 0.98, R * 0.08), 0.2, "core", rot=(90, 0, 0), ranges_normal=calm, ranges_warn=warn)
    pp.group("band", (0, 0, 0), "core")
    pp.part("cyl", "belt", (R * 1.1, R * 0.26), (0, 0, -R * 0.08), K.dark(col, 0.78), "band")
    lamps, lamps_w = [], []
    for i, x in enumerate((-0.8, -0.4, 0.4, 0.8)):
        n = f"lamp{i}"
        at = (x * R, -R * 1.02 * (1 - (x * x) * 0.45), -R * 0.08)
        pp.part("ball", n, (0.07, 0.05, 0.07), at, K.dark(P["e_trim"], 0.8), "band", line=None)
        pp.part("ball", n + "w", (0.085, 0.06, 0.085), at, P["warn"], "band", line=None)
        lamps.append(n)
        lamps_w.append(n + "w")
    vanes = []
    for side, z, rx in (("t", 1, 0), ("u", -1, 180)):
        pp.group(f"vane_{side}", (0, 0, z * R * 0.85), "core")
        pp.part("cone", f"vane_{side}_c", (R * 0.32, R * 0.6), (0, 0, z * R * 0.85), K.dark(col, 0.9), f"vane_{side}", rot=(rx, 0, 0))
        for k, x in (("a", -1), ("b", 1)):
            n = f"vane_{side}_{k}"
            pp.part("box", n, (R * 0.55, 0.06, R * 0.16), (x * R * 0.42, 0.05, z * R * 0.98), P["e_trim"], f"vane_{side}", rot=(0, x * z * 28, 0))
            vanes.append(n)
        vanes.append(f"vane_{side}_c")
    K.show_all(pp, ["shell", "face", "eye_rim", "belt", *vanes], body)
    K.show_all(pp, lamps, calm)
    K.show_all(pp, lamps_w, warn)
    # 砲口 4 本(1 本が自分を指す長い物、他は 90 度ずつ)
    pp.group("gun", (0, 0, 0))
    ports = []
    for i, (deg, length) in enumerate(((0, 1.45), (90, 1.2), (180, 1.2), (270, 1.2))):
        g = f"port{i}_g"
        pp.group(g, (0, 0, 0), "gun")
        pp.objs[g].rotation_euler = (0, -0.0174533 * deg, 0)
        pp.rest[g] = (pp.rest[g][0], (0, -0.0174533 * deg, 0), pp.rest[g][2])
        n = f"port{i}"
        pp.part("cyl", n, (0.13, R * (length - 0.7)), (R * (length + 0.7) / 2, -0.12, 0), K.dark(col, 0.65), g, rot=(0, 90, 0))
        pp.part("cyl", n + "m", (0.17, 0.1), (R * length, -0.12, 0), P["e_dark"], g, rot=(0, 90, 0))
        ports += [n, n + "m"]
    pp.part("ball", "glow", (0.13, 0.13, 0.13), (R * 1.45 + 0.08, -0.2, 0), P["warn"], "port0_g", line=None)
    pp.part("cone", "flash", (0.16, 0.42), (R * 1.45 + 0.06, -0.2, 0), P["warn"], "port0_g", rot=(0, 90, 0))
    K.show_all(pp, ports, K.only(NAMES, K.GUNS))
    pp.show("glow", K.only(NAMES, ["gun_warn"]))
    pp.show("flash", K.only(NAMES, ["gun_fire"]))

    for f, dz in ((1, 0.0), (5, 0.03), (9, 0.0)):
        pp.pose(f, {"core": {"off": (0, 0, dz)}, "vane_t": {"rot": (0, 4 * dz / 0.03, 0)}, "vane_u": {"rot": (0, -4 * dz / 0.03, 0)}})
    for i, f in enumerate((21, 23, 25, 27, 29)):
        k = i / 4
        pp.pose(f, {"core": {"scale": (1 + 0.05 * k, 1, 1 - 0.04 * k)}, "vane_t": {"off": (0, 0, 0.18 * k), "scale": (1 + 0.3 * k, 1, 1)},
                    "vane_u": {"off": (0, 0, -0.18 * k), "scale": (1 + 0.3 * k, 1, 1)}})
    for f, k in ((31, 1.0), (33, 0.5), (35, 0.0)):
        pp.pose(f, {"core": {"off": (-0.1 * k, 0, 0.02 * k), "rot": (0, -6 * k, 0)}, "vane_t": {"off": (0, 0, 0.18 * k)},
                    "vane_u": {"off": (0, 0, -0.18 * k)}})
    for f, k in ((41, 1.0), (43, 0.6), (45, 0.2)):
        pp.pose(f, {"core": {"rot": (0, -16 * k, 0), "off": (-0.08 * k, 0, 0), "scale": (1 + 0.04 * k, 1, 1 - 0.05 * k)}})
    for i, f in enumerate((51, 53, 55, 57, 59)):
        k = i / 4
        pp.pose(f, {"core": {"off": (-0.2 * k, 0, -0.55 * k * k), "rot": (0, -70 * k, 0)},
                    "band": {"off": (0.3 * k, 0, -0.4 * k), "rot": (0, 25 * k, 0)},
                    "vane_t": {"off": (-0.4 * k, 0, 0.5 * k), "rot": (0, -60 * k, 0)}, "vane_u": {"off": (0.4 * k, 0, -0.2 * k)}})
    for f in (61, 63, 65):
        pp.pose(f)
    return K.info(NAMES, (400, 400))
