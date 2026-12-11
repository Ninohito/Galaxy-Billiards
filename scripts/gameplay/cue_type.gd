class_name CueType
extends RefCounted
## キューの種類と、その性能・見た目のデータ(CueSpec)の登録場所。どれを使うかは UI で選び、ShotData.cue_kind で
## Shot Controller に渡す。各キューの数値は _builtin_specs() の CueSpec にまとめてある(ここ以外に数値を書かない)。
##   PLAY : 通常のキュー。細身で、横回転がよくかかり(1.4倍)、スクワートが小さい。強さの上限はプレイヤーが変えられる。
##   BREAK: ブレイク用。初速が高く(1.3倍、強さ180%以上でさらに上乗せ、200% で1.25倍)、回転は控えめ、立てられない。
##   JUMP : ジャンプ用。立てて撞くと手球が跳ぶ(jump_lift)。少し立てた状態から始まる。初速が高め(1.1倍)で、
##          回転が PLAY よりかかりやすい(縦1.25倍・横1.6倍。ユーザー指示)代わりに、スクワートが大きく(3.5°)、
##          照準の補助(ゴーストボール・分離角)が無い。
## キューを足すとき: Kind に名前を足し、_builtin_specs() に CueSpec を足し、ORDER(持ち替えの順)に入れる。
## カスタムするとき: set_spec(kind, spec) で差し替える(spec(kind).duplicate() を変えて渡す)。reset_specs() で元に戻る。
## ブレイクの後に PLAY へ戻す・AI がどれを使うか、のような「役割」は種類(Kind)で決めている(数値ではない)。

enum Kind { PLAY, BREAK, JUMP }

## 持ち替えの順(CUE ボタン・1/2/3 キー)。
const ORDER: Array[Kind] = [Kind.PLAY, Kind.BREAK, Kind.JUMP]

static var _specs: Dictionary = {}


## 組み込みのキューのデータ。数値はすべて暫定値。
static func _builtin_specs() -> Dictionary:
	var play: CueSpec = CueSpec.new()
	play.display_name = "PLAY"
	play.power_limit = 1.25
	play.power_limit_adjustable = true
	play.side_spin_scale = 1.4
	play.squirt_deg = 1.5
	play.max_elevation_deg = 80.0
	play.jump_lift = 0.3
	play.length_scale = 1.0
	play.thickness_scale = 0.92
	play.wire_color = Color(0.3, 0.92, 1.0, 1.0)
	# 色は元のデザイン(黒に青緑の模様)のまま

	var brk: CueSpec = CueSpec.new()
	brk.display_name = "BREAK"
	brk.speed_scale = 1.3
	brk.boost_start = 1.8
	brk.boost_at_max = 1.25
	brk.power_limit = 2.0
	brk.side_spin_scale = 1.0
	brk.squirt_deg = 3.0
	brk.max_elevation_deg = 0.0
	brk.elevation_presets = PackedFloat32Array()
	brk.jump_lift = 0.0
	brk.length_scale = 1.03
	brk.thickness_scale = 1.2
	brk.wire_color = Color(1.0, 0.8, 0.3, 1.0)
	# 黒を基調に、ところどころ金の装飾(先端の金具・継ぎ目・握りの模様・バットの輪)。白い硬い先端。
	brk.colors = {
		"tip": Color("ece6d6"),
		"ferrule": Color("d9b04a"),
		"ferrule_highlight": Color("fff0b0"),
		"ferrule_seam": Color("3a2a08"),
		"shaft_base": Color("08080a"),
		"shaft_gloss": Color("26262c"),
		"shaft_sheen": Color("4a4a54"),
		"joint_ring": Color("e8c25a"),
		"joint_seam": Color("2a1e06"),
		"forearm": Color("060608"),
		"grip_base": Color("040405"),
		"grip_trim": Color("f2cc5c"),
		"lattice_main": Color("c89a2e"),
		"lattice_highlight": Color("ffe58a"),
		"lattice_dark": Color("4a3608"),
		"butt_sleeve": Color("08080a"),
		"butt_ring": Color("e8c25a"),
	}

	var jump: CueSpec = CueSpec.new()
	jump.display_name = "JUMP"
	jump.speed_scale = 1.1
	jump.power_limit = 2.0
	jump.spin_scale = 1.25
	jump.side_spin_scale = 1.6
	# 寝かせて普通のショットに使うと PLAY より強いので、ひねると照準がずれやすくした(以前 2.5°。ユーザー指示 B1)
	jump.squirt_deg = 3.5
	jump.max_elevation_deg = 70.0
	jump.default_elevation_deg = 30.0
	jump.elevation_presets = PackedFloat32Array([30.0, 60.0])  # 右クリックで 30° ⇔ 60°(ユーザー指示)
	jump.jump_lift = 0.6
	jump.aim_table_line_only = true
	jump.length_scale = 0.72
	jump.thickness_scale = 1.08
	jump.camera_distance_scale = 1.35
	jump.wire_color = Color(0.75, 0.85, 1.0, 1.0)
	# 銀を基調に黒と青(銀のシャフト、黒い握りに青の模様)。
	jump.colors = {
		"tip": Color("1c2a44"),
		"ferrule": Color("e6ecf4"),
		"ferrule_highlight": Color("ffffff"),
		"shaft_base": Color("8a94a4"),
		"shaft_gloss": Color("b8c2d0"),
		"shaft_sheen": Color("eef3fa"),
		"joint_ring": Color("2a6cff"),
		"joint_seam": Color("10141c"),
		"forearm": Color("9aa4b4"),
		"grip_base": Color("0c0e14"),
		"grip_trim": Color("dfe6f0"),
		"lattice_main": Color("2f7bff"),
		"lattice_highlight": Color("8ec0ff"),
		"lattice_dark": Color("123a8a"),
		"butt_sleeve": Color("a8b2c0"),
		"butt_ring": Color("2a6cff"),
		"bumper": Color("0c0e14"),
	}
	return {Kind.PLAY: play, Kind.BREAK: brk, Kind.JUMP: jump}


