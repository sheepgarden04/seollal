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


if __name__ == "__main__":
    rng = random.Random(2004)
    write("room_tone_loop.wav", room_tone(rng))
    write("fire_crackle_loop.wav", fire_crackle(rng))
    write("bell.wav", bell(rng))
