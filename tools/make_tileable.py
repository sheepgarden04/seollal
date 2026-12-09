# 생성 이미지를 반복 텍스처로 만든다: 반 칸 밀어 이음매를 가운데로 옮기고, 가장자리와 섞는다.
#   python3 tools/make_tileable.py 입력.png 출력.jpg [크기]
import sys
import numpy as np
from PIL import Image

src, dst = sys.argv[1], sys.argv[2]
size = int(sys.argv[3]) if len(sys.argv) > 3 else 1024
img = np.asarray(Image.open(src).convert("RGB").resize((size, size), Image.LANCZOS), float)
shifted = np.roll(np.roll(img, size // 2, 0), size // 2, 1)
# 가장자리는 원본(shifted의 가운데 = 이음매 없음), 가운데는 원본 그대로가 되도록 섞는다
t = np.linspace(0, 1, size)
w1 = np.clip(np.minimum(t, 1 - t) * 2 / 0.35, 0, 1)   # 가장자리에서 0, 안쪽 17.5%부터 1
w = np.minimum(w1[:, None], w1[None, :])[..., None]
out = img * w + shifted * (1 - w)
Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).save(dst, quality=88)
print("saved", dst)
