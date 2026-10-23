#!/usr/bin/env python3
"""임시 소리를 합성해 audio/placeholder/ 에 만든다.

실제 에셋(노션 「에셋 목록과 출처」)이 정해지기 전까지 쓰는 자리 표시용이다.
코드로 직접 만든 소리라 라이선스 문제가 없다. 다시 만들 때: python3 tools/gen_placeholder_audio.py
"""
import math
import os
import random
import struct
import wave

RATE = 22050
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "audio", "placeholder")


def write(name, samples):
    os.makedirs(OUT, exist_ok=True)
    peak = max(1e-9, max(abs(s) for s in samples))
    path = os.path.join(OUT, name)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1.0, min(1.0, s / peak * 0.8)) * 32767)) for s in samples))
    print("wrote", path)


def crossfade_loop(samples, fade):
    """끝부분을 앞부분에 겹쳐 이음매 없이 반복되게 한다."""
    body = samples[:-fade]
    for i in range(fade):
        t = i / fade
        body[i] = body[i] * t + samples[len(samples) - fade + i] * (1 - t)
    return body


def brown_noise(n, rng, step=0.02):
    out, v = [], 0.0
    for _ in range(n):
        v = (v + rng.uniform(-step, step)) * 0.998
        out.append(v)
    return out


def room_tone(rng):
    # 시골집 겨울밤: 아주 낮은 바람 소리
    n = RATE * 8
    noise = brown_noise(n + RATE, rng, 0.015)
    slow = [0.6 + 0.4 * math.sin(2 * math.pi * i / (RATE * 4.0)) for i in range(n + RATE)]
    return crossfade_loop([a * b for a, b in zip(noise, slow)], RATE)


