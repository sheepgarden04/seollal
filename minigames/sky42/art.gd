# 도트 그림을 코드로 만든다. 줄마다 한 글자가 한 픽셀이고, 팔레트에 없는 글자('.')는 투명하다.
# 비행기는 전부 위(-Y)를 보고 있게 그린다. 회전은 main.gd가 한다.
# 바다·섬·구름·항공모함·폭발은 시작할 때 한 번 그려 텍스처로 쓴다.
extends RefCounted

const PAL := {
	# 은색 (내 비행기)
	"W": Color8(240, 240, 232), "L": Color8(190, 196, 202), "M": Color8(132, 140, 152), "D": Color8(76, 82, 96),
	"K": Color8(18, 18, 26), "B": Color8(96, 168, 248), "b": Color8(40, 76, 160),
	# 초록 (적)
	"H": Color8(136, 184, 96), "G": Color8(82, 134, 60), "g": Color8(44, 84, 40), "k": Color8(24, 46, 24),
	# 빨강
	"R": Color8(220, 40, 32), "r": Color8(128, 20, 18), "P": Color8(248, 120, 104),
	"Y": Color8(248, 212, 64), "O": Color8(240, 132, 32), "S": Color8(232, 220, 196),
}

# P-38 같은 쌍동체 (원작 주인공 비행기 느낌)
const PLAYER := [
	"...L.............L...",
	"..LWL...........LWL..",
	"..WMW.....W.....WMW..",
	"..WMW....WBW....WMW..",
	".MWMWM...WBW...MWMWM.",
	"LWWWWWWWWWbWWWWWWWWWL",
	"MLLLLLLLLLLLLLLLLLLLM",
	".DDDDDLMDDMDDMLDDDDD.",
	"..WMW....WMW....WMW..",
	"..WMW.....M.....WMW..",
	"..WMW...........WMW..",
	"..WMW...........WMW..",
	"..WMW...........WMW..",
	".LWMWL.........LWMWL.",
	".WWWWWWWWWWWWWWWWWWW.",
	".DDDDDDDDDDDDDDDDDDD.",
	"..D.D...........D.D..",
]

const WINGMAN := [
	"..L.....L..",
	".WMW...WMW.",
	"LWWWWbWWWWL",
	"MLLLLLLLLLM",
	".WMW.M.WMW.",
	".WMW...WMW.",
	"WWWWWWWWWWW",
	".D.D...D.D.",
]

# 단발 전투기 (초록, 날개에 붉은 원)
const ZERO := [
	"........k........",
	".......gGg.......",
	".......GHG.......",
	".HHHHHHGKGHHHHHH.",
	"HGGGRGGGKGGGRGGGH",
	"gGGGGGGGGGGGGGGGg",
	".ggggggGGGgggggg.",
	".......GHG.......",
	".......GGG.......",
	"........G........",
	"......HGGGH......",
	".....gGGGGGg.....",
	"........g........",
]

const POW := [
	"...RRRRRRR...",
	".RRPPPPPPPRR.",
	"RRPRRRRRRRRRR",
	"RPRWWWRWRRWRR",
	"RPRWRRWWRRWRR",
	"RRRWWWRWWRWRR",
	"RRRWRRRWRWRWR",
	"RRRWRRRWRWRWR",
	".RRRRRRRRRRr.",
	"...rrrrrrr...",
]

const BULLET := ["Y.Y", "Y.Y", "W.W", "W.W", "Y.Y", "O.O"]
const BULLET_ONE := ["Y", "W", "W", "Y", "O"]
const EBULLET := [".RRR.", "RPWPR", "RWWWR", "RPWPR", ".RRR."]


static func from_rows(rows: Array, swap := {}) -> ImageTexture:
	var w := 0
	for r in rows:
		w = maxi(w, (r as String).length())
	var img := Image.create(w, rows.size(), false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var c := row[x]
			if swap.has(c):
				c = swap[c]
			if PAL.has(c):
				img.set_pixel(x, y, PAL[c])
	return ImageTexture.create_from_image(img)


static func _hash(x: int, y: int, s: int) -> float:
	var h := (x * 374761393 + y * 668265263 + s * 2147483647) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h % 10000) / 10000.0


# 명암 있는 사각형: 위·왼쪽은 밝게, 아래·오른쪽은 어둡게
static func _block(img: Image, x: int, y: int, w: int, h: int, base: Color, hi: Color, lo: Color) -> void:
	img.fill_rect(Rect2i(x, y, w, h), base)
	img.fill_rect(Rect2i(x, y, w, 1), hi)
	img.fill_rect(Rect2i(x, y, 1, h), hi)
	img.fill_rect(Rect2i(x, y + h - 1, w, 1), lo)
	img.fill_rect(Rect2i(x + w - 1, y, 1, h), lo)


static func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)


static func _outline(img: Image, c: Color) -> void:
	var src := img.duplicate()
	for y in img.get_height():
		for x in img.get_width():
			if src.get_pixel(x, y).a > 0.0:
				continue
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + o
				if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height() and src.get_pixelv(q).a > 0.0:
					img.set_pixel(x, y, c)
					break


