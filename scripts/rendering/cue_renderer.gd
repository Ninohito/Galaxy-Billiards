class_name CueRenderer
extends Node2D
## キュー(Cue)の描画を担当する純粋な表示ノード。物理状態は一切変更しない。
## 実寸比率(ボール直径2.25インチに対しキュー全長58インチ ≒ 25.8倍)を TableGeometry から取得し、
## ブラック基調＋金属先端＋アイボリーリング＋青緑幾何学模様のテーパー形状を描画する。
## 各部位を分離して描画しているため、色・模様・比率の差し替えが容易。

## 構え状態における手球中心からキュー先端までの標準距離(px)。
const REST_TIP_DISTANCE: float = TableGeometry.BALL_RADIUS + 4.0 * TableGeometry.WORLD_SCALE
## 実寸に基づく太さ(px。キューの種類ごとに CueType.thickness_scale を掛ける): 先端約12.4mm(約2.6px) → バットエンド約31mm(約6.5px)。
const TIP_THICKNESS: float = 2.6 * TableGeometry.WORLD_SCALE
const BUTT_THICKNESS: float = 6.5 * TableGeometry.WORLD_SCALE

## 各部位の色設定(後から変更しやすいよう部位別に定義)。
const COLORS: Dictionary = {
	"shadow": Color(0.0, 0.0, 0.0, 0.35),
	"tip": Color("1f252e"),
	"ferrule": Color("b8c4d4"),
	"ferrule_highlight": Color("eef5ff"),
	"ferrule_seam": Color("2a303b"),
	"shaft_base": Color("0e1016"),
	"shaft_gloss": Color("394050"),
	"shaft_sheen": Color("67738c"),
	"joint_ring": Color("f0ece1"),
	"joint_seam": Color("1c1e26"),
	"forearm": Color("10131a"),
	"grip_base": Color("090b10"),
	"grip_trim": Color("2ee6c5"),
	"lattice_main": Color("24d4b4"),
	"lattice_highlight": Color("7af7e0"),
	"lattice_dark": Color("117a69"),
	"butt_sleeve": Color("12151d"),
	"butt_ring": Color("b8c4d4"),
	"bumper": Color("06070a"),
}

## キューの種類ごとに差し替える色(CueType.Kind -> 部位 -> 色)。書いていない部位は COLORS のまま。
## PLAY : 元のデザイン(黒に青緑の模様。差し替えなし)。
## BREAK: 黒を基調に、ところどころ金の装飾(先端の金具・継ぎ目・握りの模様・バットの輪)。白い硬い先端。
## JUMP : 銀を基調に黒と青(銀のシャフト、黒い握りに青の模様)。
const KIND_COLORS: Dictionary = {
	CueType.Kind.PLAY: {},
	CueType.Kind.BREAK: {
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
	},
	CueType.Kind.JUMP: {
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
	},
}

## 全長に対する各部位の境界比率(0.0=先端 〜 1.0=バットエンド)。
const PART_TIP_END: float = 0.007
const PART_FERRULE_END: float = 0.025
const PART_SHAFT_END: float = 0.500
const PART_JOINT_END: float = 0.515
const PART_FOREARM_END: float = 0.585
const PART_GRIP_END: float = 0.895
const PART_SLEEVE_END: float = 0.985

const LATTICE_PITCH_PX: float = 7.0 * TableGeometry.WORLD_SCALE
const SHADOW_OFFSET: Vector2 = Vector2(1.0, 2.0) * TableGeometry.WORLD_SCALE
const DISSOLVE_SHADER: Shader = preload("res://shaders/cue_dissolve.gdshader")

var cue_visible: bool = false
var cue_position: Vector2 = Vector2.ZERO
var aim_direction: Vector2 = Vector2.RIGHT
var tip_distance: float = REST_TIP_DISTANCE
var dissolve_progress: float = 0.0
## 描くキューの種類(色が変わる)。
var cue_kind: CueType.Kind = CueType.Kind.PLAY:
	set(value):
		if value == cue_kind:
			return
		cue_kind = value
		_colors = colors_for(value)
		queue_redraw()

var _colors: Dictionary = colors_for(CueType.Kind.PLAY)

var _drawn_angle: float = 0.0
var _drawn_tip_distance: float = -1.0
var _drawn_dissolving: bool = false
var _dissolve_material: ShaderMaterial = null
var _beam_layer: CueDissolveBeam = null


## キューの種類 kind の部位別の色。
static func colors_for(kind: CueType.Kind) -> Dictionary:
	var colors: Dictionary = COLORS.duplicate()
	colors.merge(KIND_COLORS.get(kind, {}), true)
	return colors


## キューの角度(度。0 = 水平)。上から見た長さを縮めるのに使う。
var elevation: float = 0.0


func _ready() -> void:
	visible = false
	_dissolve_material = ShaderMaterial.new()
	_dissolve_material.shader = DISSOLVE_SHADER
	_dissolve_material.set_shader_parameter("pixel_size", 1.5 * TableGeometry.WORLD_SCALE)
	_beam_layer = CueDissolveBeam.new()
	add_child(_beam_layer)


