# ParryStorm(仮称)

> **開発の状況: Phase 1(遊びの芯)。名前は仮称です。**
> 遊べるのは最初の面 1-1 の区画 1〜3 だけです(走る・跳ぶ・転がる・弾く・見切り・空振り、白い弾と赤い弾、砲台)。敵は形だけ、音と演出は仮です。

![Blender の台本で描いた自分の動き(上から 待機・跳ぶ・弾く・転がる・走る)](docs/phase1-player.png)

自分から攻める手が無く、飛んでくる弾を弾き返すことだけで敵を倒す、横から見たアクションゲーム。Windows 用。絵は Blender の台本で作る。

## 遊び方

`ParryStorm.exe` を開くと、すぐ 1-1 が始まります。区画の敵を全部倒すと、右の壁(黄色の帯)が消えて先へ進めます。区画 1〜3 では体力は減りません。

| 動作 | キーボード | ゲームパッド |
|---|---|---|
| 走る | A / D | 左スティック・十字キー |
| 跳ぶ(長く押すほど高い) | Space | A |
| 弾く | J | X または RB |
| 返す向き(見切りの時) | W / A / S / D(8 方向) | 左スティック・十字キー |
| 転がる(無敵) | K | B |
| 遅れを測る画面 / タイミング合わせの画面 | L / C | (キーボードだけ) |
| 画面からもどる | Esc | Start |

- 弾くを押すと短い間だけ構え、輪の中に入った白い弾を返します。何も捕まえないと少しの間弾けません(空振り)。
- 弾が体に届く直前に弾くと「見切り」。向きを入れた方へ、速く大きな弾が敵を貫いて飛びます。向きを入れなければ撃った敵へ返ります。
- とげのある赤い弾は弾けません。転がってすり抜けます。

起動引数(設定の画面は後のフェーズで作ります):

| 引数 | 意味 |
|---|---|
| `-- --offset=N` | 判定のずれ(-10〜10 tick。1 tick = 1/120 秒)。既定 0 |
| `-- --shake=0` / `0.5` / `1` | 画面の揺れ。既定 1 |
| `-- --flash=0` | 倒した敵を白く光らせない |

## 動かすのに要る物

| 物 | 版 |
|---|---|
| Godot | 4.7.2(Windows の書き出しテンプレートも) |
| Blender | 4.2 LTS(絵を作り直す時だけ) |
| Python | 3.11 以上と Pillow(絵をシートにまとめる時だけ。効果音は標準ライブラリだけ) |

Godot と Blender の場所は環境変数 `GODOT`・`BLENDER` で渡します(無ければ PATH の `godot`・`blender`)。どのコマンドも窓を出しません。

```
python tools/gd.py import     # 最初に 1 回(取り込み)
python tools/gd.py test       # テスト
python tools/gd.py run res://tools/api_probe.gd   # 使う API 名がこの版の Godot にあるか(API_OK)
python tools/gd.py export     # build/ParryStorm.exe を作る
python tools/gd.py smoke      # 書き出した exe を窓なしで動かす。1-1 を自動で遊んで SMOKE_OK と終了コード 0 を確かめる
python tools/gd.py smoke --offset=10 --shake=0 --flash=0   # 起動引数を付けて同じ確かめ
python tools/gd.py run res://tools/draw_check.gd   # 面の画面の描く関数を、弾や演出のある状態で窓なしのまま回す(DRAW_OK)
python tools/gd.py art        # Blender で描き出し(art_out/)、シートにまとめる(assets/sprites/)
python tools/gen_sfx.py       # 効果音(仮)を合成して assets/sfx/ に書く(何度回しても同じ)
```

## 作り

```
core/        画面に依存しないロジック。world(面の全状態と step)・player・bullets(弾を進める)・parry(弾く判定)・
             enemy_kinds・stage_store / pattern_store(json の読み込みと検査)・calib・balance(数値)・strings(文言)
data/        面(stages/<区域>/<番号>.json)と撃ち方(patterns/<名前>.json)
ui/          画面(面・遅れを測る・タイミング合わせ)と演出(fx.gd)。core の snapshot と events を描くだけ
audio/       効果音の再生
art_src/     Blender の台本(物ごと)と色の表(palette.py)
tools/       gd.py(窓なしで回す入口)・art/(描き出しとシート)・gen_sfx.py
tests/       自前のテストランナーとテスト。bot.gd(自動で遊ぶ相手。--smoke も使う)
```

core は 1 tick = 1/120 秒で進み、同じ面・同じ入力なら毎回同じ結果になります。絵は「台本で形と骨と動きを組む → 背景透過の連番を描き出す → 1 枚のシートとコマの表(足元の点・印)にまとめる → Godot が起動時に読む」の流れです。2 倍の大きさ(1 m = 120 px)で描き、画面では半分に縮めて出します。

## ライセンス

MIT(LICENSE)。
