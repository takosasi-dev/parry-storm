"""効果音 14 個を合成して assets/sfx/<名前>.wav に書く。標準ライブラリだけ・乱数は種を固定(何度回しても同じバイト列)。
16bit PCM・モノラル・44100 Hz。音ごとに最大振幅を決めて釣り合いを取る。
写し元: parry-duel の tools/gen_sfx.py(コミット df8197f)。使う音だけを残し、名前をこのゲームの出来事に合わせた
(perfect = just、multi = counter、kill = shatter、roll = dodge、clear = warn_white)。
    python tools/gen_sfx.py
"""

import math
import random
import struct
import wave
from pathlib import Path

OUT = Path(__file__).resolve().parents[1] / "assets" / "sfx"
RATE = 44100
TAU = 2 * math.pi
RELEASE = int(0.003 * RATE)  # 部品の尻を切る時の短い下り
HEAD_FADE = int(0.0005 * RATE)  # ファイルの頭。打つ音の立ち上がりを 1 ms 以内に保つ
TAIL_FADE = int(0.006 * RATE)  # ファイルの尻


def silence(dur):
    return [0.0] * int(dur * RATE)


def tone(buf, at, dur, f0, f1=None, gain=1.0, decay=0.0, attack=0.0, bend=1.0):
    """正弦波 1 本を buf に足す。f0→f1 へ指数で滑り(bend が 1 より小さいと前半で大きく動く)、exp(-decay*t) で消える。"""
    f1 = f1 or f0
    start = int(at * RATE)
    n = min(int(dur * RATE), len(buf) - start)
    phase = 0.0
    for i in range(n):
        t = i / RATE
        e = gain * math.exp(-decay * t) * min(1.0, (n - i) / RELEASE)
        if t < attack:
            e *= t / attack
        buf[start + i] += e * math.sin(phase)
        phase += TAU * f0 * (f1 / f0) ** ((i / n) ** bend) / RATE


def hiss(rng, buf, at, dur, f0, f1, q, gain=1.0, decay=0.0, attack=0.0, swell=0.0, mode=1):
    """帯域を f0→f1 へ動かしたノイズを buf に足す(状態変数フィルター)。mode: 0 低域・1 帯域・2 高域。
    swell を入れると音量が山なりになる(小さいほど山が前に寄る)。入れなければ exp(-decay*t)。"""
    start = int(at * RATE)
    n = min(int(dur * RATE), len(buf) - start)
    low = band = 0.0
    for i in range(n):
        x = i / n
        t = i / RATE
        f = 2 * math.sin(math.pi * min(f0 * (f1 / f0) ** x, 7000.0) / RATE)
        damp = min(1.0 / q, 2.0 / f - 0.5 * f - 0.05)  # これを超えるとフィルターが発散する
        high = rng.random() * 2 - 1 - low - damp * band
        band += f * high
        low += f * band
        if swell:
            e = math.sin(math.pi * x ** swell)
        else:
            e = math.exp(-decay * t) * min(1.0, (n - i) / RELEASE)
        if t < attack:
            e *= t / attack
        buf[start + i] += gain * e * (low, band, high)[mode]


def norm(buf):
    """最大振幅を 1 にそろえる。部品を重ねる時の gain を、聞こえる大きさの比として書けるようにする。"""
    peak = max(abs(s) for s in buf)
    for i in range(len(buf)):
        buf[i] /= peak
    return buf


def drive(buf, amount):
    """tanh でつぶして倍音を足す。低い音が小さいスピーカーでも聞こえるようにする。"""
    for i in range(len(buf)):
        buf[i] = math.tanh(buf[i] * amount)
    return buf


def mix(dst, src, at=0.0, gain=1.0):
    start = int(at * RATE)
    for i in range(min(len(src), len(dst) - start)):
        dst[start + i] += src[i] * gain