## キューの表示状態・基準位置・照準方向・先端距離・Dissolve進行度(0.0〜1.0)を更新する。
func set_cue_state(
		p_visible: bool,
		p_position: Vector2,
		p_direction: Vector2,
		p_tip_distance: float = REST_TIP_DISTANCE,
		p_dissolve_progress: float = 0.0,
		p_elevation: float = 0.0) -> void:
	cue_visible = p_visible
	visible = p_visible
	if not p_visible:
		dissolve_progress = 0.0
		material = null
		if _beam_layer != null:
			_beam_layer.set_beam(0.0, tip_distance, 0.0)
		return

	cue_position = p_position
	position = TableGeometry.get_playfield_origin() + p_position.round()
	if p_direction.length_squared() > 0.0001:
		aim_direction = p_direction.normalized()
	var angle: float = aim_direction.angle()
	rotation = angle
	tip_distance = p_tip_distance
	dissolve_progress = clampf(p_dissolve_progress, 0.0, 1.0)
	var elevation_changed: bool = not is_equal_approx(p_elevation, elevation)
	elevation = p_elevation

	var is_dissolving: bool = dissolve_progress > 0.0
	if is_dissolving:
		material = _dissolve_material
		_dissolve_material.set_shader_parameter("progress", dissolve_progress)
	else:
		material = null

	if _beam_layer != null:
		_beam_layer.set_beam(dissolve_progress, tip_distance, CueType.cue_length(cue_kind))

	if (
			not is_equal_approx(angle, _drawn_angle)
			or not is_equal_approx(tip_distance, _drawn_tip_distance)
			or is_dissolving != _drawn_dissolving
			or elevation_changed
	):
		_drawn_angle = angle
		_drawn_tip_distance = tip_distance
		_drawn_dissolving = is_dissolving
		queue_redraw()


func _draw() -> void:
	if not cue_visible:
		return
	# 上から見るので、立てたキューは cos(角度) 倍に短く見える
	var total_len: float = CueType.cue_length(cue_kind) * cos(deg_to_rad(elevation))
	var lit_sign: float = -1.0 if cos(rotation) >= 0.0 else 1.0
	if dissolve_progress <= 0.0:
		_draw_shadow(total_len)
	_draw_tip(total_len)
	_draw_ferrule(total_len, lit_sign)
	_draw_shaft(total_len, lit_sign)
	_draw_joint_ring(total_len)
	_draw_forearm(total_len, lit_sign)
	_draw_grip(total_len)
	_draw_butt(total_len, lit_sign)


func _x_at(t: float, total_len: float) -> float:
	return -tip_distance - t * total_len


func _half_w_at(t: float) -> float:
	return lerpf(TIP_THICKNESS * 0.5, BUTT_THICKNESS * 0.5, clampf(t, 0.0, 1.0)) * CueType.thickness_scale(cue_kind)


func _draw_taper_band(
		t0: float,
		t1: float,
		total_len: float,
		y_ratio_top: float,
		y_ratio_bottom: float,
		color: Color,
		offset: Vector2 = Vector2.ZERO) -> void:
	var x0: float = _x_at(t0, total_len)
	var x1: float = _x_at(t1, total_len)
	var h0: float = _half_w_at(t0)
	var h1: float = _half_w_at(t1)
	var poly: PackedVector2Array = PackedVector2Array([
		Vector2(x0, h0 * y_ratio_top) + offset,
		Vector2(x1, h1 * y_ratio_top) + offset,
		Vector2(x1, h1 * y_ratio_bottom) + offset,
		Vector2(x0, h0 * y_ratio_bottom) + offset,
	])
	draw_colored_polygon(poly, color)


func _draw_shadow(total_len: float) -> void:
	var local_shadow: Vector2 = SHADOW_OFFSET.rotated(-rotation)
	_draw_taper_band(0.0, 1.0, total_len, -1.0, 1.0, _colors["shadow"], local_shadow)


func _draw_tip(total_len: float) -> void:
	_draw_taper_band(0.0, PART_TIP_END, total_len, -1.0, 1.0, _colors["tip"])


func _draw_ferrule(total_len: float, lit_sign: float) -> void:
	_draw_taper_band(PART_TIP_END, PART_FERRULE_END, total_len, -1.0, 1.0, _colors["ferrule"])
	var top_r: float = -0.7 if lit_sign < 0.0 else 0.0
	var bot_r: float = 0.0 if lit_sign < 0.0 else 0.7
	_draw_taper_band(PART_TIP_END, PART_FERRULE_END, total_len, top_r, bot_r, _colors["ferrule_highlight"])
	var seam_x: float = _x_at(PART_FERRULE_END, total_len)
	var seam_h: float = _half_w_at(PART_FERRULE_END)
	draw_line(Vector2(seam_x, -seam_h), Vector2(seam_x, seam_h), _colors["ferrule_seam"], 1.0)


