"""タイトルとメニューの曲と区域 1〜4 の曲(BGM、仕様書 FR-25・Q-7)を合成して assets/bgm/<名前>.wav に書く。標準ライブラリだけ・乱数は種を固定(何度回しても同じバイト列)。
1 周ぴったりに音を置いて尾は頭へ回し、響きと EQ は 2 周つないで掛けて後ろの 1 周を取る。頭と尻は 5 ms で 0 へ寄せる(繰り返しの継ぎ目が切れない)。
曲の WAV は git に入れない(tools/gd.py が export・test・smoke の前に無ければ作る)。写し元: parry-duel の tools/gen_bgm.py(コミット 9fe2749)。
    python tools/gen_bgm.py            5 曲を書く(並べて合成する)
    python tools/gen_bgm.py --check    作り直して、置いてある WAV とバイト列が同じかを見る
"""

import array
import io
import math
import random
import sys
import wave
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

from gen_sfx import RATE, TAU, burst, hiss, lowpass, mix, norm, reverb, silence, thump, tone

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "bgm"
SFX = ROOT / "assets" / "sfx"
PEAK_MAX_DB = -10.0  # 曲の最大振幅の上限(dBFS)
BELOW_PARRY_LU = 16.0  # 弾いた音(parry)の瞬間の大きさより、これだけ小さく。聞こえ方でおよそ 1/3
SEAM_FADE = 0.005  # 頭と尻を 0 へ寄せる秒(継ぎ目の振幅を 0 近くにする。tests/test_bgm.gd が見る)
SIZE = 4096  # 波形表の長さ


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def rms(buf):
    return math.sqrt(sum(s * s for s in buf) / len(buf)) or 1e-12


def put(dst, src, at, gain=1.0):
    """src を dst の at サンプル目から足す。1 周の終わりを越えた分は頭へ回す(ループの継ぎ目で音が切れない)。"""
    n = len(dst)
    at %= n
    i = 0
    while i < len(src):
        k = min(len(src) - i, n - at)
        dst[at:at + k] = [d + s * gain for d, s in zip(dst[at:at + k], src[i:i + k])]
        i += k
        at = 0


def fade(buf, attack, release):
    """頭を attack 秒で上げ、尻を release 秒で下げる(どちらも余弦)。"""
    n = len(buf)
    a, r = max(1, int(attack * RATE)), max(1, int(release * RATE))
    for i in range(min(a, n)):
        buf[i] *= 0.5 - 0.5 * math.cos(math.pi * i / a)
    for i in range(max(0, n - r), n):
        buf[i] *= 0.5 - 0.5 * math.cos(math.pi * (n - 1 - i) / r)
    return buf


# ---- 音色(写し元のまま) ------------------------------------------------------------------------------

_cache = {}


def table(amps):
    """1 周期の波形(amps[k-1] が k 倍音の大きさ)。補間のために頭の 1 点を尻に足しておく。"""
    key = ("table", amps)
    if key not in _cache:
        t = norm([sum(a * math.sin(TAU * k * j / SIZE) for k, a in enumerate(amps, 1)) for j in range(SIZE)])
        _cache[key] = t + t[:1]
    return _cache[key]


def bowed(amps, m, dur, attack, release, cents=(-7, 0, 6)):
    """弦の合奏のような持続音。少しずらした 3 本を重ねてうならせる。dur 秒の後、release 秒で消える。"""
    key = ("bowed", amps, m, round(dur, 4), attack, release, cents)
    if key in _cache:
        return _cache[key]
    tab = table(amps)
    n = int((dur + release) * RATE)
    out = [0.0] * n
    rng = random.Random(m * 131 + len(cents))
    for c in cents:
        inc = SIZE * hz(m) * 2 ** (c / 1200) / RATE
        p = rng.random() * SIZE
        for i in range(n):
            j = int(p)
            a = tab[j]
            out[i] += a + (tab[j + 1] - a) * (p - j)
            p += inc
            if p >= SIZE:
                p -= SIZE
    k = 1 / len(cents)
    a, d = int(attack * RATE), int(dur * RATE)
    for i in range(n):
        if i < a:
            e = 0.5 - 0.5 * math.cos(math.pi * i / a)
        elif i < d:
            e = 1.0
        else:
            e = 0.5 + 0.5 * math.cos(math.pi * (i - d) / (n - d))
        out[i] *= e * k
    _cache[key] = out
    return out