def fire_crackle(rng):
    # 아궁이: 낮은 웅웅거림 + 드문드문 탁 튀는 소리
    n = RATE * 6
    base = brown_noise(n + RATE // 2, rng, 0.03)
    out = [b * 0.6 for b in base]
    for _ in range(70):
        start = rng.randrange(0, len(out) - 400)
        amp = rng.uniform(0.3, 1.0)
        for k in range(rng.randrange(60, 300)):
            out[start + k] += amp * rng.uniform(-1, 1) * math.exp(-k / 40.0)
    return crossfade_loop(out, RATE // 2)


def bell(rng):
    # 무당 방울: 금속성 배음이 빨리 사그라지는 짤랑임을 세 번
    n = int(RATE * 2.6)
    out = [0.0] * n
    partials = [(2200, 1.0), (3150, 0.6), (4470, 0.45), (5900, 0.3), (7100, 0.2)]
    for hit_time in (0.0, 0.32, 0.6):
        for jingle in range(4):
            start = int((hit_time + jingle * 0.025 + rng.uniform(0, 0.01)) * RATE)
            detune = rng.uniform(0.97, 1.03)
            for f, a in partials:
                f *= detune
                for k in range(start, n):
                    t = (k - start) / RATE
                    out[k] += a * math.sin(2 * math.pi * f * t) * math.exp(-t * 6.0) * 0.25
    return out


def _lowpass(x, a):
    import numpy as np
    y = np.zeros_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc += a * (x[i] - acc)
        y[i] = acc
    return y


def step_snow(seed):
    # 눈 밟는 소리: 짧게 뽀드득 — 잘게 부서지는 소리 여러 개 + 낮은 눌림
    import numpy as np
    r = np.random.default_rng(seed)
    n = int(RATE * 0.32)
    t = np.arange(n) / RATE
    out = np.zeros(n)
    for _ in range(int(r.integers(18, 30))):
        start = int(r.uniform(0.0, 0.2) * RATE)
        length = int(r.uniform(0.004, 0.02) * RATE)
        seg = r.uniform(-1, 1, length) * np.exp(-np.arange(length) / (length * 0.3))
        out[start:start + length] += seg[: max(0, min(length, n - start))] * r.uniform(0.3, 1.0)
    thump = _lowpass(r.uniform(-1, 1, n), 0.05) * np.exp(-t * 18) * 3.0
    out = _lowpass(out, 0.45) + thump
    out *= np.minimum(1.0, t * 200)   # 딸깍 소리 없이 시작
    return list(out)


def wind_loop(rng):
    # 바깥 겨울바람: 낮게 깔리고 가끔 휘익 (12초 반복)
    import numpy as np
    r = np.random.default_rng(77)
    n = RATE * 12
    noise = r.uniform(-1, 1, n + RATE)
    low = _lowpass(noise, 0.02)
    mid = _lowpass(noise, 0.12) - _lowpass(noise, 0.03)
    t = np.arange(n + RATE) / RATE
    gust = 0.45 + 0.35 * np.sin(2 * np.pi * t / 6.0) + 0.2 * np.sin(2 * np.pi * t / 2.3 + 1.0)
    out = low * 2.5 + mid * gust * 1.6
    return crossfade_loop(list(out), RATE)


def dog_bark(rng):
    # 멀리서 개 짖는 소리 (두 번 컹컹). 멀리 들리게 높은 소리를 깎는다.
    import numpy as np
    r = np.random.default_rng(5)
    n = int(RATE * 1.4)
    out = np.zeros(n)
    for start_s in (0.05, 0.42):
        length = int(0.17 * RATE)
        tt = np.arange(length) / RATE
        f0 = 520 - 900 * tt
        phase = 2 * np.pi * np.cumsum(f0) / RATE
        tone = sum(np.sin(phase * h) / h for h in range(1, 7))
        env = np.minimum(1.0, tt * 120) * np.exp(-tt * 14)
        seg = (tone + r.uniform(-0.6, 0.6, length)) * env
        s0 = int(start_s * RATE)
        out[s0:s0 + length] += seg
    out = _lowpass(out, 0.12)
    # 아주 약한 메아리
    d = int(0.11 * RATE)
    out[d:] += out[:-d] * 0.25
    return list(out)


def broadcast_chime(rng):
    # 마을 방송 스피커: 딩-동 (먼 확성기라 찌그러지고, 지직거린다)
    import numpy as np
    r = np.random.default_rng(9)
    n = int(RATE * 2.2)
    t = np.arange(n) / RATE
    out = np.zeros(n)
    for start, f in ((0.15, 784.0), (0.75, 622.0)):
        tt = np.clip(t - start, 0, None)
        on = (t >= start)
        out += on * np.sin(2 * np.pi * f * tt) * np.exp(-tt * 2.2) * (1 + 0.4 * np.sin(2 * np.pi * f * 2 * tt))
    out = np.tanh(out * 2.5)   # 낡은 확성기
    out += r.uniform(-1, 1, n) * 0.06 * (t < 2.1)
    out = _lowpass(out, 0.35)
    return list(out)


def clock_tick_loop(rng):
    # 대청 벽시계: 똑-딱 (2초에 네 번, 1초 반복이 아니라 4초 반복으로 약간 고르지 않게)
    import numpy as np
    n = RATE * 4
    out = np.zeros(n)
    r = np.random.default_rng(31)
    for k in range(8):
        start = int((k * 0.5 + r.uniform(-0.004, 0.004)) * RATE)
        length = int(0.03 * RATE)
        t = np.arange(length) / RATE
        f = 2400 if k % 2 == 0 else 1900
        click = np.sin(2 * np.pi * f * t) * np.exp(-t * 260) + r.uniform(-0.3, 0.3, length) * np.exp(-t * 500)
        out[start:start + length] += click * (1.0 if k % 2 == 0 else 0.8)
    return list(_lowpass(out, 0.6))


def tv_murmur_loop(rng):
    # 건넛방 TV: 벽 너머로 웅얼거리는 말소리와 가끔 웃음 (알아들을 수 없게 낮게 깎는다)
    import numpy as np
    r = np.random.default_rng(41)
    n = RATE * 10
    t = np.arange(n) / RATE
    out = np.zeros(n)
    pos = 0.0
    while pos < 9.5:
        dur = r.uniform(0.12, 0.3)
        s0 = int(pos * RATE); length = int(dur * RATE)
        tt = np.arange(length) / RATE
        f0 = r.uniform(110, 210)
        syl = sum(np.sin(2 * np.pi * f0 * h * tt) / h for h in range(1, 5))
        env = np.sin(np.pi * tt / dur) ** 1.5
        out[s0:s0 + length] += (syl * env)[: max(0, min(length, n - s0))]
        pos += dur + (r.uniform(0.02, 0.08) if r.random() > 0.15 else r.uniform(0.3, 0.7))
    for lt in (3.2, 7.6):   # 방청객 웃음 비슷한 잡음 덩어리
        s0 = int(lt * RATE); length = int(0.9 * RATE)
        tt = np.arange(length) / RATE
        out[s0:s0 + length] += r.uniform(-1, 1, length) * np.sin(np.pi * tt / 0.9) * (0.6 + 0.4 * np.sin(2 * np.pi * 7 * tt))
    out = _lowpass(_lowpass(out, 0.08), 0.1)   # 벽 너머
    return crossfade_loop(list(out), RATE // 2)


def step_wood(seed):
    # 마루 밟는 소리: 낮은 쿵 + 짧은 삐걱
    import numpy as np
    r = np.random.default_rng(seed)
    n = int(RATE * 0.35)
    t = np.arange(n) / RATE
    thump = _lowpass(r.uniform(-1, 1, n), 0.04) * np.exp(-t * 30) * 4.0
    creak = np.zeros(n)
    if r.random() > 0.4:
        s0 = int(r.uniform(0.04, 0.1) * RATE); length = int(r.uniform(0.08, 0.16) * RATE)
        tt = np.arange(length) / RATE
        f = r.uniform(380, 620) + 120 * tt / tt[-1]
        creak[s0:s0 + length] = np.sign(np.sin(2 * np.pi * np.cumsum(f) / RATE)) * np.sin(np.pi * tt / tt[-1]) * 0.25
    out = thump + _lowpass(creak, 0.3)
    out *= np.minimum(1.0, t * 300)
    return list(out)


def gut_drums_loop(seed):
    # 멀리서 들리는 굿: 장구(덩·기덕)와 징. 8초(마디 4개) 반복.
    import numpy as np
    r = np.random.default_rng(seed)
    n = RATE * 8
    out = np.zeros(n + RATE * 3)
    beat = 8.0 / 12.0   # 한 박 (마디 4개 × 3박 = 8초에 딱 맞춘다)

    def hit(t0, kind, amp):
        s0 = int(t0 * RATE)
        if kind == "deong":   # 양손: 낮은 북편 + 채편
            length = int(0.5 * RATE)
            tt = np.arange(length) / RATE
            body = np.sin(2 * np.pi * (95 + 40 * np.exp(-tt * 30)) * tt) * np.exp(-tt * 7)
            slap = _lowpass(r.uniform(-1, 1, length), 0.35) * np.exp(-tt * 45) * 0.6
            out[s0:s0 + length] += amp * (body + slap)
        elif kind == "gi":    # 채편만: 높고 짧은 딱
            length = int(0.15 * RATE)
            tt = np.arange(length) / RATE
            out[s0:s0 + length] += amp * (_lowpass(r.uniform(-1, 1, length), 0.5) * np.exp(-tt * 60) * 0.7 + np.sin(2 * np.pi * 420 * tt) * np.exp(-tt * 40) * 0.3)
        elif kind == "jing":  # 징: 낮고 길게 맥놀이
            length = int(3.0 * RATE)
            tt = np.arange(length) / RATE
            g = sum(a * np.sin(2 * np.pi * f * tt) for f, a in [(148, 1.0), (151.5, 0.8), (296, 0.25), (447, 0.12)])
            out[s0:s0 + length] += amp * g * np.exp(-tt * 0.9) * np.minimum(1.0, tt * 40) * 0.45

    pattern = [("deong", 0.0), ("gi", 1.0), ("gi", 1.5), ("deong", 2.0), ("gi", 2.5)]   # 덩 기덕 덩 기
    for bar in range(4):
        t_bar = bar * beat * 3
        for kind, b in pattern:
            hit(t_bar + b * beat + r.uniform(-0.012, 0.012), kind, r.uniform(0.75, 1.0))
    hit(0.0, "jing", 1.0)
    hit(beat * 6, "jing", 0.8)
    out = _lowpass(out, 0.25)   # 산 너머, 멀리
    loop = out[:n].copy()
    loop[:RATE * 3] += out[n:n + RATE * 3]   # 꼬리를 앞에 겹친다
    return list(loop)


if __name__ == "__main__":
    rng = random.Random(2004)
    write("room_tone_loop.wav", room_tone(rng))
    write("fire_crackle_loop.wav", fire_crackle(rng))
    write("bell.wav", bell(rng))
    for i in range(3):
        write("step_snow_%d.wav" % i, step_snow(10 + i))
    write("wind_loop.wav", wind_loop(rng))
    write("dog_bark.wav", dog_bark(rng))
    write("broadcast_chime.wav", broadcast_chime(rng))
    write("clock_tick_loop.wav", clock_tick_loop(rng))
    write("tv_murmur_loop.wav", tv_murmur_loop(rng))
    for i in range(3):
        write("step_wood_%d.wav" % i, step_wood(20 + i))
    write("gut_drums_loop.wav", gut_drums_loop(2004))
