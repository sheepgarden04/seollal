# 도트 그림을 코드로 만든다. 줄마다 한 글자가 한 픽셀이고, 팔레트에 없는 글자('.')는 투명하다.
# 비행기는 전부 위(-Y)를 보고 있게 그린다. 회전은 main.gd가 한다.
extends RefCounted

const PAL := {
	"W": Color8(236, 236, 228), "L": Color8(164, 170, 176), "D": Color8(84, 90, 100),
	"K": Color8(18, 18, 24), "B": Color8(70, 140, 236), "R": Color8(212, 36, 30),
	"G": Color8(84, 132, 64), "g": Color8(46, 86, 42), "Y": Color8(244, 208, 56),
	"O": Color8(240, 130, 30),
}

const PLAYER := [
	".......W.......",
	"......WLW......",
	"..L...WBW...L..",
	"..L...WBW...L..",
	".LLL..WLW..LLL.",
	"WWWWWWWWWWWWWWW",
	"DLLLLLLWLLLLLLD",
	"..L...WLW...L..",
	"..L...WLW...L..",
	"..L....W....L..",
	"..L.........L..",
	".LLL.......LLL.",
	"..D.........D..",
]

const WINGMAN := [
	"...W...",
	"..WBW..",
	"WWWWWWW",
	"..WLW..",
	"...W...",
	"..LLL..",
]

const ZERO := [
	"......G......",
	".....GgG.....",
	".....GKG.....",
	"GGGGGGGGGGGGG",
	"gGGGGGRGGGGGg",
	"..g..GGG..g..",
	"......G......",
	"......G......",
	"....GGGGG....",
	".....g.g.....",
]

const POW := [
	"..RRRRRRR..",
	".RRRRRRRRR.",
	"RRWWWRRRRRR",
	"RRWRRWRRRRR",
	"RRWWWRRRRRR",
	"RRWRRRRRRRR",
	"RRWRRRRRRRR",
	".RRRRRRRRR.",
	"..RRRRRRR..",
]

const BULLET := ["Y.Y", "Y.Y", "W.W", "Y.Y", "Y.Y"]
const BULLET_ONE := ["Y", "W", "Y", "Y"]
const EBULLET := [".O.", "OWO", ".O."]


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


static func _rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	img.fill_rect(Rect2i(x, y, w, h), c)


# 중형 폭격기 (쌍발)
static func bomber() -> ImageTexture:
	var img := Image.create(31, 23, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var g: Color = PAL["G"]
	var dg: Color = PAL["g"]
	_rect(img, 0, 8, 31, 5, g)
	_rect(img, 0, 12, 31, 1, dg)
	_rect(img, 13, 0, 5, 23, g)
	_rect(img, 14, 1, 3, 2, PAL["K"])
	for ex in [5, 22]:
		_rect(img, ex, 4, 4, 11, dg)
		_rect(img, ex, 3, 4, 1, PAL["L"])
	_rect(img, 8, 19, 15, 3, g)
	_rect(img, 3, 9, 2, 2, PAL["R"])
	_rect(img, 26, 9, 2, 2, PAL["R"])
	return ImageTexture.create_from_image(img)


# 보스 거대 폭격기 (4발)
static func boss() -> ImageTexture:
	var img := Image.create(64, 40, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var g: Color = PAL["G"]
	var dg: Color = PAL["g"]
	_rect(img, 0, 13, 64, 8, g)
	_rect(img, 0, 20, 64, 1, dg)
	_rect(img, 28, 0, 8, 40, g)
	_rect(img, 29, 1, 6, 4, PAL["B"])
	_rect(img, 30, 6, 4, 1, PAL["K"])
	for ex in [7, 17, 42, 52]:
		_rect(img, ex, 8, 5, 15, dg)
		_rect(img, ex, 7, 5, 1, PAL["L"])
	_rect(img, 18, 33, 28, 4, g)
	_rect(img, 18, 36, 28, 1, dg)
	_rect(img, 3, 15, 3, 3, PAL["R"])
	_rect(img, 58, 15, 3, 3, PAL["R"])
	return ImageTexture.create_from_image(img)
