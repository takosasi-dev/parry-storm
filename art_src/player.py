# 自分(弾き返す人)の形・骨・動き(待機・走る・弾く・跳ぶ・転がる・空振り・被弾)。render.py が build(kit) を呼ぶ。右(+X)を向く。左向きは Godot の flip_h。
# 部品は丸と角の丸い箱で、骨に親子付けする(重みは使わない)。手前(-Y)の手足は明るく、奥(+Y)は少し暗い。手前の腕が弾く腕(籠手)。
# 写し元: knock-chain の art_src/player.py(コミット 242bcba)。服・籠手・襟巻きと、殴るの代わりに弾くの動きにした。
from palette import PALETTE as P

NEAR, FAR = -0.2, 0.2  # 手前と奥の手足の奥行き(m)

BONES = [
    ("hips", None, (0, 0.92), (0, 1.02), 0),
    ("spine", "hips", (0, 1.02), (0, 1.42), 0),
    ("head", "spine", (0, 1.46), (0, 1.72), 0),
    ("scarf", "spine", (-0.06, 1.44), (-0.4, 1.44), 0.12),  # 横向きの骨。+ で先が上がる
    ("arm_n", "spine", (0, 1.38), (0, 1.12), NEAR),
    ("fore_n", "arm_n", (0, 1.12), (0, 0.88), NEAR),
    ("arm_f", "spine", (0, 1.38), (0, 1.12), FAR),
    ("fore_f", "arm_f", (0, 1.12), (0, 0.88), FAR),
    ("thigh_n", "hips", (0, 0.92), (0, 0.5), NEAR / 2),
    ("shin_n", "thigh_n", (0, 0.5), (0, 0.1), NEAR / 2),
    ("thigh_f", "hips", (0, 0.92), (0, 0.5), FAR / 2),
    ("shin_f", "thigh_f", (0, 0.5), (0, 0.1), FAR / 2),
]


def _dark(hexcol, k=0.78):
    h = hexcol.lstrip("#")
    return "#" + "".join(f"{round(int(h[i:i + 2], 16) * k):02X}" for i in (0, 2, 4))


