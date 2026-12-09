# SKY '42 — 1942 스타일 세로 슈팅 (테스트용 별개 프로젝트).
# 화면은 원작과 같은 224x256 세로. 그림·소리는 전부 코드로 만든 오리지널이다.
# 조작: 화면을 끌면 비행기가 따라 움직이고 누르는 동안 자동 발사. 두 번째 손가락 탭 또는 오른쪽 아래 ROLL = 공중회전.
#       키보드: 방향키/WASD 이동, Z·J·스페이스 발사, X·K 회전, P 일시정지, Enter 시작.
extends Node2D

const W := 224
const H := 256
const Art := preload("res://art.gd")
const Font5 := preload("res://font5.gd")
const SfxScript := preload("res://sfx.gd")

const PLAYER_SPEED := 96.0
const SCROLL := 18.0
const ROLL_TIME := 1.25
const ROLL_BUTTON := Rect2(W - 40, H - 26, 36, 22)
const HI_PATH := "user://hi.save"

enum State { TITLE, READY, PLAY, DEAD, CLEAR, GAMEOVER }


class Enemy extends Sprite2D:
	var kind := "zero"        # zero, red, bomber, boss
	var pattern := "swoop"    # swoop, loop, cross, rise, bomber, boss
	var t := 0.0
	var x0 := 0.0
	var y0 := 0.0
	var side := 1.0
	var turn_y := 120.0
	var speed := 70.0
	var hp := 1
	var max_hp := 1
	var radius := 7.0
	var points := 50
	var group := -1
	var fire_t := 1.0
	var flash := 0.0
	var shots := 0


class Boom extends Sprite2D:
	var t := 0.0
	var dur := 0.5
	var frames: Array = []

	func _process(delta: float) -> void:
		t += delta
		if t >= dur:
			queue_free()
			return
		texture = frames[mini(frames.size() - 1, int(t / dur * frames.size()))]


class ScorePopup extends Node2D:
	var text := ""
	var t := 0.0
	var col := Color.WHITE

	func _process(delta: float) -> void:
		t += delta
		position.y -= 14.0 * delta
		queue_redraw()
		if t > 1.0:
			queue_free()

	func _draw() -> void:
		var c := col
		c.a = 1.0 - t * t
		Font5.draw_centered(self, text, 0, -3, c)


var state := State.TITLE
var state_t := 0.0
var paused := false
var sfx: Node

var tex := {}
var bg: Node2D
var ents: Node2D
var clouds: Node2D
var hud: Node2D

var scroll_y := 0.0
var island_texs: Array = []
var cloud_texs: Array = []
var boom_frames: Array = []
var _uid := 0
var w3d: Node3D        # 3D 리메이크 화면 (world3d.gd). 없으면 예전 도트 화면
var overlay: Node2D    # 점수 팝업 (3D 위에 보이게)
const USE_3D := true
var god_mode := false   # 화면 확인용 (테스트에서만 켠다)
var islands: Array = []      # {pos, blobs:[[offset, r]]}
var cloud_list: Array = []   # {pos, blobs}
var island_t := 0.0
var cloud_t := 0.0
var carrier_y := -999.0

var player: Sprite2D
var p_pos := Vector2(W / 2.0, H - 48)
var p_alive := true
var p_invuln := 0.0
var fire_cd := 0.0
var shot_level := 0
var rolls := 3
var roll_t := 0.0
var lives := 3
var score := 0
var hi := 20000
var next_extend := 20000
var stage := 1
var wingmen: Array = []

var bullets: Array = []    # [Sprite2D, Vector2 vel]
var ebullets: Array = []
var enemies: Array = []
var items: Array = []      # Sprite2D
var timeline: Array = []
var tl_i := 0
var stage_time := 0.0
var spawned := 0
var killed := 0
var boss: Enemy = null
var groups := {}
var clear_bonus := 0
var clear_pct := 0

var touch_id := -1
var touch_start := Vector2.ZERO
var plane_start := Vector2.ZERO
var touching := false


