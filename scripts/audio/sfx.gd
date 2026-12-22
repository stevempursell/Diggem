extends Node
## Every sound in the game, synthesised in code at start-up, so there are no
## audio files to source or license yet. Swap any entry for a recorded sound
## later by loading a file into `streams[name]` instead.

const RATE := 22050

var streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _rng := RandomNumberGenerator.new()
var _music: AudioStreamPlayer
var _music_task := -1
var _music_data: PackedFloat32Array


func _ready() -> void:
	_rng.seed = 7
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 12:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
	_build_all()
	_load_recorded()
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	add_child(_music)
	_music_task = WorkerThreadPool.add_task(_build_music)


func _process(_delta: float) -> void:
	if _music_task >= 0 and WorkerThreadPool.is_task_completed(_music_task):
		WorkerThreadPool.wait_for_task_completion(_music_task)
		_music_task = -1
		streams["music"] = _to_stream(_music_data, true)
		_music.stream = streams["music"]
		_music.volume_db = -6.0
		if not DisplayServer.get_name() == "headless":
			_music.play()


## Picks one of a sound's takes: "bite" may also have "bite1", "bite2"...
func _take(name: String) -> AudioStream:
	var n := 1
	while streams.has(name + str(n)):
		n += 1
	var k := randi() % n
	return streams[name] if k == 0 else streams[name + str(k)]


## Plays a one-shot sound that is not placed in the world.
func play(name: String, volume_db := 0.0, pitch := 1.0) -> void:
	if not streams.has(name):
		return
	for p in _pool:
		if not p.playing:
			p.stream = _take(name)
			p.volume_db = volume_db
			p.pitch_scale = pitch
			p.play()
			return


## Plays a one-shot sound at a point in the world.
func play_at(name: String, pos: Vector3, parent: Node, volume_db := 0.0, pitch := 1.0) -> void:
	if not streams.has(name) or parent == null or not parent.is_inside_tree():
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = _take(name)
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.bus = "SFX"
	p.unit_size = 6.0
	p.max_distance = 80.0
	parent.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()


## A looping sound attached to `parent` (3D if it is a Node3D), started and
## stopped by its owner through `playing`.
func loop_player(name: String, parent: Node, volume_db := 0.0) -> Node:
	var p: Node
	if parent is Node3D:
		var p3 := AudioStreamPlayer3D.new()
		p3.unit_size = 5.0
		p3.max_distance = 60.0
		p = p3
	else:
		p = AudioStreamPlayer.new()
	p.stream = streams.get(name)
	p.volume_db = volume_db
	p.bus = "SFX"
	parent.add_child(p)
	return p


# ---------------------------------------------------------------------------
# Synthesis


func _build_all() -> void:
	streams["drill_loop"] = _to_stream(_drill_loop(), true)
	streams["bite"] = _to_stream(_bite(), false)
	streams["bite1"] = _to_stream(_bite(), false)
	streams["bite2"] = _to_stream(_bite(), false)
	streams["motor_loop"] = _to_stream(_motor_loop(), true)
	streams["fire_loop"] = _to_stream(_fire_loop(), true)
	streams["rig_loop"] = _to_stream(_rig_loop(), true)
	streams["pickup"] = _to_stream(_tone_sweep(0.07, 1300.0, 1900.0, 0.25), false)
	streams["place"] = _to_stream(_thunk(0.28, 140.0, 55.0), false)
	streams["remove"] = _to_stream(_thunk(0.22, 60.0, 150.0), false)
	streams["ui"] = _to_stream(_tone_sweep(0.05, 900.0, 900.0, 0.2), false)
	streams["deny"] = _to_stream(_buzz(0.16, 150.0), false)
	streams["machine_loop"] = _to_stream(_hum_loop(), true)
	streams["smelter_loop"] = _to_stream(_roar_loop(), true)
	streams["wind_loop"] = _to_stream(_wind_loop(), true)
	streams["jet_loop"] = _to_stream(_hiss_loop(), true)
	streams["thunder"] = _to_stream(_rumble(2.6, true, 0.9), false)
	streams["quake"] = _to_stream(_rumble(3.2, false, 0.8), false)
	streams["launch"] = _to_stream(_launch(), false)
	streams["tier"] = _to_stream(_chime([523.25, 659.25, 783.99, 1046.5], 0.14, 1.6), false)
	streams["message"] = _to_stream(_chime([660.0, 880.0], 0.07, 0.5), false)
	streams["step"] = _to_stream(_step(), false)
	streams["step1"] = _to_stream(_step(), false)
	streams["step2"] = _to_stream(_step(), false)
	streams["radio"] = _to_stream(_radio(), false)
	streams["scan"] = _to_stream(_scan(), false)


