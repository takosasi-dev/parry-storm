# 面の奥の背景(区域ごとに 1 枚。FR-24)。1280x720 を 1 倍で描き、面の画面がカメラの BG_PARALLAX 倍の速さで横に流して並べる(視差の層)。
# 横につないでも継ぎ目が出ないように、左右の端をまたぐ物は 1 画面ぶんずらした写しも置く。遊びの物より暗く・彩度を下げ、輪郭を描かない。
# 区域 1 嵐の入口(曇った草原と風の柱)・2 霧の谷(針葉樹と霧の帯)・3 砂の砦(砂丘と崩れた壁)・4 嵐の目(渦の雲と浮く岩)。座標は m(1 m = 120 px、左下が原点)。
import math

import _parts as K
from palette import PALETTE as P

W, H = 1280 / 120, 720 / 120
FRAMES = {"a1": 1, "a2": 3, "a3": 5, "a4": 7}


def build(kit):
    pp = K.Puppet(kit)
    made = {a: [] for a in FRAMES}
    count = [0]

    def put(area, kind, size, loc, col, rot=(0, 0, 0), half=None):
        """物を置く。half(横の半分の幅 m)が端をまたげば、W ずらした写しも置く(横につないだ時の継ぎ目を消す)。"""
        h = half if half is not None else (size[0] if kind in ("ball", "cyl", "cone") else size[0] / 2)
        xs = [loc[0]]
        if loc[0] - h < 0:
            xs.append(loc[0] + W)
        if loc[0] + h > W:
            xs.append(loc[0] - W)
        for x in xs:
            count[0] += 1
            n = f"{area}_{count[0]}"
            pp.part(kind, n, size, (x, loc[1], loc[2]), col, line=None, rot=rot)
            made[area].append(n)

    # 区域 1: 曇った空・低い雲・遠い丘・風で傾いた柱と柵
    put("a1", "box", (W * 1.2, 0.2, H * 1.2), (W / 2, 12.0, H / 2), P["bg1_sky"], half=0)
    put("a1", "box", (W * 1.2, 0.1, 1.2), (W / 2, 11.8, 2.2), K.blend(P["bg1_sky"], P["bg1_far"], 0.5), half=0)
    for i, (x, z, s) in enumerate(((1.0, 5.3, 1.6), (3.8, 5.6, 2.2), (6.6, 5.2, 1.8), (9.2, 5.5, 2.0))):
        put("a1", "ball", (s, 0.3, s * 0.32), (x, 11.0, z), K.blend(P["bg1_far"], P["bg1_near"], 0.4))
        put("a1", "ball", (s * 0.7, 0.3, s * 0.25), (x + s * 0.5, 10.9, z - 0.25), P["bg1_far"])
    for i, (x, s) in enumerate(((0.8, 2.6), (4.2, 3.2), (7.4, 2.4), (9.9, 2.8))):
        put("a1", "ball", (s, 0.4, s * 0.45), (x, 10.0, 0.9), P["bg1_far"])
    for i, (x, s) in enumerate(((2.4, 2.0), (6.0, 2.6), (9.0, 1.8))):
        put("a1", "ball", (s, 0.4, s * 0.32), (x, 9.0, 0.6), P["bg1_near"])
    put("a1", "box", (0.32, 0.3, 2.4), (8.1, 10.2, 1.8), K.dark(P["bg1_far"], 0.85))  # 遠い見張りの塔
    put("a1", "cone", (0.34, 0.5), (8.1, 10.2, 3.0), K.dark(P["bg1_far"], 0.85))
    for i, x in enumerate((1.2, 3.1, 5.0, 6.9, 8.8, 10.4)):
        put("a1", "box", (0.08, 0.1, 1.3 + 0.2 * (i % 3)), (x, 8.0, 0.75), K.dark(P["bg1_near"], 0.8), rot=(0, 9, 0))
        put("a1", "box", (1.9, 0.08, 0.05), (x + 0.95, 8.1, 1.05), K.dark(P["bg1_near"], 0.85), rot=(0, 3, 0))

    # 区域 2: 霧の空・遠い山の稜線・針葉樹の 2 列・霧の帯
    put("a2", "box", (W * 1.2, 0.2, H * 1.2), (W / 2, 12.0, H / 2), P["bg2_sky"], half=0)
    for i, (x, s) in enumerate(((0.5, 3.0), (3.4, 4.0), (6.6, 3.4), (9.4, 3.8))):
        put("a2", "cone", (s * 0.9, s * 0.95), (x, 11.5, 0.6), K.blend(P["bg2_sky"], P["bg2_far"], 0.6))
    put("a2", "box", (W * 1.2, 0.1, 0.8), (W / 2, 11.0, 2.4), K.blend(P["bg2_sky"], P["bg2_mist"], 0.5), half=0)
    for i in range(11):
        x = 0.45 + i * 0.97
        h = 1.6 + 0.5 * ((i * 7) % 3)
        put("a2", "cone", (0.34, h), (x, 10.4, 0.8), P["bg2_far"])
    put("a2", "box", (W * 1.2, 0.1, 0.55), (W / 2, 10.0, 1.5), P["bg2_mist"], half=0)
    for i in range(8):
        x = 0.7 + i * 1.33
        h = 2.2 + 0.6 * ((i * 5) % 3)
        put("a2", "cone", (0.5, h), (x, 9.0, 0.5), K.blend(P["bg2_far"], P["bg2_mist"], 0.25))
        put("a2", "cyl", (0.06, 0.6), (x, 9.0, 0.3), K.dark(P["bg2_far"], 0.85))
    put("a2", "box", (W * 1.2, 0.1, 0.7), (W / 2, 8.2, 0.7), K.blend(P["bg2_mist"], P["bg2_sky"], 0.2), half=0)

    # 区域 3: 夕暮れの砂の空・遠い砦・砂丘・崩れた壁と柱
    put("a3", "box", (W * 1.2, 0.2, H * 1.2), (W / 2, 12.0, H / 2), P["bg3_sky"], half=0)
    put("a3", "ball", (0.7, 0.1, 0.7), (2.6, 11.8, 4.6), K.blend(P["bg3_sky"], P["bg3_near"], 0.55))  # 霞んだ日
    put("a3", "box", (2.6, 0.3, 1.4), (7.4, 11.0, 1.6), P["bg3_far"])
    for i in range(6):
        put("a3", "box", (0.22, 0.3, 0.3), (6.3 + 0.44 * i, 11.0, 2.4), P["bg3_far"])
    put("a3", "cyl", (0.4, 2.2), (6.0, 11.0, 1.6), P["bg3_far"])
    put("a3", "cyl", (0.4, 2.2), (8.8, 11.0, 1.6), P["bg3_far"])
    for i, (x, s) in enumerate(((0.6, 2.8), (3.6, 3.4), (6.8, 2.6), (9.6, 3.0))):
        put("a3", "ball", (s, 0.4, s * 0.3), (x, 10.0, 0.6), K.blend(P["bg3_far"], P["bg3_near"], 0.5))
    for i, (x, w, h) in enumerate(((1.4, 1.6, 1.4), (4.9, 1.2, 0.9), (9.0, 1.9, 1.2))):
        put("a3", "box", (w, 0.3, h), (x, 9.0, h / 2 + 0.4), P["bg3_near"])
        for k in range(int(w / 0.4)):
            if (k + i) % 3 != 1:
                put("a3", "box", (0.22, 0.3, 0.26), (x - w / 2 + 0.2 + 0.4 * k, 9.0, h + 0.53), P["bg3_near"])
    for i, (x, h, tilt) in enumerate(((3.0, 1.8, 0), (3.4, 1.1, 0), (7.6, 1.5, 8), (10.3, 0.9, -12))):
        put("a3", "cyl", (0.16, h), (x, 8.6, h / 2 + 0.3), K.blend(P["bg3_near"], P["bg3_far"], 0.3), rot=(0, tilt, 0))

    # 区域 4: 暗い空・渦の雲の輪(弧を板で)・目の真ん中・浮く岩
    put("a4", "box", (W * 1.2, 0.2, H * 1.2), (W / 2, 12.0, H / 2), P["bg4_sky"], half=0)
    cx, cz = 5.3, 3.9
    for ring, (rad, col, n) in enumerate(((1.0, K.blend(P["bg4_sky"], P["bg4_near"], 0.6), 12), (2.0, P["bg4_far"], 18),
                                          (3.1, K.blend(P["bg4_far"], P["bg4_sky"], 0.3), 24))):
        for i in range(n):
            if (i + ring) % 4 == 3:
                continue  # 切れ目を入れて渦らしく
            a = math.tau * i / n + ring * 0.35
            x, z = cx + math.cos(a) * rad, cz + math.sin(a) * rad * 0.55
            put("a4", "box", (rad * math.tau / n * 0.95, 0.1, 0.22 + 0.08 * ring), (x, 11.5 - ring * 0.2, z), col,
                rot=(0, -math.degrees(math.atan2(math.sin(a) * 0.55, math.cos(a))) - 90, 0))
    put("a4", "ball", (0.45, 0.1, 0.25), (cx, 11.9, cz), K.blend(P["bg4_sky"], P["bg4_near"], 0.3))
    for i, (x, z, s, r) in enumerate(((1.0, 2.2, 0.5, 20), (2.4, 1.2, 0.3, -10), (8.6, 2.6, 0.6, 35), (9.9, 1.4, 0.35, 5),
                                      (6.9, 0.9, 0.28, -25))):
        put("a4", "box", (s * 1.3, 0.3, s * 0.8), (x, 9.5, z), P["bg4_near"], rot=(0, r, 0))
        put("a4", "cone", (s * 0.55, s * 0.9), (x + 0.05, 9.5, z - s * 0.35), K.dark(P["bg4_near"], 0.85), rot=(180, 0, 0))
    for i, (x, h) in enumerate(((0.4, 1.6), (3.6, 2.2), (7.8, 1.8), (10.2, 2.5))):
        put("a4", "cone", (0.3, h), (x, 10.5, 0.0), P["bg4_far"])

    for area, f in FRAMES.items():
        for n in made[area]:
            pp.show(n, [(f, f)])
    for f in FRAMES.values():
        pp.pose(f)
    return {
        "size_px": (1280, 720),
        "center_m": (W / 2, H / 2),
        "pivot_m": (0.0, H),  # 左上(Godot の原点)
        "scale": 1.0,
        "animations": {a: {"start": f, "end": f, "step": 1, "loop": False} for a, f in FRAMES.items()},
    }