func _draw_shaft(total_len: float, lit_sign: float) -> void:
	_draw_taper_band(PART_FERRULE_END, PART_SHAFT_END, total_len, -1.0, 1.0, _colors["shaft_base"])
	# 滑らかなカーボン調の光沢ハイライト
	var gloss_a: float = -0.65 if lit_sign < 0.0 else 0.05
	var gloss_b: float = -0.05 if lit_sign < 0.0 else 0.65
	_draw_taper_band(PART_FERRULE_END, PART_SHAFT_END, total_len, gloss_a, gloss_b, _colors["shaft_gloss"])
	var sheen_a: float = -0.45 if lit_sign < 0.0 else 0.2
	var sheen_b: float = -0.2 if lit_sign < 0.0 else 0.45
	_draw_taper_band(PART_FERRULE_END, PART_SHAFT_END, total_len, sheen_a, sheen_b, _colors["shaft_sheen"])


func _draw_joint_ring(total_len: float) -> void:
	_draw_taper_band(PART_SHAFT_END, PART_JOINT_END, total_len, -1.0, 1.0, _colors["joint_ring"])
	for boundary in [PART_SHAFT_END, PART_JOINT_END]:
		var x: float = _x_at(boundary, total_len)
		var h: float = _half_w_at(boundary)
		draw_line(Vector2(x, -h), Vector2(x, h), _colors["joint_seam"], 1.0)


func _draw_forearm(total_len: float, lit_sign: float) -> void:
	_draw_taper_band(PART_JOINT_END, PART_FOREARM_END, total_len, -1.0, 1.0, _colors["forearm"])
	var a: float = -0.55 if lit_sign < 0.0 else 0.1
	var b: float = -0.1 if lit_sign < 0.0 else 0.55
	_draw_taper_band(PART_JOINT_END, PART_FOREARM_END, total_len, a, b, _colors["shaft_gloss"])


func _draw_grip(total_len: float) -> void:
	_draw_taper_band(PART_FOREARM_END, PART_GRIP_END, total_len, -1.0, 1.0, _colors["grip_base"])

	# 青緑の直線幾何学(編み込み・格子)パターン
	var start_dist: float = PART_FOREARM_END * total_len
	var end_dist: float = PART_GRIP_END * total_len
	var span: float = end_dist - start_dist
	var cells: int = maxi(1, floori(span / LATTICE_PITCH_PX))
	var step: float = span / float(cells)

	for i in range(cells):
		var d0: float = start_dist + float(i) * step
		var d1: float = d0 + step
		var t0: float = d0 / total_len
		var t1: float = d1 / total_len
		var x0: float = _x_at(t0, total_len)
		var x1: float = _x_at(t1, total_len)
		var h0: float = maxf(_half_w_at(t0) - 0.5, 0.8)
		var h1: float = maxf(_half_w_at(t1) - 0.5, 0.8)
		var mid_x: float = (x0 + x1) * 0.5
		var mid_h: float = (h0 + h1) * 0.5

		# 格子クロス線(\ と / の組み合わせ)
		draw_line(Vector2(x0, -h0), Vector2(x1, h1), _colors["lattice_dark"], 1.0)
		draw_line(Vector2(x0, h0), Vector2(x1, -h1), _colors["lattice_main"], 1.0)
		# 中央を走る編み込みダイヤモンドアクセント
		draw_line(Vector2(x0, 0.0), Vector2(mid_x, -mid_h * 0.75), _colors["lattice_highlight"], 1.0)
		draw_line(Vector2(mid_x, -mid_h * 0.75), Vector2(x1, 0.0), _colors["lattice_main"], 1.0)
		draw_line(Vector2(x0, 0.0), Vector2(mid_x, mid_h * 0.75), _colors["lattice_dark"], 1.0)
		draw_line(Vector2(mid_x, mid_h * 0.75), Vector2(x1, 0.0), _colors["lattice_highlight"], 1.0)

	# グリップ両端のトリムリング
	for boundary in [PART_FOREARM_END, PART_GRIP_END]:
		var x: float = _x_at(boundary, total_len)
		var h: float = _half_w_at(boundary)
		draw_line(Vector2(x, -h), Vector2(x, h), _colors["grip_trim"], 1.0)


func _draw_butt(total_len: float, lit_sign: float) -> void:
	_draw_taper_band(PART_GRIP_END, PART_SLEEVE_END, total_len, -1.0, 1.0, _colors["butt_sleeve"])
	var a: float = -0.55 if lit_sign < 0.0 else 0.1
	var b: float = -0.1 if lit_sign < 0.0 else 0.55
	_draw_taper_band(PART_GRIP_END, PART_SLEEVE_END, total_len, a, b, _colors["shaft_gloss"])

	var ring_t: float = PART_SLEEVE_END - 0.01
	var rx: float = _x_at(ring_t, total_len)
	var rh: float = _half_w_at(ring_t)
	draw_line(Vector2(rx, -rh), Vector2(rx, rh), _colors["butt_ring"], 1.0)

	_draw_taper_band(PART_SLEEVE_END, 1.0, total_len, -1.0, 1.0, _colors["bumper"])
