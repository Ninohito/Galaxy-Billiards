class_name SoundManager
extends Node
## 効果音を鳴らす(表示側。物理・ルールは変更しない)。
## 音は res://assets/audio/sfx/ の WAV(CC0 のフリー音源。assets/audio/CREDITS.md)。名前_1, 名前_2 … があれば
## 鳴らすたびに選ぶ(同じものが続かないように)。ファイルが無い音は SoundSynth の合成音で鳴らす。
##   球の音: 物理の ball_hit / cushion_hit / pocket_entered と、ShotController.shot_fired(撞く音)を聞き、当たりの強さで音量を変える。
##   UIの音: GameUI の下のボタン(押すと「ピッ」、切り替えボタンは「ピポッ」)、UI のゲージ開始・中止・キューの持ち替え、ファウル。
## 同じ音が一度に重なりすぎないよう、短い間隔(MIN_INTERVAL)の中では大きい方だけを鳴らす(ブレイクで数十回当たるため)。
## 音量は SETTINGS の SOUND(GameSettings.master_volume / sfx_volume / bgm_volume)。バスは default_bus_layout.tres
## (Master の下に SFX と BGM)。効果音は SFX バスで鳴らす。設定が変わったら(GameSettings.revision)_process で反映する。
## 設定画面などでゲームが一時停止していても UI の音は鳴らす(PROCESS_MODE_ALWAYS)。

## 同時に鳴らせる音の数。
const VOICES: int = 16
## 同じ音を続けて鳴らすときの最短の間隔(秒)。この間に来た音は、前より大きいときだけ鳴らす。
const MIN_INTERVAL: float = 0.025
## 音ごとの基本の音量(0〜1)。
const BASE_VOLUME: Dictionary = {
	"cue": 0.9, "ball": 0.8, "cushion": 0.7, "pocket": 0.8,
	"click": 0.35, "toggle": 0.4, "gauge_start": 0.45, "cancel": 0.45, "cue_swap": 0.75, "foul": 0.5,
	"break": 0.9,
}
## 当たりの強さ(px/s)を音量 0〜1 にする基準(この速さで最大)。
const BALL_FULL_SPEED: float = 700.0 * TableGeometry.WORLD_SCALE
const CUSHION_FULL_SPEED: float = 900.0 * TableGeometry.WORLD_SCALE
## ジャンプした球が台に着く音が最大になる、落ちてくる速さ(px/s)。
const LANDING_FULL_SPEED: float = 400.0 * TableGeometry.WORLD_SCALE
const POCKET_FULL_SPEED: float = 450.0 * TableGeometry.WORLD_SCALE
## これより弱い当たりは鳴らさない(px/s)。
const MIN_HIT_SPEED: float = 6.0 * TableGeometry.WORLD_SCALE
## ショットの最初の球どうしの当たりがこれ以上速ければ、ブレイクの音(実際のブレイクの録音)を重ねる(px/s)。
## BREAK キュー 160%(初速832px/s)なら越え、PLAY 125%(500px/s)では越えない。
const BREAK_SOUND_MIN_SPEED: float = 650.0 * TableGeometry.WORLD_SCALE
## ブレイクの音が最大になる速さ(px/s。BREAK 200% の初速1300px/s)。
const BREAK_FULL_SPEED: float = 1300.0 * TableGeometry.WORLD_SCALE
## 音程のばらつき(±)。同じ音が続いても機械的に聞こえないように。
const PITCH_JITTER: float = 0.04
## 当たりの強さで音程を変える(弱い当たりは高く軽く、強い当たりは低く重く)。強さ0 → 1 でこの範囲。
const HIT_PITCH_SOFT: float = 1.08
const HIT_PITCH_HARD: float = 0.93
const SFX_DIR: String = "res://assets/audio/sfx/"
## 録音の音(ファイル)で鳴らす音の名前。
const SOUND_NAMES: Array[String] = [
	"cue", "ball", "cushion", "pocket", "click", "toggle", "gauge_start", "cancel", "cue_swap", "foul", "break",
]
## クリック音を鳴らさないボタン(押すと別の音が鳴るもの)。
const SILENT_BUTTONS: Array[String] = ["ShootButton", "CueButton"]

