# 사람 모델 (MakeHuman 기반)

`art/characters/<이름>/`의 부품(.glb)은 이 폴더의 스크립트로 만든다. `tools/build_scenes.gd`가 부품을 사람의 관절(목·어깨·엉덩이)에 붙인다.

- 몸: [MakeHuman](https://github.com/makehumancommunity/makehuman) 기본 몸(hm08)과 타깃(나이·성별·인종·키). **CC0** (2020년 9월 공개).
- 얼굴: 사진을 앞에서 비춘다. 할아버지는 `art/props/grandpa_portrait.png`(Canva 생성, 실존 인물 아님).
- 옷: 피부를 부풀려 저고리·바지를 만들고, 동정·옷고름·대님·고무신을 붙인다.

## 다시 만들기 (할아버지)

```sh
# MakeHuman 데이터 (필요한 폴더만)
git clone --depth 1 --filter=blob:none --sparse https://github.com/makehumancommunity/makehuman mh
git -C mh sparse-checkout set makehuman/data/3dobjs makehuman/data/targets/macrodetails makehuman/data/rigs makehuman/data/eyes
python3 tools/blender/make_grandpa_face.py /tmp/face.png
# bpy(Blender 4.x 이상)로
for P in stand sit; do FACE_PNG=/tmp/face.png POSE=$P python tools/blender/mh_character.py -- mh/makehuman/data out/; done
# out/의 torso·head·arm_l·arm_r·leg_l·leg_r·seated_legs.glb를 art/characters/grandpa/로,
# joints_stand.json + joints_sit.json(→ "sit")을 합쳐 art/characters/grandpa/joints.json으로
GODOT=godot sh tools/rebuild.sh
```