func _ready() -> void:
	randomize()
	sfx = SfxScript.new()
	add_child(sfx)
	tex["player"] = Art.from_rows(Art.PLAYER)
	tex["wingman"] = Art.from_rows(Art.WINGMAN)
	tex["zero"] = Art.from_rows(Art.ZERO)
	tex["red"] = Art.from_rows(Art.ZERO, {"G": "R", "g": "r", "H": "P", "R": "W", "k": "r"})
	tex["pow"] = Art.from_rows(Art.POW)
	tex["bullet"] = Art.from_rows(Art.BULLET)
	tex["bullet1"] = Art.from_rows(Art.BULLET_ONE)
	tex["ebullet"] = Art.from_rows(Art.EBULLET)
	tex["bomber"] = Art.bomber()
	tex["boss"] = Art.boss()
	tex["ocean"] = Art.ocean(W, H)
	tex["carrier"] = Art.carrier()
	island_texs = []
	for i in 6:
		island_texs.append(Art.island(100 + i * 17, 56 + i * 14, 48 + i * 11))
	cloud_texs = []
	for i in 4:
		cloud_texs.append(Art.cloud(500 + i * 31, 60 + i * 12, 30 + i * 5))
	boom_frames = [Art.explosion_frames(1), Art.explosion_frames(2)]
	bg = _layer("_draw_bg")
	ents = Node2D.new()
	add_child(ents)
	clouds = _layer("_draw_clouds")
	overlay = Node2D.new()
	add_child(overlay)
	hud = _layer("_draw_hud")
	if USE_3D:
		w3d = preload("res://world3d.gd").new()
		add_child(w3d)
		move_child(w3d, 0)
		w3d.setup(self)
		bg.visible = false
		clouds.visible = false
		ents.visible = false
	for i in 3:
		_add_island(randf() * H)
	player = Sprite2D.new()
	player.texture = tex["player"]
	ents.add_child(player)
	player.visible = false
	_load_hi()


func _layer(method: String) -> Node2D:
	var n := Node2D.new()
	n.set_script(_DrawProxy)
	n.set_meta("target", self)
	n.set_meta("method", method)
	add_child(n)
	return n


# 레이어마다 main의 그리기 함수를 부르는 얇은 노드
const _DrawProxy := preload("res://draw_proxy.gd")


# ---------------- 입력 ----------------

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		if e.pressed:
			if state == State.TITLE or (state == State.GAMEOVER and state_t > 2.0):
				_start_game()
				return
			if ROLL_BUTTON.grow(6).has_point(e.position) or (touch_id != -1 and e.index != touch_id):
				_try_roll()
				return
			touch_id = e.index
			touch_start = e.position
			plane_start = p_pos
			touching = true
		elif e.index == touch_id:
			touch_id = -1
			touching = false
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == touch_id and _can_move():
			p_pos = plane_start + (d.position - touch_start) * 1.25
			_clamp_player()
			# 벽에 붙은 뒤에도 반대로 끌면 바로 움직이게 기준점을 다시 잡는다
			plane_start = p_pos - (d.position - touch_start) * 1.25
	elif event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).keycode:
			KEY_ENTER, KEY_KP_ENTER:
				if state == State.TITLE or state == State.GAMEOVER:
					_start_game()
			KEY_SPACE:
				if state == State.TITLE or (state == State.GAMEOVER and state_t > 2.0):
					_start_game()
			KEY_X, KEY_K:
				_try_roll()
			KEY_P, KEY_ESCAPE:
				if state == State.PLAY:
					paused = not paused


func _can_move() -> bool:
	return p_alive and (state == State.PLAY or state == State.CLEAR)


func _clamp_player() -> void:
	p_pos.x = clampf(p_pos.x, 8, W - 8)
	p_pos.y = clampf(p_pos.y, 24, H - 12)


# ---------------- 진행 ----------------

func _start_game() -> void:
	score = 0
	lives = 3
	stage = 1
	next_extend = 20000
	_clear_world()
	_begin_stage()
	sfx.play("start")


func _begin_stage() -> void:
	_clear_world()
	state = State.READY
	state_t = 0.0
	stage_time = 0.0
	tl_i = 0
	spawned = 0
	killed = 0
	boss = null
	carrier_y = H - 92
	islands = islands.filter(func(i): return absf(i["pos"].x + i["tex"].get_width() / 2.0 - W / 2.0) > i["tex"].get_width() / 2.0 + 30)
	p_pos = Vector2(W / 2.0, H - 48)
	_respawn_player(false)
	_build_timeline()


func _respawn_player(with_invuln := true) -> void:
	p_alive = true
	player.visible = true
	player.scale = Vector2.ONE
	rolls = 3
	roll_t = 0.0
	shot_level = 0
	p_invuln = 2.5 if with_invuln else 0.0
	for wm in wingmen:
		(wm as Node).queue_free()
	wingmen.clear()


