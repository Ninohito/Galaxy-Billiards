class_name TableView3D
extends Node3D
## 3D視点の描画(簡素な3D)。物理状態(BilliardPhysicsWorld)を読み取って表示するだけで、変更しない。
## 物理は2Dのまま。ボールは常にクロス面の上(高さ = 半径)にあるものとして描く。
## 台の形は RailGeometry / TableGeometry を2Dと共有する(ツノの当たり判定と見た目が一致)。
## 照準・キューの状態は UIController から受け取る(set_aim / set_cue_state)。
## 配色は2D(table_renderer.gd / cue_renderer.gd)に合わせている。
## 画面の位置から球・台の上の点を求める問い合わせ(pick_ball / table_point / is_on_table / project_ball)も持つ(読み取りのみ)。
## 手球を動かせる状態(set_ball_in_hand)では、手球の周りに黄緑のリングを表示する。
## REFRAIN の前回の軌跡(RefrainManager.shown_trails())を、クロスの上に線で描く(2Dの RefrainTrailRenderer と同じ色)。

const CLOTH_COLOR: Color = Color("1f6b5a")
const CUSHION_COLOR: Color = Color("2b8f78")
const RAIL_COLOR: Color = Color("3a2250")
const RAIL_SIDE_COLOR: Color = Color("1c0f2b")
const POCKET_DEEP: Color = Color("04020a")
const DIAMOND_COLOR: Color = Color("d8c8f0")
const MARK_COLOR: Color = Color("2c8a73")
const LINE_COLOR: Color = Color(1.0, 0.92, 0.3, 0.85)
const TARGET_COLOR: Color = Color(0.3, 0.9, 0.45, 1.0)
const DEFLECT_COLOR: Color = Color(0.85, 0.85, 1.0, 0.8)
const GHOST_COLOR: Color = Color(1.0, 0.92, 0.3, 0.28)

## クッションとレール上面の高さ(px)。実際の卓ではクッションの先端はボール直径の約0.63倍。
const CUSHION_HEIGHT: float = 7.6 * TableGeometry.WORLD_SCALE
const RAIL_HEIGHT: float = 8.0 * TableGeometry.WORLD_SCALE
## ポケットの奥(穴の底)の深さ(px)。
const PIT_DEPTH: float = 14.0 * TableGeometry.WORLD_SCALE
## キューの傾き(度)。ジャンプは扱わないので、構えの見た目だけ。
const CUE_ELEVATION_DEG: float = 3.0
## カメラに近いキューの部分は、ディザで透かして消す(低い視点でキューが画面を覆わないように)。
## カメラからこの距離(px)より近いと見えず、FADE_END より遠いと完全に見える。
const CUE_FADE_START: float = 18.0 * TableGeometry.WORLD_SCALE
const CUE_FADE_END: float = 55.0 * TableGeometry.WORLD_SCALE
## 構えている間(SHOOT を押す前)のキューのワイヤーフレーム表示。
## ワイヤーフレームのキューの色(キューの種類ごと)。PLAY=水色、BREAK=金、JUMP=銀青。
const CUE_WIRE_COLORS: Dictionary = {
	CueType.Kind.PLAY: Color(0.3, 0.92, 1.0, 1.0),
	CueType.Kind.BREAK: Color(1.0, 0.8, 0.3, 1.0),
	CueType.Kind.JUMP: Color(0.75, 0.85, 1.0, 1.0),
}
## ワイヤーフレームの縦の線の本数(周方向)。
const CUE_WIRE_SIDES: int = 6
## 照準線の点線(px)。
const DASH: float = 2.0 * TableGeometry.WORLD_SCALE
const GAP: float = 3.0 * TableGeometry.WORLD_SCALE
## 的球の進路・手球のそれ方の表示の長さ(px)。2Dの AimingGuide と同じ。
const PATH_LENGTH: float = 26.0 * TableGeometry.WORLD_SCALE
## 手球を動かせる状態の表示(2Dの CueBallInHandIndicator と同じ色・動き)。
const IN_HAND_COLOR: Color = CueBallInHandIndicator.RING_COLOR
## 手球を動かしている間、カメラの中心を持ち上げた位置から手球へ寄せる割合(0 = 動かない、1 = 完全に追従)。
## カーソルの下の点はカメラと一緒に動くので、1未満にして少しだけ追従させる(寄った分だけ落ち着く)。
const PLACING_FOLLOW: float = 0.3
## 狙う球(最小番号の的球)の表示: 足元の細い輪(うっすら明滅)と、2Dの TargetIndicator と同じ広がる波紋、
## 球自体のかすかな光(シェーダーの highlight)。ボールが動いている間は出さない。
const TARGET_RING_COLOR: Color = Color(1.0, 1.0, 1.0, 1.0)
## 足元の輪の大きさ(半径の倍率)と、不透明度の最小・最大(明滅)。
const TARGET_RING_SCALE: float = 1.18
const TARGET_RING_ALPHA_MIN: float = 0.25
const TARGET_RING_ALPHA_MAX: float = 0.7
## 波紋の不透明度(2Dの TargetIndicator.TARGET_COLOR と同じ)。
const TARGET_RIPPLE_ALPHA: float = 0.8
## 球の光の強さの最大(明滅の山)。
const TARGET_GLOW_MAX: float = 0.3
## 明滅の周期(秒)。2Dの波紋の周期(広がる時間 + 休み)と同じにして、波紋の出始めで明るくなるようにする。
const TARGET_BLINK_PERIOD: float = TargetIndicator.PULSE_DURATION + TargetIndicator.PAUSE_DURATION

const BALL_SHADER: Shader = preload("res://shaders/ball_3d.gdshader")
const SHADOW_SHADER: Shader = preload("res://shaders/blob_shadow.gdshader")