## Recorded sounds in assets/audio (cut by tools/audio/import_sfx.py) take
## the place of the synthesised ones with the same name. Anything named
## ..._loop repeats. The drill, rock and footsteps stay synthesised: the
## library has nothing close to a drill in rock.
const RECORDED := "res://assets/audio"


func _load_recorded() -> void:
	for file in ResourceLoader.list_directory(RECORDED):
		if not file.ends_with(".ogg"):
			continue
		var s = load(RECORDED.path_join(file))
		if s == null:
			continue
		var name := file.get_basename()
		if s is AudioStreamOggVorbis:
			s.loop = name.ends_with("_loop")
		streams[name] = s


func _to_stream(data: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size():
		bytes.encode_s16(i * 2, int(clampf(data[i], -1.0, 1.0) * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = bytes
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = data.size()
	return s


func _buf(seconds: float) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(int(seconds * RATE))
	return a


## Blends the end of a loop into its start so it repeats without a click.
func _seam(a: PackedFloat32Array, fade := 0.06) -> PackedFloat32Array:
	var n := int(fade * RATE)
	var out := a.slice(0, a.size() - n)
	for i in n:
		var w := float(i) / n
		out[i] = a[i] * w + a[a.size() - n + i] * (1.0 - w)
	return out


func _noise() -> float:
	return _rng.randf_range(-1.0, 1.0)


## The bit in rock: a grinding saw, coarse grit, and irregular grabs where
## the teeth catch. Two seconds, so the grabs don't sound like a loop.
func _drill_loop() -> PackedFloat32Array:
	var a := _buf(2.06)
	var lp := 0.0
	var bp_lo := 0.0
	var bp_hi := 0.0
	var ph := 0.0
	var grab := 0.0
	for i in a.size():
		var t := float(i) / RATE
		var f := 88.0 + 7.0 * sin(TAU * 5.0 * t) + 4.0 * sin(TAU * 13.0 * t)
		ph += f / RATE
		var saw := fmod(ph, 1.0) * 2.0 - 1.0
		var n := _noise()
		lp += 0.25 * (n - lp)
		# A band of grit around 1-3 kHz: two one-pole filters, high minus low.
		bp_hi += 0.55 * (n - bp_hi)
		bp_lo += 0.12 * (n - bp_lo)
		var grit := (bp_hi - bp_lo) * (0.5 + 0.5 * absf(sin(TAU * 23.0 * t)))
		if _rng.randf() < 9.0 / RATE:
			grab = _rng.randf_range(0.5, 1.0)
		grab *= 0.9993
		a[i] = (saw * 0.28 * (0.7 + grab * 0.6) + lp * 0.45 * (0.6 + 0.4 * sin(TAU * 31.0 * t)) + grit * 0.5 + grab * lp * 0.4) * 0.6
	return _seam(a)


## A sound's crunch as a bite breaks out: several small cracks in quick
## succession, a dull thump, and pebbles trickling after. Each call differs.
func _bite() -> PackedFloat32Array:
	var a := _buf(0.42)
	var lp := 0.0
	var cracks: Array[float] = []
	for k in _rng.randi_range(3, 6):
		cracks.append(_rng.randf_range(0.0, 0.09))
	var thump_f := _rng.randf_range(55.0, 80.0)
	for i in a.size():
		var t := float(i) / RATE
		var n := _noise()
		lp += 0.35 * (n - lp)
		var v := sin(TAU * thump_f * t) * 0.45 * exp(-t * 20.0) + lp * 0.55 * exp(-t * 16.0)
		for c in cracks:
			if t >= c:
				v += (n - lp) * 0.5 * exp(-(t - c) * 140.0)
		# Pebbles: sparse ticks fading out over the tail.
		if t > 0.08 and _rng.randf() < 60.0 / RATE * exp(-(t - 0.08) * 6.0):
			v += _rng.randf_range(-0.35, 0.35)
		a[i] = v
	# Soften the pebble ticks a touch.
	for i in range(1, a.size()):
		a[i] = a[i] * 0.7 + a[i - 1] * 0.3
	return a


## The drill's electric motor on its own, without the bit in rock. Pitched and
## faded by the player with the bit's speed, so it winds up and down.
## Whole-number frequencies, and a crossfade whose length is a whole number of
## cycles of each, keep the tones in phase where the loop joins.
func _motor_loop() -> PackedFloat32Array:
	var a := _buf(1.0)
	var lp := 0.0
	for i in a.size():
		var t := float(i) / RATE
		var wob := 1.0 + 0.004 * sin(TAU * 3.0 * t)
		var tone := sin(TAU * 240.0 * t * wob) * 0.4 + sin(TAU * 480.0 * t) * 0.18 + sin(TAU * 720.0 * t) * 0.08 + sin(TAU * 1200.0 * t) * 0.04
		lp += 0.4 * (_noise() - lp)
		# Brushes: a little noise in step with the rotation.
		var brush := lp * 0.18 * (0.5 + 0.5 * sin(TAU * 40.0 * t))
		a[i] = (tone + brush) * 0.5
	return _seam(a, 0.05)


## A firebox: a low roar of draught with crackles and the odd pop.
func _fire_loop() -> PackedFloat32Array:
	var a := _buf(3.15)
	var lp := 0.0
	var lp2 := 0.0
	var crack := 0.0
	var crack_lp := 0.0
	for i in a.size():
		var t := float(i) / RATE
		var n := _noise()
		lp += 0.03 * (n - lp)
		lp2 += 0.006 * (n - lp2)
		if _rng.randf() < 18.0 / RATE:
			crack = _rng.randf_range(0.2, 0.7) * (2.0 if _rng.randf() < 0.08 else 1.0)
		crack *= 0.992
		var c := _noise() * crack
		crack_lp += 0.6 * (c - crack_lp)
		var breathe := 0.8 + 0.2 * sin(TAU * t / 3.15 * 2.0)
		a[i] = (lp * 1.6 * breathe + lp2 * 4.0 + (c - crack_lp) * 0.9) * 0.6
	return _seam(a, 0.15)


## A drill rig at work: heavy motor, bit grinding far down the shaft, and the
## knock of the feed ratchet.
func _rig_loop() -> PackedFloat32Array:
	var a := _buf(2.0)
	var lp := 0.0
	var lp2 := 0.0
	for i in a.size():
		var t := float(i) / RATE
		var n := _noise()
		lp += 0.06 * (n - lp)
		lp2 += 0.25 * (n - lp2)
		var motor := sin(TAU * 50.0 * t) * 0.3 + sin(TAU * 100.0 * t) * 0.18 + sin(TAU * 150.0 * t) * 0.06
		var beat := fmod(t * 2.0, 1.0)
		var knock := sin(TAU * 70.0 * beat / 2.0) * exp(-beat * 30.0) * 0.6 + (n - lp2) * exp(-beat * 90.0) * 0.4
		var grind := lp * 1.2 * (0.7 + 0.3 * sin(TAU * 7.0 * t))
		a[i] = (motor + knock + grind) * 0.55
	return _seam(a, 0.5)


func _tone_sweep(dur: float, f0: float, f1: float, vol: float) -> PackedFloat32Array:
	var a := _buf(dur)
	var ph := 0.0
	for i in a.size():
		var k := float(i) / a.size()
		ph += lerpf(f0, f1, k) / RATE
		a[i] = sin(TAU * ph) * vol * (1.0 - k) * minf(1.0, i / 60.0)
	return a


func _thunk(dur: float, f0: float, f1: float) -> PackedFloat32Array:
	var a := _buf(dur)
	var ph := 0.0
	for i in a.size():
		var t := float(i) / RATE
		var k := t / dur
		ph += lerpf(f0, f1, k) / RATE
		a[i] = (sin(TAU * ph) * 0.7 + _noise() * 0.25 * exp(-t * 60.0)) * exp(-t * 9.0)
	return a


func _buzz(dur: float, f: float) -> PackedFloat32Array:
	var a := _buf(dur)
	for i in a.size():
		var t := float(i) / RATE
		a[i] = (1.0 if fmod(t * f, 1.0) < 0.5 else -1.0) * 0.18 * (1.0 - t / dur)
	return a


func _hum_loop() -> PackedFloat32Array:
	var a := _buf(1.0)
	var lp := 0.0
	var lp2 := 0.0
	for i in a.size():
		var t := float(i) / RATE
		var n := _noise()
		lp += 0.05 * (n - lp)
		lp2 += 0.3 * (n - lp2)
		var hum := sin(TAU * 60.0 * t) * 0.22 + sin(TAU * 120.0 * t) * 0.14 + sin(TAU * 180.0 * t) * 0.05
		# Gear teeth: a quick tick twelve times a second, every third one louder.
		var tick_t := fmod(t * 12.0, 1.0) / 12.0
		var accent := 1.0 if int(t * 12.0) % 3 == 0 else 0.45
		var tick := (n - lp2) * exp(-tick_t * 400.0) * 0.5 * accent
		a[i] = hum + lp * 0.45 + tick
	return _seam(a, 0.25)


func _roar_loop() -> PackedFloat32Array:
	var a := _buf(1.56)
	var lp := 0.0
	var lp2 := 0.0
	for i in a.size():
		var t := float(i) / RATE
		lp += 0.08 * (_noise() - lp)
		lp2 += 0.02 * (_noise() - lp2)
		a[i] = (lp * 0.7 + lp2 * 1.5 + sin(TAU * 41.0 * t) * 0.2) * 0.7
	return _seam(a, 0.15)


func _wind_loop() -> PackedFloat32Array:
	var a := _buf(4.2)
	var lp := 0.0
	for i in a.size():
		var t := float(i) / RATE
		var gust := 0.55 + 0.45 * sin(TAU * t / 4.0) * sin(TAU * t / 1.3 + 1.0)
		lp += (0.02 + 0.05 * gust) * (_noise() - lp)
		a[i] = lp * 2.2 * gust
	return _seam(a, 0.4)


func _hiss_loop() -> PackedFloat32Array:
	var a := _buf(1.06)
	var prev := 0.0
	for i in a.size():
		var n := _noise()
		a[i] = (n - prev * 0.6) * 0.25
		prev = n
	return _seam(a)


func _rumble(dur: float, crack: bool, vol: float) -> PackedFloat32Array:
	var a := _buf(dur)
	var lp := 0.0
	for i in a.size():
		var t := float(i) / RATE
		lp += 0.012 * (_noise() - lp)
		var env := minf(1.0, t * 8.0) * exp(-t * 1.4)
		var c := _noise() * exp(-t * 18.0) * 0.8 if crack else 0.0
		a[i] = (lp * 9.0 * env + c) * vol * (0.8 + 0.2 * sin(TAU * 7.0 * t))
	return a


func _launch() -> PackedFloat32Array:
	var a := _buf(7.5)
	var lp := 0.0
	var lp2 := 0.0
	for i in a.size():
		var t := float(i) / RATE
		lp += 0.03 * (_noise() - lp)
		lp2 += 0.2 * (_noise() - lp2)
		var env := smoothstep(0.0, 1.8, t) * (1.0 - smoothstep(4.5, 7.5, t))
		a[i] = (lp * 4.0 + lp2 * 0.5) * env * 0.8
	return a


func _chime(notes: Array, gap: float, dur: float) -> PackedFloat32Array:
	var a := _buf(dur + gap * notes.size())
	for n in notes.size():
		var start := int(n * gap * RATE)
		for i in range(start, a.size()):
			var t := float(i - start) / RATE
			a[i] += (sin(TAU * notes[n] * t) + 0.3 * sin(TAU * notes[n] * 2.0 * t)) * 0.22 * exp(-t * 3.0)
	return a


## A rising sonar sweep with a soft echo.
func _scan() -> PackedFloat32Array:
	var d := _buf(1.1)
	var ph := 0.0
	for i in d.size():
		var t := float(i) / RATE
		var f := lerpf(300.0, 1400.0, minf(t / 0.35, 1.0))
		ph += TAU * f / RATE
		var env := minf(t / 0.02, 1.0) * exp(-t * 3.2)
		d[i] = (sin(ph) * 0.5 + sin(ph * 2.01) * 0.15) * env * 0.35
		if i > 0.18 * RATE:
			d[i] += d[i - int(0.18 * RATE)] * 0.35
	return d


## Two short squelch clicks and a carrier blip, like a radio keying up.
func _radio() -> PackedFloat32Array:
	var d := _buf(0.22)
	for i in d.size():
		var t := float(i) / RATE
		var v := 0.0
		if t < 0.03 or (t > 0.17 and t < 0.2):
			v = _noise() * 0.25
		elif t > 0.05 and t < 0.15:
			v = sin(TAU * 1450.0 * t) * 0.12 * (1.0 - absf(t - 0.1) / 0.05)
		d[i] = v
	return d


## A boot on loose rock: a soft thud and a scuff of grit. Each call differs.
func _step() -> PackedFloat32Array:
	var a := _buf(0.16)
	var lp := 0.0
	var hp_lp := 0.0
	var scuff := _rng.randf_range(0.02, 0.05)
	for i in a.size():
		var t := float(i) / RATE
		var n := _noise()
		lp += 0.3 * (n - lp)
		hp_lp += 0.5 * (n - hp_lp)
		var grit := (n - hp_lp) * 0.25 * exp(-absf(t - scuff) * 60.0)
		a[i] = lp * 0.5 * exp(-t * 45.0) + grit
	return a


## A slow ambient pad: four drifting chords on soft detuned sines.
## Runs on a worker thread at start-up.
func _build_music() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var chord_len := 9.0
	var chords := [
		[110.0, 164.81, 220.0, 261.63],
		[98.0, 146.83, 196.0, 233.08],
		[87.31, 130.81, 174.61, 220.0],
		[98.0, 146.83, 196.0, 246.94],
	]
	var total := int(chord_len * chords.size() * RATE)
	var a := PackedFloat32Array()
	a.resize(total)
	var lp := 0.0
	for i in total:
		var t := float(i) / RATE
		var ci := int(t / chord_len) % chords.size()
		var local := fmod(t, chord_len)
		var env := smoothstep(0.0, 3.0, local) * (1.0 - smoothstep(chord_len - 3.0, chord_len, local))
		var cur: Array = chords[ci]
		var s := 0.0
		for k in 4:
			var f: float = cur[k]
			s += sin(TAU * f * t) * 0.5 + sin(TAU * (f * 1.004) * t) * 0.5
		lp += 0.002 * (rng.randf_range(-1, 1) - lp)
		a[i] = s * env * 0.05 + lp * 0.6
	_music_data = a
