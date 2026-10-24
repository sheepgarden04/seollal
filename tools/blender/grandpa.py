# 다시 만들기 (Blender 4.x 이상 bpy 또는 blender -b -P):
#   python3 tools/blender/make_grandpa_face.py /tmp/face.png
#   python tools/blender/grandpa.py -- art/characters/grandpa /tmp/face.png
#   GODOT=godot sh tools/rebuild.sh   (tools/build_scenes.gd가 부품을 할아버지에 붙인다)
# 할아버지 (최종본에 가까운 시안). 로우폴리 + 사진 얼굴 (칠라스 아트풍).
# 부품을 따로 내보낸다: torso / head / arm_l / arm_r / leg_l / leg_r / seated_legs (.glb)
# 좌표: Blender Z가 위, 캐릭터는 +Y를 본다 (glTF로 내보내면 Godot의 -Z = 앞).
# 부품 원점 = Godot Person의 관절 자리: 몸통 1.05, 머리 1.62, 어깨 (±0.275, 1.49), 엉덩이 (±0.11, 0.69)
import bpy, bmesh, math, sys, os
from mathutils import Vector

out_dir = sys.argv[-2]
face_png = sys.argv[-1]
os.makedirs(out_dir, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def srgb(c):
    return tuple(x ** 2.2 for x in c)


def mat(name, color, rough=0.85, image=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*srgb(color), 1)
    b.inputs["Roughness"].default_value = rough
    m.use_backface_culling = True   # glTF 한면 재질 (열린 머리카락 안쪽이 검게 보이지 않게)
    if image:
        t = m.node_tree.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(image)
        m.node_tree.links.new(t.outputs["Color"], b.inputs["Base Color"])
    return m


JACKET = mat("Jacket", (0.13, 0.12, 0.13), 0.7)          # 짙은 저고리 (영정 사진과 같다)
COLLAR = mat("Collar", (0.9, 0.88, 0.82), 0.8)           # 흰 동정
PANTS = mat("Pants", (0.55, 0.52, 0.47), 0.9)            # 누런 회색 바지
BAND = mat("Daenim", (0.25, 0.23, 0.22), 0.9)            # 대님
SHOE = mat("Gomusin", (0.07, 0.07, 0.08), 0.35)          # 검정 고무신
SKIN = mat("Skin", (0.8, 0.64, 0.52), 0.65)
HAIR = mat("Hair", (0.62, 0.62, 0.62), 0.9)              # 짧은 흰머리
FACE = mat("Face", (1, 1, 1), 0.6, face_png)


def lathe(name, rings, segs=20, cap_bottom=True, cap_top=False):
    """rings: [(z, rx, ry, cy, material)] 아래에서 위로. 타원 고리를 이어 붙인다."""
    bm = bmesh.new()
    loops = []
    for z, rx, ry, cy, _m in rings:
        loop = []
        for i in range(segs):
            a = 2 * math.pi * i / segs
            loop.append(bm.verts.new((math.sin(a) * rx, cy + math.cos(a) * ry, z)))
        loops.append(loop)
    mats = []
    for k in range(len(loops) - 1):
        for i in range(segs):
            j = (i + 1) % segs
            f = bm.faces.new((loops[k][i], loops[k][j], loops[k + 1][j], loops[k + 1][i]))
            mats.append(rings[k][4])
            f.material_index = len(mats) - 1
    if cap_bottom:
        f = bm.faces.new(list(reversed(loops[0])))
        mats.append(rings[0][4]); f.material_index = len(mats) - 1
    if cap_top:
        f = bm.faces.new(loops[-1])
        mats.append(rings[-1][4]); f.material_index = len(mats) - 1
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    scene.collection.objects.link(ob)
    uniq = []
    for m in mats:
        if m not in uniq:
            uniq.append(m)
    for m in uniq:
        me.materials.append(m)
    for p, m in zip(me.polygons, mats):
        p.material_index = uniq.index(m)
    return ob


def smooth(ob, levels=1):
    bpy.context.view_layer.objects.active = ob
    for o in scene.objects:
        o.select_set(o == ob)
    if levels:
        mod = ob.modifiers.new("sub", "SUBSURF")
        mod.levels = levels
        mod.render_levels = levels
        bpy.ops.object.modifier_apply(modifier="sub")
    bpy.ops.object.shade_smooth()


def join(obs, name):
    for o in scene.objects:
        o.select_set(o in obs)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.join()
    obs[0].name = name
    return obs[0]


def box(name, size, loc, material, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = bpy.context.object
    o.name = name
    o.scale = size
    bpy.ops.object.transform_apply(scale=True, rotation=True, location=False)
    o.data.materials.append(material)
    return o


def ellipsoid(name, r, loc, material, segs=16, rings=10):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=1, location=loc, segments=segs, ring_count=rings)
    o = bpy.context.object
    o.name = name
    o.scale = r
    bpy.ops.object.transform_apply(scale=True)
    o.data.materials.append(material)
    bpy.ops.object.shade_smooth()
    return o


def tube(name, a, b, r0, r1, material, segs=12):
    a, b = Vector(a), Vector(b)
    d = b - a
    bpy.ops.mesh.primitive_cone_add(vertices=segs, radius1=r0, radius2=r1, depth=d.length, location=(a + b) / 2)
    o = bpy.context.object
    o.name = name
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d.normalized())
    bpy.ops.object.transform_apply(rotation=True)
    o.data.materials.append(material)
    bpy.ops.object.shade_smooth()
    return o