var _active: bool = false
var _was_moving: bool = false
var _camera: CameraRig3D = null
var _bound: Array[BallState] = []
var _ball_nodes: Array[MeshInstance3D] = []
var _shadow_nodes: Array[MeshInstance3D] = []
## ボールごとのポケットに落ちる動き(PocketDrop)。_bound と同じ並び。
var _drop_trackers: Array[PocketDrop.Tracker] = []
var _cue_pivot: Node3D = null
var _cue_body: Node3D = null
var _cue_materials: Array[StandardMaterial3D] = []
var _cue_solid: Node3D = null
var _cue_wire: MeshInstance3D = null
var _cue_wire_material: StandardMaterial3D = null
## _cue_materials(実体のキューの部位)と同じ順の、色の部位名。
var _cue_part_keys: Array[String] = []
var _cue_kind: CueType.Kind = CueType.Kind.PLAY
var _guide_mesh: ImmediateMesh = ImmediateMesh.new()
var _trail_mesh: ImmediateMesh = ImmediateMesh.new()
var _guide_material: StandardMaterial3D = null
var _ghost: MeshInstance3D = null

# UI から受け取る表示状態
var _aim_direction: Vector2 = Vector2.RIGHT
var _aim_active: bool = false
var _assist: bool = true
## 台の線だけ(JUMP キュー): ゴーストボールと分離角を出さず、線はほかの球を無視してクッションまで。
var _table_line_only: bool = false
var _cue_visible: bool = false
var _cue_origin: Vector2 = Vector2.ZERO
var _cue_direction: Vector2 = Vector2.RIGHT
var _tip_distance: float = CueRenderer.REST_TIP_DISTANCE
## キューの角度(度。0 = 水平)。
var _cue_elevation: float = 0.0
var _dissolve: float = 0.0
var _spin: Vector2 = Vector2.ZERO
var _cue_is_solid: bool = true
# 手球を動かせる状態(UI から受け取る)
var _in_hand: bool = false
var _in_hand_held: bool = false
var _in_hand_time: float = 0.0
## 手球を持ち上げた位置(カメラの中心の基準)。
var _hold_anchor: Vector2 = Vector2.ZERO
var _in_hand_ring: MeshInstance3D = null
var _in_hand_ring_material: StandardMaterial3D = null
var _in_hand_ripple: MeshInstance3D = null
var _in_hand_ripple_material: StandardMaterial3D = null
# 狙う球の表示
var _target_ring: MeshInstance3D = null
var _target_ring_material: StandardMaterial3D = null
var _target_ripple: MeshInstance3D = null
var _target_ripple_material: StandardMaterial3D = null
var _target_time: float = 0.0
var _target_id: int = -1

@onready var _physics: BilliardPhysicsWorld = $"../../../PhysicsWorld"
@onready var _refrain: RefrainManager = $"../../../RefrainManager"


func _ready() -> void:
	_build_environment()
	_build_table()
	_build_cue()
	_build_guides()
	_build_in_hand_marks()
	_build_target_marks()
	_build_trails()
	_camera = CameraRig3D.new()
	_camera.cue_distance_scale = CueType.camera_distance_scale(_cue_kind)
	add_child(_camera)
	_camera.current = true
	set_active(false)


## 3D表示の有効/無効。無効の間は更新を止める(描画負荷の節約)。
func set_active(active: bool) -> void:
	_active = active
	visible = active
	set_process(active)
	if active:
		_sync_balls()
		var cue: BallState = _physics.get_ball(0) if _physics != null else null
		if cue != null and not cue.is_pocketed:
			_camera.set_focus(cue.position, _aim_direction, true)


## 照準の状態(direction: 打つ向き、is_active: 打てる状態か、show_assist: ゴーストボール等を出すか、
## table_line_only: 台の線だけ(JUMP キュー。AimingGuide と同じ))。
func set_aim(direction: Vector2, is_active: bool, show_assist: bool, table_line_only: bool = false) -> void:
	if direction.length_squared() > 0.0001:
		_aim_direction = direction.normalized()
	_aim_active = is_active
	_assist = show_assist and not table_line_only
	_table_line_only = table_line_only


## キューの状態。origin: 構えたときの手球の位置、tip_distance: 手球中心から先端まで(2Dと同じ値)、
## dissolve: 消える演出の進み(0〜1)、spin: 撞点(-1〜1)、
## solid: false ならワイヤーフレームで描く(構えている間。SHOOT を押した後は true)。
func set_cue_state(
		p_visible: bool,
		origin: Vector2,
		direction: Vector2,
		tip_distance: float = CueRenderer.REST_TIP_DISTANCE,
		dissolve: float = 0.0,
		spin: Vector2 = Vector2.ZERO,
		solid: bool = true,
		elevation: float = 0.0) -> void:
	_cue_visible = p_visible
	_cue_is_solid = solid
	_cue_origin = origin
	if direction.length_squared() > 0.0001:
		_cue_direction = direction.normalized()
	_tip_distance = tip_distance
	_dissolve = clampf(dissolve, 0.0, 1.0)
	_spin = spin
	if not is_equal_approx(elevation, _cue_elevation):
		_cue_elevation = elevation
		if _camera != null:
			_camera.cue_elevation_deg = elevation


## キューの種類(長さ・太さ・色が変わる。ワイヤーフレームの色も種類ごと)。形ごと作り直す。
func set_cue_kind(kind: CueType.Kind) -> void:
	if kind == _cue_kind:
		return
	_cue_kind = kind
	if _camera != null:
		_camera.cue_distance_scale = CueType.camera_distance_scale(kind)
	_build_cue_meshes()


## 見下ろす角度を変える(↑↓キー)。
func adjust_camera_pitch(steps: int) -> void:
	_camera.adjust_pitch(steps)


## 視点を回す(左右・高さ。ラジアン)。
func orbit_camera(d_yaw: float, d_pitch: float) -> void:
	_camera.orbit(d_yaw, d_pitch)


## 拡大・縮小(steps: +で拡大、-で縮小。小数も可)。
func zoom_camera(steps: float) -> void:
	_camera.zoom_steps(steps)