func _clear_world() -> void:
	for arr in [bullets, ebullets]:
		for b in arr:
			(b[0] as Node).queue_free()
		arr.clear()
	for e in enemies:
		(e as Node).queue_free()
	enemies.clear()
	for it in items:
		(it as Node).queue_free()
	items.clear()
	groups.clear()


func _build_timeline() -> void:
	timeline.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = stage * 7919 + 13
	var t := 3.0
	var wave := 0
	var gid := 0
	var patterns := ["swoop", "swoop", "loop", "cross", "rise", "swoop", "loop"]
	while t < 76.0:
		wave += 1
		var red := wave % 5 == 0
		var pat: String = patterns[rng.randi() % patterns.size()]
		var n := 5 if red else rng.randi_range(3, 5)
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var x := rng.randf_range(36, W - 36)
		var y := rng.randf_range(40, 130)
		var ty := rng.randf_range(90, 150)
		gid += 1
		groups[gid] = {"left": n, "red": red}
		for i in n:
			timeline.append([t + i * 0.26, "enemy", {"pattern": pat, "x": x, "y": y, "side": side, "turn_y": ty, "red": red, "group": gid}])
		t += maxf(1.3, 3.0 - stage * 0.12) + rng.randf() * 0.9
		if wave % 8 == 0:
			timeline.append([t, "bomber", {"x": rng.randf_range(50, W - 50)}])
			t += 1.2
	timeline.append([82.0, "boss", {}])
	timeline.sort_custom(func(a, b): return a[0] < b[0])


func _process(delta: float) -> void:
	if paused:
		hud.queue_redraw()
		return
	state_t += delta
	_update_background(delta)
	match state:
		State.TITLE:
			pass
		State.READY:
			carrier_y += SCROLL * delta
			p_pos.y = carrier_y + 52 if state_t < 2.0 else lerpf(p_pos.y, H - 60, delta * 2.0)
			player.position = p_pos
			if state_t > 2.8:
				state = State.PLAY
				state_t = 0.0
		State.PLAY, State.DEAD, State.CLEAR:
			carrier_y += SCROLL * delta
			if state != State.CLEAR:
				stage_time += delta
				_run_timeline()
			_update_player(delta)
			_update_bullets(delta)
			_update_enemies(delta)
			_update_items(delta)
			_collide()
			if state == State.DEAD and state_t > 2.2:
				if lives <= 0:
					state = State.GAMEOVER
					state_t = 0.0
					player.visible = false
					_save_hi()
				else:
					state = State.PLAY
					state_t = 0.0
					p_pos = Vector2(W / 2.0, H - 48)
					_respawn_player()
			elif state == State.CLEAR and state_t > 5.0:
				stage += 1
				_begin_stage()
		State.GAMEOVER:
			_update_bullets(delta)
			_update_enemies(delta)
	bg.queue_redraw()
	clouds.queue_redraw()
	hud.queue_redraw()
	if w3d:
		w3d.sync(delta)


func _run_timeline() -> void:
	while tl_i < timeline.size() and timeline[tl_i][0] <= stage_time:
		var ev: Array = timeline[tl_i]
		tl_i += 1
		match ev[1]:
			"enemy":
				_spawn_enemy(ev[2])
			"bomber":
				_spawn_bomber(ev[2])
			"boss":
				_spawn_boss()


# ---------------- 배경 ----------------

func _add_island(y: float) -> void:
	var t: Texture2D = island_texs[randi() % island_texs.size()]
	var x := randf_range(-20, W - t.get_width() + 20)
	# 항공모함이 보이는 동안은 가운데(항모 자리)를 피한다
	if carrier_y > -200 and absf(x + t.get_width() / 2.0 - W / 2.0) < t.get_width() / 2.0 + 30:
		x = -t.get_width() * 0.6 if randf() < 0.5 else W - t.get_width() * 0.4
	_uid += 1
	islands.append({"id": _uid, "kind": island_texs.find(t), "tex": t, "pos": Vector2(x, y - t.get_height()), "flip": randf() < 0.5})


func _add_cloud(y: float) -> void:
	var t: Texture2D = cloud_texs[randi() % cloud_texs.size()]
	_uid += 1
	cloud_list.append({"id": _uid, "kind": cloud_texs.find(t), "tex": t, "pos": Vector2(randf_range(-30, W - t.get_width() + 30), y - t.get_height())})