def fix_normals(ob):
    for o in scene.objects:
        o.select_set(o == ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")


def export(ob, origin, fname):
    fix_normals(ob)
    # 원점을 관절 자리로 옮긴다
    ob.location = (-origin[0], -origin[1], -origin[2])
    for o in scene.objects:
        o.select_set(o == ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.transform_apply(location=True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(out_dir, fname), use_selection=True, export_format="GLB",
                              export_apply=True, export_yup=True)


# ---------- 몸통: 바지 허리 + 짧은 저고리. 등이 조금 굽었다 ----------
P, J = PANTS, JACKET
torso = lathe("Torso", [
    (0.62, 0.19, 0.15, 0.0, P),
    (0.72, 0.2, 0.16, 0.0, P),
    (0.84, 0.205, 0.16, 0.0, P),
    (0.86, 0.225, 0.18, 0.005, J),   # 저고리 밑단이 바지 위로 살짝 퍼진다
    (0.95, 0.215, 0.165, 0.01, J),
    (1.1, 0.205, 0.15, 0.0, J),
    (1.25, 0.215, 0.145, -0.01, J),
    (1.33, 0.225, 0.14, -0.02, J),   # 굽은 등
    (1.41, 0.215, 0.13, -0.02, J),   # 처진 어깨
    (1.46, 0.16, 0.105, -0.015, J),
    (1.5, 0.09, 0.075, -0.005, J),
    (1.52, 0.06, 0.055, 0.01, SKIN),
    (1.56, 0.055, 0.05, 0.015, SKIN),
], segs=20, cap_top=True)
smooth(torso, 1)
# 동정(흰 깃)과 깃: 목에서 가슴으로 V자
parts = [torso]
for side in (-1, 1):
    # 동정: 목 옆(어깨선)에서 가슴 가운데로 내려오는 흰 띠, 그 바깥은 짙은 깃
    a = Vector((side * 0.065, 0.06, 1.49)); b = Vector((side * -0.01, 0.152, 1.3))
    parts.append(tube("Dongjeong%d" % side, a, b, 0.016, 0.016, COLLAR, 8))
    a2 = a + Vector((side * 0.03, 0.0, -0.02)); b2 = b + Vector((side * 0.035, 0.0, -0.03))
    parts.append(tube("Git%d" % side, a2, b2, 0.022, 0.022, JACKET, 8))
parts.append(box("CollarBack", (0.12, 0.02, 0.03), (0, -0.045, 1.505), COLLAR))
# 옷고름: 오른쪽 가슴에서 두 가닥
for k, (dx, ln) in enumerate([(0.0, 0.26), (0.03, 0.2)]):
    parts.append(box("Otgoreum%d" % k, (0.035, 0.01, ln), (0.07 + dx, 0.158, 1.2 - ln * 0.5 + 0.06), JACKET,
                     rot=(0, math.radians(-8 + k * 10), 0)))
parts.append(ellipsoid("Knot", (0.03, 0.02, 0.022), (0.075, 0.16, 1.26), JACKET, 10, 6))
torso = join(parts, "Torso")
export(torso, (0, 0, 1.05), "torso.glb")
bpy.data.objects.remove(torso)

# ---------- 머리: 사진 얼굴을 앞에서 비춘다 ----------
head = ellipsoid("Head", (0.093, 0.1, 0.122), (0, 0, 0), SKIN, 36, 24)
me = head.data
bm = bmesh.new()
bm.from_mesh(me)
for v in bm.verts:
    x, y, z = v.co
    if z < -0.02:   # 턱으로 갈수록 좁게
        t = min(1.0, (-0.02 - z) / 0.1)
        v.co.x *= 1.0 - 0.28 * t
        v.co.y *= 1.0 - 0.12 * t
    if y > 0.05 and -0.03 < z < 0.04 and abs(x) < 0.05:   # 광대·눈두덩이 쪽 살짝 평평하게
        v.co.y -= 0.006
    if y < -0.02 and z > -0.05:   # 뒤통수
        v.co.y *= 1.05
    if y > 0.0:   # 코와 이마·광대 볼륨 (사진의 코 자리에 맞춘다)
        v.co.y += 0.014 * math.exp(-(x * x) / 0.00018 - ((z + 0.035) ** 2) / 0.0009)
        v.co.y += 0.004 * math.exp(-(x * x) / 0.002 - ((z - 0.045) ** 2) / 0.001)
bm.to_mesh(me)
bm.free()
# 앞을 보는 면은 사진, 위·뒤는 흰머리, 나머지는 피부
me.materials.append(FACE)
me.materials.append(HAIR)
uv = me.uv_layers.active   # 구에 이미 있는 UV를 고쳐 쓴다 (새로 만들면 렌더가 옛 UV를 쓴다)
# 사진(384x512)에서 얼굴 자리: 귀 x 100~290, 머리 꼭대기 y 40, 턱 y 300
for p in me.polygons:
    n = p.normal
    c = p.center
    if n.y > 0.25 and c.z > -0.125:
        p.material_index = 1
    elif c.z > 0.035 and n.y < 0.5:
        p.material_index = 2
    else:
        p.material_index = 0
    for li in p.loop_indices:
        co = me.vertices[me.loops[li].vertex_index].co
        u = (195 - co.x / 0.093 * 92) / 384   # 앞에서 보면 +x가 왼쪽
        v = (40 + (0.125 - co.z) / 0.25 * 262) / 512
        uv.data[li].uv = (u, 1 - v)
smooth(head, 0)
hp = [head]
for s in (-1, 1):
    hp.append(ellipsoid("Ear%d" % s, (0.012, 0.024, 0.034), (s * 0.093, -0.005, 0.0), SKIN, 10, 8))
# 짧게 깎은 흰머리 (뒤·옆)
hair = ellipsoid("HairCap", (0.096, 0.104, 0.1), (0, -0.01, 0.03), HAIR, 28, 16)
bm = bmesh.new()
bm.from_mesh(hair.data)
bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.y > 0.0 or v.co.z < -0.045], context="VERTS")
bm.to_mesh(hair.data)
bm.free()
hp.append(hair)
head = join(hp, "Head")
export(head, (0, 0, 0), "head.glb")
bpy.data.objects.remove(head)