def build(kit):
    rig = kit.Rig(BONES)
    s = kit.shape
    # 胴と頭。上着は胴と、腰から下の裾の 2 つ
    rig.attach(s("box", "pelvis", (0.36, 0.34, 0.2), (0, 0, 0.95), P["pants"]), "hips")
    rig.attach(s("box", "skirt", (0.42, 0.4, 0.3), (-0.02, 0, 0.88), P["coat"]), "hips")
    rig.attach(s("box", "torso", (0.42, 0.38, 0.48), (0.01, 0, 1.22), P["coat"]), "spine")
    rig.attach(s("ball", "collar", (0.17, 0.2, 0.07), (0.0, 0, 1.45), P["scarf"]), "spine")
    rig.attach(s("box", "scarf_tail", (0.32, 0.06, 0.1), (-0.22, 0.12, 1.44), P["scarf"]), "scarf")
    rig.attach(s("ball", "head", (0.19, 0.18, 0.19), (0.02, 0, 1.6), P["skin"]), "head")
    rig.attach(s("ball", "hair", (0.21, 0.19, 0.13), (-0.03, 0, 1.71), P["hair"]), "head")
    rig.attach(s("ball", "eye", (0.025, 0.02, 0.045), (0.17, -0.07, 1.62), P["eye"], line=None), "head")
    # 手足(奥を先に。手前ほど明るい)。前腕は籠手
    for side, y in (("f", FAR), ("n", NEAR)):
        coat = P["coat"] if side == "n" else _dark(P["coat"])
        pants = P["pants"] if side == "n" else _dark(P["pants"])
        bracer = P["bracer"] if side == "n" else _dark(P["bracer"])
        skin = P["skin"] if side == "n" else _dark(P["skin"])
        rig.attach(s("box", f"uarm_{side}", (0.13, 0.13, 0.28), (0, y, 1.25), coat), f"arm_{side}")
        rig.attach(s("box", f"farm_{side}", (0.15, 0.15, 0.22), (0, y, 1.0), bracer), f"fore_{side}")
        rig.attach(s("ball", f"hand_{side}", (0.09, 0.08, 0.09), (0.01, y, 0.85), skin), f"fore_{side}")
        rig.attach(s("box", f"thigh_{side}", (0.17, 0.16, 0.4), (0, y / 2, 0.72), pants), f"thigh_{side}")
        rig.attach(s("box", f"shin_{side}", (0.14, 0.14, 0.36), (0, y / 2, 0.3), pants), f"shin_{side}")
        rig.attach(s("box", f"shoe_{side}", (0.26, 0.16, 0.12), (0.06, y / 2, 0.06), P["shoe"]), f"shin_{side}")

    # 待機(1〜24): 弾く腕を前に上げて構え、小さく上下。襟巻きは垂れて揺れる
    guard = {"spine": 6, "head": -4, "arm_n": 35, "fore_n": 85, "arm_f": 15, "fore_f": 60,
             "thigh_n": 16, "shin_n": -20, "thigh_f": -12, "shin_f": -10}
    for f, bob, sc in ((1, 0.0, -55), (7, -0.025, -48), (13, 0.0, -55), (19, -0.025, -48), (25, 0.0, -55)):
        rig.pose(f, {**guard, "scarf": sc}, offset=(0, bob - 0.03))
    # 走る(31〜46): 2 歩で 1 周。襟巻きは後ろへなびく
    stride = [
        (31, 30, -45, -25, -5, 0.0, -40, 50, 5),
        (35, 5, -90, -5, -40, 0.04, -10, 10, 15),
        (39, -30, -5, 30, -45, 0.0, 50, -40, 5),
        (43, -5, -40, 5, -90, 0.04, 10, -10, 15),
        (47, 30, -45, -25, -5, 0.0, -40, 50, 5),
    ]
    for f, tn, sn, tf, sf, up, an, af, sc in stride:
        rig.pose(f, {"spine": 14, "head": -10, "thigh_n": tn, "shin_n": sn, "thigh_f": tf, "shin_f": sf,
                     "arm_n": an, "fore_n": 80, "arm_f": af, "fore_f": 80, "scarf": sc}, offset=(0, up - 0.02))
    # 弾く(51〜68): 引く → 籠手を前へ払う(55 に印 parry)→ 止め → 構えに戻る
    legs = {"thigh_n": 16, "shin_n": -20, "thigh_f": -12, "shin_f": -10}
    rig.pose(51, {**guard, "scarf": -55}, offset=(0, -0.03))
    rig.pose(53, {**legs, "spine": -6, "head": 2, "arm_n": -25, "fore_n": 115, "arm_f": 20, "fore_f": 70, "scarf": -45},
             offset=(-0.04, -0.05))
    rig.pose(55, {"spine": 16, "head": -12, "arm_n": 122, "fore_n": 14, "arm_f": -25, "fore_f": 55,
                  "thigh_n": 38, "shin_n": -18, "thigh_f": -22, "shin_f": -6, "scarf": 10}, offset=(0.1, -0.08))
    rig.pose(59, {"spine": 14, "head": -10, "arm_n": 114, "fore_n": 18, "arm_f": -20, "fore_f": 60,
                  "thigh_n": 36, "shin_n": -20, "thigh_f": -20, "shin_f": -6, "scarf": 0}, offset=(0.09, -0.08))
    rig.pose(63, {**legs, "spine": 10, "head": -6, "arm_n": 70, "fore_n": 50, "arm_f": 0, "fore_f": 60, "scarf": -30},
             offset=(0.04, -0.05))
    rig.pose(69, {**guard, "scarf": -55}, offset=(0, -0.03))

    # 跳ぶ(71・73・75、Phase 1): 上る(膝を上げ腕を振り上げる)・頂上(縮こまる)・落ちる(脚を伸ばす)。画面は速さでコマを選ぶ
    rig.pose(71, {"spine": 8, "head": -6, "arm_n": 140, "fore_n": 25, "arm_f": 115, "fore_f": 30,
                  "thigh_n": 75, "shin_n": -105, "thigh_f": 15, "shin_f": -55, "scarf": -70}, offset=(0, 0.02))
    rig.pose(73, {"spine": 14, "head": -8, "arm_n": 95, "fore_n": 45, "arm_f": 80, "fore_f": 50,
                  "thigh_n": 55, "shin_n": -85, "thigh_f": 35, "shin_f": -75, "scarf": -20}, offset=(0, 0.02))
    rig.pose(75, {"spine": 4, "head": -2, "arm_n": 60, "fore_n": 40, "arm_f": 40, "fore_f": 40,
                  "thigh_n": 25, "shin_n": -25, "thigh_f": -10, "shin_f": -20, "scarf": 35}, offset=(0, 0.0))
    # 転がる(81〜96、Phase 1): 体を丸めて前へ 1 回転する。根の骨(腰)を 45 度ずつ回し、腰を下げる
    tuck = {"spine": 55, "head": -25, "arm_n": 80, "fore_n": 70, "arm_f": 70, "fore_f": 70,
            "thigh_n": 115, "shin_n": -140, "thigh_f": 105, "shin_f": -140, "scarf": 20}
    for k in range(9):
        rig.pose(81 + 2 * k, {**tuck, "hips": 45 * k}, offset=(0.12, -0.14))
    # 空振り(101〜107、Phase 5): 籠手を振り切って前へつんのめり、腕が下がったまま体勢を立て直す(空振りの硬直の間)
    rig.pose(101, {"spine": 24, "head": -14, "arm_n": 100, "fore_n": 8, "arm_f": -30, "fore_f": 40,
                   "thigh_n": 45, "shin_n": -30, "thigh_f": -28, "shin_f": -8, "scarf": 25}, offset=(0.12, -0.1))
    rig.pose(103, {"spine": 30, "head": -6, "arm_n": 60, "fore_n": 10, "arm_f": -20, "fore_f": 30,
                   "thigh_n": 40, "shin_n": -34, "thigh_f": -24, "shin_f": -10, "scarf": 5}, offset=(0.1, -0.12))
    rig.pose(105, {"spine": 26, "head": 0, "arm_n": 30, "fore_n": 20, "arm_f": -5, "fore_f": 30,
                   "thigh_n": 32, "shin_n": -30, "thigh_f": -18, "shin_f": -12, "scarf": -20}, offset=(0.07, -0.1))
    rig.pose(107, {"spine": 18, "head": -2, "arm_n": 20, "fore_n": 40, "arm_f": 5, "fore_f": 40,
                   "thigh_n": 24, "shin_n": -26, "thigh_f": -14, "shin_f": -12, "scarf": -40}, offset=(0.04, -0.07))
    # 被弾(111〜115、Phase 5): 後ろへのけぞり、腕が跳ね上がる。被弾の止めの間は 2 コマ目で止める(画面が選ぶ)
    rig.pose(111, {"spine": -10, "head": 10, "arm_n": 20, "fore_n": 60, "arm_f": 0, "fore_f": 50,
                   "thigh_n": 10, "shin_n": -25, "thigh_f": -20, "shin_f": -15, "scarf": -60}, offset=(-0.05, -0.05))
    rig.pose(113, {"spine": -24, "head": 22, "arm_n": -40, "fore_n": 50, "arm_f": -60, "fore_f": 40,
                   "thigh_n": 25, "shin_n": -45, "thigh_f": -30, "shin_f": -20, "scarf": 30}, offset=(-0.12, -0.1))
    rig.pose(115, {"spine": -14, "head": 12, "arm_n": 0, "fore_n": 70, "arm_f": -20, "fore_f": 60,
                   "thigh_n": 20, "shin_n": -35, "thigh_f": -22, "shin_f": -18, "scarf": 0}, offset=(-0.08, -0.08))

    return {
        "size_px": (288, 288),
        "center_m": (0.15, 1.0),  # 画の中心。足元(0, 0)は下から 24 px
        "pivot_m": (0.0, 0.0),
        "animations": {
            "idle": {"start": 1, "end": 24, "step": 2, "loop": True},
            "run": {"start": 31, "end": 46, "step": 2, "loop": True},
            "parry": {"start": 51, "end": 68, "step": 2, "loop": False, "marks": {"parry": 55}},
            "jump": {"start": 71, "end": 76, "step": 2, "loop": False},
            "roll": {"start": 81, "end": 96, "step": 2, "loop": False},
            "whiff": {"start": 101, "end": 107, "step": 2, "loop": False},
            "hurt": {"start": 111, "end": 115, "step": 2, "loop": False},
        },
    }
