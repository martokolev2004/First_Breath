extends Node
## Procedural audio. Every sound is synthesised at start-up, so the game ships
## with no external audio files (nothing to license). Buses: Master, Music, SFX.

const RATE := 16000

var _streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _loops: Dictionary = {}
var _music: AudioStreamPlayer
var _music_tween: Tween
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus("Music")
	_ensure_bus("SFX")
	_rng.seed = 991
	_build_all()
	for i in 12:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	add_child(_music)


func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, "Master")


func has_sound(sound: String) -> bool:
	return _streams.has(sound)


func play(sound: String, volume_db := 0.0, pitch := 1.0) -> void:
	if not _streams.has(sound):
		return
	var chosen: AudioStreamPlayer = null
	for p in _pool:
		if not p.playing:
			chosen = p
			break
	if chosen == null:
		chosen = _pool[0]
		chosen.stop()
	chosen.stream = _streams[sound]
	chosen.volume_db = volume_db
	chosen.pitch_scale = pitch
	chosen.play()


func set_loop(sound: String, on: bool, volume_db := 0.0, pitch := 1.0) -> void:
	if not _streams.has(sound):
		return
	var p: AudioStreamPlayer = _loops.get(sound)
	if p == null:
		p = AudioStreamPlayer.new()
		p.bus = "SFX"
		p.stream = _streams[sound]
		add_child(p)
		_loops[sound] = p
	p.volume_db = volume_db
	p.pitch_scale = pitch
	if on and not p.playing:
		p.play()
	elif not on and p.playing:
		p.stop()


func stop_all_loops() -> void:
	for k in _loops:
		(_loops[k] as AudioStreamPlayer).stop()


func play_music(track: String, fade := 2.0) -> void:
	if not _streams.has(track):
		return
	if _music.playing and _music.stream == _streams[track]:
		return
	if _music_tween:
		_music_tween.kill()
	_music.stream = _streams[track]
	_music.volume_db = -40.0
	_music.play()
	_music_tween = create_tween()
	_music_tween.tween_property(_music, "volume_db", -6.0, fade)


func stop_music(fade := 2.0) -> void:
	if not _music.playing:
		return
	if _music_tween:
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.tween_property(_music, "volume_db", -45.0, fade)
	_music_tween.tween_callback(_music.stop)


# ---------------------------------------------------------------- synthesis