def burst(seed, dur, f0, f1, q, decay, mode=1):
    """打撃の頭に置く、短いノイズ。"""
    buf = silence(dur)
    hiss(random.Random(seed), buf, 0, dur, f0, f1, q, decay=decay, mode=mode)
    return norm(buf)


def lowpass(buf, fc, passes=2):
    """1 次の低域通過を passes 回。耳に刺さる高い所を丸める。"""
    a = 1 - math.exp(-TAU * fc / RATE)
    for _ in range(passes):
        y = 0.0
        for i in range(len(buf)):
            y += a * (buf[i] - y)
            buf[i] = y
    return buf


def reverb(buf, tail, size=0.7, damp=0.4, wet=0.2):
    """小さな部屋の響き(櫛形 4 本 + 全域通過 2 本。Freeverb の形)。尻に tail 秒を足し、そこで静かに消す。
    合成した音の「乾いた電子音っぽさ」を消すのが目的。wet は響きの最大振幅を、元の音の最大振幅の何倍にするか。"""
    n = len(buf) + int(tail * RATE)
    dry = buf + [0.0] * (n - len(buf))
    out = [0.0] * n
    for d in (1116, 1188, 1277, 1356):
        line = [0.0] * d
        idx = 0
        store = 0.0
        for i in range(n):
            y = line[idx]
            store = y * (1 - damp) + store * damp
            line[idx] = dry[i] + store * size
            idx = (idx + 1) % d
            out[i] += y
    for d in (556, 441):
        line = [0.0] * d
        idx = 0
        for i in range(n):
            b = line[idx]
            x = out[i]
            line[idx] = x + b * 0.5
            out[i] = b - x
            idx = (idx + 1) % d
    k = wet * max(abs(s) for s in dry) / max(abs(s) for s in out)
    m = len(buf)
    for i in range(n):
        fade = 1.0 if i < m else 0.5 + 0.5 * math.cos(math.pi * (i - m) / (n - m))
        out[i] = (dry[i] + out[i] * k) * fade
    return out


def thump(dur, f0, f1, decay, amount=2.2):
    """低い胴(f0→f1 へ落ちる正弦 + 2 倍音)をつぶして倍音を足す。小さいスピーカーでも重さが残る。"""
    body = silence(dur)
    tone(body, 0, dur, f0, f1, decay=decay, bend=0.45)
    tone(body, 0, dur * 0.6, f0 * 2, f1 * 2, gain=0.5, decay=decay * 1.5, bend=0.45)
    return drive(norm(body), amount)


def _metal(dur, f0, parts):
    """金属の棒・板の倍音(整数倍でない)。parts は (比, 大きさ, 消える速さ)。近い比を 2 本置くと、うなりで金属のざらつきが出る。"""
    buf = silence(dur)
    for ratio, gain, decay in parts:
        tone(buf, 0, dur, f0 * ratio, gain=gain, decay=decay)
    return norm(buf)


def _parry_dry():
    # 「カッ」(頭のノイズ)+「ドッ」(胴)+「キィン」(金属)。金属の土台は 660 Hz で、+12 半音でも刺さらない高さにする
    out = silence(0.34)
    mix(out, burst(11, 0.012, 2600, 1700, 1.2, 320), gain=0.55)
    mix(out, thump(0.12, 170, 95, 30), gain=0.8)
    metal = _metal(0.34, 660, [(1.0, 1.0, 13), (1.011, 0.6, 13), (2.32, 0.5, 21), (2.355, 0.28, 23), (4.25, 0.2, 38), (6.63, 0.07, 70)])
    mix(out, metal, gain=0.7)
    return lowpass(out, 6500)


def parry():
    return reverb(_parry_dry(), 0.22, size=0.68, damp=0.45, wet=0.2)