## キューのデータ。書き換えないこと(変えるときは duplicate() して set_spec)。
static func spec(kind: Kind) -> CueSpec:
	if _specs.is_empty():
		_specs = _builtin_specs()
	return _specs[kind] as CueSpec


## キューのデータを差し替える(カスタム・追加したキュー)。
static func set_spec(kind: Kind, value: CueSpec) -> void:
	if _specs.is_empty():
		_specs = _builtin_specs()
	_specs[kind] = value


## 組み込みのデータに戻す。
static func reset_specs() -> void:
	_specs = _builtin_specs()


# --- 以下は spec(kind) の値を読むだけの近道(呼ぶ側を短くするため) ---

static func display_name(kind: Kind) -> String:
	return spec(kind).display_name


## 通常のキューの初速に掛ける倍率(power: 0〜ShotData.MAX_POWER)。
static func speed_scale(kind: Kind, power: float) -> float:
	return spec(kind).speed_scale_at(power)


## キューの全長(px)。
static func cue_length(kind: Kind) -> float:
	return TableGeometry.get_cue_length() * spec(kind).length_scale


static func length_scale(kind: Kind) -> float:
	return spec(kind).length_scale


static func thickness_scale(kind: Kind) -> float:
	return spec(kind).thickness_scale


## 強さの上限の既定値(0〜ShotData.MAX_POWER)。
static func default_power_limit(kind: Kind) -> float:
	return spec(kind).power_limit


## 強さの上限をプレイヤーが動かせるか。
static func is_power_limit_adjustable(kind: Kind) -> bool:
	return spec(kind).power_limit_adjustable


## 撞点による回転(縦回転)の倍率。
static func spin_scale(kind: Kind) -> float:
	return spec(kind).spin_scale


## 撞点の横による回転(横回転・マッセ)の倍率。
static func side_spin_scale(kind: Kind) -> float:
	return spec(kind).side_spin_scale


## キューの角度(度)の上限。0 なら立てられない。
static func max_elevation(kind: Kind) -> float:
	return spec(kind).max_elevation_deg


static func default_elevation(kind: Kind) -> float:
	return spec(kind).default_elevation_deg


## 角度の図を右クリックしたときの、次の角度(度)。決まっていなければ current のまま。
static func next_elevation_preset(kind: Kind, current: float) -> float:
	var presets: PackedFloat32Array = spec(kind).elevation_presets
	if presets.is_empty():
		return current
	for i in range(presets.size()):
		if absf(current - presets[i]) < 0.5:
			return presets[(i + 1) % presets.size()]
	return presets[0]


static func jump_lift(kind: Kind) -> float:
	return spec(kind).jump_lift


static func camera_distance_scale(kind: Kind) -> float:
	return spec(kind).camera_distance_scale


## スクワートの角度(度、撞点の横の限界のとき)。
static func squirt_deg(kind: Kind) -> float:
	return spec(kind).squirt_deg


## 照準の補助を台の面の線だけにするか(ゴーストボール・分離角を出さない)。
static func aim_table_line_only(kind: Kind) -> bool:
	return spec(kind).aim_table_line_only


static func next(kind: Kind) -> Kind:
	return ORDER[(ORDER.find(kind) + 1) % ORDER.size()]
