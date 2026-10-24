# MakeHuman(CC0) 기본 몸 → 나이·인종·성별 타깃 → 뼈대·가중치 → 자세. 단계 1: 몸만 만들어 렌더해 본다.
import bpy, bmesh, json, math, os, sys
from mathutils import Vector, Matrix

DATA = sys.argv[sys.argv.index("--") + 1]
OUT = sys.argv[sys.argv.index("--") + 2]
AGE = 75.0
TARGETS = None  # 아래에서 계산


def read_obj(path):
    verts, uvs, faces, groups = [], [], [], {}
    g = None
    for line in open(path):
        if line.startswith("v "):
            x, y, z = map(float, line.split()[1:4])
            verts.append((x, y, z))
        elif line.startswith("vt "):
            uvs.append(tuple(map(float, line.split()[1:3])))
        elif line.startswith("g "):
            g = line.split()[1]
            groups.setdefault(g, [])
        elif line.startswith("f "):
            vs, ts = [], []
            for tok in line.split()[1:]:
                a = tok.split("/")
                vs.append(int(a[0]) - 1)
                ts.append(int(a[1]) - 1 if len(a) > 1 and a[1] else -1)
            groups[g].append(len(faces))
            faces.append((vs, ts))
    return verts, uvs, faces, groups


def read_target(path):
    d = {}
    for line in open(path):
        if line.startswith("#") or not line.strip():
            continue
        p = line.split()
        d[int(p[0])] = (float(p[1]), float(p[2]), float(p[3]))
    return d


verts, uvs, faces, groups = read_obj(os.path.join(DATA, "3dobjs/base.obj"))
co = [list(v) for v in verts]

# 매크로 가중치 (MakeHuman과 같은 식): 나이 0.5=25세, 1.0=90세
age = 0.5 + (AGE - 25.0) / (90.0 - 25.0) * 0.5
old = (age - 0.5) / 0.5
young = 1.0 - old
male = 1.0
T = os.path.join(DATA, "targets/macrodetails")
plan = [
    ("universal-male-young-averagemuscle-averageweight", male * young),
    ("universal-male-old-averagemuscle-averageweight", male * old),
    ("universal-male-old-minmuscle-averageweight", male * old * 0.35),   # 근육이 빠졌다
    ("asian-male-young", male * young),
    ("asian-male-old", male * old),
    ("height/male-old-averagemuscle-averageweight-minheight", male * old * 0.45),   # 키가 좀 작다
]
for name, w in plan:
    p = os.path.join(T, name + ".target")
    if w <= 0 or not os.path.exists(p):
        continue
    for i, (dx, dy, dz) in read_target(p).items():
        co[i][0] += dx * w
        co[i][1] += dy * w
        co[i][2] += dz * w

# MakeHuman: y 위, +z 앞, 단위 데시미터 → Blender: z 위, +y 앞, 미터
def conv(v):
    # 회전만(거울 없이): 내보내면 Godot에서 -Z(앞)를 본다
    return Vector((-v[0] * 0.1, v[2] * 0.1, v[1] * 0.1))

bco = [conv(v) for v in co]
minz = min(v.z for v in bco)
for v in bco:
    v.z -= minz   # 발바닥 = 0

keep = groups["body"] + groups["helper-l-eye"] + groups["helper-r-eye"]
me = bpy.data.meshes.new("Body")
bm = bmesh.new()
bv = [bm.verts.new(v) for v in bco]
uv_layer = bm.loops.layers.uv.new("UVMap")
eye_faces = set(groups["helper-l-eye"] + groups["helper-r-eye"])
for fi in keep:
    vs, ts = faces[fi]
    try:
        f = bm.faces.new([bv[i] for i in vs])
    except ValueError:
        continue
    f.material_index = 1 if fi in eye_faces else 0
    for loop, t in zip(f.loops, ts):
        if t >= 0:
            loop[uv_layer].uv = uvs[t]
bm.to_mesh(me)
bm.free()
ob = bpy.data.objects.new("Body", me)
bpy.context.scene.collection.objects.link(ob)

# 관절 위치 (정점 묶음의 평균)
skel = json.load(open(os.path.join(DATA, "rigs/default.mhskel")))
joints = {}
for name, idx in skel["joints"].items():
    p = Vector()
    for i in idx:
        p += bco[i]
    joints[name] = p / len(idx)

# 뼈대
arm_data = bpy.data.armatures.new("Rig")
rig = bpy.data.objects.new("Rig", arm_data)
bpy.context.scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="EDIT")
for bname, b in skel["bones"].items():
    eb = arm_data.edit_bones.new(bname)
    eb.head = joints[b["head"]]
    eb.tail = joints[b["tail"]]
    if (eb.tail - eb.head).length < 1e-4:
        eb.tail = eb.head + Vector((0, 0, 0.01))
