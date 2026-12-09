# 마을 표면 텍스처를 코드로 만든다 (외부 에셋 없이, 저작권 걱정 없이).
#   python3 tools/gen_textures.py
# 결과: art/textures/*.jpg (512x512, 이음매 없이 반복된다)
# 실제 사진 텍스처(CC0)로 바꾸고 싶으면 같은 이름으로 덮어쓰면 된다.
import os
import sys
import numpy as np
from PIL import Image, ImageFilter

N = 512
OUT = os.path.join(os.path.dirname(__file__), "..", "art", "textures")
rng = np.random.default_rng(2004)


def tile_noise(scale, octaves=4, seed=0):
    """이음매 없는 값 노이즈 (0~1)"""
    r = np.random.default_rng(seed)
    acc = np.zeros((N, N))
    amp, total = 1.0, 0.0
    for o in range(octaves):
        cells = max(2, int(scale * (2 ** o)))
        grid = r.random((cells, cells))
        # 반복되도록 감싼다
        y = np.linspace(0, cells, N, endpoint=False)
        x = np.linspace(0, cells, N, endpoint=False)
        yi = np.floor(y).astype(int); xi = np.floor(x).astype(int)
        fy = (y - yi)[:, None]; fx = (x - xi)[None, :]
        fy = fy * fy * (3 - 2 * fy); fx = fx * fx * (3 - 2 * fx)
        a = grid[yi % cells][:, xi % cells]
        b = grid[yi % cells][:, (xi + 1) % cells]
        c = grid[(yi + 1) % cells][:, xi % cells]
        d = grid[(yi + 1) % cells][:, (xi + 1) % cells]
        acc += amp * (a * (1 - fx) * (1 - fy) + b * fx * (1 - fy) + c * (1 - fx) * fy + d * fx * fy)
        total += amp
        amp *= 0.5
    return acc / total


def colorize(v, lo, hi):
    lo = np.array(lo, float); hi = np.array(hi, float)
    return lo + (hi - lo) * v[..., None]


# 생성 이미지(Canva)로 바꾼 텍스처는 덮어쓰지 않는다. 다시 만들려면 --force
PHOTO = {"roof_tile", "stone_wall"}


def save(name, rgb):
    if name in PHOTO and "--force" not in sys.argv:
        print("skip (photo texture)", name)
        return
    os.makedirs(OUT, exist_ok=True)
    img = Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8))
    img.save(os.path.join(OUT, name + ".jpg"), quality=86)
    print("saved", name)


def grain(amount, seed):
    return (np.random.default_rng(seed).random((N, N)) - 0.5) * amount


# 흙벽·회벽: 얼룩, 아래쪽 물때는 월드 좌표를 모르니 넣지 않는다
def plaster():
    v = tile_noise(4, 5, 1) * 0.6 + tile_noise(24, 2, 2) * 0.4
    rgb = colorize(v, (168, 156, 138), (222, 214, 198))
    stains = np.clip(tile_noise(3, 3, 3) - 0.55, 0, 1) * 2.2
    rgb *= (1 - stains[..., None] * 0.35)
    cracks = (np.abs(tile_noise(10, 3, 4) - 0.5) < 0.0025) & (tile_noise(3, 2, 6) > 0.6)
    rgb[cracks] *= 0.75
    rgb += grain(14, 5)[..., None]
    save("plaster", rgb)


# 돌담: 둥근 돌 + 흙 줄눈
def stone_wall():
    pts = rng.random((70, 2)) * N
    yy, xx = np.mgrid[0:N, 0:N]
    d1 = np.full((N, N), 1e9); d2 = np.full((N, N), 1e9); idx = np.zeros((N, N), int)
    for i, (px, py) in enumerate(pts):
        for ox in (-N, 0, N):
            for oy in (-N, 0, N):
                dx = xx - (px + ox); dy = (yy - (py + oy)) * 1.35   # 가로로 긴 돌
                d = np.sqrt(dx * dx + dy * dy)
                closer = d < d1
                d2 = np.where(closer, d1, np.minimum(d2, d))
                idx = np.where(closer, i, idx)
                d1 = np.where(closer, d, d1)
    edge = np.clip((d2 - d1) / 10.0, 0, 1)
    tone = np.random.default_rng(7).random(len(pts))[idx]
    v = 0.35 + tone * 0.4 + tile_noise(16, 3, 8) * 0.25
    stone = colorize(np.clip(v, 0, 1), (70, 68, 64), (165, 160, 150))
    mortar = np.array([92, 80, 64], float)
    rgb = stone * edge[..., None] ** 0.5 + mortar * (1 - edge[..., None] ** 0.5)
    rgb *= (0.75 + 0.25 * edge)[..., None]
    rgb += grain(18, 9)[..., None]
    save("stone_wall", rgb)


# 기와: 짙은 회색 골 + 줄
def roof_tile():
    yy, xx = np.mgrid[0:N, 0:N]
    cols = 16; rows = 8
    u = (xx / N * cols) % 1.0
    v = (yy / N * rows) % 1.0
    ridge = np.cos((u - 0.5) * np.pi) ** 0.6          # 둥근 골
    overlap = np.clip(1.0 - v * 1.15, 0, 1) ** 0.3      # 아래 장이 위 장 밑으로
    shade = 0.35 + 0.65 * ridge * (0.55 + 0.45 * overlap)
    shade *= 0.85 + tile_noise(6, 3, 11) * 0.3
    rgb = colorize(np.clip(shade, 0, 1), (28, 30, 34), (112, 116, 122))
    moss = np.clip(tile_noise(5, 3, 12) - 0.6, 0, 1) * 2
    rgb = rgb * (1 - moss[..., None] * 0.4) + np.array([60, 70, 45]) * moss[..., None] * 0.4
    rgb += grain(10, 13)[..., None]
    save("roof_tile", rgb)


