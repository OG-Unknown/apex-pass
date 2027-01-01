class_name RaceAudio
extends Node

## Zero-Asset Procedural Motorsport Audio Engine (Godot 4 GL Compatibility & Android safe)
## Synthesizes dynamic RPM-tracking sport/GT3 engine roar, upshift crack/pop, Nitro jet whoosh,
## tire scrub/drift squeal, countdown beeps, overtake/near-miss chime & impact thud.

const MIX_RATE := 22050.0

var player: AudioStreamPlayer
var playback: AudioStreamGeneratorPlayback
var muted := false
var enabled := false

var rpm_norm := 0.18
var throttle := 0.0
var slip := 0.0
var nitro := 0.0
var speed_norm := 0.0

var _phase1 := 0.0
var _phase2 := 0.0
var _phase3 := 0.0
var _sub_phase := 0.0
var _lp_noise := 0.0
var _bp_tire := 0.0
var _pop_env := 0.0
var _thud_env := 0.0
var _beep_env := 0.0
var _beep_freq := 880.0
var _beep_phase := 0.0
var _chime_phase := 0.0
var _rng := RandomNumberGenerator.new()
var _in_menu := true


func _ready() -> void:
	_rng.seed = 42069
	# Skip audio setup cleanly in dummy/headless driver so automated CI tests never warn
	if DisplayServer.get_name() == "headless":
		return
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = MIX_RATE
	stream.buffer_length = 0.12
	player = AudioStreamPlayer.new()
	player.name = "ProcRaceAudio"
	player.stream = stream
	player.volume_db = -9.0
	add_child(player)
	enabled = true
	# Start paused on Home/Garage menu (saves mobile CPU & prevents idle drone!)
	player.stream_paused = true


func set_muted(is_muted: bool) -> void:
	muted = is_muted
	_in_menu = is_muted
	if not enabled or player == null:
		return
	if muted:
		if player.playing:
			player.stop()
		playback = null
	else:
		if not player.playing:
			player.play()
			playback = player.get_stream_playback() as AudioStreamGeneratorPlayback


func set_telemetry(spd_ratio: float, gear: int, num_gears: int, gas_in: float, slip_in: float, nitro_in: float, dt: float = 0.0167) -> void:
	speed_norm = clampf(spd_ratio, 0.0, 1.35)
	throttle = clampf(gas_in, 0.0, 1.0)
	slip = clampf(slip_in, 0.0, 1.0)
	nitro = clampf(nitro_in, 0.0, 1.0)
	var g_span := 1.0 / maxf(1.0, float(num_gears))
	var g_lo := float(maxi(0, gear - 1)) * g_span * 0.85
	var local_r := clampf((speed_norm - g_lo) / maxf(0.12, g_span * 1.15), 0.0, 1.0)
	var target_rpm := clampf(0.14 + local_r * 0.80 + throttle * 0.12 + nitro * 0.14, 0.12, 1.15)
	if speed_norm < 0.03:
		target_rpm = 0.14 + throttle * 0.62
	var alpha := clampf(1.0 - exp(-dt * 12.0), 0.0, 1.0)
	rpm_norm = lerpf(rpm_norm, target_rpm, alpha)


func trigger_shift_pop() -> void:
	_pop_env = 1.0


func trigger_impact(strength: float = 0.8) -> void:
	_thud_env = clampf(maxf(_thud_env, strength), 0.0, 1.0)


func trigger_beep(freq: float = 780.0, env_gain: float = 0.85) -> void:
	_beep_freq = freq
	_beep_env = env_gain


func _process(_delta: float) -> void:
	if not enabled or muted or _in_menu or playback == null:
		return
	var frames := playback.get_frames_available()
	if frames <= 0:
		return
	var inv_sr := 1.0 / MIX_RATE
	# Sport flat-6 / V10 harmonic pitch curve (precompute increments outside sample loop!)
	var f0 := lerpf(58.0, 265.0, rpm_norm) * (1.0 + nitro * 0.08)
	var d1 := f0 * inv_sr
	var d2 := d1 * 1.50
	var d3 := d1 * 2.02
	var ds := d1 * 0.50
	var d_sq := (690.0 + slip * 190.0) * inv_sr
	var d_ch := _beep_freq * inv_sr
	var drive := 1.35 + throttle * 1.45 + nitro * 0.85
	var load_g := lerpf(0.28, 0.92, clampf(throttle * 0.72 + nitro * 0.55 + speed_norm * 0.25, 0.0, 1.0)) * 0.26
	var noise_k := 0.08 + nitro * 0.14 + speed_norm * 0.06
	var wind_g := clampf(speed_norm - 0.32, 0.0, 1.0) * 0.10
	var tire_g := slip * sqrt(slip) * 0.24

	for _i in range(frames):
		_phase1 += d1; if _phase1 >= 1.0: _phase1 -= 1.0
		_phase2 += d2; if _phase2 >= 1.0: _phase2 -= 1.0
		_phase3 += d3; if _phase3 >= 1.0: _phase3 -= 1.0
		_sub_phase += ds; if _sub_phase >= 1.0: _sub_phase -= 1.0

		# Gritty resonant engine body wave (cheap cubic soft-clip instead of tanh per sample!)
		var saw := (_phase1 * 2.0 - 1.0) * 0.52 + sin(_phase2 * TAU) * 0.26 + sin(_phase3 * TAU) * 0.20 + sin(_sub_phase * TAU) * 0.24
		var dx := clampf(saw * drive * 0.55, -1.0, 1.0)
		var eng := (dx * (1.5 - 0.5 * dx * dx)) * load_g

		var wn := _rng.randf_range(-1.0, 1.0)
		_lp_noise += (wn - _lp_noise) * noise_k

		var jet := _lp_noise * nitro * 0.34 + sin(_phase3 * TAU * 3.0) * nitro * 0.09 if nitro > 0.01 else 0.0
		var wind := _lp_noise * wind_g

		var tire := 0.0
		if tire_g > 0.005:
			_bp_tire += (wn - _bp_tire) * 0.38
			_beep_phase += d_sq; if _beep_phase >= 1.0: _beep_phase -= 1.0
			tire = (sin(_beep_phase * TAU) * 0.25 + (_bp_tire - _lp_noise) * 0.45) * tire_g

		var pop := 0.0
		if _pop_env > 0.002:
			pop = _lp_noise * _pop_env * 0.52
			_pop_env *= 0.9965

		var thud := 0.0
		if _thud_env > 0.002:
			thud = sin(_sub_phase * TAU * 0.7) * _thud_env * 0.50
			_thud_env *= 0.9980

		var beep := 0.0
		if _beep_env > 0.002:
			_chime_phase += d_ch; if _chime_phase >= 1.0: _chime_phase -= 1.0
			beep = sin(_chime_phase * TAU) * _beep_env * 0.24
			_beep_env *= 0.9988

		var s := clampf(eng + jet + wind + tire + pop + thud + beep, -0.92, 0.92)
		playback.push_frame(Vector2(s, s))