for bname, b in skel["bones"].items():
    if b["parent"]:
        arm_data.edit_bones[bname].parent = arm_data.edit_bones[b["parent"]]
bpy.ops.object.mode_set(mode="OBJECT")

weights = json.load(open(os.path.join(DATA, "rigs/default_weights.mhw")))["weights"]
for bname, lst in weights.items():
    vg = ob.vertex_groups.new(name=bname)
    for i, w in lst:
        vg.add([i], w, "REPLACE")
mod = ob.modifiers.new("rig", "ARMATURE")
mod.object = rig

# 자세: 팔을 내리고(기본은 A자), 등을 조금 굽히고, 고개를 앞으로
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="POSE")
pb = rig.pose.bones

def aim(name, target_dir, twist_deg=0.0):
    """뼈가 월드 방향 target_dir을 향하게 돌린다 (자식은 따라온다)."""
    bpy.context.view_layer.update()
    b = pb[name]
    m = rig.matrix_world @ b.matrix
    head = m.translation
    d = (m.to_3x3() @ Vector((0, 1, 0))).normalized()   # 뼈는 로컬 +Y로 뻗는다
    q = d.rotation_difference(Vector(target_dir).normalized())
    R = Matrix.Translation(head) @ q.to_matrix().to_4x4() @ Matrix.Translation(-head)
    b.matrix = rig.matrix_world.inverted() @ R @ m
    bpy.context.view_layer.update()


def bend(name, axis_world, deg):
    bpy.context.view_layer.update()
    b = pb[name]
    m = rig.matrix_world @ b.matrix
    head = m.translation
    R = Matrix.Translation(head) @ Matrix.Rotation(math.radians(deg), 4, Vector(axis_world)) @ Matrix.Translation(-head)
    b.matrix = rig.matrix_world.inverted() @ R @ m
    bpy.context.view_layer.update()


POSE = os.environ.get("POSE", "stand")
# 서 있기: 팔을 몸 옆으로 내리고 팔꿈치를 살짝, 등을 굽히고 고개를 앞으로 (노인)
FWD = 1.0   # 캐릭터 앞 = Blender +Y (conv 참고)
for s_ in ("L", "R"):
    side = 1.0 if joints[skel["bones"]["upperarm01." + s_]["head"]].x > 0 else -1.0
    if POSE == "stand":
        aim("upperarm01." + s_, (side * 0.13, FWD * 0.02, -1.0))
        aim("lowerarm01." + s_, (side * 0.05, FWD * 0.2, -1.0))
    else:   # 앉기: 손을 무릎 위에
        aim("upperarm01." + s_, (side * 0.15, FWD * 0.35, -1.0))
        aim("lowerarm01." + s_, (side * -0.1, FWD * 1.0, -0.35))
    if POSE == "sit":   # 양반다리: 허벅지는 앞·바깥으로 눕히고, 정강이는 반대쪽으로 접는다
        aim("upperleg01." + s_, (side * 0.75, FWD * 1.0, -0.12))
        aim("lowerleg01." + s_, (-side * 1.0, FWD * 0.25, -0.05))
        aim("foot." + s_, (-side * 0.3, FWD * 0.2, -1.0))
bend("spine03", (1, 0, 0), -7 * FWD)   # 굽은 등 (앞으로)
bend("neck01", (1, 0, 0), 5 * FWD)
bpy.ops.object.mode_set(mode="OBJECT")

# ---------- 자세를 굳힌다 ----------
for o in bpy.context.scene.objects:
    o.select_set(o == ob)
bpy.context.view_layer.objects.active = ob
bpy.ops.object.modifier_apply(modifier="rig")
bpy.context.view_layer.update()
pj = {}   # 자세 잡은 뒤의 관절 (뼈 머리)
for b in rig.pose.bones:
    pj[b.name] = rig.matrix_world @ b.head
    pj[b.name + ".tail"] = rig.matrix_world @ b.tail


def srgb(c):
    return tuple(x ** 2.2 for x in c)


def mat(name, color, rough=0.8, image=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    m.use_backface_culling = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*srgb(color), 1)
    bsdf.inputs["Roughness"].default_value = rough
    if image:
        t = m.node_tree.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(image)
        m.node_tree.links.new(t.outputs["Color"], bsdf.inputs["Base Color"])
    return m