def pluck(m, dur, decay, bright, variant=0):
    """弦をはじく音(Karplus-Strong)。decay 秒で −60 dB。bright は最初のノイズを丸める Hz。dur 秒の後は 0.08 秒で消す。"""
    key = ("pluck", m, round(dur, 4), decay, bright, variant)
    if key in _cache:
        return _cache[key]
    period = RATE / hz(m)
    size = int(period - 0.6)
    frac = period - 0.5 - size
    c = (1 - frac) / (1 + frac)
    rng = random.Random(m * 977 + variant)
    line = lowpass([rng.random() * 2 - 1 for _ in range(size)], bright, 2)
    mean = sum(line) / size
    line = [x - mean for x in line]
    g = 0.001 ** (period / (decay * RATE))
    n = int((dur + 0.08) * RATE)
    out = [0.0] * n
    idx = 0
    prev = ax = ay = 0.0
    for i in range(n):
        x = line[idx]
        out[i] = x
        y = g * 0.5 * (x + prev)
        prev = x
        ay = c * (y - ay) + ax
        ax = y
        line[idx] = ay
        idx += 1
        if idx == size:
            idx = 0
    out = norm(fade(out, 0.0005, 0.08))
    _cache[key] = out
    return out


def drum(seed, dur, f0, f1, decay, modes, skin, amount):
    """膜の太鼓。音程の落ちる胴 + 円い膜の倍音 + 打った所のノイズ + 小さな部屋の響き。"""
    out = silence(dur)
    mix(out, thump(dur, f0, f1, decay, amount))
    for ratio, gain, dec in modes:
        tone(out, 0, dur, f0 * ratio, f1 * ratio, gain=gain, decay=dec, bend=0.45)
    mix(out, burst(seed, 0.04, skin, skin * 0.5, 0.8, 70, mode=0), gain=0.3)
    out = lowpass(out, 3000, 1)
    return norm(reverb(norm(out), 0.25, size=0.7, damp=0.45, wet=0.18))


def shaker(seed):
    """高い所だけのノイズの粒(7 kHz より上)。拍を刻む。"""
    out = silence(0.07)
    hiss(random.Random(seed), out, 0, 0.07, 7000, 6500, 1.2, swell=0.35, mode=2)
    out = lowpass(norm(out), 12000, 1)
    return norm(reverb(norm(out), 0.12, size=0.6, damp=0.5, wet=0.2))


# ---- 仕上げ(響き・EQ) -----------------------------------------------------------------------------

def hall(buf, size, damp, wet, predelay=0.02):
    """広い部屋の響き(櫛形 8 本 + 全域通過 4 本。Freeverb の長さ)。同じ長さで返す。"""
    n = len(buf)
    pd = int(predelay * RATE)
    x = [0.0] * pd + buf[:n - pd]
    acc = [0.0] * n
    for d in (1116, 1188, 1277, 1356, 1422, 1491, 1557, 1617):
        line = [0.0] * d
        idx = 0
        store = 0.0
        for i in range(n):
            y = line[idx]
            store = y * (1 - damp) + store * damp
            line[idx] = x[i] + store * size
            idx += 1
            if idx == d:
                idx = 0
            acc[i] += y
    for d in (556, 441, 341, 225):
        line = [0.0] * d
        idx = 0
        for i in range(n):
            b = line[idx]
            v = acc[i]
            line[idx] = v + b * 0.5
            acc[i] = b - v
            idx += 1
            if idx == d:
                idx = 0
    k = wet * rms(buf) / rms(acc)
    return [a + b * k for a, b in zip(buf, acc)]


def biquad(buf, b0, b1, b2, a1, a2):
    out = [0.0] * len(buf)
    x1 = x2 = y1 = y2 = 0.0
    for i, x in enumerate(buf):
        y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        x2, x1, y2, y1 = x1, x, y1, y
        out[i] = y
    return out