func _update_background(delta: float) -> void:
	scroll_y += SCROLL * delta
	for isl in islands:
		isl["pos"].y += SCROLL * delta
	islands = islands.filter(func(i): return i["pos"].y < H + 10)
	island_t -= delta
	if island_t <= 0.0:
		island_t = randf_range(5.0, 10.0)
		_add_island(0)
	for c in cloud_list:
		c["pos"].y += SCROLL * 2.2 * delta
	cloud_list = cloud_list.filter(func(c): return c["pos"].y < H + 10)
	cloud_t -= delta
	if cloud_t <= 0.0:
		cloud_t = randf_range(3.5, 8.0)
		_add_cloud(0)


func _draw_bg(ci: CanvasItem) -> void:
	var o: Texture2D = tex["ocean"]
	var oy := fmod(scroll_y, H)
	ci.draw_texture(o, Vector2(0, oy))
	ci.draw_texture(o, Vector2(0, oy - H))
	for isl in islands:
		var t: Texture2D = isl["tex"]
		var p: Vector2 = (isl["pos"] as Vector2).round()
		if isl["flip"]:
			ci.draw_texture_rect(t, Rect2(p + Vector2(t.get_width(), 0), Vector2(-t.get_width(), t.get_height())), false)
		else:
			ci.draw_texture(t, p)
	if carrier_y > -200 and carrier_y < H + 20:
		var c: Texture2D = tex["carrier"]
		ci.draw_texture(c, Vector2(roundf(W / 2.0 - c.get_width() / 2.0), roundf(carrier_y - 40)))


func _draw_clouds(ci: CanvasItem) -> void:
	for c in cloud_list:
		ci.draw_texture(c["tex"], (c["pos"] as Vector2).round(), Color(1, 1, 1, 0.9))


# ---------------- 플레이어 ----------------

func _update_player(delta: float) -> void:
	if not p_alive:
		return
	if _can_move():
		var dir := Vector2.ZERO
		if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A): dir.x -= 1
		if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D): dir.x += 1
		if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W): dir.y -= 1
		if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S): dir.y += 1
		if dir != Vector2.ZERO:
			p_pos += dir.normalized() * PLAYER_SPEED * delta
			_clamp_player()
	p_invuln = maxf(0.0, p_invuln - delta)
	if roll_t > 0.0:
		roll_t -= delta
		var k := 1.0 - roll_t / ROLL_TIME
		player.scale = Vector2(1.0 + 0.35 * sin(k * PI), cos(k * TAU))
		if roll_t <= 0.0:
			player.scale = Vector2.ONE
	player.position = p_pos.round()
	player.visible = p_invuln <= 0.0 or int(p_invuln * 14.0) % 2 == 0
	# 호위기
	for i in wingmen.size():
		var wm: Sprite2D = wingmen[i]
		var target := p_pos + Vector2(-20 if i == 0 else 20, 5)
		wm.position = wm.position.lerp(target, minf(1.0, delta * 12.0)).round()
		wm.scale = player.scale
	fire_cd -= delta
	var firing := touching or Input.is_key_pressed(KEY_Z) or Input.is_key_pressed(KEY_J) or Input.is_key_pressed(KEY_SPACE)
	if firing and fire_cd <= 0.0 and roll_t <= 0.0 and state != State.CLEAR:
		fire_cd = 0.11
		_fire()


func _fire() -> void:
	_add_bullet(p_pos + Vector2(0, -8), Vector2(0, -260), "bullet")
	if shot_level >= 1:
		_add_bullet(p_pos + Vector2(-6, -4), Vector2(-14, -255), "bullet1")
		_add_bullet(p_pos + Vector2(6, -4), Vector2(14, -255), "bullet1")
	for wm in wingmen:
		_add_bullet((wm as Node2D).position + Vector2(0, -5), Vector2(0, -260), "bullet1")
	sfx.play("shot")


func _add_bullet(pos: Vector2, vel: Vector2, t: String) -> void:
	var s := Sprite2D.new()
	s.texture = tex[t]
	s.position = pos
	ents.add_child(s)
	bullets.append([s, vel])


func _try_roll() -> void:
	if state != State.PLAY or not p_alive or roll_t > 0.0 or rolls <= 0:
		return
	rolls -= 1
	roll_t = ROLL_TIME
	sfx.play("roll")


func _kill_player() -> void:
	if god_mode:
		return
	if not p_alive or p_invuln > 0.0 or roll_t > 0.0 or state != State.PLAY:
		return
	p_alive = false
	player.visible = false
	lives -= 1
	_boom(p_pos, 14.0, 0.9)
	for wm in wingmen:
		_boom((wm as Node2D).position, 7.0, 0.5)
		(wm as Node).queue_free()
	wingmen.clear()
	sfx.play("die")
	state = State.DEAD
	state_t = 0.0