def just():
    # 弾く音を太くして、澄んだ鐘(880 Hz、整数倍)を長く重ねる。最後に高い所がかすかにきらめく
    out = silence(0.55)
    mix(out, _parry_dry())
    mix(out, thump(0.16, 130, 70, 22), gain=0.5)
    bell = _metal(0.55, 880, [(1.0, 1.0, 7), (2.0, 0.45, 9), (3.0, 0.25, 13), (4.2, 0.08, 20)])
    mix(out, bell, at=0.004, gain=0.6)
    glint = silence(0.4)
    for f, gain in [(2637, 1.0), (2660, 0.9)]:
        tone(glint, 0, 0.4, f, gain=gain, decay=8, attack=0.015)
    mix(out, norm(glint), at=0.03, gain=0.16)
    lowpass(out, 7000)
    return reverb(out, 0.32, size=0.74, damp=0.4, wet=0.26)


def counter():
    # 低い衝撃(70→38 Hz を長く)+ 中域の割れ + 擦れ上がる刃 + 鳴り残る刃 + 下がっていく崩れ。響きは大きめ
    out = silence(0.66)
    mix(out, thump(0.6, 72, 38, 6, 2.6), gain=0.95)
    mix(out, burst(31, 0.03, 1800, 900, 0.9, 120), gain=0.8)
    scrape = silence(0.16)
    hiss(random.Random(32), scrape, 0, 0.16, 1500, 4500, 4.0, swell=0.3)
    mix(out, norm(scrape), gain=0.4)
    blade = _metal(0.45, 520, [(1.0, 1.0, 7), (1.012, 0.7, 7), (2.32, 0.45, 12), (4.25, 0.15, 22)])
    mix(out, blade, gain=0.42)
    crash = silence(0.6)
    hiss(random.Random(33), crash, 0, 0.6, 2400, 300, 0.8, decay=7, mode=0)
    mix(out, norm(crash), at=0.005, gain=0.6)
    lowpass(out, 7000)
    return drive(norm(reverb(out, 0.4, size=0.78, damp=0.4, wet=0.3)), 1.8)


def shatter():
    # 割れる頭 + 低い崩れ + 石の粒 22 個(始めに密、あとはまばらに小さく)+ 部屋の響き
    rng = random.Random(51)
    out = silence(0.62)
    mix(out, burst(52, 0.02, 3000, 1300, 0.8, 180), gain=0.8)
    mix(out, thump(0.4, 80, 40, 9, 2.4), gain=0.8)
    rumble = silence(0.55)
    hiss(rng, rumble, 0, 0.55, 900, 300, 0.8, decay=6, mode=0)
    mix(out, norm(rumble), gain=0.4)
    for _ in range(22):
        u = rng.random()
        dur = 0.014 + 0.03 * rng.random()
        fc = 500 * 5 ** rng.random()
        grain = silence(dur)
        hiss(rng, grain, 0, dur, fc, fc * 0.8, 4 + 4 * rng.random(), decay=3 / dur)
        mix(out, norm(grain), at=0.015 + 0.5 * u ** 1.5, gain=(0.75 - 0.5 * u) * (0.6 + 0.4 * rng.random()))
    lowpass(out, 6000)
    return reverb(out, 0.4, size=0.78, damp=0.4, wet=0.26)


def hurt():
    # 鈍く重い「ドスッ」。−7 半音(player_down)でも消えないよう、つぶした胴に中域の叩く音を重ねる
    out = silence(0.22)
    mix(out, thump(0.2, 120, 55, 16, 2.6), gain=0.9)
    mix(out, burst(61, 0.05, 1400, 600, 0.8, 70, mode=0), gain=0.8)
    tone(out, 0, 0.06, 480, 300, gain=0.4, decay=45, bend=0.5)
    lowpass(out, 3500)
    return reverb(out, 0.16, size=0.6, damp=0.5, wet=0.12)


def whiff():
    # 空を切る「スッ」。帯域が上がっていくノイズ。高すぎない所に置く
    out = silence(0.17)
    cut = silence(0.17)
    hiss(random.Random(71), cut, 0, 0.17, 700, 2200, 1.4, swell=0.5)
    mix(out, norm(cut))
    air = silence(0.17)
    hiss(random.Random(72), air, 0, 0.17, 1500, 3500, 2.0, swell=0.5)
    mix(out, norm(air), gain=0.25)
    return lowpass(out, 5000)