# ---------- 팔: 넓은 저고리 소매 + 손 ----------
for side, fname in ((-1, "arm_l.glb"), (1, "arm_r.glb")):
    sleeve = lathe("Sleeve", [
        (-0.5, 0.045, 0.044, 0.0, J),
        (-0.45, 0.054, 0.052, 0.0, J),
        (-0.28, 0.06, 0.058, 0.004, J),
        (-0.1, 0.057, 0.055, 0.0, J),
        (0.0, 0.052, 0.05, 0.0, J),
        (0.035, 0.03, 0.03, 0.0, J),
    ], segs=14, cap_bottom=False, cap_top=True)
    smooth(sleeve, 1)
    ap = [sleeve]
    ap.append(ellipsoid("Wrist", (0.028, 0.026, 0.04), (0, 0.0, -0.51), SKIN, 10, 6))
    palm = ellipsoid("Palm", (0.024, 0.042, 0.055), (side * 0.004, 0.008, -0.57), SKIN, 12, 8)
    ap.append(palm)
    ap.append(ellipsoid("Thumb", (0.014, 0.014, 0.035), (side * -0.02, 0.032, -0.56), SKIN, 8, 6))
    ap.append(ellipsoid("Fingers", (0.024, 0.038, 0.04), (side * 0.006, 0.012, -0.64), SKIN, 10, 6))
    arm = join(ap, "Arm")
    arm.rotation_euler = (math.radians(4), 0, 0)   # 팔이 살짝 앞으로
    export(arm, (0, 0, 0), fname)
    bpy.data.objects.remove(arm)