func _wav(s: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(s.size() * 2)
	for i in s.size():
		bytes.encode_s16(i * 2, int(clampf(s[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = s.size()
	return w


func _buf(dur: float) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(int(dur * RATE))
	return a


static func _env(t: float, dur: float, att: float, rel: float) -> float:
	var e := 1.0
	if t < att:
		e = t / att
	var r := dur - t
	if r < rel:
		e = minf(e, r / rel)
	return clampf(e, 0.0, 1.0)


func _sweep(dur: float, f0: float, f1: float, amp: float, harmonics := 0.0, vibrato := 0.0) -> PackedFloat32Array:
	var a := _buf(dur)
	var phase := 0.0
	for i in a.size():
		var t := float(i) / RATE
		var k := t / dur
		var f := lerpf(f0, f1, k) * (1.0 + vibrato * sin(t * 38.0))
		phase += TAU * f / RATE
		var v := sin(phase)
		if harmonics > 0.0:
			v += harmonics * sin(phase * 2.0) + harmonics * 0.5 * sin(phase * 3.0)
		a[i] = v * amp * _env(t, dur, 0.008, dur * 0.45)
	return a


func _noise(dur: float, alpha: float, amp: float, att := 0.005, rel := 0.1, high := false) -> PackedFloat32Array:
	var a := _buf(dur)
	var y := 0.0
	var y2 := 0.0
	for i in a.size():
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		y += alpha * (x - y)
		var v := y
		if high:
			y2 += alpha * 0.15 * (y - y2)
			v = y - y2
		a[i] = v * amp * _env(t, dur, att, rel)
	return a


func _thump(dur: float, freq: float, amp: float) -> PackedFloat32Array:
	var a := _buf(dur)
	var phase := 0.0
	for i in a.size():
		var t := float(i) / RATE
		var f := freq * (1.0 + 1.5 * exp(-t * 25.0))
		phase += TAU * f / RATE
		a[i] = sin(phase) * amp * exp(-t * 7.0)
	return a


func _mix(a: PackedFloat32Array, b: PackedFloat32Array, offset_sec := 0.0, gain := 1.0) -> PackedFloat32Array:
	var off := int(offset_sec * RATE)
	var out := a.duplicate()
	if out.size() < off + b.size():
		out.resize(off + b.size())
	for i in b.size():
		out[off + i] += b[i] * gain
	return out


func _loopify(a: PackedFloat32Array, fade_sec: float) -> PackedFloat32Array:
	# Cross-fade the tail into the head so the loop point is seamless.
	var n := int(fade_sec * RATE)
	var out := PackedFloat32Array()
	out.resize(a.size() - n)
	for i in out.size():
		out[i] = a[i]
	for i in n:
		var k := float(i) / n
		out[i] = a[i] * k + a[a.size() - n + i] * (1.0 - k)
	return out


func _build_all() -> void:
	_streams["chirp_happy"] = _wav(_mix(_sweep(0.11, 900, 1500, 0.32), _sweep(0.14, 1300, 2100, 0.28), 0.09))
	_streams["chirp_sad"] = _wav(_sweep(0.42, 1050, 520, 0.3, 0.0, 0.03))
	_streams["chirp_curious"] = _wav(_mix(_sweep(0.1, 800, 1350, 0.3), _sweep(0.16, 1350, 1050, 0.28), 0.1))
	_streams["beep"] = _wav(_sweep(0.12, 880, 880, 0.2, 0.3))
	_streams["confirm"] = _wav(_mix(_sweep(0.08, 880, 880, 0.2, 0.2), _sweep(0.12, 1320, 1320, 0.2, 0.2), 0.09))
	_streams["deny"] = _wav(_sweep(0.28, 180, 150, 0.28, 0.6))
	_streams["ui_click"] = _wav(_sweep(0.035, 2200, 1700, 0.16))
	_streams["clunk"] = _wav(_mix(_thump(0.45, 70, 0.8), _noise(0.12, 0.25, 0.45)))
	var lever := _buf(0.1)
	for i in 5:
		lever = _mix(lever, _noise(0.03, 0.6, 0.3), i * 0.06)
	_streams["lever"] = _wav(_mix(lever, _thump(0.4, 90, 0.7), 0.32))
	_streams["power_up"] = _wav(_mix(_sweep(1.6, 55, 240, 0.35, 0.4), _noise(1.6, 0.05, 0.12, 0.8, 0.3)))
	_streams["servo"] = _wav(_sweep(0.7, 250, 330, 0.14, 0.9))
	_streams["scan_ping"] = _wav(_mix(_sweep(0.5, 1500, 1350, 0.25), _sweep(0.5, 1500, 1350, 0.1), 0.22))
	var burst := _noise(1.0, 0.5, 0.18, 0.01, 0.2, true)
	var tone := _buf(1.0)
	var ph := 0.0
	for i in tone.size():
		var t := float(i) / RATE
		var f := 1200.0 if int(t * 40.0) % 2 == 0 else 1800.0
		ph += TAU * f / RATE
		tone[i] = signf(sin(ph)) * 0.08 * _env(t, 1.0, 0.02, 0.2)
	_streams["radio_burst"] = _wav(_mix(burst, tone))
	_streams["radio_blip"] = _wav(_mix(_noise(0.18, 0.5, 0.18, 0.005, 0.08, true), _sweep(0.08, 1400, 1400, 0.08), 0.05))
	_streams["impact"] = _wav(_mix(_noise(1.4, 0.06, 0.9, 0.003, 1.0), _thump(1.0, 45, 0.9)))
	var alarm := _buf(0.0)
	for i in 3:
		alarm = _mix(alarm, _sweep(0.1, 720, 720, 0.18, 0.5), i * 0.2)
		alarm = _mix(alarm, _sweep(0.1, 940, 940, 0.18, 0.5), i * 0.2 + 0.1)
	_streams["alarm"] = _wav(alarm)
	_streams["static_loop"] = _wav(_loopify(_noise(2.2, 0.45, 0.25, 0.0, 0.0, true), 0.2), true)
	var wind := _noise(4.4, 0.02, 1.4, 0.0, 0.0)
	for i in wind.size():
		var t := float(i) / RATE
		wind[i] *= 0.55 + 0.45 * sin(TAU * t / 4.4)
	_streams["wind_loop"] = _wav(_loopify(wind, 0.4), true)
	var tread := _buf(1.0)
	var tp := 0.0
	for i in tread.size():
		var t := float(i) / RATE
		tp += TAU * 55.0 / RATE
		var click := 0.0
		var cphase := fmod(t * 12.0, 1.0)
		if cphase < 0.04:
			click = _rng.randf_range(-1.0, 1.0) * (1.0 - cphase / 0.04) * 0.35
		tread[i] = sin(tp) * 0.25 + sin(tp * 2.0) * 0.1 + click
	_streams["tread_loop"] = _wav(tread, true)
	var hum := _buf(1.0)
	for i in hum.size():
		var t := float(i) / RATE
		hum[i] = 0.12 * sin(TAU * 50.0 * t) + 0.06 * sin(TAU * 100.0 * t) + 0.03 * sin(TAU * 150.0 * t)
	_streams["hum_loop"] = _wav(hum, true)
	# A single drop landing in still water: a bright plink and a softer falling tail.
	_streams["drip"] = _wav(_mix(_sweep(0.07, 1500, 2700, 0.2), _sweep(0.16, 1250, 650, 0.09), 0.03))
	# Running water: low rushing noise with a slow swell and faint gurgles.
	var flow := _noise(3.2, 0.09, 0.9, 0.0, 0.0)
	for i in flow.size():
		var t := float(i) / RATE
		flow[i] *= 0.7 + 0.2 * sin(TAU * t / 3.2) + 0.1 * sin(TAU * t * 2.7 / 3.2)
	for i in 9:
		flow = _mix(flow, _sweep(0.06, 500 + i * 70, 900 + i * 50, 0.05), 0.2 + i * 0.33)
	_streams["water_loop"] = _wav(_loopify(flow, 0.3), true)
	_streams["music_pad"] = _wav(_build_pad(), true)


func _build_pad() -> PackedFloat32Array:
	# Sparse ambient pad: four chords, slow swells, a faint high shimmer.
	var chords := [
		[220.0, 261.63, 329.63],
		[174.61, 220.0, 261.63],
		[196.0, 246.94, 293.66],
		[164.81, 207.65, 246.94],
	]
	var seg := 4.0
	var total := seg * chords.size()
	var a := _buf(total)
	for i in a.size():
		var t := float(i) / RATE
		var idx := int(t / seg) % chords.size()
		var lt := fmod(t, seg)
		var env := sin(PI * lt / seg)
		env = env * env
		var v := 0.0
		for f in chords[idx]:
			v += sin(TAU * f * t) + 0.25 * sin(TAU * f * 2.0 * t + 0.3)
		v *= 0.05 * env
		v += 0.012 * sin(TAU * 880.0 * t) * (0.5 + 0.5 * sin(TAU * t / total))
		a[i] = v
	return a