## 音の名前 → 鳴らす候補(Array[AudioStream])。
var _streams: Dictionary = {}
## 音の名前 → 前回選んだ候補の番号。
var _last_variant: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
## 音ごとの最後に鳴らした時刻と音量。
var _last_time: Dictionary = {}
var _last_volume: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## 最後に反映した設定(GameSettings.revision)。
var _applied_revision: int = -1
## 撞いてから、まだ球どうしが当たっていないか(ブレイクの音は最初の当たりだけ)。
var _first_hit_pending: bool = false

@onready var _physics: BilliardPhysicsWorld = $"../PhysicsWorld"
@onready var _shot_controller: ShotController = $"../ShotController"
@onready var _game: GameManager = $"../GameManager"
@onready var _ui: UIController = $"../GameUI"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_streams = _load_streams()
	for i in range(VOICES):
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		player.bus = &"SFX"
		add_child(player)
		_players.append(player)
	GameSettings.ensure_loaded()
	apply_volume()
	_physics.ball_hit.connect(_on_ball_hit)
	_physics.cushion_hit.connect(func(_id: int, speed: float) -> void: _hit("cushion", speed, CUSHION_FULL_SPEED))
	# ジャンプした球が台に着いた音(専用の音源はまだ無いので、クッションの音で代用)
	_physics.ball_landed.connect(func(_id: int, speed: float) -> void: _hit("cushion", speed, LANDING_FULL_SPEED))
	_physics.pocket_entered.connect(func(_id: int, speed: float) -> void:
		play("pocket", 0.6 + 0.4 * clampf(speed / POCKET_FULL_SPEED, 0.0, 1.0)))
	_shot_controller.shot_fired.connect(func(data: ShotData) -> void:
		_first_hit_pending = true
		var strength: float = clampf(data.power / ShotData.MAX_POWER, 0.0, 1.0)
		play("cue", 0.35 + 0.65 * strength, lerpf(HIT_PITCH_SOFT, HIT_PITCH_HARD, strength)))
	_game.shot_evaluated.connect(func(fouls: Array[NineBallRules.FoulReason]) -> void:
		if not fouls.is_empty():
			play("foul"))
	_ui.charge_started.connect(play.bind("gauge_start", 1.0))
	_ui.charge_cancelled.connect(play.bind("cancel", 1.0))
	_ui.cue_swapped.connect(func(_kind: CueType.Kind) -> void: play("cue_swap"))
	_connect_buttons(_ui)
	get_tree().node_added.connect(func(node: Node) -> void:
		if node is BaseButton and _ui.is_ancestor_of(node):
			_connect_button(node as BaseButton)
		elif node is Slider and _ui.is_ancestor_of(node):
			_connect_slider(node as Slider))


## 音量の設定を各バスに反映する(SETTINGS で変えたとき)。
func apply_volume() -> void:
	_applied_revision = GameSettings.revision
	_set_bus_volume(&"Master", GameSettings.master_volume)
	_set_bus_volume(&"SFX", GameSettings.sfx_volume)
	_set_bus_volume(&"BGM", GameSettings.bgm_volume)


func _set_bus_volume(bus_name: StringName, position: float) -> void:
	var index: int = AudioServer.get_bus_index(bus_name)
	if index < 0:
		return
	var gain: float = GameSettings.volume_gain(position)
	AudioServer.set_bus_mute(index, gain <= 0.0)
	if gain > 0.0:
		AudioServer.set_bus_volume_db(index, linear_to_db(gain))


func _process(_delta: float) -> void:
	if GameSettings.revision != _applied_revision:
		apply_volume()


