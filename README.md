# ParryStorm(仮称)

> **開発の状況: Phase 0(試作の土台)。まだ遊べません。名前は仮称です。**
> いまあるのは、Godot のプロジェクト・Windows の exe の書き出し・テスト・Blender で描いた自分(待機・走る・弾く)をシートにして Godot で動かす通り道・入力から描画までの遅れを測る画面・タイミング合わせの試作だけです。

![Blender の台本で描いた自分の 3 つの動き(上から 待機・弾く・走る)](docs/phase0-player.png)

自分から攻める手が無く、飛んでくる弾を弾き返すことだけで敵を倒す、横から見たアクションゲーム。Windows 用。絵は Blender の台本で作る。

## 動かすのに要る物

| 物 | 版 |
|---|---|
| Godot | 4.7.2(Windows の書き出しテンプレートも) |
| Blender | 4.2 LTS(絵を作り直す時だけ) |
| Python | 3.11 以上と Pillow(絵をシートにまとめる時だけ) |

Godot と Blender の場所は環境変数 `GODOT`・`BLENDER` で渡します(無ければ PATH の `godot`・`blender`)。どのコマンドも窓を出しません。

```
python tools/gd.py import     # 最初に 1 回(取り込み)
python tools/gd.py test       # テスト
python tools/gd.py run res://tools/api_probe.gd   # 使う API 名がこの版の Godot にあるか(API_OK)
python tools/gd.py export     # build/ParryStorm.exe を作る
python tools/gd.py smoke      # 書き出した exe を窓なしで動かし、SMOKE_OK と終了コード 0 を確かめる
python tools/gd.py art        # Blender で描き出し(art_out/)、シートにまとめる(assets/sprites/)
```

## Phase 0 の画面

`ParryStorm.exe` を開くと、自分の 待機・走る・弾く が並びます。

| キー | 画面 |
|---|---|
| L | 遅れを測る。J(パッドは X か RB)を押すと右の四角が白くなり、押しを受けてから描き終えるまでの時間の中央値・95% 値を出す |
| C | タイミング合わせ(試作)。右から来る白い弾が体に届く瞬間に J を押す(8 発)。押したずれの中央値・標準偏差と、提案する判定のずれを出す |
| Esc | もどる |

遅れを測る画面の値は、Godot が押しを受けてから描き終えるまでで、OS と画面の遅れは入りません(下限の値です)。

## 作り

```
core/        画面に依存しないロジック(乱数・調整値・文言・タイミング合わせ)
ui/          画面。シートの読み込み(sprites.gd)・足元で立たせる絵(actor.gd)・遅れを測る画面・タイミング合わせの画面
art_src/     Blender の台本(物ごと)と色の表(palette.py)
tools/art/   render.py(Blender で描き出す)・pack.py(シートと表にまとめる)
assets/sprites/  シートの PNG とコマの表の JSON
tests/       自前のテストランナー(python tools/gd.py test)
```

絵は「台本で形と骨と動きを組む → 背景透過の連番を描き出す → 1 枚のシートとコマの表(足元の点・印)にまとめる → Godot が起動時に読む」の流れです。2 倍の大きさ(1 m = 120 px)で描き、画面では半分に縮めて出します。

## ライセンス

MIT(LICENSE)。
