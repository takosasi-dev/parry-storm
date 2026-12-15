"""予兆の色の確認画像: 敵とボスの予兆の最後のコマ(と砲身の予兆のコマ)を、弾 6 色の丸と予兆の色の見本の隣に並べ、
普通の見え方・1 型・2 型(Machado ほか 2009、強さ 1.0。tests/test_art.gd と同じ行列)の 3 段にする。
python tools/warn_sheet.py <出力.png> <シートの場所>[=<見出し>] ...  (シートの場所を 2 つ渡すと、段ごとに前と後を並べる。
見出しに「#<6 桁の色>」があれば、それを予兆の色の見本にする)
色は ui/kit.gd(弾)と art_src/palette.py(予兆)から読む。窓を出さず Pillow だけで描く。"""
import json
import re
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
KINDS = ["enemy_turret", "enemy_walker", "enemy_heavy_gun", "enemy_sniper", "enemy_splitter", "enemy_orb_mage",
         "enemy_shielder", "boss_1", "boss_2", "boss_3", "boss_4"]
BULLETS = ["C_WHITE_BULLET", "C_RED_BULLET", "C_HEAVY_BULLET", "C_SPLIT_BULLET", "C_ORB_BULLET", "C_RING"]
PROTAN = ((0.152286, 1.052583, -0.204868), (0.114503, 0.786281, 0.099216), (-0.003882, -0.048116, 1.051998))
DEUTAN = ((0.367322, 0.860646, -0.227968), (0.280085, 0.672501, 0.047413), (-0.011820, 0.042940, 0.968881))
BG = (22, 28, 33)


def _lin_table():
    return [(v / 255 / 12.92) if v / 255 <= 0.04045 else ((v / 255 + 0.055) / 1.055) ** 2.4 for v in range(256)]


LIN = _lin_table()


def _srgb(x):
    x = min(1.0, max(0.0, x))
    return round(255 * (x * 12.92 if x <= 0.0031308 else 1.055 * x ** (1 / 2.4) - 0.055))


def simulate(img, m):
    """RGBA の絵を 1 型・2 型の見え方にする(色ごとに 1 回計算して表を引く)。"""
    if m is None:
        return img
    cache = {}
    out = []
    for r, g, b, a in img.getdata():
        key = (r, g, b)
        if key not in cache:
            l = (LIN[r], LIN[g], LIN[b])
            cache[key] = tuple(_srgb(sum(m[i][j] * l[j] for j in range(3))) for i in range(3))
        out.append(cache[key] + (a,))
    res = Image.new("RGBA", img.size)
    res.putdata(out)
    return res


def bullet_colors():
    kit = (ROOT / "ui" / "kit.gd").read_text(encoding="utf-8")
    return [re.search(rf'const {n} := Color\("([0-9A-Fa-f]{{6}})"\)', kit).group(1) for n in BULLETS]


def warn_color():
    """予兆の色の見本は今の palette.py(前の版のシートには見出しに「#<色>」を書いて渡す)。"""
    pal = (ROOT / "art_src" / "palette.py").read_text(encoding="utf-8")
    return re.search(r'"warn": "#([0-9A-Fa-f]{6})"', pal).group(1)


def frames(sprites: Path):
    out = []
    for k in KINDS:
        doc = json.loads((sprites / f"{k}.json").read_text(encoding="utf-8"))
        sheet = Image.open(sprites / f"{k}.png").convert("RGBA")
        for anim in ("windup", "gun_warn"):
            if anim in doc["animations"]:
                f = doc["animations"][anim]["frames"][-1]
                im = sheet.crop((f["x"], f["y"], f["x"] + f["w"], f["y"] + f["h"]))
                out.append(im.resize((f["w"] // 2, f["h"] // 2), Image.LANCZOS))  # 2 倍で描いて半分で出す
    return out


def row(frs, bullets, warn):
    h = max(max(im.height for im in frs), 60)
    w = 20 + len(bullets) * 34 + 60 + sum(im.width + 6 for im in frs)
    im = Image.new("RGBA", (w, h + 10), BG + (255,))
    d = ImageDraw.Draw(im)
    x, cy = 14, (h + 10) // 2
    for c in bullets:
        d.ellipse((x, cy - 12, x + 24, cy + 12), fill="#" + c, outline=(20, 24, 32), width=2)
        x += 34
    d.rectangle((x + 4, cy - 18, x + 40, cy + 18), fill="#" + warn)
    x += 60
    for f in frs:
        im.alpha_composite(f, (x, (h + 10 - f.height) // 2))
        x += f.width + 6
    return im


def main():
    out = Path(sys.argv[1])
    sets = []
    for arg in sys.argv[2:]:
        path, _, label = arg.partition("=")
        sets.append((Path(path), label))
    bullets = bullet_colors()
    rows = []
    for name, m in (("normal", None), ("protan (1)", PROTAN), ("deutan (2)", DEUTAN)):
        for path, label in sets:
            frs = frames(path)
            warn = label.split("#")[1] if "#" in label else warn_color()
            rows.append((f"{name}  {label}", simulate(row(frs, bullets, warn), m)))
    w = max(r.width for _, r in rows)
    sheet = Image.new("RGB", (w, sum(r.height + 22 for _, r in rows)), BG)
    d = ImageDraw.Draw(sheet)
    y = 0
    for text, r in rows:
        d.text((8, y + 4), text, fill=(200, 206, 214))
        sheet.paste(r, (0, y + 22), r)
        y += r.height + 22
    sheet.save(out)
    print(out, sheet.size)


if __name__ == "__main__":
    main()
