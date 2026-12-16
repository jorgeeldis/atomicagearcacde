extends Node
## Menu sounds, synthesized at startup (no audio files needed):
## Bakelite knob click, page swish, two-note chime, CRT power-on/off, off-air buzz.

const RATE := 22050

var _sounds: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []


func _ready() -> void:
	for i in 4:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_sounds["click"] = _wav(_click())
	_sounds["page"] = _wav(_page())
	_sounds["tune"] = _wav(_chime())
	_sounds["power_on"] = _wav(_power_on())
	_sounds["power_off"] = _wav(_power_off())
	_sounds["deny"] = _wav(_deny())


func play(sound: String, volume_db := 0.0) -> void:
	if not _sounds.has(sound):
		return
	var p := _players[0]
	for candidate in _players:
		if not candidate.playing:
			p = candidate
			break
	p.stream = _sounds[sound]
	p.volume_db = volume_db
	p.play()


func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w


func _buf(seconds: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(RATE * seconds))
	return b


func _click() -> PackedFloat32Array:
	var b := _buf(0.07)
	for i in b.size():
		var t := float(i) / RATE
		b[i] = (randf() * 2.0 - 1.0) * exp(-t * 140.0) * 0.5 + sin(TAU * 170.0 * t) * exp(-t * 70.0) * 0.5
	return b


func _page() -> PackedFloat32Array:
	var b := _buf(0.2)
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		lp += ((randf() * 2.0 - 1.0) - lp) * 0.25  # low-passed noise
		b[i] = lp * sin(PI * t / 0.2) * 0.6
	return b


func _bell(t: float, f: float) -> float:
	return (sin(TAU * f * t) + 0.35 * sin(TAU * f * 2.0 * t) + 0.12 * sin(TAU * f * 3.0 * t)) * exp(-t * 5.0)


func _chime() -> PackedFloat32Array:
	var b := _buf(0.9)
	for i in b.size():
		var t := float(i) / RATE
		var v := _bell(t, 659.25)
		if t > 0.22:
			v += _bell(t - 0.22, 523.25)
		b[i] = v * 0.3
	return b


func _power_on() -> PackedFloat32Array:
	var dur := 1.4
	var b := _buf(dur)
	for i in b.size():
		var t := float(i) / RATE
		var fade := clampf((dur - t) * 3.0, 0.0, 1.0)
		var thump := sin(TAU * 48.0 * t) * exp(-t * 9.0) * 0.7
		var hum := (sin(TAU * 60.0 * t) + 0.5 * sin(TAU * 120.0 * t)) * 0.12 * clampf(t * 3.0, 0.0, 1.0) * fade
		var whine := sin(TAU * 7800.0 * t) * 0.025 * smoothstep(0.2, 0.9, t) * fade
		b[i] = thump + hum + whine
	return b


func _power_off() -> PackedFloat32Array:
	var b := _buf(1.0)
	var phase := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var f := 900.0 * pow(60.0 / 900.0, minf(t / 0.8, 1.0))
		phase += TAU * f / RATE
		b[i] = sin(phase) * 0.35 * exp(-t * 2.5)
	return b


func _deny() -> PackedFloat32Array:
	var b := _buf(0.32)
	for i in b.size():
		var t := float(i) / RATE
		var on := 1.0 if (t < 0.12 or (t > 0.18 and t < 0.30)) else 0.0
		b[i] = signf(sin(TAU * 110.0 * t)) * 0.18 * on
	return b
