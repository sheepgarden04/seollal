# 효과음을 코드로 합성한다 (8비트 사각파·잡음). play("shot") 처럼 부른다.
extends Node

const RATE := 22050

var _players: Array[AudioStreamPlayer] = []
var _streams := {}
var _next := 0


func _ready() -> void:
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.volume_db = -10.0
		add_child(p)
		_players.append(p)
	_streams["shot"] = _tone(0.045, 1500.0, 800.0, 0.22)
	_streams["hit"] = _noise(0.06, 0.35, 1)
	_streams["boom"] = _noise(0.35, 0.6, 2)
	_streams["bigboom"] = _noise(1.3, 0.85, 5)
	_streams["pow"] = _arp([523.0, 659.0, 784.0, 1047.0, 1319.0], 0.055, 0.3)
	_streams["roll"] = _tone(0.6, 260.0, 880.0, 0.25)
	_streams["die"] = _tone(0.9, 700.0, 70.0, 0.35)
	_streams["start"] = _arp([392.0, 523.0, 659.0, 784.0, 0.0, 659.0, 784.0, 1047.0], 0.09, 0.3)
	_streams["clear"] = _arp([523.0, 523.0, 659.0, 784.0, 1047.0, 0.0, 784.0, 1047.0], 0.11, 0.3)
	_streams["oneup"] = _arp([784.0, 1047.0, 784.0, 1047.0, 1319.0], 0.07, 0.3)


func play(sound: String) -> void:
	if not _streams.has(sound):
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[sound]
	p.play()


func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size())
	for i in samples.size():
		data[i] = int(clampf(samples[i], -1.0, 1.0) * 120.0) & 0xFF   # 부호 있는 8비트
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_8_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	return s


func _tone(dur: float, f0: float, f1: float, vol: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var k := float(i) / n
		phase += lerpf(f0, f1, k) / RATE
		var sq := 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
		out[i] = sq * vol * (1.0 - k)
	return _wav(out)


func _noise(dur: float, vol: float, hold: int) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var v := 0.0
	for i in n:
		if i % hold == 0:
			v = randf_range(-1.0, 1.0)
		var k := float(i) / n
		out[i] = v * vol * pow(1.0 - k, 1.6)
	return _wav(out)


func _arp(freqs: Array, step: float, vol: float) -> AudioStreamWAV:
	var per := int(step * RATE)
	var out := PackedFloat32Array()
	out.resize(per * freqs.size())
	var phase := 0.0
	for j in freqs.size():
		var f: float = freqs[j]
		for i in per:
			var idx := j * per + i
			if f <= 0.0:
				out[idx] = 0.0
				continue
			phase += f / RATE
			var sq := 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
			out[idx] = sq * vol * (1.0 - float(i) / per * 0.6)
	return _wav(out)