## 拡大・縮小を倍率で(factor > 1 で拡大。トラックパッドのピンチ用)。
func zoom_camera_by(factor: float) -> void:
	if factor > 0.0:
		_camera.zoom_by(1.0 / factor)


## 俯瞰(台全体を見る)のオン/オフ。from_front: true = 台の前から(Shift)、false = 今の向きのまま(ショット後の自動俯瞰)。
func set_overview(value: bool, from_front: bool = true) -> void:
	_camera.set_overview(value, from_front)


## キュー操作モードの視点(アシストON のとき true)。入るとキューの真後ろへ戻る。
func set_cue_camera(active: bool) -> void:
	_camera.set_cue_mode(active)


## キュー操作モードで視点を動かす(アシストON なら低い感度・範囲あり・自動で戻る。それ以外は orbit と同じ)。
func look_camera(d_yaw: float, d_pitch: float) -> void:
	_camera.look(d_yaw, d_pitch)


## 視点をキューの真後ろに戻す。
func reset_camera_orbit() -> void:
	_camera.reset_orbit()


## 手球を動かせる状態の表示。held: 持ち上げている間(カメラの中心を止める。リングは明るく固定)。
func set_ball_in_hand(active: bool, held: bool) -> void:
	_in_hand = active
	var now_held: bool = held and active
	if now_held and not _in_hand_held and _physics != null:
		var cue: BallState = _physics.get_ball(0)
		if cue != null:
			_hold_anchor = cue.position
	_in_hand_held = now_held
	_camera.set_placing(now_held)


# --- 画面位置の問い合わせ(読み取りのみ) ------------------------------------

## 主画面の位置 screen_pos を、3D画面(SubViewport)内の位置にする。3D画面の外なら null。
func _to_viewport(screen_pos: Vector2) -> Variant:
	var container: SubViewportContainer = get_viewport().get_parent() as SubViewportContainer
	if container == null:
		return screen_pos
	var local: Vector2 = container.get_global_transform().affine_inverse() * screen_pos
	if not Rect2(Vector2.ZERO, container.size).has_point(local):
		return null
	return local * (Vector2(get_viewport().size) / container.size)


## 3D画面の位置 → 主画面の位置。
func _from_viewport(p: Vector2) -> Vector2:
	var container: SubViewportContainer = get_viewport().get_parent() as SubViewportContainer
	if container == null:
		return p
	return container.get_global_transform() * (p * (container.size / Vector2(get_viewport().size)))


## 画面の位置にある球(手前のもの)。include_cue: 手球も対象にする。無ければ null。
func pick_ball(screen_pos: Vector2, include_cue: bool = false) -> BallState:
	if not _active or _physics == null:
		return null
	var vp: Variant = _to_viewport(screen_pos)
	if vp == null:
		return null
	var origin: Vector3 = _camera.project_ray_origin(vp)
	var dir: Vector3 = _camera.project_ray_normal(vp)
	var r: float = TableGeometry.BALL_RADIUS
	var best: BallState = null
	var best_t: float = INF
	for state in _physics.balls:
		if state.is_pocketed or (state.ball_id == 0 and not include_cue):
			continue
		var oc: Vector3 = origin - View3DMapping.to_3d(state.position, r)
		var b: float = oc.dot(dir)
		var c: float = oc.length_squared() - r * r
		var disc: float = b * b - c
		if disc < 0.0:
			continue
		var t: float = -b - sqrt(disc)
		if t > 0.0 and t < best_t:
			best_t = t
			best = state
	return best


## 画面の位置から、高さ height の水平面上の点(プレイフィールド座標)。当たらなければ null。
func table_point(screen_pos: Vector2, height: float = 0.0) -> Variant:
	if not _active:
		return null
	var vp: Variant = _to_viewport(screen_pos)
	if vp == null:
		return null
	var origin: Vector3 = _camera.project_ray_origin(vp)
	var dir: Vector3 = _camera.project_ray_normal(vp)
	if dir.y > -0.0001:
		return null
	var t: float = (height - origin.y) / dir.y
	var hit: Vector3 = origin + dir * t
	return Vector2(hit.x, hit.z)


## 画面の位置が台の上(レールを含む。球の上も含む)か。
func is_on_table(screen_pos: Vector2) -> bool:
	if pick_ball(screen_pos, true) != null:
		return true
	var p: Variant = table_point(screen_pos, 0.0)
	if p == null:
		return false
	var rail: float = TableGeometry.RAIL_WIDTH
	return Rect2(Vector2(-rail, -rail), TableGeometry.get_outer_size()).has_point(p)


## 球の画面上の位置と見かけの半径(主画面のpx)。Vector3(x, y, 半径)。カメラの後ろなら null。
func project_ball(state: BallState) -> Variant:
	if not _active:
		return null
	var center: Vector3 = View3DMapping.to_3d(state.position, TableGeometry.BALL_RADIUS)
	if _camera.is_position_behind(center):
		return null
	var p: Vector2 = _from_viewport(_camera.unproject_position(center))
	var edge: Vector2 = _from_viewport(_camera.unproject_position(
			center + _camera.global_basis.x * TableGeometry.BALL_RADIUS))
	return Vector3(p.x, p.y, p.distance_to(edge))


func _process(delta: float) -> void:
	if _physics == null:
		return
	if not _active:
		# 2D表示中も落ちる動きの状態だけは追う(3Dへ戻したときに古い落下を出さない)
		if _same_balls(_physics.balls):
			for i in range(_bound.size()):
				_drop_trackers[i].update(_bound[i], delta)
		return
	_sync_balls(delta)
	var cue: BallState = _physics.get_ball(0)
	# ボールが動いている間はカメラの中心を止め、止まったら新しい手球の真後ろへ回り込む
	var moving: bool = _physics.is_any_moving()
	if _was_moving and not moving:
		_camera.reset_orbit()
	_was_moving = moving
	# 手球を持ち上げている間は、カメラの中心を持ち上げた位置から少しだけ手球へ寄せる(PLACING_FOLLOW)
	if cue != null and not cue.is_pocketed and not moving:
		var focus: Vector2 = cue.position
		if _in_hand_held:
			focus = _hold_anchor.lerp(cue.position, PLACING_FOLLOW)
		_camera.set_focus(focus, _aim_direction)
	_update_cue()
	_update_guides(cue)
	_update_in_hand_marks(cue, moving, delta)
	_update_target_marks(moving, delta)