# ---------------- 적 ----------------

func _diff() -> float:
	return 1.0 + (stage - 1) * 0.18


func _spawn_enemy(p: Dictionary) -> void:
	var e := Enemy.new()
	e.kind = "red" if p["red"] else "zero"
	e.texture = tex[e.kind]
	e.pattern = p["pattern"]
	e.x0 = p["x"]
	e.y0 = p["y"]
	e.side = p["side"]
	e.turn_y = p["turn_y"]
	e.speed = 74.0 * minf(1.6, _diff())
	e.points = 100 if p["red"] else 50
	e.group = p["group"]
	e.fire_t = randf_range(0.6, 2.4)
	e.position = _enemy_pos(e)
	_add_enemy(e)


func _spawn_bomber(p: Dictionary) -> void:
	var e := Enemy.new()
	e.kind = "bomber"
	e.texture = tex["bomber"]
	e.pattern = "bomber"
	e.x0 = p["x"]
	e.hp = 10 + stage * 2
	e.radius = 13.0
	e.points = 1000
	e.fire_t = 1.0
	e.rotation = PI
	e.position = _enemy_pos(e)
	_add_enemy(e)


func _spawn_boss() -> void:
	var e := Enemy.new()
	e.kind = "boss"
	e.texture = tex["boss"]
	e.pattern = "boss"
	e.hp = 160 + stage * 40
	e.radius = 26.0
	e.points = 5000 + stage * 1000
	e.fire_t = 4.5
	e.position = _enemy_pos(e)
	boss = e
	_add_enemy(e)


func _add_enemy(e: Enemy) -> void:
	e.max_hp = e.hp
	ents.add_child(e)
	ents.move_child(e, 0)
	enemies.append(e)
	spawned += 1


# 패턴별 위치 (t초 뒤). 원작처럼 위에서 내려와 U턴, 한 바퀴 돌기, 옆에서 가로지르기, 뒤(아래)에서 치고 오르기.
func _enemy_pos(e: Enemy) -> Vector2:
	var d := e.speed * e.t
	var r := 26.0
	match e.pattern:
		"swoop":
			var d1 := e.turn_y + 12.0
			if d < d1:
				return Vector2(e.x0, -12.0 + d)
			var a := (d - d1) / r
			if a < PI:
				return Vector2(e.x0 + e.side * r - e.side * r * cos(a), e.turn_y + r * sin(a))
			return Vector2(e.x0 + 2.0 * e.side * r, e.turn_y - (d - d1 - PI * r))
		"loop":
			var d1 := e.turn_y + 12.0
			if d < d1:
				return Vector2(e.x0, -12.0 + d)
			var a := (d - d1) / r
			if a < TAU:
				return Vector2(e.x0 + e.side * r - e.side * r * cos(a), e.turn_y + r * sin(a))
			return Vector2(e.x0, e.turn_y + (d - d1 - TAU * r))
		"cross":
			var sx := -14.0 if e.side > 0 else W + 14.0
			return Vector2(sx + e.side * d, e.y0 + 16.0 * sin(e.t * 2.6))
		"rise":
			return Vector2(e.x0 + 22.0 * sin(e.t * 2.0) * e.side, H + 14.0 - d * 1.5)
		"bomber":
			return Vector2(e.x0 + 18.0 * sin(e.t * 0.7), -24.0 + 20.0 * e.t)
		"boss":
			if e.t < 5.0:
				var k := e.t / 5.0
				return Vector2(W / 2.0, lerpf(H + 40.0, 72.0, 1.0 - (1.0 - k) * (1.0 - k)))
			var tt := e.t - 5.0
			return Vector2(W / 2.0 + 56.0 * sin(tt * 0.45), 72.0 + 12.0 * sin(tt * 0.9))
	return Vector2.ZERO


