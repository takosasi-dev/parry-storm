"""art_out/<物>/<動き>/*.png を、物ごとの見出しと動きの名前つきで縦に並べる確認画像(docs/phase5b-enemies.png・phase5b-bosses.png)。
先に python tools/gd.py art で art_out/ を作る。窓を出さず Pillow だけで描く。
python tools/anim_sheet.py <リポジトリ> <出力.png> <幅> <物> ..."""
import sys
from pathlib import Path

from PIL import Image, ImageDraw

repo, out, width = Path(sys.argv[1]), Path(sys.argv[2]), int(sys.argv[3])
things = sys.argv[4:]
LABEL = 90
blocks = []
for t in things:
    src = repo / "art_out" / t
    rows = [(d.name, sorted(d.glob("*.png"))) for d in sorted(p for p in src.iterdir() if p.is_dir())]
    order = ["idle", "walk", "windup", "attack", "hurt", "down", "gun", "gun_warn", "gun_fire"]
    rows = sorted([r for r in rows if r[1]], key=lambda r: order.index(r[0]) if r[0] in order else 99)
    w, h = Image.open(rows[0][1][0]).size
    cols = max(len(r[1]) for r in rows)
    k = min(1.0, (width - LABEL) / (cols * w))
    cw, ch = int(w * k), int(h * k)
    blk = Image.new("RGBA", (width, 18 + len(rows) * ch), (90, 96, 104, 255))
    d = ImageDraw.Draw(blk)
    for y in range(18, blk.height, 16):
        for x in range(LABEL, LABEL + cols * cw, 16):
            if (x // 16 + y // 16) % 2:
                d.rectangle([x, y, x + 15, y + 15], fill=(110, 116, 124, 255))
    d.text((4, 3), t, fill=(235, 238, 242))
    for j, (name, files) in enumerate(rows):
        d.text((4, 18 + j * ch + ch // 2 - 6), name, fill=(235, 238, 242))
        for i, f in enumerate(files):
            im = Image.open(f).convert("RGBA").resize((cw, ch), Image.LANCZOS)
            blk.alpha_composite(im, (LABEL + i * cw, 18 + j * ch))
    blocks.append(blk)
sheet = Image.new("RGB", (width, sum(b.height for b in blocks)), (40, 44, 52))
y = 0
for b in blocks:
    sheet.paste(b.convert("RGB"), (0, y))
    y += b.height
sheet.save(out)
print(out, sheet.size)