def _rbj(kind, f, q=0.7071, gain_db=0.0):
    """RBJ の式の 2 次フィルター係数(b0, b1, b2, a1, a2)。"""
    w = TAU * f / RATE
    cs, al = math.cos(w), math.sin(w) / (2 * q)
    a = 10 ** (gain_db / 40)
    if kind == "lp":
        b, den = ((1 - cs) / 2, 1 - cs, (1 - cs) / 2), (1 + al, -2 * cs, 1 - al)
    elif kind == "hp":
        b, den = ((1 + cs) / 2, -(1 + cs), (1 + cs) / 2), (1 + al, -2 * cs, 1 - al)
    elif kind == "peak":
        b, den = (1 + al * a, -2 * cs, 1 - al * a), (1 + al / a, -2 * cs, 1 - al / a)
    else:  # 高域の棚
        sq = 2 * math.sqrt(a) * al
        b = (a * ((a + 1) + (a - 1) * cs + sq), -2 * a * ((a - 1) + (a + 1) * cs), a * ((a + 1) + (a - 1) * cs - sq))
        den = ((a + 1) - (a - 1) * cs + sq, 2 * ((a - 1) - (a + 1) * cs), (a + 1) - (a - 1) * cs - sq)
    return b[0] / den[0], b[1] / den[0], b[2] / den[0], den[1] / den[0], den[2] / den[0]


def filt(buf, kind, f, q=0.7071, gain_db=0.0):
    return biquad(buf, *_rbj(kind, f, q, gain_db))


# 効果音の合図の所を少し削る(弾いた音 parry と、区画が済んだ音 clear の芯)。写し元の 4 つから 2 つに絞った
CUTS = [(665, 2.2, -10.0), (1060, 2.5, -8.0)]


def master(dry, size, damp, wet, top, extra):
    """1 周の dry に響きと EQ を掛ける。2 周つないで掛け、後ろの 1 周を取る(響きの尾と EQ の状態が頭に回った形になる)。
    extra(高い所だけの粒)は低域通過を通さずに後から足す。"""
    n = len(dry)
    x = filt(hall(dry + dry, size, damp, wet), "hp", 35)
    for f, q, g in CUTS:
        x = filt(x, "peak", f, q, g)
    x = filt(filt(x, "lp", top), "lp", top)
    return [a + b for a, b in zip(x[n:], extra)]


def lines(chords, cap):
    """和音の並び [(拍, 長さ, [音...])] を、声部ごとの音符 [(拍, 長さ, 音)] にする。同じ音が続けば cap 拍までつなぐ。"""
    out = []
    for v in range(len(chords[0][2])):
        cur = None
        for at, length, notes in chords:
            m = notes[v]
            if cur and cur[2] == m and cur[1] + length <= cap:
                cur[1] += length
            else:
                if cur:
                    out.append(tuple(cur))
                cur = [at, length, m]
        out.append(tuple(cur))
    return out


# ---- 曲 --------------------------------------------------------------------------------------------
# 区域ごとに雰囲気を変える。どの曲も 4/4。小節ごとの和音(下から 3 音)・太鼓の 16 分の位置・低い弦のはじき方・歌を変える。

STRINGS = tuple(1.0 / k for k in range(1, 21))
SOFT = tuple(1.0 / k ** 1.6 for k in range(1, 13))
DEEP = (1.0, 0.3, 0.12)