FACE_PNG = os.environ["FACE_PNG"]
EYE_PNG = os.path.join(DATA, "eyes/materials/brown_eye.png")
M_SKIN = mat("Skin", (0.72, 0.58, 0.48), 0.6)   # 사진 볼 색에 맞춘다
M_FACE = mat("Face", (1, 1, 1), 0.6, FACE_PNG)
M_EYE = mat("Eye", (1, 1, 1), 0.2, EYE_PNG)
M_HAIR = mat("Hair", (0.46, 0.45, 0.44), 0.95)   # 사진 머리 색
M_HIDE = mat("Hidden", (1, 0, 1), 1.0)   # 신발 속 발: 부품을 나눌 때 지운다
M_JACKET = mat("Jacket", (0.13, 0.12, 0.13), 0.7)
M_COLLAR = mat("Collar", (0.9, 0.88, 0.82), 0.8)
M_PANTS = mat("Pants", (0.55, 0.52, 0.47), 0.9)
M_BAND = mat("Daenim", (0.25, 0.23, 0.22), 0.9)
M_SHOE = mat("Gomusin", (0.07, 0.07, 0.08), 0.35)
for m in (M_SKIN, M_EYE, M_FACE, M_HAIR, M_JACKET, M_COLLAR, M_PANTS, M_BAND, M_SHOE, M_HIDE):
    me.materials.append(m)
MI = {m.name: k for k, m in enumerate(me.materials)}

# 정점마다 가장 센 뼈
vgname = {g.index: g.name for g in ob.vertex_groups}
dom = []
for v in me.vertices:
    best, bw = "", -1.0
    for g in v.groups:
        if g.weight > bw:
            best, bw = vgname[g.group], g.weight
    dom.append(best)


def part_of(bone):
    if bone.startswith(("head", "jaw", "eye", "neck02", "neck03", "special", "tongue", "levator", "oris", "orbicularis", "temporalis", "risorius", "mandible", "nose")) or bone.startswith("neck0") and bone != "neck01":
        return "head"
    if bone.startswith(("shoulder01", "upperarm", "lowerarm", "wrist", "finger", "metacarpal", "thumb")):
        return "arm_l" if bone.endswith(".L") else "arm_r"
    if bone.startswith(("upperleg", "lowerleg", "foot", "toe")):
        return "leg_l" if bone.endswith(".L") else "leg_r"
    return "torso"


def kind_of(bone):
    if bone.startswith(("wrist", "finger", "metacarpal", "thumb")):
        return "hand"
    if bone.startswith(("foot", "toe")):
        return "foot"
    return part_of(bone)


# ---------- 얼굴: 사진을 앞에서 비춘다 (두 눈과 입에 맞춘다) ----------
eye_l, eye_r = pj["eye.L"], pj["eye.R"]
eye_mid = (eye_l + eye_r) * 0.5
eye_dx = abs(eye_l.x - eye_r.x)
MOUTH_DROP = 0.066 * (eye_dx / 0.062)   # 눈→입 세로 거리 (눈 사이에 비례)
# 사진(384x512): 눈 x 158·231, y 173 / 입 y 258
PX_EYE_L, PX_EYE_R, PX_EYE_Y, PX_MOUTH_Y = 158.0, 231.0, 173.0, 258.0
sx = (PX_EYE_R - PX_EYE_L) / eye_dx
sz = (PX_MOUTH_Y - PX_EYE_Y) / MOUTH_DROP
cx = (PX_EYE_L + PX_EYE_R) * 0.5
uvl = me.uv_layers.active
head_top = max(v.co.z for v in me.vertices if dom[v.index] == "head" or part_of(dom[v.index]) == "head")
for p in me.polygons:
    bone = dom[p.vertices[0]]
    k = kind_of(bone)
    c = p.center
    is_eye = p.material_index == 1   # 눈알도 사진으로 (사진에 눈이 있다)
    if k == "head" or is_eye:
        front = (p.normal.y > 0.2 and c.y > eye_mid.y - 0.06) or is_eye
        if front and eye_mid.z - 0.13 < c.z < eye_mid.z + 0.095:
            p.material_index = MI["Face"]
            for li in p.loop_indices:
                co_ = me.vertices[me.loops[li].vertex_index].co
                u = (cx + (co_.x - eye_mid.x) * sx) / 384.0
                v = (PX_EYE_Y - (co_.z - eye_mid.z) * sz) / 512.0
                uvl.data[li].uv = (u, 1.0 - v)
        elif c.z > eye_mid.z + 0.025:
            p.material_index = MI["Hair"]
        else:
            p.material_index = MI["Skin"]
    elif k == "hand":
        p.material_index = MI["Skin"]
    elif k == "foot":
        p.material_index = MI["Gomusin"]
    elif k in ("leg_l", "leg_r"):
        p.material_index = MI["Pants"]
    elif k in ("arm_l", "arm_r"):
        p.material_index = MI["Jacket"]
    else:   # 몸통: 허리 위는 저고리, 아래는 바지
        hem = pj["pelvis.L"].z + 0.09
        neck_line = pj["neck01"].z + 0.015
        if c.z > neck_line:
            p.material_index = MI["Skin"]
        else:
            p.material_index = MI["Jacket"] if c.z > hem else MI["Pants"]