def dodge():
    # 風の「シュッ」。上がる風と下がる風を重ねて、通り過ぎる感じにする
    out = silence(0.24)
    up = silence(0.24)
    hiss(random.Random(81), up, 0, 0.24, 300, 1300, 1.2, swell=0.6)
    mix(out, norm(up))
    down = silence(0.24)
    hiss(random.Random(82), down, 0, 0.24, 1600, 500, 1.2, swell=0.6)
    mix(out, norm(down), gain=0.4)
    return lowpass(out, 4000)


def warn_white():
    # 白の予告。小さな金属の「チン」(頭に短いノイズ)。目立たせすぎない
    out = silence(0.1)
    mix(out, burst(111, 0.004, 3500, 3500, 1.0, 700), gain=0.4)
    for ratio, gain, decay in [(1.0, 1.0, 24), (2.76, 0.3, 42)]:
        tone(out, 0, 0.1, 1046 * ratio, gain=gain, decay=decay, attack=0.002)
    lowpass(out, 6000)
    return reverb(out, 0.08, size=0.6, damp=0.5, wet=0.15)


# ---- Phase 5 で足した音(音の無かった出来事)。上の 8 つは変えない(曲の大きさが parry.wav から決まるため) ----

def clank():
    # 返した弾が当たったが倒れなかった(体力 2 の敵・ボス)。短く硬い「ガン」: 頭の粒 + 小さな胴 + 鈍い金属(短く消える)
    out = silence(0.2)
    mix(out, burst(121, 0.008, 3200, 2000, 1.0, 400), gain=0.5)
    mix(out, thump(0.09, 210, 120, 40, 2.0), gain=0.6)
    mix(out, _metal(0.2, 430, [(1.0, 1.0, 26), (1.37, 0.5, 30), (2.71, 0.25, 45)]), gain=0.55)
    lowpass(out, 5000)
    return reverb(out, 0.1, size=0.6, damp=0.5, wet=0.12)


def guard():
    # 盾持ち・ボスに返した弾を打ち返された。うつろな盾の「ゴィン」: 低めの金属を 2 本ずらしてうならせ、弾く音より暗く
    out = silence(0.36)
    mix(out, burst(131, 0.015, 1500, 800, 0.9, 200, mode=0), gain=0.6)
    mix(out, _metal(0.36, 290, [(1.0, 1.0, 10), (1.018, 0.8, 10), (2.05, 0.4, 16), (3.9, 0.15, 30)]), gain=0.75)
    mix(out, thump(0.1, 140, 90, 30, 1.8), gain=0.45)
    lowpass(out, 4000)
    return reverb(out, 0.2, size=0.7, damp=0.45, wet=0.18)


def rally_up():
    # 打ち合いで弾の段が上がった。上へ駆ける 3 つの澄んだ音(段ごとに画面が音程を上げる)と短いきらめき
    out = silence(0.42)
    for k, (f, at) in enumerate([(660, 0.0), (880, 0.045), (1320, 0.09)]):
        note = _metal(0.3, f, [(1.0, 1.0, 12), (2.0, 0.35, 18), (3.0, 0.12, 26)])
        mix(out, note, at=at, gain=0.55 + 0.15 * k)
    glint = silence(0.25)
    tone(glint, 0, 0.25, 2640, gain=1.0, decay=14, attack=0.01)
    mix(out, glint, at=0.09, gain=0.12)
    lowpass(out, 7000)
    return reverb(out, 0.25, size=0.72, damp=0.4, wet=0.22)