# 중형 폭격기 (쌍발)
static func bomber() -> ImageTexture:
	var img := Image.create(35, 27, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var H: Color = PAL["H"]
	var G: Color = PAL["G"]
	var g: Color = PAL["g"]
	_block(img, 1, 9, 33, 6, G, H, g)               # 주날개
	_block(img, 15, 0, 5, 26, G, H, g)              # 동체
	_block(img, 16, 1, 3, 3, PAL["B"], PAL["W"], PAL["b"])   # 조종석
	for ex in [6, 25]:
		_block(img, ex, 4, 4, 13, g, G, PAL["k"])   # 엔진
		img.fill_rect(Rect2i(ex, 3, 4, 1), PAL["M"])
		img.fill_rect(Rect2i(ex - 1, 2, 6, 1), PAL["L"])   # 프로펠러
	_block(img, 9, 21, 17, 4, G, H, g)              # 꼬리날개
	img.fill_rect(Rect2i(3, 10, 3, 3), PAL["R"])
	img.fill_rect(Rect2i(29, 10, 3, 3), PAL["R"])
	_px(img, 17, 25, PAL["k"])
	_outline(img, Color(0, 0, 0, 0.55))
	return ImageTexture.create_from_image(img)


# 보스 거대 폭격기 (4발)
static func boss() -> ImageTexture:
	var img := Image.create(72, 48, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var H: Color = PAL["H"]
	var G: Color = PAL["G"]
	var g: Color = PAL["g"]
	_block(img, 1, 15, 70, 9, G, H, g)              # 주날개
	for x in range(4, 68, 6):
		img.fill_rect(Rect2i(x, 19, 3, 1), g)       # 날개 판 이음
	_block(img, 31, 0, 10, 47, G, H, g)             # 동체
	_block(img, 33, 2, 6, 5, PAL["B"], PAL["W"], PAL["b"])
	img.fill_rect(Rect2i(34, 8, 4, 1), PAL["k"])
	for y in range(12, 42, 5):
		img.fill_rect(Rect2i(32, y, 8, 1), g)
	for ex in [8, 19, 48, 59]:
		_block(img, ex, 8, 6, 18, g, G, PAL["k"])
		img.fill_rect(Rect2i(ex, 7, 6, 1), PAL["M"])
		img.fill_rect(Rect2i(ex - 2, 6, 10, 1), PAL["L"])
	_block(img, 20, 38, 32, 5, G, H, g)             # 꼬리날개
	img.fill_rect(Rect2i(34, 43, 4, 4), g)
	for c in [Vector2i(5, 18), Vector2i(64, 18)]:
		img.fill_rect(Rect2i(c.x - 1, c.y - 1, 4, 4), PAL["R"])
		_px(img, c.x, c.y - 1, PAL["P"])
	_outline(img, Color(0, 0, 0, 0.55))
	return ImageTexture.create_from_image(img)


# 바다 (세로로 이어지는 한 장). 진한 파랑 위에 물결 획.
static func ocean(w: int, h: int) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color8(30, 66, 164))
	var light := Color8(70, 112, 204)
	var dark := Color8(20, 48, 132)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in 170:
		var x := rng.randi() % w
		var y := rng.randi() % h
		var len := rng.randi_range(3, 7)
		for k in len:
			var yy := (y + (1 if k == 0 or k == len - 1 else 0)) % h
			img.set_pixel((x + k) % w, yy, light)
			img.set_pixel((x + k) % w, (yy + 1) % h, dark)
	for i in 260:
		img.set_pixel(rng.randi() % w, rng.randi() % h, Color8(40, 80, 180))
	return ImageTexture.create_from_image(img)


# 섬: 노이즈로 해안선을 만들고 거품·얕은 물·모래·정글을 층으로 칠한다
static func island(seed: int, w: int, h: int) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var n := FastNoiseLite.new()
	n.seed = seed
	n.frequency = 0.035
	n.fractal_octaves = 4
	var tn := FastNoiseLite.new()
	tn.seed = seed + 99
	tn.frequency = 0.22
	var vals := PackedFloat32Array()
	vals.resize(w * h)
	for y in h:
		for x in w:
			var dx := (x - w / 2.0) / (w * 0.5)
			var dy := (y - h / 2.0) / (h * 0.5)
			vals[y * w + x] = (1.0 - sqrt(dx * dx + dy * dy)) + n.get_noise_2d(x, y) * 0.55
	var foam := Color8(214, 232, 255)
	var shallow := Color8(58, 116, 206)
	var shallow2 := Color8(84, 150, 220)
	var sand := Color8(226, 204, 136)
	var sand_d := Color8(190, 164, 100)
	var jungle := Color8(52, 110, 42)
	var jungle_hi := Color8(96, 160, 64)
	var jungle_lo := Color8(30, 70, 28)
	for y in h:
		for x in w:
			var v := vals[y * w + x]
			var c := Color(0, 0, 0, 0)
			if v > 0.47:
				var t := tn.get_noise_2d(x, y)
				c = jungle
				if t > 0.3:
					c = jungle_hi
				elif t < -0.28:
					c = jungle_lo
				# 왼쪽 위에서 빛: 왼쪽 위 이웃보다 높으면 밝게, 낮으면 그늘
				if x > 1 and y > 1:
					var up := vals[(y - 2) * w + x - 2]
					if up < 0.47:
						c = jungle_hi
					elif v < 0.52 and up > v:
						c = jungle_lo
				if _hash(x, y, seed) < 0.05:
					c = jungle_lo
			elif v > 0.40:
				c = sand_d if _hash(x, y, seed + 1) < 0.18 or v < 0.415 else sand
			elif v > 0.33:
				c = shallow2 if v > 0.37 else shallow
			elif v > 0.30:
				if (x + y) % 2 == 0 or v > 0.315:
					c = foam
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


# 구름: 흰 덩어리, 아래쪽은 회색 그늘, 가장자리는 체크무늬로 흩어진다
static func cloud(seed: int, w: int, h: int) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var n := FastNoiseLite.new()
	n.seed = seed
	n.frequency = 0.07
	n.fractal_octaves = 3
	for y in h:
		for x in w:
			var dx := (x - w / 2.0) / (w * 0.5)
			var dy := (y - h / 2.0) / (h * 0.5)
			var v := (1.0 - sqrt(dx * dx + dy * dy * 1.4)) + n.get_noise_2d(x, y) * 0.5
			if v > 0.30:
				var c := Color8(246, 248, 252)
				var below := (1.0 - sqrt(dx * dx + pow((y + 4 - h / 2.0) / (h * 0.5), 2) * 1.4)) + n.get_noise_2d(x, y + 4) * 0.5
				if below < 0.30:
					c = Color8(196, 206, 226)
				elif n.get_noise_2d(x * 2.0, y * 2.0) > 0.35:
					c = Color8(222, 228, 240)
				img.set_pixel(x, y, c)
			elif v > 0.24 and (x + y) % 2 == 0:
				img.set_pixel(x, y, Color8(222, 230, 244))
	return ImageTexture.create_from_image(img)


# 항공모함 (위에서 본 모습, 뱃머리가 위)
static func carrier() -> ImageTexture:
	var w := 52
	var h := 168
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var hull := Color8(64, 70, 80)
	var deck := Color8(150, 146, 132)
	var deck_d := Color8(126, 122, 110)
	for y in h:
		var half := 23.0
		if y < 30:
			half = 6.0 + 17.0 * sqrt(y / 30.0)
		elif y > h - 10:
			half = 23.0 - (y - (h - 10)) * 0.8
		for x in w:
			var dx := absf(x - w / 2.0)
			if dx < half:
				img.set_pixel(x, y, hull)
			if dx < half - 3 and y > 4 and y < h - 4:
				img.set_pixel(x, y, deck_d if (y % 6 == 0) else deck)
	for y in range(20, h - 14, 10):
		img.fill_rect(Rect2i(w / 2 - 1, y, 2, 6), Color8(240, 240, 232))
	img.fill_rect(Rect2i(8, 40, w - 16, 1), Color8(240, 240, 232, 140))
	img.fill_rect(Rect2i(8, h - 30, w - 16, 1), Color8(240, 240, 232, 140))
	_block(img, w / 2 - 6, 60, 12, 12, Color8(110, 108, 98), Color8(170, 166, 150), Color8(80, 78, 70))   # 승강기
	_block(img, w - 12, 82, 8, 30, Color8(104, 110, 122), Color8(170, 176, 186), Color8(52, 56, 66))  # 함교
	_block(img, w - 11, 90, 6, 8, Color8(70, 74, 84), Color8(130, 134, 144), Color8(40, 44, 52))
	img.fill_rect(Rect2i(w - 9, 100, 2, 2), Color8(30, 30, 36))
	return ImageTexture.create_from_image(img)


# 폭발 프레임들: 흰빛 → 노랑 → 주황 → 빨강 → 연기
static func explosion_frames(seed: int) -> Array:
	var frames := []
	var size := 32
	var cols := [Color8(255, 255, 236), Color8(252, 228, 96), Color8(244, 150, 40), Color8(212, 66, 28), Color8(104, 90, 86), Color8(70, 64, 64)]
	for f in 7:
		var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		var r := 4.0 + f * 2.2
		for y in size:
			for x in size:
				var d := Vector2(x - size / 2.0, y - size / 2.0).length()
				var jitter := _hash(x / 2, y / 2, seed + f) * 0.5 + 0.75
				var k := d / (r * jitter)
				if k > 1.0:
					continue
				var idx := int(clampf(k * 2.2 + f * 0.75, 0, cols.size() - 1))
				if f >= 5 and (x + y) % 2 == 0:
					continue
				img.set_pixel(x, y, cols[idx])
		frames.append(ImageTexture.create_from_image(img))
	return frames