def song(seed, bpm, chords, kick, frame, shake, bass, melody, mel_pluck=False, trem=(), pad=SOFT, pad_gain=0.2,
         wet=0.4, top=5000):
    """1 小節 16 分 × len(chords) 小節の 1 周を作る。
    kick・frame: 太鼓・小さい太鼓の {16 分の位置: 強さ}(全部の小節)。shake: シェイカーの強さ(0 で無し)。
    bass: 低い弦のはじき {16 分の位置: (強さ, オクターブ上げ)}。空なら低い弦は伸ばすだけ。
    melody: [(拍, 長さ, 音)]。mel_pluck なら撥弦、でなければ合奏の弦(1 オクターブ下を重ねる)。trem: 高い弦のトレモロ [(拍, 長さ, 音)]。"""
    beat = 60 / bpm
    s16 = beat / 4
    bars = len(chords)
    n = int(round(bars * 4 * beat * RATE))
    rng = random.Random(seed)
    out = [0.0] * n
    high = [0.0] * n
    taikos = [drum(seed + i, 0.9, 84, 56, 5.0, [(1.59, 0.35, 14), (2.14, 0.22, 18), (2.65, 0.12, 24)], 900, 1.5) for i in range(3)]
    frames = [drum(seed + 10 + i, 0.35, 200, 140, 14.0, [(1.59, 0.3, 30), (2.14, 0.2, 40)], 1300, 1.3) for i in range(2)]
    shakers = [shaker(seed + 20 + i) for i in range(4)] if shake else []

    def at(bar, slot, jitter=0.003):
        return int(((bar * 16 + slot) * s16 + rng.uniform(-jitter, jitter)) * RATE)

    for bar in range(bars):
        fill = bar == bars - 1  # 最後の小節は太鼓を詰めて頭へつなぐ
        hits = dict(kick)
        if fill:
            hits.update({10: 0.6, 13: 0.6, 14: 0.85, 15: 0.7})
        for slot, v in hits.items():
            put(out, taikos[rng.randrange(3)], at(bar, slot), 0.8 * v)
        for slot, v in frame.items():
            put(out, frames[rng.randrange(2)], at(bar, slot), 0.32 * v)
        for slot in range(16 if shake else 0):
            v = (0.55, 0.3, 0.9, 0.3)[slot % 4]
            put(high, shakers[rng.randrange(4)], at(bar, slot, 0.002), 0.11 * shake * v * rng.uniform(0.85, 1.0))
        root = chords[bar][0] - 12
        for slot, (v, up) in bass.items():
            put(out, pluck(root + 12 * up, 0.12, 0.35, 1400, rng.randrange(3)), at(bar, slot), 0.4 * v * rng.uniform(0.9, 1.0))

    for a, length, m in lines([(i * 4, 4, c) for i, c in enumerate(chords)], 8):
        put(out, bowed(pad, m, length * beat, 0.5, 0.8), int(a * beat * RATE), pad_gain)
    for a, length, m in lines([(i * 4, 4, [c[0] - 12]) for i, c in enumerate(chords)], 8):
        put(out, bowed(DEEP, m, length * beat, 0.05, 0.3, (-3, 3)), int(a * beat * RATE), 0.3)

    for a, length, m in melody:
        if mel_pluck:
            put(out, pluck(m, max(1.2, length * beat + 0.5), 2.2, 3000, rng.randrange(3)), int((a * beat + rng.uniform(-0.005, 0.005)) * RATE), 0.55)
        else:
            for octave, gain in ((0, 0.42), (-12, 0.2)):
                put(out, bowed(STRINGS, m + octave, length * beat, 0.07, 0.25), int(a * beat * RATE), gain)
    # 高い弦のトレモロは 16 分で揺らす。1 周が 16 分の整数倍なので、継ぎ目でも揺れがそろう
    for a, length, m in trem:
        note = bowed(STRINGS, m, length * beat, 0.4, 0.5)
        start = int(a * beat * RATE)
        rate = 1 / s16
        note = [s * (1 - 0.7 * (0.5 + 0.5 * math.cos(TAU * rate * (start + i) / RATE))) for i, s in enumerate(note)]
        put(out, note, start, 0.13)
    return master(out, 0.82, 0.4, wet, top, high)


def area1():
    """区域 1。120 BPM・12 小節(24 秒)・ニ短調。太鼓の 3+3+2 と低い弦の 16 分。嵐の入口で、走り出す曲。"""
    dm, bb, c, a, gm = [50, 53, 57], [50, 53, 58], [52, 55, 60], [52, 57, 61], [50, 55, 58]
    chords = [dm, dm, gm, dm, dm, bb, c, a, dm, bb, gm, a]
    accent = [1.0, 0.4, 0.5, 0.4, 0.55, 0.4, 0.9, 0.4, 0.5, 0.4, 0.55, 0.4, 0.9, 0.4, 0.6, 0.45]
    bass = {s: (v, 1 if s in (10, 14) else 0) for s, v in enumerate(accent)}
    melody = [(16, 1, 62), (17, 1, 65), (18, 2, 69), (20, 1.5, 70), (21.5, 0.5, 69), (22, 2, 67),
              (24, 1, 64), (25, 1, 65), (26, 2, 67), (28, 3, 64), (31, 1, 61),
              (32, 2, 69), (34, 1, 70), (35, 1, 69), (36, 2, 74), (38, 2, 72),
              (40, 2, 70), (42, 1, 69), (43, 1, 67), (44, 3, 69), (47, 1, 64)]
    return song(101, 120, chords, {0: 1.0, 6: 0.75, 12: 0.85}, {12: 1.0}, 1.0, bass, melody)


def area2():
    """区域 2。92 BPM・8 小節(約 20.9 秒)・ホ短調。太鼓は薄く、撥弦の分散和音と長い弦。霧の中を探る曲。"""
    em, cmaj, am, b7 = [52, 55, 59], [52, 55, 60], [52, 57, 60], [51, 54, 59]
    chords = [em, em, cmaj, am, em, cmaj, am, b7]
    melody = []
    arp = [64, 67, 71, 74, 71, 67, 64, 59]
    for bar, ch in enumerate(chords):
        shift = ch[0] - 52
        for k, m in enumerate(arp):
            if (bar + k) % 3 != 2:  # ところどころ抜いて、霧の切れ間のように
                melody.append((bar * 4 + k * 0.5, 0.5, m + shift + (12 if bar >= 4 and k == 3 else 0)))
    bass = {0: (0.8, 0), 10: (0.5, 0)}
    return song(202, 92, chords, {0: 0.6}, {8: 0.7}, 0.45, bass, melody, mel_pluck=True, pad_gain=0.26, wet=0.7, top=4200)


def area3():
    """区域 3。132 BPM・12 小節(約 21.8 秒)・イのフリギア(B♭ の濁り)。毎拍の太鼓と 8 分の低い弦。重い砦の曲。"""
    am, bb, gm, dm, e = [57, 60, 64], [58, 62, 65], [55, 58, 62], [50, 57, 62], [52, 56, 59]
    chords = [am, bb, am, bb, am, gm, bb, am, dm, bb, am, e]
    bass = {s: (1.0 if s % 4 == 0 else 0.6, 1 if s in (6, 14) else 0) for s in range(0, 16, 2)}
    melody = [(16, 1, 69), (17, 0.5, 70), (17.5, 0.5, 69), (18, 2, 67), (20, 1, 65), (21, 1, 64), (22, 2, 65),
              (24, 1.5, 70), (25.5, 0.5, 69), (26, 2, 67), (28, 4, 69),
              (32, 1, 74), (33, 1, 72), (34, 1, 70), (35, 1, 69), (36, 2, 70), (38, 2, 72),
              (40, 1, 69), (41, 1, 67), (42, 2, 65), (44, 2, 64), (46, 2, 68)]
    return song(303, 132, chords, {0: 1.0, 4: 0.7, 8: 0.85, 12: 0.7, 14: 0.5}, {4: 0.9, 12: 1.0}, 0.8, bass, melody,
                pad=STRINGS, pad_gain=0.16, wet=0.3)


def area4():
    """区域 4。144 BPM・16 小節(約 26.7 秒)・ハ短調。詰めた太鼓と 16 分の低い弦、9 小節目から高い弦のトレモロ。嵐の目の曲。"""
    cm, ab, eb, bb, g, fm = [48, 51, 55], [48, 51, 56], [51, 55, 58], [50, 53, 58], [50, 55, 59], [48, 53, 56]
    chords = [cm, cm, ab, bb, cm, eb, fm, g, ab, bb, eb, cm, ab, fm, g, g]
    bass = {s: (1.0 if s % 4 == 0 else 0.55, 1 if s % 8 == 6 else 0) for s in range(16)}
    melody = [(16, 2, 67), (18, 1, 68), (19, 1, 70), (20, 3, 72), (23, 1, 70), (24, 2, 68), (26, 2, 67),
              (28, 2, 65), (30, 2, 67),
              (32, 1, 72), (33, 1, 74), (34, 2, 75), (36, 2, 74), (38, 2, 72), (40, 2, 70), (42, 2, 72),
              (44, 3, 67), (47, 1, 70), (48, 2, 72), (50, 2, 75), (52, 2, 77), (54, 2, 75),
              (56, 2, 74), (58, 2, 72), (60, 4, 71)]
    trem = [(32, 8, 79), (40, 8, 77), (48, 8, 79), (56, 8, 74)]
    return song(404, 144, chords, {0: 1.0, 3: 0.6, 6: 0.8, 8: 0.9, 11: 0.6, 14: 0.8}, {4: 1.0, 12: 1.0}, 1.0, bass,
                melody, trem=trem, wet=0.32, top=5500)