# 함석(골함석) 지붕: 새마을운동 때 칠한 파랑·빨강이 바랜 색
def tin_roof(name, base):
    yy, xx = np.mgrid[0:N, 0:N]
    corr = 0.5 + 0.5 * np.sin(xx / N * 2 * np.pi * 24)
    rust = np.clip(tile_noise(6, 4, 21) - 0.5, 0, 1) * 2.0
    streak = tile_noise(2, 2, 22)[:, :] * 0.2
    rgb = np.array(base, float) * (0.7 + 0.3 * corr[..., None]) * (0.9 + streak[..., None])
    rgb = rgb * (1 - rust[..., None] * 0.7) + np.array([120, 62, 30]) * rust[..., None] * 0.7
    rgb += grain(10, 23)[..., None]
    save(name, rgb)


# 나무: 기둥·대문·마루
def wood():
    yy, xx = np.mgrid[0:N, 0:N]
    warp = tile_noise(3, 3, 31) * 6.0
    rings = 0.5 + 0.5 * np.sin((xx / N * 2 * np.pi * 7) + warp * 2.0)
    fine = tile_noise(64, 2, 32)
    v = rings * 0.55 + fine * 0.25 + tile_noise(4, 2, 33) * 0.2
    rgb = colorize(v, (62, 40, 24), (138, 98, 62))
    planks = (yy % (N // 4)) < 2
    rgb[planks] *= 0.5
    rgb += grain(10, 34)[..., None]
    save("wood", rgb)


# 눈: 거의 흰색, 푸른 그늘, 반짝이
def snow():
    v = tile_noise(3, 5, 41) * 0.7 + tile_noise(30, 2, 42) * 0.3
    rgb = colorize(v, (196, 204, 218), (244, 246, 250))
    sparkle = np.random.default_rng(43).random((N, N)) > 0.997
    rgb[sparkle] = 255
    prints = np.clip(tile_noise(9, 2, 44) - 0.7, 0, 1) * 2.5
    rgb *= (1 - prints[..., None] * 0.12)
    save("snow", rgb)


# 마을 길: 눈 녹은 흙 + 바퀴 자국 + 남은 눈
def road():
    v = tile_noise(5, 5, 51)
    mud = colorize(v, (62, 54, 46), (118, 106, 92))
    snowy = np.clip(tile_noise(4, 4, 52) * 1.6 - 0.55, 0, 1)
    yy, xx = np.mgrid[0:N, 0:N]
    # 바퀴 자국은 길 방향을 몰라 넣지 않는다 (가로·세로 길에 같은 텍스처를 쓴다)
    rgb = mud * (1 - snowy[..., None]) + np.array([215, 220, 228]) * snowy[..., None]
    rgb += grain(16, 53)[..., None]
    save("road", rgb)


# 시멘트: 마을회관·다리·전봇대
def concrete():
    v = tile_noise(6, 5, 61) * 0.7 + tile_noise(40, 2, 62) * 0.3
    rgb = colorize(v, (120, 120, 116), (178, 176, 170))
    stain = np.clip(tile_noise(2, 3, 63) - 0.5, 0, 1) * 1.6
    rgb *= (1 - stain[..., None] * 0.35)
    rgb += grain(20, 64)[..., None]
    save("concrete", rgb)


# 한지 창살 문: 격자 + 종이 결 (빛이 비친다)
def paper_door():
    yy, xx = np.mgrid[0:N, 0:N]
    paper = colorize(tile_noise(20, 3, 71), (214, 204, 180), (240, 232, 214))
    fibers = tile_noise(80, 1, 72)
    paper *= (0.94 + fibers * 0.08)[..., None]
    bar = ((xx % (N // 6)) < 10) | ((yy % (N // 8)) < 10)
    paper[bar] = np.array([92, 64, 40]) * (0.85 + tile_noise(8, 2, 73)[bar] * 0.3)[..., None]
    save("paper_door", paper)


# 논: 눈 덮인 그루터기
def paddy():
    v = tile_noise(4, 4, 81)
    rgb = colorize(v, (200, 206, 214), (238, 240, 244))
    yy, xx = np.mgrid[0:N, 0:N]
    stub = ((xx % 16) < 2) & ((yy % 20) < 3) & (np.random.default_rng(82).random((N, N)) > 0.35)
    rgb[stub] = np.array([120, 104, 70])
    rgb += grain(10, 83)[..., None]
    save("paddy", rgb)


# 나무껍질: 당산나무·장승
def bark():
    yy, xx = np.mgrid[0:N, 0:N]
    warp = tile_noise(4, 3, 91) * 4
    fur = np.abs(np.sin(xx / N * 2 * np.pi * 14 + warp))
    v = fur * 0.6 + tile_noise(30, 2, 92) * 0.4
    rgb = colorize(v, (34, 28, 22), (104, 90, 74))
    rgb += grain(12, 93)[..., None]
    save("bark", rgb)


if __name__ == "__main__":
    plaster(); stone_wall(); roof_tile()
    tin_roof("tin_roof_blue", (64, 104, 140)); tin_roof("tin_roof_red", (150, 64, 52))
    wood(); snow(); road(); concrete(); paper_door(); paddy(); bark()