func _update_enemies(delta: float) -> void:
	for e in enemies.duplicate():
		var en: Enemy = e
		var before := en.position
		en.t += delta
		en.position = _enemy_pos(en)
		var v := en.position - before
		if en.kind == "zero" or en.kind == "red":
			if v.length() > 0.01:
				en.rotation = snappedf(v.angle() + PI / 2.0, PI / 8.0)
		elif en.kind == "bomber":
			en.rotation = PI
		en.flash = maxf(0.0, en.flash - delta)
		en.modulate = Color(3, 3, 3) if en.flash > 0.0 else Color.WHITE
		if state == State.PLAY or state == State.DEAD:
			_enemy_fire(en, delta)
		var out := en.position.x < -40 or en.position.x > W + 40 or en.position.y < -50 or en.position.y > H + 50
		if out and en.t > 1.5 and en.kind != "boss":
			_remove_enemy(en, false)


func _enemy_fire(e: Enemy, delta: float) -> void:
	e.fire_t -= delta
	if e.fire_t > 0.0:
		return
	var on_screen := e.position.y > 8 and e.position.y < H - 50 and e.position.x > 4 and e.position.x < W - 4
	match e.kind:
		"zero", "red":
			e.fire_t = randf_range(1.6, 3.4) / _diff()
			if on_screen and e.shots < 2 and randf() < 0.55:
				e.shots += 1
				_enemy_bullet(e.position, _aim(e.position), 70.0 * minf(1.7, _diff()))
		"bomber":
			e.fire_t = 1.3 / _diff()
			if on_screen:
				var a := _aim(e.position)
				for k in [-0.25, 0.0, 0.25]:
					_enemy_bullet(e.position + Vector2(0, 8), a.rotated(k), 62.0)
		"boss":
			e.fire_t = maxf(0.45, 1.0 / _diff())
			if e.t < 5.0:
				return
			e.shots += 1
			if e.shots % 3 == 0:
				for i in 10:
					_enemy_bullet(e.position, Vector2.DOWN.rotated(i * TAU / 10.0 + e.t), 55.0)
			else:
				var a := _aim(e.position)
				for k in [-0.36, -0.18, 0.0, 0.18, 0.36]:
					_enemy_bullet(e.position + Vector2(0, 14), a.rotated(k), 66.0)


func _aim(from: Vector2) -> Vector2:
	var v := p_pos - from
	return v.normalized() if v.length() > 1.0 else Vector2.DOWN


func _enemy_bullet(pos: Vector2, dir: Vector2, spd: float) -> void:
	var s := Sprite2D.new()
	s.texture = tex["ebullet"]
	s.position = pos
	ents.add_child(s)
	ebullets.append([s, dir * spd])


func _remove_enemy(e: Enemy, destroyed: bool) -> void:
	enemies.erase(e)
	if e.group >= 0 and groups.has(e.group):
		var g: Dictionary = groups[e.group]
		if destroyed:
			g["left"] -= 1
			if g["red"] and g["left"] == 0:
				_spawn_pow(e.position)
		else:
			g["left"] = -999   # 하나라도 놓치면 POW는 없다
	if destroyed:
		killed += 1
	e.queue_free()


func _hit_enemy(e: Enemy, dmg: int) -> void:
	e.hp -= dmg
	if e.hp > 0:
		e.flash = 0.06
		sfx.play("hit")
		return
	_add_score(e.points, e.position)
	if e.kind == "boss":
		for i in 9:
			_boom(e.position + Vector2(randf_range(-26, 26), randf_range(-14, 14)), randf_range(8, 16), randf_range(0.6, 1.2))
		sfx.play("bigboom")
		boss = null
		_remove_enemy(e, true)
		_stage_clear()
	else:
		_boom(e.position, 12.0 if e.kind == "bomber" else 7.0, 0.5)
		sfx.play("boom")
		_remove_enemy(e, true)


func _stage_clear() -> void:
	clear_pct = int(round(100.0 * killed / maxf(1.0, spawned)))
	clear_bonus = clear_pct * 100 + (20000 if clear_pct >= 100 else 0)
	for b in ebullets:
		(b[0] as Node).queue_free()
	ebullets.clear()
	state = State.CLEAR
	state_t = 0.0
	sfx.play("clear")
	get_tree().create_timer(1.6).timeout.connect(func(): _add_score(clear_bonus, Vector2(-100, -100)))


# ---------------- POW ----------------

func _spawn_pow(pos: Vector2) -> void:
	var s := Sprite2D.new()
	s.texture = tex["pow"]
	s.position = pos
	ents.add_child(s)
	items.append(s)


func _update_items(delta: float) -> void:
	for it in items.duplicate():
		var s: Sprite2D = it
		s.position.y += 22.0 * delta
		s.position.x += sin(state_t * 3.0 + s.position.y * 0.05) * 10.0 * delta
		if s.position.y > H + 10:
			items.erase(s)
			s.queue_free()


