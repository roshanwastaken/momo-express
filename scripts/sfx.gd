class_name Sfx
extends Node
## Tiny procedural sound kit: every sound is synthesized into an AudioStreamWAV
## at startup, so the project needs no audio files.

const RATE := 22050
const POOL_SIZE := 10

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player := 0
var _engine: AudioStreamPlayer
var _engine_target_db := -80.0
var _engine_target_pitch := 1.0
var _engine_active := false
var _drift: AudioStreamPlayer
var _drift_target_db := -80.0
var _drift_target_pitch := 1.0
var _drift_active := false
## Master sound switch from the Settings screen.
var enabled := true


func _ready() -> void:
	_build_streams()
	_load_external_streams()
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "OneShot%d" % i
		add_child(p)
		_players.append(p)
	_engine = AudioStreamPlayer.new()
	_engine.name = "Engine"
	_engine.stream = _streams["engine"]
	_engine.volume_db = -80.0
	add_child(_engine)
	_drift = AudioStreamPlayer.new()
	_drift.name = "Drift"
	_drift.stream = _streams.get("drift", null)
	_drift.volume_db = -80.0
	add_child(_drift)


func _process(delta: float) -> void:
	if _engine == null:
		return
	_engine.volume_db = move_toward(_engine.volume_db, _engine_target_db, 70.0 * delta)
	_engine.pitch_scale = lerpf(_engine.pitch_scale, _engine_target_pitch, 1.0 - exp(-8.0 * delta))
	if _drift != null:
		_drift.volume_db = move_toward(_drift.volume_db, _drift_target_db, 70.0 * delta)
		_drift.pitch_scale = lerpf(_drift.pitch_scale, _drift_target_pitch, 1.0 - exp(-8.0 * delta))
		if not _drift_active and _drift.playing and _drift.volume_db <= -58.0:
			_drift.stop()


func set_enabled(value: bool) -> void:
	if enabled == value:
		return
	enabled = value
	if not enabled:
		for p in _players:
			p.stop()
		if _engine != null:
			_engine_target_db = -80.0
			_engine.stop()
		if _drift != null:
			_drift_active = false
			_drift_target_db = -80.0
			_drift.stop()
	elif _engine_active and _engine != null:
		_engine_target_db = -24.0
		if not _engine.playing:
			_engine.volume_db = -50.0
			_engine.play()


func is_enabled() -> bool:
	return enabled