def title():
    """タイトルとメニュー(Phase 5)。96 BPM・8 小節(20 秒)・ニ長調(ロ短調・ホ短調を通る)。太鼓は 1 小節に 2 つだけ、
    撥弦の 3 連の分散和音の上に長い弦の歌。区域 1 の曲(ニ短調)と同じ主音で、面に入ると同じ空の下で嵐が来る形にする。"""
    d, bm, g, a, em = [50, 54, 57], [50, 54, 59], [50, 55, 59], [49, 52, 57], [52, 55, 59]
    chords = [d, a, bm, g, d, em, g, a]
    arp = [62, 66, 69, 74, 69, 66]
    plucks = []
    for bar, ch in enumerate(chords):
        shift = ch[1] - 54
        for k, m in enumerate(arp):
            plucks.append((bar * 4 + k * 2 / 3, 2 / 3, m + shift))
    out = song(505, 96, chords, {0: 0.55, 10: 0.35}, {8: 0.45}, 0.0, {0: (0.6, 0)}, plucks, mel_pluck=True,
               pad_gain=0.22, wet=0.6, top=4600)
    # 歌は長い弦(song() の歌は撥弦か弦のどちらか 1 つなので、別に作って重ねる。尾は頭へ回す)
    melody = [(0, 3, 74), (3, 1, 73), (4, 4, 69), (8, 2, 71), (10, 1, 73), (11, 1, 74), (12, 4, 66),
              (16, 3, 74), (19, 1, 76), (20, 2, 78), (22, 2, 76), (24, 3, 74), (27, 1, 71), (28, 4, 73)]
    beat = 60 / 96
    lead = [0.0] * len(out)
    for at, length, m in melody:
        for octave, gain in ((0, 0.3), (-12, 0.12)):
            put(lead, bowed(STRINGS, m + octave, length * beat, 0.12, 0.4), int(at * beat * RATE), gain)
    return [o + v for o, v in zip(out, master(lead, 0.82, 0.4, 0.6, 4600, [0.0] * len(lead)))]


TRACKS = {"title": title, "area1": area1, "area2": area2, "area3": area3, "area4": area4}


# ---- 大きさ・書き出し --------------------------------------------------------------------------------

def loudness(buf, window=None):
    """K 特性に近い重みの大きさ(LUFS 相当)。window 秒を渡すと、その窓の中で一番大きい所。"""
    k = filt(filt(buf, "shelf", 1500, 0.7071, 4.0), "hp", 38, 0.5)
    if window is None:
        ms = sum(s * s for s in k) / len(k)
    else:
        w = int(window * RATE)
        k = [0.0] * w + k + [0.0] * w
        acc = [0.0]
        for s in k:
            acc.append(acc[-1] + s * s)
        ms = max(acc[i + w] - acc[i] for i in range(0, len(k) - w, 441)) / w
    return -0.691 + 10 * math.log10(max(ms, 1e-20))


def target_lufs():
    with wave.open(str(SFX / "parry.wav"), "rb") as w:
        parry = [s / 32768 for s in array.array("h", w.readframes(w.getnframes()))]
    return loudness(parry, 0.4) - BELOW_PARRY_LU


def render(name):
    """1 曲を作って WAV のバイト列にする(16bit・モノラル・RATE)。"""
    loop = TRACKS[name]()
    gain = min(10 ** ((target_lufs() - loudness(loop)) / 20), 10 ** (PEAK_MAX_DB / 20) / max(abs(s) for s in loop))
    n = len(loop)
    f = int(SEAM_FADE * RATE)
    pcm = array.array("h", (max(-32767, min(32767, round(s * gain * 32767 * min(1.0, i / f, (n - 1 - i) / f))))
                            for i, s in enumerate(loop)))
    buf = io.BytesIO()
    with wave.open(buf, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(pcm.tobytes())
    return buf.getvalue()


def main():
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    check = "--check" in sys.argv
    OUT.mkdir(parents=True, exist_ok=True)
    with ProcessPoolExecutor() as pool:
        done = dict(zip(TRACKS, pool.map(render, TRACKS)))
    bad = 0
    for name, data in done.items():
        path = OUT / (name + ".wav")
        if check:
            same = path.exists() and path.read_bytes() == data
            bad += not same
            print("%s: %s" % (name, "同じ" if same else "違う"))
        else:
            path.write_bytes(data)
            print("%s: %.2f 秒 %d バイト" % (name, (len(data) - 44) / 2 / RATE, len(data)))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
