class_name CityAudio
extends Node
## Audio manager for Novara:
## - Animation-event-driven footsteps (low-passed soft concrete steps, zero timer drift!)
## - Real door open & door close WAVs
## - 6-band crossfading RPM engine loops (OpenGameArt CC0)
## - Engine starter crank (OpenGameArt CC0) & tire squeal loop (CC-BY 3.0)

const FOOT_PATHS: Array[String] = [
	"res://src/assets/oga_audio/footsteps/boot_0.ogg",
	"res://src/assets/oga_audio/footsteps/boot_1.ogg",
	"res://src/assets/oga_audio/footsteps/boot_2.ogg",
	"res://src/assets/oga_audio/footsteps/boot_3.ogg",
	"res://src/assets/oga_audio/footsteps/boot_4.ogg",
	"res://src/assets/oga_audio/footsteps/boot_5.ogg",
]
const ENGINE_PATHS: Array[String] = [
	"res://src/assets/oga_audio/engine/loop_0.wav",
	"res://src/assets/oga_audio/engine/loop_1.wav",
	"res://src/assets/oga_audio/engine/loop_2.wav",
	"res://src/assets/oga_audio/engine/loop_3.wav",
	"res://src/assets/oga_audio/engine/loop_4.wav",
	"res://src/assets/oga_audio/engine/loop_5.wav",
]
const ENGINE_START_PATH: String = "res://src/assets/oga_audio/engine/engine_start.wav"
const TIRE_SQUEAL_PATH: String = "res://src/assets/oga_audio/engine/tire_squeal.wav"
const DOOR_OPEN_PATH: String = "res://src/assets/private_proto/novara_hatch/audio/door_open.wav"
const DOOR_CLOSE_PATH: String = "res://src/assets/private_proto/novara_hatch/audio/door_close.wav"

var _foot_streams: Array[AudioStream] = []
var _steps_player: AudioStreamPlayer = null
var _engine_players: Array[AudioStreamPlayer] = []
var _starter_player: AudioStreamPlayer = null
var _squeal_player: AudioStreamPlayer = null
var _door_open_player: AudioStreamPlayer = null
var _door_close_player: AudioStreamPlayer = null

var _last_foot_idx: int = -1
var _last_step_ms: int = 0
var _rpm_norm: float = 0.12
var _slip_ratio: float = 0.0
var _engine_active: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	var steps_bus: StringName = _ensure_footstep_bus()
	for path: String in FOOT_PATHS:
		var stream: AudioStream = load(path) as AudioStream
		if stream != null:
			_foot_streams.append(stream)
	_steps_player = _make_player(null, -17.0)
	_steps_player.bus = steps_bus

	for path: String in ENGINE_PATHS:
		var wav: AudioStreamWAV = load(path) as AudioStreamWAV
		if wav != null:
			wav = wav.duplicate() as AudioStreamWAV
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			var frames: int = wav.data.size() / (2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1)
			if wav.stereo:
				frames /= 2
			wav.loop_begin = 0
			wav.loop_end = maxi(frames, 1)
			_engine_players.append(_make_player(wav, -60.0))

	_starter_player = _make_player(load(ENGINE_START_PATH) as AudioStream, -12.0)
	_starter_player.pitch_scale = 0.90

	var squeal_wav: AudioStreamWAV = load(TIRE_SQUEAL_PATH) as AudioStreamWAV
	if squeal_wav != null:
		squeal_wav = squeal_wav.duplicate() as AudioStreamWAV
		squeal_wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		var sframes: int = squeal_wav.data.size() / (2 if squeal_wav.format == AudioStreamWAV.FORMAT_16_BITS else 1)
		if squeal_wav.stereo:
			sframes /= 2
		squeal_wav.loop_begin = 0
		squeal_wav.loop_end = maxi(sframes, 1)
	_squeal_player = _make_player(squeal_wav, -60.0)

	_door_open_player = _make_player(load(DOOR_OPEN_PATH) as AudioStream, -5.0)
	_door_close_player = _make_player(load(DOOR_CLOSE_PATH) as AudioStream, -5.0)

	EventBus.vehicle_drivetrain_updated.connect(_on_drivetrain_updated)
	EventBus.vehicle_door_open_sfx.connect(func() -> void: _play_safe(_door_open_player))
	EventBus.vehicle_door_close_sfx.connect(func() -> void: _play_safe(_door_close_player))
	EventBus.vehicle_door_sfx.connect(func() -> void: _play_safe(_door_close_player))
	EventBus.vehicle_engine_start_sfx.connect(func() -> void: _play_safe(_starter_player))
	EventBus.player_footstep_sfx.connect(_on_footstep_event)
	EventBus.player_exited_vehicle.connect(_on_exited_vehicle)


