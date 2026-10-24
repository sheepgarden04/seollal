# 영정 사진(흑백, art/props/grandpa_portrait.png)을 할아버지 얼굴 텍스처로: 피부는 따뜻하게, 이마 위 머리카락은 회색 그대로.
#   python3 tools/blender/make_grandpa_face.py 출력.png
import sys
import numpy as np
from PIL import Image

im = Image.open("art/props/grandpa_portrait.png").convert("L")
a = np.asarray(im, float) / 255
H = a.shape[0]
skin = np.array([1.0, 0.80, 0.66])
ys = np.arange(H)[:, None] / H
hair_w = np.clip((0.30 - ys) / 0.08, 0, 1)
rgb = a[..., None] * (skin * 1.12 * (1 - hair_w[..., None]) + np.array([0.95, 0.95, 0.97]) * hair_w[..., None])
Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8)).save(sys.argv[1])