# ---------- 옷: 피부를 옷 두께만큼 부풀린다 (한복은 넉넉하다) ----------
bm = bmesh.new()
bm.from_mesh(me)
bm.verts.ensure_lookup_table()
bm.normal_update()
puff = {}
for f in bm.faces:
    m = me.materials[f.material_index].name
    for v in f.verts:
        amt = {"Jacket": 0.018, "Pants": 0.022, "Gomusin": 0.01, "Hair": 0.004}.get(m, 0.0)
        if m == "Jacket" and kind_of(dom[v.index]) in ("arm_l", "arm_r"):
            # 소매: 팔꿈치 아래로 갈수록 넓고, 손목에서 좁다
            wr = pj["wrist.L"] if dom[v.index].endswith(".L") else pj["wrist.R"]
            dz = v.co.z - wr.z
            amt = 0.02 + 0.02 * max(0.0, min(1.0, (0.3 - dz) / 0.25)) if dz > 0.03 else 0.008
        if m == "Pants":
            an = pj["foot.L"] if v.co.x * pj["foot.L"].x > 0 else pj["foot.R"]
            dz = v.co.z - an.z
            amt = 0.01 if dz < 0.07 else 0.022   # 발목은 대님으로 묶었다
        puff[v.index] = max(puff.get(v.index, 0.0), amt)
for v in bm.verts:
    if v.index in puff:
        v.co += v.normal * puff[v.index]
# 대님 띠
for f in bm.faces:
    if me.materials[f.material_index].name == "Pants":
        an = pj["foot.L"] if f.calc_center_median().x * pj["foot.L"].x > 0 else pj["foot.R"]
        if f.calc_center_median().z - an.z < 0.075:
            f.material_index = MI["Daenim"]
bm.to_mesh(me)
bm.free()
me.update()

# ---------- 고무신: 발을 지우고 배 모양 신을 신긴다 ----------
extras = []
shoe_parts = {}
bm = bmesh.new()
bm.from_mesh(me)
for side in ("L", "R"):
    fv = [v for v in bm.verts if kind_of(dom[v.index]) == "foot" and dom[v.index].endswith("." + side)]
    if not fv:
        continue
    xs = [v.co.x for v in fv]; ys = [v.co.y for v in fv]; zs = [v.co.z for v in fv]
    shoe_parts[side] = (sum(xs) / len(xs), min(ys), max(ys), min(zs), max(zs), max(xs) - min(xs))
ff = [f for f in bm.faces if kind_of(dom[f.verts[0].index]) == "foot"]
for f in ff:
    f.material_index = MI["Hidden"]   # 신 안에 숨는다
bm.to_mesh(me)
bm.free()
for side, (cxs, y0, y1, z0, z1, wx) in shoe_parts.items():
    ln = (y1 - y0) * 1.08
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=10, radius=1, location=(cxs, (y0 + y1) * 0.5 + 0.005, z0 + 0.035))
    sh = bpy.context.object
    sh.scale = (wx * 0.62, ln * 0.5, 0.045)
    bpy.ops.object.transform_apply(scale=True)
    sbm = bmesh.new(); sbm.from_mesh(sh.data)
    for v in sbm.verts:
        if v.co.z < z0 + 0.008:
            v.co.z = z0 + 0.002          # 밑창은 평평
        rel = (v.co.y - (y0 + y1) * 0.5) / (ln * 0.5)
        if rel > 0.6:
            v.co.z += (rel - 0.6) * 0.05   # 앞코가 들린다
    sbm.to_mesh(sh.data); sbm.free()
    sh.data.materials.append(M_SHOE)
    bpy.ops.object.shade_smooth()
    extras.append(("leg_l" if side == "L" else "leg_r", sh))

# ---------- 동정(흰 깃)과 옷고름 ----------


def tube(name, a, b, r, material):
    a, b = Vector(a), Vector(b)
    d = b - a
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=r, depth=d.length, location=(a + b) / 2)
    o = bpy.context.object
    o.name = name
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d.normalized())
    bpy.ops.object.transform_apply(rotation=True)
    o.data.materials.append(material)
    bpy.ops.object.shade_smooth()
    return o