func _ensure_footstep_bus() -> StringName:
	var bus_name: StringName = &"Footsteps"
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx == -1:
		idx = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, &"Master")
		var lp: AudioEffectLowPassFilter = AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 860.0
		lp.resonance = 0.25
		AudioServer.add_bus_effect(idx, lp)
	return bus_name


func _physics_process(delta: float) -> void:
	_tick_engine(delta)


func _on_footstep_event(sprinting: bool) -> void:
	if _foot_streams.is_empty():
		return
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _last_step_ms < 160:
		return
	_last_step_ms = now_ms
	var idx: int = _rng.randi_range(0, _foot_streams.size() - 1)
	if _foot_streams.size() > 1 and idx == _last_foot_idx:
		idx = (idx + 1) % _foot_streams.size()
	_last_foot_idx = idx
	_steps_player.stream = _foot_streams[idx]
	_steps_player.volume_db = -13.0 if sprinting else -18.0
	_steps_player.pitch_scale = _rng.randf_range(0.86, 0.98) if sprinting else _rng.randf_range(0.76, 0.88)
	_steps_player.play()


func _tick_engine(delta: float) -> void:
	var driving: bool = GameManager.is_driving() and GameManager.active_vehicle != null
	if not driving:
		if _engine_active:
			_engine_active = false
			for ep: AudioStreamPlayer in _engine_players:
				ep.stop()
			if _squeal_player != null:
				_squeal_player.stop()
		return

	if not _engine_active:
		_engine_active = true
		for ep: AudioStreamPlayer in _engine_players:
			if not ep.playing:
				ep.play()
		if _squeal_player != null and _squeal_player.stream != null and not _squeal_player.playing:
			_squeal_player.play()

	var count: int = _engine_players.size()
	if count > 0:
		var pos: float = clampf(_rpm_norm, 0.0, 1.0) * float(count - 1)
		for i: int in range(count):
			var dist: float = absf(pos - float(i))
			var weight: float = clampf(1.0 - dist * 0.92, 0.0, 1.0)
			var target_db: float = lerpf(-60.0, -11.5, sqrt(weight))
			var ep: AudioStreamPlayer = _engine_players[i]
			ep.volume_db = lerpf(ep.volume_db, target_db, minf(12.0 * delta, 1.0))
			ep.pitch_scale = lerpf(0.86, 1.22, clampf(_rpm_norm, 0.0, 1.0))

	if _squeal_player != null:
		var sq_target: float = -60.0 if _slip_ratio < 0.18 else lerpf(-28.0, -10.0, clampf((_slip_ratio - 0.18) / 0.72, 0.0, 1.0))
		_squeal_player.volume_db = lerpf(_squeal_player.volume_db, sq_target, minf(10.0 * delta, 1.0))
		_squeal_player.pitch_scale = lerpf(0.92, 1.14, clampf(_slip_ratio, 0.0, 1.0))


func _play_safe(player: AudioStreamPlayer) -> void:
	if player != null and player.stream != null:
		player.play()


func _on_drivetrain_updated(rpm_norm: float, _gear: int, slip_ratio: float) -> void:
	_rpm_norm = rpm_norm
	_slip_ratio = slip_ratio


func _on_exited_vehicle(_vehicle: Node3D) -> void:
	_rpm_norm = 0.0
	_slip_ratio = 0.0


func _make_player(stream: AudioStream, volume_db: float) -> AudioStreamPlayer:
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = volume_db
	p.bus = "Master"
	add_child(p)
	return p