func _take_pow(s: Sprite2D) -> void:
	items.erase(s)
	s.queue_free()
	sfx.play("pow")
	var roll := randf() * 100.0
	var label := ""
	if roll < 5.0:
		lives += 1
		label = "1UP"
	elif roll < 38.0 and shot_level == 0:
		shot_level = 1
		label = "QUAD GUN"
	elif roll < 62.0 and wingmen.size() < 2:
		for i in 2 - wingmen.size():
			var wm := Sprite2D.new()
			wm.texture = tex["wingman"]
			wm.position = p_pos
			ents.add_child(wm)
			wingmen.append(wm)
		label = "SIDE FIGHTERS"
	elif roll < 82.0:
		for e in enemies.duplicate():
			if (e as Enemy).kind == "boss":
				_hit_enemy(e, 30)
			else:
				_hit_enemy(e, 999)
		for b in ebullets:
			(b[0] as Node).queue_free()
		ebullets.clear()
		label = "BOMB"
	else:
		rolls += 1
		label = "EXTRA ROLL"
	_add_score(1000, s.position)
	_popup(label, p_pos + Vector2(0, -16), Color8(244, 208, 56))


# ---------------- 충돌 ----------------

func _update_bullets(delta: float) -> void:
	for arr in [bullets, ebullets]:
		for b in arr.duplicate():
			var s: Sprite2D = b[0]
			s.position += (b[1] as Vector2) * delta
			if s.position.y < -10 or s.position.y > H + 10 or s.position.x < -10 or s.position.x > W + 10:
				arr.erase(b)
				s.queue_free()


func _collide() -> void:
	# 내 총알 → 적
	for b in bullets.duplicate():
		var s: Sprite2D = b[0]
		for e in enemies:
			var en: Enemy = e
			var hit := false
			if en.kind == "boss":
				var d := s.position - en.position
				hit = (absf(d.x) < 35 and d.y > -10 and d.y < 2) or (absf(d.x) < 6 and absf(d.y) < 23)
			else:
				hit = s.position.distance_to(en.position) < en.radius + 2.0
			if hit and en.position.y > -4:
				bullets.erase(b)
				s.queue_free()
				_hit_enemy(en, 1)
				break
	if not p_alive or state != State.PLAY:
		return
	var invulnerable := p_invuln > 0.0 or roll_t > 0.0
	# 적 총알 → 나·호위기
	for b in ebullets.duplicate():
		var s: Sprite2D = b[0]
		if not invulnerable and s.position.distance_to(p_pos) < 4.5:
			ebullets.erase(b)
			s.queue_free()
			_kill_player()
			return
		for wm in wingmen.duplicate():
			if roll_t <= 0.0 and s.position.distance_to((wm as Node2D).position) < 4.0:
				ebullets.erase(b)
				s.queue_free()
				_lose_wingman(wm)
				break
	# 적 몸통 → 나
	for e in enemies.duplicate():
		var en: Enemy = e
		var reach := 18.0 if en.kind == "boss" else en.radius
		if not invulnerable and en.position.distance_to(p_pos) < reach + 3.0:
			if en.kind == "zero" or en.kind == "red":
				_hit_enemy(en, 999)
			_kill_player()
			return
		for wm in wingmen.duplicate():
			if roll_t <= 0.0 and en.position.distance_to((wm as Node2D).position) < reach + 2.0:
				_lose_wingman(wm)
				if en.kind == "zero" or en.kind == "red":
					_hit_enemy(en, 999)
				break
	# POW
	for it in items.duplicate():
		if (it as Sprite2D).position.distance_to(p_pos) < 12.0:
			_take_pow(it)


func _lose_wingman(wm: Sprite2D) -> void:
	wingmen.erase(wm)
	_boom(wm.position, 7.0, 0.5)
	sfx.play("boom")
	wm.queue_free()


# ---------------- 점수·효과 ----------------

func _add_score(n: int, at: Vector2) -> void:
	score += n
	if score > hi:
		hi = score
	if score >= next_extend:
		lives += 1
		next_extend += 80000 if next_extend > 20000 else 60000
		sfx.play("oneup")
		_popup("1UP", p_pos + Vector2(0, -16), Color8(120, 240, 120))
	if at.x > -50 and n >= 1000:
		_popup(str(n), at, Color.WHITE)