neck = pj["neck01"]
chest = pj["spine05"] if "spine05" in pj else pj["spine04"]
front_y = max(v.co.y for v in me.vertices if abs(v.co.x) < 0.04 and abs(v.co.z - (neck.z - 0.12)) < 0.02)
for sd in (-1, 1):
    a = Vector((sd * 0.065, neck.y + 0.035, neck.z + 0.02))
    b = Vector((sd * -0.012, front_y + 0.014, neck.z - 0.17))
    extras.append(("torso", tube("Dongjeong", a, b, 0.017, M_COLLAR)))
for k, (dx, ln) in enumerate([(0.0, 0.24), (0.03, 0.18)]):
    top = Vector((-0.07 - dx, front_y + 0.01, neck.z - 0.2))
    extras.append(("torso", tube("Otgoreum%d" % k, top, top + Vector((0.01 * k, 0.005, -ln)), 0.012, M_JACKET)))

# ---------- 부품으로 나눈다 ----------
def split(part_name):
    bpy.ops.object.select_all(action="DESELECT")
    dup = ob.copy()
    dup.data = ob.data.copy()
    bpy.context.scene.collection.objects.link(dup)
    bm = bmesh.new()
    bm.from_mesh(dup.data)
    hid = MI["Hidden"]
    gone = [f for f in bm.faces if part_of(dom[f.verts[0].index]) != part_name or f.material_index == hid]
    bmesh.ops.delete(bm, geom=gone, context="FACES")
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bm.to_mesh(dup.data)
    bm.free()
    dup.vertex_groups.clear()
    return dup


def split_all():
    dup = ob.copy(); dup.data = ob.data.copy(); bpy.context.scene.collection.objects.link(dup)
    bm = bmesh.new(); bm.from_mesh(dup.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index == MI["Hidden"]], context="FACES")
    bm.to_mesh(dup.data); bm.free()
    return dup


def export(o, origin, fname):
    o.location = (-origin.x, -origin.y, -origin.z)
    for x in bpy.context.scene.objects:
        x.select_set(x == o)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.transform_apply(location=True)
    bpy.ops.object.shade_smooth()
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, fname), use_selection=True, export_format="GLB", export_yup=True)


def join_into(base, others):
    for x in bpy.context.scene.objects:
        x.select_set(x == base or x in others)
    bpy.context.view_layer.objects.active = base
    bpy.ops.object.join()
    return base


info = {"height": max(v.co.z for v in me.vertices)}
full = split_all()
cp = []
for t, e in extras:
    c2 = e.copy(); c2.data = e.data.copy(); bpy.context.scene.collection.objects.link(c2); cp.append(c2)
full = join_into(full, cp)
export(full, Vector((0, 0, 0)), "full_%s.glb" % POSE)
bpy.data.objects.remove(full)
if POSE == "stand":
    pivots = {
        "head": pj["neck02"] if "neck02" in pj else pj["head"],
        "arm_l": pj["upperarm01.L"], "arm_r": pj["upperarm01.R"],
        "leg_l": pj["upperleg01.L"], "leg_r": pj["upperleg01.R"],
        "torso": pj["spine03"],
    }
    for name, piv in pivots.items():
        o = split(name)
        mine = [e for t, e in extras if t == name]
        if mine:
            o = join_into(o, mine)
        export(o, piv, name + ".glb")
        bpy.data.objects.remove(o)
    # Godot의 부품 관절 자리 (Godot 좌표: x, z(위), -y)
    def g(v):
        return [v.x, v.z, -v.y]
    info.update({k: g(v) for k, v in pivots.items()})
    json.dump(info, open(os.path.join(OUT, "joints_stand.json"), "w"), indent=1)
else:
    legs = split("leg_l")
    legs = join_into(legs, [split("leg_r")] + [e for t, e in extras if t.startswith("leg")])
    hip_mid = (pj["upperleg01.L"] + pj["upperleg01.R"]) * 0.5
    floor = min(v.co.z for v in legs.data.vertices)
    export(legs, Vector((0, 0, floor)), "seated_legs.glb")
    tor = pj["spine03"]
    info.update({"torso_above_floor": tor.z - floor, "head_above_floor": (pj["neck02"] if "neck02" in pj else pj["head"]).z - floor,
                 "torso_y": -(tor.y - 0.0), "hip_y": -hip_mid.y})
    json.dump(info, open(os.path.join(OUT, "joints_sit.json"), "w"), indent=1)
print("done", POSE, info["height"])
