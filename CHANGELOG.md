# Changelog

この形は [Keep a Changelog](https://keepachangelog.com/ja/1.1.0/) に従います。版は [Semantic Versioning](https://semver.org/lang/ja/) です。

## [0.0.1] - 2026-12-04

### 追加

- Phase 0 の土台: Godot 4.7.2 のプロジェクト(1280×720、Compatibility)、Windows の exe の書き出しと `--smoke`、自前のテストランナー
- 入力の割り当て(キーボードとゲームパッド): 走る・狙う・跳ぶ・弾く・転がる・一時停止
- Blender の台本で作った自分(待機・走る・弾く)と、描き出し(render.py)・シートにまとめる(pack.py)流れ
- シートの表(JSON)から SpriteFrames を組み、足元の点で立たせる読み込み
- 入力から描画までの遅れを測る画面と、タイミング合わせの試作