# ---------- 다리: 통 넓은 바지, 발목은 대님으로 묶고, 고무신 ----------
def leg_mesh(side):
    pants = lathe("PantsLeg", [
        (-0.62, 0.05, 0.05, 0.0, BAND),
        (-0.6, 0.058, 0.058, 0.0, BAND),
        (-0.57, 0.072, 0.072, 0.0, P),   # 대님 위로 불룩
        (-0.47, 0.088, 0.088, 0.0, P),
        (-0.3, 0.092, 0.095, 0.005, P),
        (-0.1, 0.1, 0.105, 0.0, P),
        (0.03, 0.105, 0.115, 0.0, P),
    ], segs=14, cap_bottom=True, cap_top=True)
    smooth(pants, 1)
    lp = [pants]
    shoe = ellipsoid("Gomusin", (0.048, 0.125, 0.04), (0, 0.04, -0.655), SHOE, 16, 8)
    bm = bmesh.new()
    bm.from_mesh(shoe.data)
    for v in bm.verts:
        if v.co.y > 0.09:    # 앞코가 살짝 들린다
            v.co.z += (v.co.y - 0.09) * 0.6
        if v.co.z < -0.68:
            v.co.z = -0.68   # 바닥은 평평하게
    bm.to_mesh(shoe.data)
    bm.free()
    lp.append(shoe)
    return join(lp, "Leg")


for side, fname in ((-1, "leg_l.glb"), (1, "leg_r.glb")):
    leg = leg_mesh(side)
    export(leg, (0, 0, 0), fname)
    bpy.data.objects.remove(leg)

# ---------- 앉은 다리 (양반다리): 엉덩이 → 바깥 무릎 → 반대쪽 발목 ----------
sp = []
for side in (-1, 1):
    hip = (side * 0.1, 0.02, 0.12)
    knee = (side * 0.3, 0.24, 0.1)
    ankle = (side * -0.1, 0.32, 0.07)
    sp.append(tube("Thigh%d" % side, hip, knee, 0.105, 0.085, P))
    sp.append(ellipsoid("Knee%d" % side, (0.085, 0.085, 0.08), knee, P, 12, 8))
    sp.append(tube("Shin%d" % side, knee, ankle, 0.08, 0.065, P))
    foot = ellipsoid("Foot%d" % side, (0.04, 0.1, 0.035), (side * -0.17, 0.3, 0.05), SHOE, 12, 6)
    foot.rotation_euler = (0, 0, side * math.radians(-65))
    bpy.ops.object.transform_apply(rotation=True)
    sp.append(foot)
seated = join(sp, "SeatedLegs")
export(seated, (0, 0, 0), "seated_legs.glb")
bpy.data.objects.remove(seated)
print("grandpa parts exported to", out_dir)