## 名前の音を volume(0〜1、BASE_VOLUME に掛ける)・音程 pitch(1 = そのまま。少しばらつかせる)で鳴らす。
func play(sound: String, volume: float = 1.0, pitch: float = 1.0) -> void:
	var stream: AudioStream = _pick(sound)
	if stream == null or volume <= 0.0:
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - float(_last_time.get(sound, -1.0)) < MIN_INTERVAL and volume <= float(_last_volume.get(sound, 0.0)):
		return
	_last_time[sound] = now
	_last_volume[sound] = volume
	var player: AudioStreamPlayer = _players[_next_voice]
	_next_voice = (_next_voice + 1) % _players.size()
	player.stream = stream
	player.volume_db = linear_to_db(clampf(volume * float(BASE_VOLUME.get(sound, 1.0)), 0.0001, 1.0))
	player.pitch_scale = pitch * (1.0 + _rng.randf_range(-PITCH_JITTER, PITCH_JITTER))
	player.play()


func _on_ball_hit(_a: int, _b: int, speed: float) -> void:
	if _first_hit_pending:
		_first_hit_pending = false
		if speed >= BREAK_SOUND_MIN_SPEED:
			play("break", 0.55 + 0.45 * clampf((speed - BREAK_SOUND_MIN_SPEED) / (BREAK_FULL_SPEED - BREAK_SOUND_MIN_SPEED), 0.0, 1.0))
	_hit("ball", speed, BALL_FULL_SPEED)


func _hit(sound: String, speed: float, full_speed: float) -> void:
	if speed < MIN_HIT_SPEED:
		return
	# 小さい当たりも聞こえるよう、速さに対して緩やかに大きくする。強いほど低く重い音程に
	var strength: float = clampf(speed / full_speed, 0.0, 1.0)
	play(sound, pow(strength, 0.6), lerpf(HIT_PITCH_SOFT, HIT_PITCH_HARD, strength))


## 音ごとの候補を読み込む。sfx/名前_1.wav, 名前_2.wav …(または 名前.wav)。無ければ合成音を使う。
func _load_streams() -> Dictionary:
	var synth: Dictionary = SoundSynth.build_all()
	var result: Dictionary = {}
	for sound in SOUND_NAMES:
		var variants: Array[AudioStream] = []
		var single: String = SFX_DIR + sound + ".wav"
		if ResourceLoader.exists(single):
			variants.append(load(single) as AudioStream)
		var index: int = 1
		while ResourceLoader.exists(SFX_DIR + "%s_%d.wav" % [sound, index]):
			variants.append(load(SFX_DIR + "%s_%d.wav" % [sound, index]) as AudioStream)
			index += 1
		if variants.is_empty() and synth.has(sound):
			variants.append(synth[sound] as AudioStream)
		result[sound] = variants
	return result


## 候補から1つ選ぶ(2つ以上あれば前回と違うもの)。
func _pick(sound: String) -> AudioStream:
	var variants: Array = _streams.get(sound, [])
	if variants.is_empty():
		return null
	var index: int = 0
	if variants.size() > 1:
		index = _rng.randi_range(0, variants.size() - 2)
		if index >= int(_last_variant.get(sound, -1)):
			index += 1
	_last_variant[sound] = index
	return variants[index]


func _connect_buttons(node: Node) -> void:
	for child in node.get_children():
		if child is BaseButton:
			_connect_button(child as BaseButton)
		elif child is Slider:
			_connect_slider(child as Slider)
		_connect_buttons(child)


func _connect_button(button: BaseButton) -> void:
	if button.name in SILENT_BUTTONS or button.has_meta("sound_connected"):
		return
	button.set_meta("sound_connected", true)
	button.pressed.connect(func() -> void: play("toggle" if button.toggle_mode else "click"))


## つまみ(音量など)を離したときに音を鳴らす(新しい音量の確かめ用。音量は反映済み)。
func _connect_slider(slider: Slider) -> void:
	if slider.has_meta("sound_connected"):
		return
	slider.set_meta("sound_connected", true)
	slider.drag_ended.connect(func(_changed: bool) -> void:
		apply_volume()
		play("ball", 0.8))