func _boom(pos: Vector2, size: float, dur: float) -> void:
	var b := Boom.new()
	b.position = pos.round()
	b.frames = boom_frames[randi() % boom_frames.size()]
	b.texture = b.frames[0]
	b.scale = Vector2.ONE * snappedf(clampf(size / 10.0, 0.5, 2.0), 0.5)
	b.dur = dur
	ents.add_child(b)


func _popup(text: String, pos: Vector2, col: Color) -> void:
	var p := ScorePopup.new()
	p.text = text
	p.col = col
	p.position = pos
	overlay.add_child(p)


func _load_hi() -> void:
	if FileAccess.file_exists(HI_PATH):
		var f := FileAccess.open(HI_PATH, FileAccess.READ)
		if f:
			hi = maxi(hi, int(f.get_line()))


func _save_hi() -> void:
	var f := FileAccess.open(HI_PATH, FileAccess.WRITE)
	if f:
		f.store_line(str(hi))


# ---------------- HUD ----------------

func _draw_hud(ci: CanvasItem) -> void:
	var white := Color8(236, 236, 228)
	var red := Color8(240, 70, 60)
	var yellow := Color8(244, 208, 56)
	Font5.draw_text(ci, "1UP", Vector2(8, 3), red)
	Font5.draw_text(ci, "%06d" % score, Vector2(8, 12), white)
	Font5.draw_centered(ci, "HIGH SCORE", W / 2.0 + 18, 3, red)
	Font5.draw_centered(ci, "%06d" % hi, W / 2.0 + 18, 12, white)
	if state != State.TITLE:
		for i in mini(maxi(0, lives - 1), 6):   # 남은 예비 비행기
			ci.draw_texture(tex["wingman"], Vector2(6 + i * 9, H - 10))
		for i in mini(rolls, 6):
			Font5.draw_text(ci, "R", Vector2(W - 82 - i * 7, H - 9), yellow)
		# 회전 버튼 (터치)
		if state == State.PLAY or state == State.DEAD:
			ci.draw_rect(ROLL_BUTTON, Color(1, 1, 1, 0.12))
			ci.draw_rect(ROLL_BUTTON, Color(1, 1, 1, 0.5), false, 1.0)
			Font5.draw_centered(ci, "ROLL", ROLL_BUTTON.get_center().x, ROLL_BUTTON.position.y + 8, Color(1, 1, 1, 0.8))
	match state:
		State.TITLE:
			Font5.draw_centered(ci, "SKY '42", W / 2.0, 70, red, 4)
			Font5.draw_centered(ci, "1942 STYLE ARCADE TEST", W / 2.0, 112, white)
			if int(state_t * 2.0) % 2 == 0:
				Font5.draw_centered(ci, "TAP TO START", W / 2.0, 160, yellow)
			Font5.draw_centered(ci, "DRAG: MOVE + FIRE", W / 2.0, 196, white)
			Font5.draw_centered(ci, "2ND FINGER / ROLL: LOOP", W / 2.0, 208, white)
			Font5.draw_centered(ci, "KEY: Z FIRE  X ROLL", W / 2.0, 220, Color(1, 1, 1, 0.5))
		State.READY:
			Font5.draw_centered(ci, "STAGE %02d" % stage, W / 2.0, 96, white, 2)
			if state_t > 1.0:
				Font5.draw_centered(ci, "READY", W / 2.0, 120, yellow, 2)
		State.CLEAR:
			if state_t > 0.8:
				Font5.draw_centered(ci, "STAGE %02d CLEAR" % stage, W / 2.0, 84, white, 2)
				Font5.draw_centered(ci, "SHOT DOWN %d%%" % clear_pct, W / 2.0, 112, yellow)
				Font5.draw_centered(ci, "BONUS %d" % clear_bonus, W / 2.0, 126, white)
		State.GAMEOVER:
			Font5.draw_centered(ci, "GAME OVER", W / 2.0, 110, red, 2)
			if state_t > 2.0 and int(state_t * 2.0) % 2 == 0:
				Font5.draw_centered(ci, "TAP TO RETRY", W / 2.0, 140, yellow)
	if boss and is_instance_valid(boss) and boss.t > 1.0:
		var k := float(boss.hp) / boss.max_hp
		ci.draw_rect(Rect2(W / 2.0 - 40, 23, 80, 3), Color(0, 0, 0, 0.5))
		ci.draw_rect(Rect2(W / 2.0 - 40, 23, 80 * k, 3), red)
	if paused:
		Font5.draw_centered(ci, "PAUSE", W / 2.0, 120, white, 2)