# --- REFRAIN の前回の軌跡 ---------------------------------------------------

func _build_trails() -> void:
	var material: StandardMaterial3D = _material(Color.WHITE, true)
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = _trail_mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	_refrain.previous_trails_changed.connect(_rebuild_trails)


func _rebuild_trails() -> void:
	_trail_mesh.clear_surfaces()
	var trails: Dictionary = _refrain.shown_trails()
	if trails.is_empty():
		return
	const HEIGHT: float = 0.25 * TableGeometry.WORLD_SCALE
	var r: float = TableGeometry.BALL_RADIUS
	_trail_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for id in trails.keys():
		var trail: Dictionary = trails[id]
		var points: PackedVector2Array = trail["points"]
		if points.size() < 2:
			continue
		var base: Color = RefrainTrailRenderer.trail_color(id)
		var line: Color = Color(base, RefrainTrailRenderer.trail_alpha(id, false))
		for i in range(points.size() - 1):
			_trail_mesh.surface_set_color(line)
			_trail_mesh.surface_add_vertex(View3DMapping.to_3d(points[i], HEIGHT))
			_trail_mesh.surface_set_color(line)
			_trail_mesh.surface_add_vertex(View3DMapping.to_3d(points[i + 1], HEIGHT))
		var end: Vector2 = points[points.size() - 1]
		var rest: Color = Color(base, RefrainTrailRenderer.trail_alpha(id, true))
		var segs: Array[PackedVector2Array] = []
		if trail["pocketed"]:
			var x: float = 2.0 * TableGeometry.WORLD_SCALE
			segs.append(PackedVector2Array([end + Vector2(-x, -x), end + Vector2(x, x)]))
			segs.append(PackedVector2Array([end + Vector2(-x, x), end + Vector2(x, -x)]))
		else:
			const SIDES: int = 24
			for k in range(SIDES):
				segs.append(PackedVector2Array([
						end + Vector2.from_angle(TAU * k / SIDES) * r,
						end + Vector2.from_angle(TAU * (k + 1) / SIDES) * r]))
		for seg in segs:
			_trail_mesh.surface_set_color(rest)
			_trail_mesh.surface_add_vertex(View3DMapping.to_3d(seg[0], HEIGHT))
			_trail_mesh.surface_set_color(rest)
			_trail_mesh.surface_add_vertex(View3DMapping.to_3d(seg[1], HEIGHT))
	_trail_mesh.surface_end()


# --- 手球を動かせる状態の表示 -------------------------------------------------

func _build_in_hand_marks() -> void:
	var r: float = TableGeometry.BALL_RADIUS
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = r - 0.5 * TableGeometry.WORLD_SCALE
	torus.outer_radius = r + 0.5 * TableGeometry.WORLD_SCALE
	torus.rings = 32
	torus.ring_segments = 6
	_in_hand_ring_material = _material(IN_HAND_COLOR, true)
	_in_hand_ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_in_hand_ring = _add_mesh(torus, _in_hand_ring_material, Transform3D.IDENTITY)
	_in_hand_ring.visible = false
	_in_hand_ripple_material = _material(IN_HAND_COLOR, true)
	_in_hand_ripple_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_in_hand_ripple = _add_mesh(torus, _in_hand_ripple_material, Transform3D.IDENTITY)
	_in_hand_ripple.visible = false


func _update_in_hand_marks(cue: BallState, moving: bool, delta: float) -> void:
	var show: bool = _in_hand and not moving and cue != null and not cue.is_pocketed
	_in_hand_ring.visible = show
	_in_hand_ripple.visible = show and not _in_hand_held
	if not show:
		_in_hand_time = 0.0
		return
	var at: Vector3 = View3DMapping.to_3d(cue.position, 0.35 * TableGeometry.WORLD_SCALE)
	var ring_scale: float = CueBallInHandIndicator.RING_RADIUS_SCALE
	_in_hand_ring.transform = Transform3D(Basis.from_scale(Vector3(ring_scale, 1.0, ring_scale)), at)
	_in_hand_ring_material.albedo_color.a = IN_HAND_COLOR.a * (
			1.0 if _in_hand_held else CueBallInHandIndicator.IDLE_RING_ALPHA)
	if _in_hand_held:
		_in_hand_time = 0.0
		return
	_in_hand_time += delta
	var pulse: Vector2 = CueBallInHandIndicator.pulse(_in_hand_time)
	_in_hand_ripple.transform = Transform3D(Basis.from_scale(Vector3(pulse.x, 1.0, pulse.x)), at)
	_in_hand_ripple_material.albedo_color.a = IN_HAND_COLOR.a * pulse.y


# --- 狙う球(最小番号の的球)の表示 ----------------------------------------------

func _build_target_marks() -> void:
	var r: float = TableGeometry.BALL_RADIUS
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = r - 0.5 * TableGeometry.WORLD_SCALE
	torus.outer_radius = r + 0.5 * TableGeometry.WORLD_SCALE
	torus.rings = 32
	torus.ring_segments = 6
	_target_ring_material = _material(TARGET_RING_COLOR, true)
	_target_ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_target_ring = _add_mesh(torus, _target_ring_material, Transform3D.IDENTITY)
	_target_ring.visible = false
	_target_ripple_material = _material(TARGET_RING_COLOR, true)
	_target_ripple_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_target_ripple = _add_mesh(torus, _target_ripple_material, Transform3D.IDENTITY)
	_target_ripple.visible = false


## 狙う球は NineBallRules.get_lowest_target で決める(2Dの TargetIndicator と同じ。読むだけ)。
func _update_target_marks(moving: bool, delta: float) -> void:
	var target: BallState = null if moving else NineBallRules.get_lowest_target(_physics.balls)
	var index: int = _bound.find(target) if target != null else -1
	var show: bool = index >= 0 and _ball_nodes[index].visible
	_target_ring.visible = show
	_target_ripple.visible = show
	var glow_index: int = index if show else -1
	if not show or target.ball_id != _target_id:
		_target_time = 0.0
	else:
		_target_time += delta
	_target_id = target.ball_id if show else -1
	var glow: float = 0.0
	if show:
		# 明滅の山は周期の頭(波紋の出始め)。cos で滑らかに
		var k: float = 0.5 + 0.5 * cos(_target_time * TAU / TARGET_BLINK_PERIOD)
		glow = TARGET_GLOW_MAX * k
		var at: Vector3 = View3DMapping.to_3d(target.position, 0.35 * TableGeometry.WORLD_SCALE)
		_target_ring.transform = Transform3D(Basis.from_scale(Vector3(TARGET_RING_SCALE, 1.0, TARGET_RING_SCALE)), at)
		_target_ring_material.albedo_color.a = lerpf(TARGET_RING_ALPHA_MIN, TARGET_RING_ALPHA_MAX, k)
		var pulse: Vector2 = TargetIndicator.pulse(_target_time)
		_target_ripple.visible = pulse.y > 0.01
		_target_ripple.transform = Transform3D(Basis.from_scale(Vector3(pulse.x, 1.0, pulse.x)), at)
		_target_ripple_material.albedo_color.a = TARGET_RIPPLE_ALPHA * pulse.y
	for i in range(_ball_nodes.size()):
		var material: ShaderMaterial = _ball_nodes[i].material_override as ShaderMaterial
		material.set_shader_parameter("highlight", glow if i == glow_index else 0.0)


# --- ボール ---------------------------------------------------------------

func _sync_balls(delta: float = 0.0) -> void:
	if _physics == null:
		return
	if not _same_balls(_physics.balls):
		_rebuild_balls(_physics.balls)
	var r: float = TableGeometry.BALL_RADIUS
	for i in range(_bound.size()):
		var state: BallState = _bound[i]
		var ball: MeshInstance3D = _ball_nodes[i]
		var shadow: MeshInstance3D = _shadow_nodes[i]
		# 落ちる途中は穴の奥へ寄りながらクロスの下(ポケットの穴)へ沈む(PocketDrop)
		var drop: Dictionary = _drop_trackers[i].update(state, delta)
		var sink: float = drop["sink"]
		var pos: Vector2 = drop["position"]
		ball.visible = drop["visible"]
		shadow.visible = ball.visible and sink <= 0.0
		if not ball.visible:
			continue
		ball.transform = Transform3D(
				View3DMapping.orientation_to_3d(drop["orientation"]),
				View3DMapping.to_3d(pos, lerpf(r + state.height, -PIT_DEPTH + r * 0.5, sink)))
		# 浮いている球(ジャンプ)の影は台に残り、高いほど光の向きへずれて小さくなる
		shadow.position = View3DMapping.to_3d(pos + Vector2(1.0, 2.0) * TableGeometry.WORLD_SCALE
				+ BallRenderer.AIRBORNE_SHADOW_SHIFT * state.height, 0.05 * TableGeometry.WORLD_SCALE)
		shadow.scale = Vector3.ONE / (1.0 + state.height / (r * 4.0))
	_update_ball_fade()


## 手球よりカメラ側にある球の、手球を隠している部分を透かす(シェーダー ball_3d の focus_*)。
## 手球自身と、手球が台に無いときは透かさない。
func _update_ball_fade() -> void:
	var cue: BallState = null
	for state in _bound:
		if state.ball_id == 0 and not state.is_pocketed:
			cue = state
	var center: Vector3 = Vector3.ZERO
	if cue != null:
		center = View3DMapping.to_3d(cue.position, TableGeometry.BALL_RADIUS)
	for i in range(_bound.size()):
		var material: ShaderMaterial = _ball_nodes[i].material_override as ShaderMaterial
		material.set_shader_parameter("fade_enabled", cue != null and _bound[i] != cue)
		material.set_shader_parameter("focus_center", center)


func _same_balls(balls: Array[BallState]) -> bool:
	if balls.size() != _bound.size():
		return false
	for i in range(balls.size()):
		if balls[i] != _bound[i]:
			return false
	return true


func _rebuild_balls(balls: Array[BallState]) -> void:
	for node in _ball_nodes:
		node.queue_free()
	for node in _shadow_nodes:
		node.queue_free()
	_ball_nodes.clear()
	_shadow_nodes.clear()
	_bound.assign(balls)
	_drop_trackers.clear()
	for i in range(balls.size()):
		_drop_trackers.append(PocketDrop.Tracker.new())
	var r: float = TableGeometry.BALL_RADIUS
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = r
	sphere.height = r * 2.0
	sphere.radial_segments = 24
	sphere.rings = 12
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(r * 2.6, r * 2.6)
	var shadow_material: ShaderMaterial = ShaderMaterial.new()
	shadow_material.shader = SHADOW_SHADER
	for state in balls:
		var material: ShaderMaterial = ShaderMaterial.new()
		material.shader = BALL_SHADER
		material.set_shader_parameter("pattern", BallTexture3D.get_texture(state.ball_id))
		material.set_shader_parameter("focus_radius", r)
		var ball: MeshInstance3D = MeshInstance3D.new()
		ball.mesh = sphere
		ball.material_override = material
		add_child(ball)
		_ball_nodes.append(ball)
		var shadow: MeshInstance3D = MeshInstance3D.new()
		shadow.mesh = plane
		shadow.material_override = shadow_material
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(shadow)
		_shadow_nodes.append(shadow)


# --- キュー ---------------------------------------------------------------

func _update_cue() -> void:
	var show: bool = _cue_visible and _dissolve < 1.0
	_cue_pivot.visible = show
	if not show:
		return
	var r: float = TableGeometry.BALL_RADIUS
	var forward: Vector3 = View3DMapping.dir_to_3d(_cue_direction)
	# 照準方向を向いたときの右手側(forward × 上)
	var right: Vector3 = forward.cross(Vector3.UP).normalized()
	# キューの向き(手元から先端へ)。物理の角度が小さいときも見た目は CUE_ELEVATION_DEG だけ立てる
	var e: float = deg_to_rad(maxf(CUE_ELEVATION_DEG, _cue_elevation))
	var cue_dir: Vector3 = forward * cos(e) + Vector3.DOWN * sin(e)
	# 撞点: キューに垂直な面の中の左右(right)・上下(キューに沿って上 = forward sin + UP cos)のずれ
	var cue_up: Vector3 = forward * sin(e) + Vector3.UP * cos(e)
	var offset: Vector3 = (right * _spin.x + cue_up * _spin.y) * (r * ShotData.MAX_TIP_OFFSET_RATIO)
	var back: float = sqrt(maxf(r * r - offset.length_squared(), 0.0))
	var center: Vector3 = View3DMapping.to_3d(_cue_origin, r)
	var contact: Vector3 = center - cue_dir * back + offset
	_cue_pivot.transform = Transform3D(Basis.looking_at(cue_dir, Vector3.UP), contact)
	# 先端と手球表面の隙間(2Dの tip_distance は手球中心から先端まで)
	_cue_body.position = Vector3(0.0, 0.0, _tip_distance - r)
	_cue_solid.visible = _cue_is_solid
	_cue_wire.visible = not _cue_is_solid
	var alpha: float = 1.0 - _dissolve
	for material in _cue_materials:
		material.albedo_color.a = alpha
		material.transparency = (
				BaseMaterial3D.TRANSPARENCY_ALPHA if alpha < 1.0 else BaseMaterial3D.TRANSPARENCY_DISABLED)


func _build_cue() -> void:
	_cue_pivot = Node3D.new()
	add_child(_cue_pivot)
	_cue_body = Node3D.new()
	_cue_pivot.add_child(_cue_body)
	_cue_solid = Node3D.new()
	_cue_body.add_child(_cue_solid)
	_build_cue_meshes()


## キューの形(実体・ワイヤーフレーム)を今の種類(_cue_kind)の長さ・太さ・色で作り直す。
func _build_cue_meshes() -> void:
	for child in _cue_solid.get_children():
		child.queue_free()
	_cue_materials.clear()
	_cue_part_keys.clear()
	if _cue_wire != null:
		_cue_wire.queue_free()
		_cue_wire = null
	_build_cue_wire()
	var length: float = CueType.cue_length(_cue_kind)
	var c: Dictionary = CueRenderer.colors_for(_cue_kind)
	# [始まり, 終わり, 色の部位名]。色はキューの種類で差し替える(set_cue_kind)
	var parts: Array = [
		[0.0, CueRenderer.PART_TIP_END, "tip"],
		[CueRenderer.PART_TIP_END, CueRenderer.PART_FERRULE_END, "ferrule"],
		[CueRenderer.PART_FERRULE_END, CueRenderer.PART_SHAFT_END, "shaft_gloss"],
		[CueRenderer.PART_SHAFT_END, CueRenderer.PART_JOINT_END, "joint_ring"],
		[CueRenderer.PART_JOINT_END, CueRenderer.PART_FOREARM_END, "forearm"],
		[CueRenderer.PART_FOREARM_END, CueRenderer.PART_GRIP_END, "lattice_main"],
		[CueRenderer.PART_GRIP_END, CueRenderer.PART_SLEEVE_END, "butt_sleeve"],
		[CueRenderer.PART_SLEEVE_END, 1.0, "bumper"],
	]
	for part in parts:
		var t0: float = part[0]
		var t1: float = part[1]
		var mesh: CylinderMesh = CylinderMesh.new()
		# CylinderMesh は +Y が top。X軸まわりに+90°回すと +Y が +Z(キューの後ろ側)を向く
		mesh.bottom_radius = _cue_half_width(t0)
		mesh.top_radius = _cue_half_width(t1)
		mesh.height = maxf((t1 - t0) * length, 0.1 * TableGeometry.WORLD_SCALE)
		mesh.radial_segments = 10
		mesh.rings = 1
		var material: StandardMaterial3D = _material(c[part[2]])
		_cue_part_keys.append(part[2])
		material.roughness = 0.45
		material.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
		material.distance_fade_min_distance = CUE_FADE_START
		material.distance_fade_max_distance = CUE_FADE_END
		_cue_materials.append(material)
		var node: MeshInstance3D = MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = material
		node.transform = Transform3D(
				Basis(Vector3.RIGHT, PI * 0.5),
				Vector3(0.0, 0.0, (t0 + t1) * 0.5 * length))
		_cue_solid.add_child(node)


## 構えている間のワイヤーフレームのキュー。部位の境目の輪と、先端からバットまでの縦の線。
## 線なので、キュー越しに手球と的球(厚み)が見える。
func _build_cue_wire() -> void:
	var length: float = CueType.cue_length(_cue_kind)
	var rings: Array[float] = [
		0.0, CueRenderer.PART_FERRULE_END, CueRenderer.PART_SHAFT_END, CueRenderer.PART_JOINT_END,
		CueRenderer.PART_FOREARM_END, CueRenderer.PART_GRIP_END, CueRenderer.PART_SLEEVE_END, 1.0,
	]
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_LINES)
	var ring_steps: int = CUE_WIRE_SIDES * 2
	for t in rings:
		var w: float = _cue_half_width(t)
		for i in range(ring_steps):
			var a0: float = TAU * float(i) / float(ring_steps)
			var a1: float = TAU * float(i + 1) / float(ring_steps)
			st.add_vertex(Vector3(cos(a0) * w, sin(a0) * w, t * length))
			st.add_vertex(Vector3(cos(a1) * w, sin(a1) * w, t * length))
	var tip_w: float = _cue_half_width(0.0)
	var butt_w: float = _cue_half_width(1.0)
	for i in range(CUE_WIRE_SIDES):
		var a: float = TAU * float(i) / float(CUE_WIRE_SIDES)
		var dir: Vector2 = Vector2(cos(a), sin(a))
		st.add_vertex(Vector3(dir.x * tip_w, dir.y * tip_w, 0.0))
		st.add_vertex(Vector3(dir.x * butt_w, dir.y * butt_w, length))
	var material: StandardMaterial3D = _material(CUE_WIRE_COLORS[_cue_kind], true)
	_cue_wire_material = material
	material.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	material.distance_fade_min_distance = CUE_FADE_START
	material.distance_fade_max_distance = CUE_FADE_END
	_cue_wire = MeshInstance3D.new()
	_cue_wire.mesh = st.commit()
	_cue_wire.material_override = material
	_cue_wire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cue_body.add_child(_cue_wire)


func _cue_half_width(t: float) -> float:
	return (lerpf(CueRenderer.TIP_THICKNESS * 0.5, CueRenderer.BUTT_THICKNESS * 0.5, clampf(t, 0.0, 1.0))
			* CueType.thickness_scale(_cue_kind))


# --- 照準線・ゴーストボール --------------------------------------------------

func _build_guides() -> void:
	_guide_material = _material(Color.WHITE, true)
	_guide_material.vertex_color_use_as_albedo = true
	_guide_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var lines: MeshInstance3D = MeshInstance3D.new()
	lines.mesh = _guide_mesh
	lines.material_override = _guide_material
	lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lines)
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = TableGeometry.BALL_RADIUS
	sphere.height = TableGeometry.BALL_RADIUS * 2.0
	_ghost = MeshInstance3D.new()
	_ghost.mesh = sphere
	var ghost_material: StandardMaterial3D = _material(GHOST_COLOR, true)
	ghost_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost.material_override = ghost_material
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ghost)


func _update_guides(cue: BallState) -> void:
	_guide_mesh.clear_surfaces()
	_ghost.visible = false
	if not _aim_active or cue == null or cue.is_pocketed:
		return
	var no_balls: Array[BallState] = []
	var prediction: ShotPrediction = ShotPrediction.compute(cue.position, _aim_direction,
			no_balls if _table_line_only else _physics.balls, TableGeometry.PLAYFIELD_SIZE)
	var start: Vector2 = cue.position + _aim_direction * (cue.radius + 1.0 * TableGeometry.WORLD_SCALE)
	var segments: Array = []
	if (prediction.end_position - start).dot(_aim_direction) > 0.0:
		segments.append([start, prediction.end_position, LINE_COLOR])
	if _assist and prediction.hit_ball != null:
		var from: Vector2 = prediction.hit_ball.position
		segments.append([from, from + prediction.target_direction * PATH_LENGTH, TARGET_COLOR])
		var end: Vector2 = prediction.end_position
		segments.append([end, end + prediction.deflection * PATH_LENGTH, DEFLECT_COLOR])
	if _assist:
		_ghost.visible = true
		_ghost.position = View3DMapping.to_3d(prediction.end_position, TableGeometry.BALL_RADIUS)
	if segments.is_empty():
		return
	_guide_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for seg in segments:
		_add_dashes(seg[0], seg[1], seg[2])
	_guide_mesh.surface_end()


func _add_dashes(from: Vector2, to: Vector2, color: Color) -> void:
	var length: float = from.distance_to(to)
	if length < 1.0:
		return
	var dir: Vector2 = (to - from) / length
	var d: float = 0.0
	while d < length:
		var e: float = minf(d + DASH, length)
		_guide_mesh.surface_set_color(color)
		_guide_mesh.surface_add_vertex(View3DMapping.to_3d(from + dir * d, 0.3 * TableGeometry.WORLD_SCALE))
		_guide_mesh.surface_set_color(color)
		_guide_mesh.surface_add_vertex(View3DMapping.to_3d(from + dir * e, 0.3 * TableGeometry.WORLD_SCALE))
		d += DASH + GAP


# --- 台(一度だけ作る) -----------------------------------------------------

func _build_environment() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.58, 0.85)
	env.ambient_light_energy = 0.55
	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	var light: DirectionalLight3D = DirectionalLight3D.new()
	# 2Dの陰影と同じく左上手前から照らす
	light.rotation_degrees = Vector3(-60.0, -30.0, 0.0)
	light.light_energy = 1.0
	light.light_color = Color(1.0, 0.97, 0.92)
	add_child(light)


func _build_table() -> void:
	var w: float = TableGeometry.PLAYFIELD_SIZE.x
	var h: float = TableGeometry.PLAYFIELD_SIZE.y
	var rw: float = TableGeometry.RAIL_WIDTH
	var a: float = TableGeometry.CORNER_MOUTH_OFFSET

	# ポケットの底(台全体の下に敷く)
	_flat_polygon(_rect(-rw, -rw, w + rw, h + rw), -PIT_DEPTH, POCKET_DEEP)

	# クロス面(コーナーは口の線で切り落とす。そこから先は穴)
	_flat_polygon(PackedVector2Array([
		Vector2(a, 0.0), Vector2(w - a, 0.0), Vector2(w, a), Vector2(w, h - a),
		Vector2(w - a, h), Vector2(a, h), Vector2(0.0, h - a), Vector2(0.0, a),
	]), 0.0, CLOTH_COLOR)
	_build_spots()

	# レール上面: 外枠からクロス面を除き、さらにポケットの穴をくり抜く
	var holes: Array[PackedVector2Array] = []
	for pocket in RailGeometry.build_pockets():
		holes.append(pocket.hole_polygon)
	var strips: Array[PackedVector2Array] = [
		_rect(-rw, -rw, w + rw, 0.0),
		_rect(-rw, h, w + rw, h + rw),
		_rect(-rw, 0.0, 0.0, h),
		_rect(w, 0.0, w + rw, h),
	]
	for strip in strips:
		for piece in _subtract_all(strip, holes):
			_flat_polygon(piece, RAIL_HEIGHT, RAIL_COLOR)

	# レールの外側面(台の縁)
	var side_h: float = RAIL_HEIGHT + PIT_DEPTH
	var side_y: float = RAIL_HEIGHT - side_h * 0.5
	_box(Vector3(w + rw * 2.0, side_h, 1.0 * TableGeometry.WORLD_SCALE), Vector3(w * 0.5, side_y, -rw), 0.0, RAIL_SIDE_COLOR)
	_box(Vector3(w + rw * 2.0, side_h, 1.0 * TableGeometry.WORLD_SCALE), Vector3(w * 0.5, side_y, h + rw), 0.0, RAIL_SIDE_COLOR)
	_box(Vector3(1.0 * TableGeometry.WORLD_SCALE, side_h, h + rw * 2.0), Vector3(-rw, side_y, h * 0.5), 0.0, RAIL_SIDE_COLOR)
	_box(Vector3(1.0 * TableGeometry.WORLD_SCALE, side_h, h + rw * 2.0), Vector3(w + rw, side_y, h * 0.5), 0.0, RAIL_SIDE_COLOR)

	# クッションとツノ: 物理と同じカプセルを、壁(箱+両端の円柱)として立てる
	for capsule in RailGeometry.build_capsules():
		_cushion(capsule)

	# ダイヤモンド(2Dと同じ位置)
	for k in [1, 2, 3, 5, 6, 7]:
		var x: float = w * float(k) / 8.0
		_box(Vector3(2.0, 0.2, 2.0) * TableGeometry.WORLD_SCALE, Vector3(x, RAIL_HEIGHT + 0.1 * TableGeometry.WORLD_SCALE, -rw * 0.5), 0.0, DIAMOND_COLOR, true)
		_box(Vector3(2.0, 0.2, 2.0) * TableGeometry.WORLD_SCALE, Vector3(x, RAIL_HEIGHT + 0.1 * TableGeometry.WORLD_SCALE, h + rw * 0.5), 0.0, DIAMOND_COLOR, true)
	for k in [1, 2, 3]:
		var z: float = h * float(k) / 4.0
		_box(Vector3(2.0, 0.2, 2.0) * TableGeometry.WORLD_SCALE, Vector3(-rw * 0.5, RAIL_HEIGHT + 0.1 * TableGeometry.WORLD_SCALE, z), 0.0, DIAMOND_COLOR, true)
		_box(Vector3(2.0, 0.2, 2.0) * TableGeometry.WORLD_SCALE, Vector3(w + rw * 0.5, RAIL_HEIGHT + 0.1 * TableGeometry.WORLD_SCALE, z), 0.0, DIAMOND_COLOR, true)


func _build_spots() -> void:
	for spot in [TableGeometry.get_head_spot(), TableGeometry.get_foot_spot()]:
		var p: Vector2 = spot
		_box(Vector3(2.0, 0.1, 2.0) * TableGeometry.WORLD_SCALE, View3DMapping.to_3d(p, 0.05 * TableGeometry.WORLD_SCALE), 0.0, MARK_COLOR, true)


func _cushion(capsule: RailCapsule) -> void:
	var seg: Vector2 = capsule.b - capsule.a
	var length: float = seg.length()
	var k: float = capsule.radius
	var y: float = CUSHION_HEIGHT * 0.5
	if length > 0.01:
		var mid: Vector2 = (capsule.a + capsule.b) * 0.5
		_box(Vector3(length, CUSHION_HEIGHT, k * 2.0), View3DMapping.to_3d(mid, y),
				atan2(-seg.y, seg.x), CUSHION_COLOR)
	for end in [capsule.a, capsule.b]:
		var p: Vector2 = end
		var cylinder: CylinderMesh = CylinderMesh.new()
		cylinder.top_radius = k
		cylinder.bottom_radius = k
		cylinder.height = CUSHION_HEIGHT
		cylinder.radial_segments = 12
		cylinder.rings = 1
		_add_mesh(cylinder, _material(CUSHION_COLOR), Transform3D(Basis.IDENTITY, View3DMapping.to_3d(p, y)))


## size の箱を、center に Y軸まわり yaw(ラジアン)だけ回して置く。
func _box(size: Vector3, center: Vector3, yaw: float, color: Color, unshaded: bool = false) -> void:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	_add_mesh(mesh, _material(color, unshaded), Transform3D(Basis(Vector3.UP, yaw), center))


## 水平な多角形(プレイフィールド座標)を高さ height に張る。水平面は光の当たり方が一様なので陰影なしで描く。
func _flat_polygon(polygon: PackedVector2Array, height: float, color: Color) -> void:
	var indices: PackedInt32Array = Geometry2D.triangulate_polygon(polygon)
	if indices.is_empty():
		return
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in indices:
		st.set_normal(Vector3.UP)
		st.add_vertex(View3DMapping.to_3d(polygon[i], height))
	var material: StandardMaterial3D = _material(color, true)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add_mesh(st.commit(), material, Transform3D.IDENTITY)


## polygon から holes をすべてくり抜いた多角形の一覧(内部に閉じた穴ができる場合は扱わない)。
func _subtract_all(polygon: PackedVector2Array, holes: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
	var pieces: Array[PackedVector2Array] = [polygon]
	for hole in holes:
		var next: Array[PackedVector2Array] = []
		for piece in pieces:
			for result in Geometry2D.clip_polygons(piece, hole):
				next.append(result)
		pieces = next
	return pieces


func _rect(x0: float, y0: float, x1: float, y1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)])


func _add_mesh(mesh: Mesh, material: Material, xform: Transform3D, parent: Node3D = null) -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.transform = xform
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent != null else self).add_child(node)
	return node


func _material(color: Color, unshaded: bool = false) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	if unshaded:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material