def phase_shift():
    # ボスが次の段へ移った。低い唸り(下がる胴を長く)+ 下がっていく 2 音の警報 + 崩れの擦れ
    out = silence(0.9)
    mix(out, thump(0.8, 90, 45, 3.5, 2.2), gain=0.8)
    for at, f0, f1 in [(0.05, 520, 470), (0.3, 470, 400)]:
        horn = silence(0.28)
        tone(horn, 0, 0.28, f0, f1, gain=1.0, decay=4, attack=0.02)
        tone(horn, 0, 0.28, f0 * 1.5, f1 * 1.5, gain=0.35, decay=5, attack=0.02)
        mix(out, drive(norm(horn), 1.6), at=at, gain=0.45)
    rubble = silence(0.7)
    hiss(random.Random(141), rubble, 0, 0.7, 1200, 250, 0.8, decay=4, mode=0)
    mix(out, norm(rubble), at=0.02, gain=0.35)
    lowpass(out, 5000)
    return reverb(out, 0.35, size=0.78, damp=0.4, wet=0.24)


def respawn():
    # 区画の入口からやり直す。下から上へ寄せ集まる風と、柔らかい 2 音(ド → ソ)
    out = silence(0.5)
    rise = silence(0.4)
    hiss(random.Random(151), rise, 0, 0.4, 300, 1800, 1.5, swell=1.6)
    mix(out, norm(rise), gain=0.5)
    for at, f in [(0.18, 523), (0.3, 784)]:
        tone(out, at, 0.2, f, gain=0.35, decay=10, attack=0.01)
    lowpass(out, 5000)
    return reverb(out, 0.25, size=0.7, damp=0.45, wet=0.2)


def fanfare():
    # 面が済んだ(区画が済んだ音 clear より大きく長い)。ニ長調の分散和音 D-F#-A-D を撥ねて、最後の音に鐘を重ねる
    out = silence(1.1)
    for k, (at, f) in enumerate([(0.0, 587), (0.09, 740), (0.18, 880), (0.3, 1175)]):
        note = _metal(0.8 if k == 3 else 0.35, f, [(1.0, 1.0, 5 if k == 3 else 10), (2.0, 0.4, 9), (3.0, 0.15, 14)])
        mix(out, note, at=at, gain=0.5 if k < 3 else 0.7)
    mix(out, thump(0.2, 150, 75, 18, 1.8), at=0.3, gain=0.4)
    lowpass(out, 7000)
    return reverb(out, 0.4, size=0.76, damp=0.4, wet=0.25)


# (名前, 作り方, 最大振幅 dBFS)。まとめが一番大きく、弾く・見切りは中、空振りと区画が済んだ音は小。どれも −1 dBFS 以下(tests/test_sfx.gd)。
SOUNDS = [
    ("parry", parry, -3.5), ("perfect", just, -2.5), ("whiff", whiff, -10), ("roll", dodge, -9),
    ("hurt", hurt, -2), ("kill", shatter, -1.5), ("multi", counter, -1), ("clear", warn_white, -12),
    ("hit", clank, -6), ("shield", guard, -5), ("rally", rally_up, -5), ("boss_phase", phase_shift, -3),
    ("respawn", respawn, -9), ("stage_clear", fanfare, -4),
]


def finish(buf, peak_db):
    """頭と尻を短くフェードしてから、最大振幅を peak_db に合わせて 16bit にする。"""
    n = len(buf)
    faded = [s * min(1.0, i / HEAD_FADE, (n - 1 - i) / TAIL_FADE) for i, s in enumerate(buf)]
    scale = 10 ** (peak_db / 20) * 32767 / max(abs(s) for s in faded)
    return struct.pack("<%dh" % n, *(round(s * scale) for s in faded))


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for name, make, peak_db in SOUNDS:
        data = finish(make(), peak_db)
        with wave.open(str(OUT / (name + ".wav")), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(RATE)
            w.writeframes(data)
        print("%-10s %4d ms  %5.1f dBFS" % (name, len(data) * 500 // RATE, peak_db))


if __name__ == "__main__":
    main()