func play(sound: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	if not enabled:
		return
	if not _streams.has(sound):
		return
	if _players.is_empty():
		return
	var p := _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	p.stream = _streams[sound]
	p.pitch_scale = clampf(pitch, 0.3, 3.0)
	p.volume_db = volume_db
	p.play()


func set_engine_active(active: bool) -> void:
	_engine_active = active
	if not active:
		_drift_active = false
		_drift_target_db = -80.0
		if _drift != null:
			_drift.stop()
	if _engine == null:
		return
	if active and enabled:
		_engine_target_db = -24.0
		if not _engine.playing:
			_engine.volume_db = -50.0
			_engine.play()
	else:
		_engine_target_db = -80.0
		if _engine.playing:
			_engine.stop()


## Tyre-squeal loop while drifting. `intensity` 0..1 raises volume and pitch.
func set_drift(active: bool, intensity: float = 0.0) -> void:
	_drift_active = active
	if not enabled or not active or _drift == null or _drift.stream == null:
		_drift_target_db = -80.0
		return
	var i := clampf(intensity, 0.0, 1.0)
	_drift_target_db = lerpf(FeelConfig.DRIFT_SOUND_DB_MIN, FeelConfig.DRIFT_SOUND_DB_MAX, i)
	_drift_target_pitch = lerpf(FeelConfig.DRIFT_SOUND_PITCH_MIN, FeelConfig.DRIFT_SOUND_PITCH_MAX, i)
	if not _drift.playing:
		_drift.volume_db = -50.0
		_drift.play()


func is_drift_active() -> bool:
	return _drift_active


func update_engine(speed_ratio: float, throttle: float) -> void:
	if not _engine_active or not enabled:
		return
	var r := clampf(speed_ratio, 0.0, 1.0)
	_engine_target_db = lerpf(-25.0, -12.0, r) + (2.0 if absf(throttle) > 0.15 else 0.0)
	_engine_target_pitch = lerpf(0.72, 1.85, r) + 0.10 * clampf(throttle, -1.0, 1.0)


# ---------------------------------------------------------------------------
# Stream generation
# ---------------------------------------------------------------------------

func _build_streams() -> void:
	_streams["engine"] = _make_wav(_engine_samples(), true)
	_streams["horn"] = _make_wav(_horn_samples())
	_streams["kick"] = _make_wav(_whoosh_samples(0.20, 900.0, 0.55))
	_streams["throw"] = _make_wav(_whoosh_samples(0.24, 1600.0, 0.45))
	_streams["hit"] = _make_wav(_hit_samples())
	_streams["crash"] = _make_wav(_hit_samples(1.25))
	_streams["creak"] = _make_wav(_creak_samples())
	_streams["vip"] = _make_wav(_arpeggio_samples([659.25, 880.0, 1174.66, 1567.98], 0.075, 0.5))
	_streams["delivery"] = _make_wav(_arpeggio_samples([523.25, 659.25, 783.99, 1046.5], 0.085, 0.5))
	_streams["restock"] = _make_wav(_arpeggio_samples([392.0, 523.25], 0.10, 0.42))
	_streams["blip"] = _make_wav(_arpeggio_samples([659.25], 0.10, 0.45))
	_streams["go"] = _make_wav(_arpeggio_samples([783.99, 1046.5, 1318.5], 0.09, 0.55))
	_streams["result"] = _make_wav(_arpeggio_samples([523.25, 659.25, 783.99, 1046.5, 1318.5], 0.12, 0.55))
	_streams["ui"] = _make_wav(_arpeggio_samples([880.0], 0.045, 0.32))
	_streams["boost"] = _make_wav(_arpeggio_samples([220.0, 329.63, 440.0, 659.25], 0.055, 0.42))
	_streams["canister"] = _make_wav(_arpeggio_samples([880.0, 1174.66, 1567.98], 0.055, 0.44))


func _load_external_streams() -> void:
	var skid := load("res://assets/audio/skid_loop.ogg")
	if skid is AudioStreamOggVorbis:
		(skid as AudioStreamOggVorbis).loop = true
	if skid is AudioStream:
		_streams["drift"] = skid
	var boost := load("res://assets/audio/drift_boost.wav")
	if boost is AudioStream:
		_streams["drift_boost"] = boost


func _engine_samples() -> PackedFloat32Array:
	# 0.6 s seamless loop: every frequency is a multiple of 1/0.6 Hz.
	var dur := 0.6
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var t := float(i) / float(RATE)
		var throb := 0.72 + 0.28 * sin(TAU * 20.0 * t)
		var v := 0.46 * sin(TAU * 50.0 * t)
		v += 0.24 * sin(TAU * 100.0 * t + 0.4)
		v += 0.12 * sin(TAU * 150.0 * t + 1.1)
		v += 0.06 * sin(TAU * 250.0 * t)
		out[i] = v * throb * 0.55
	return out


func _horn_samples() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for blip in range(2):
		var freq := 560.0 if blip == 0 else 680.0
		_add_tone(out, 0.13, freq, 0.52, 0.008, 0.05, "square")
		if blip == 0:
			_add_silence(out, 0.06)
	return out


func _whoosh_samples(dur: float, cutoff: float, amp: float) -> PackedFloat32Array:
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 991
	var lp := 0.0
	var alpha := clampf(TAU * cutoff / float(RATE), 0.01, 1.0)
	for i in range(n):
		var t := float(i) / float(n)
		lp += alpha * (rng.randf_range(-1.0, 1.0) - lp)
		var env := sin(t * PI) * (1.0 - t * 0.55)
		out[i] = lp * env * amp * 1.6
	return out


func _hit_samples(pitch_mul: float = 1.0) -> PackedFloat32Array:
	var dur := 0.30
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4411
	var phase := 0.0
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(RATE)
		var k := t / dur
		var f := lerpf(170.0, 46.0, clampf(k * 1.6, 0.0, 1.0)) * pitch_mul
		phase += TAU * f / float(RATE)
		var thump := sin(phase) * exp(-k * 6.0)
		lp += 0.35 * (rng.randf_range(-1.0, 1.0) - lp)
		var crunch := lp * exp(-k * 14.0) * 0.8
		out[i] = (thump * 0.72 + crunch * 0.5) * 0.85
	return out


func _creak_samples() -> PackedFloat32Array:
	# Wooden steamer carrier creak: rattling low squeak with a noisy edge.
	var dur := 0.42
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7721
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(RATE)
		var k := t / dur
		var wobble := sin(TAU * 17.0 * t) * 0.5 + 0.5
		var f := lerpf(145.0, 205.0, k) + wobble * 24.0
		var ph := fmod(TAU * f * t, TAU)
		var tone := sin(ph) * 0.55 + sin(ph * 2.0) * 0.18
		lp += 0.22 * (rng.randf_range(-1.0, 1.0) - lp)
		var grit := lp * 0.55
		var env := sin(clampf(k, 0.0, 1.0) * PI)
		var rattle := 0.65 + 0.35 * sin(TAU * 24.0 * t)
		out[i] = (tone * rattle + grit) * env * 0.7
	return out


func _arpeggio_samples(freqs: Array, step: float, amp: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in range(freqs.size()):
		var f: float = float(freqs[i])
		var tail := 0.14 if i == freqs.size() - 1 else 0.045
		_add_tone(out, step + tail, f, amp, 0.006, step + tail, "triangle")
	return out


func _add_tone(out: PackedFloat32Array, dur: float, freq: float, amp: float, attack: float, release: float, wave: String) -> void:
	var n := int(RATE * dur)
	var start := out.size()
	out.resize(start + n)
	for i in range(n):
		var t := float(i) / float(RATE)
		var ph := fmod(t * freq, 1.0)
		var v := 0.0
		if wave == "square":
			v = 0.62 if ph < 0.5 else -0.62
			v += 0.18 * sin(TAU * t * freq)
		elif wave == "triangle":
			v = 4.0 * absf(ph - 0.5) - 1.0
			v += 0.25 * sin(TAU * t * freq * 2.0)
		else:
			v = sin(TAU * t * freq)
		var env := 1.0
		if attack > 0.0 and t < attack:
			env = t / attack
		if release > 0.0 and dur - t < release:
			env *= (dur - t) / release
		out[start + i] = v * amp * env


func _add_silence(out: PackedFloat32Array, dur: float) -> void:
	var n := int(RATE * dur)
	out.resize(out.size() + n)


func _make_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v := clampf(samples[i], -1.0, 1.0)
		bytes.encode_s16(i * 2, int(v * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav
