class_name CameraRig3D
extends Camera3D
## 3D視点のカメラ(表示のみ)。2つの見方を持つ。
##   通常: 手球を中心に回り込む(オービット)。既定は手球の後ろ・斜め上(プレイヤー目線)から照準方向を見る。
##         左右のずれ(yaw_offset)と見下ろす角度(高さ)を変えられる。
##   俯瞰(Shift を押している間): 台全体が収まるよう、台の前(2D画面の下側の長辺)から台の中央を見る。
##         ショット後の自動俯瞰(設定)では、打つ直前の視点の向きのまま高く引いて台全体を映す。
##         俯瞰中も、台の中央を中心に回り込める。Shift を押すたびに前からの見え方に戻る。
## 中心・向き・高さ・距離をそれぞれ滑らかに補間するので、見方の切り替えも回り込むように動く
## (向きは角度で補間するので、大きく回してもカメラが台の中央を突き抜けない)。

## 手球の中心からカメラまでの距離(px)。
const DISTANCE: float = 90.0
## 見下ろす角度(度)。低いほど厚みが見やすく、高いほど全体が見える。
const PITCH_MIN_DEG: float = 3.0
const PITCH_MAX_DEG: float = 85.0
const PITCH_STEP_DEG: float = 4.0
const DEFAULT_PITCH_DEG: float = 16.0
## 注視点: 手球の中心から視線方向へこの距離だけ先。見下ろす角度が高いほど近くを見る
## (高い視点でも手球とキュー先端が画面に収まるように)。
const LOOK_AHEAD_LOW: float = 70.0
const LOOK_AHEAD_HIGH: float = 10.0
## 俯瞰: 台の中央からの距離(px)と、既定の見下ろす角度(度)。台全体(レール込み)が画面に収まる値。
const OVERVIEW_DISTANCE: float = 330.0
const OVERVIEW_PITCH_DEG: float = 58.0
const OVERVIEW_PITCH_MIN_DEG: float = 10.0
## 俯瞰の既定の向き: 台の前(+Z側、2D画面の下側)から奥(-Z)を見る。
const OVERVIEW_YAW: float = -PI * 0.5
## 追従の速さ(1/秒)。向きは操作の手応えのため速め。
const CENTER_RATE: float = 6.0
const YAW_RATE: float = 18.0
const PITCH_RATE: float = 14.0
const DISTANCE_RATE: float = 8.0

var pitch_deg: float = DEFAULT_PITCH_DEG
## 俯瞰中か。
var overview: bool = false

var _target_center: Vector3 = Vector3.ZERO
var _aim_yaw: float = 0.0
## 照準の向きからの左右のずれ(ラジアン)。0 ならキューの真後ろ。
var _yaw_offset: float = 0.0
var _overview_yaw: float = OVERVIEW_YAW
var _overview_pitch_deg: float = OVERVIEW_PITCH_DEG
var _overview_from_front: bool = true

var _center: Vector3 = Vector3.ZERO
var _yaw: float = 0.0
var _pitch: float = deg_to_rad(DEFAULT_PITCH_DEG)
var _distance: float = DISTANCE
var _ahead: float = LOOK_AHEAD_LOW
var _has_focus: bool = false


func _ready() -> void:
	fov = 45.0
	near = 0.5
	far = 3000.0


## 手球の位置と照準の向きに合わせる。snap = true なら補間せずに即座に合わせる。
func set_focus(cue_position: Vector2, aim_direction: Vector2, snap: bool = false) -> void:
	_target_center = View3DMapping.to_3d(cue_position, TableGeometry.BALL_RADIUS)
	_aim_yaw = aim_direction.angle()
	if snap or not _has_focus:
		_has_focus = true
		_center = _goal_center()
		_yaw = _goal_yaw()
		_pitch = _goal_pitch()
		_distance = _goal_distance()
		_ahead = _goal_ahead()
		_apply_pose()


## 俯瞰のオン/オフ。from_front = true(Shift)なら台の前から、false(ショット後の自動俯瞰)なら
## 今の視点の向きのまま高く引いて台全体を映す。オンになるたびに(前からに切り替わったときも)既定の見え方に戻す。
func set_overview(value: bool, from_front: bool = true) -> void:
	var was_from_front: bool = _overview_from_front
	_overview_from_front = from_front
	if not value:
		overview = false
		return
	if overview and (was_from_front or not from_front):
		return
	overview = true
	_overview_yaw = OVERVIEW_YAW if from_front else _yaw
	_overview_pitch_deg = OVERVIEW_PITCH_DEG


## 視点を回す。d_yaw: 左右(ラジアン、+で時計回りの側へ回り込む)、d_pitch: 高さ(ラジアン、+で高く)。
## 俯瞰中は俯瞰の向きを回す。
func orbit(d_yaw: float, d_pitch: float) -> void:
	if overview:
		_overview_yaw = wrapf(_overview_yaw + d_yaw, -PI, PI)
		_overview_pitch_deg = clampf(
				_overview_pitch_deg + rad_to_deg(d_pitch), OVERVIEW_PITCH_MIN_DEG, PITCH_MAX_DEG)
		return
	_yaw_offset = wrapf(_yaw_offset + d_yaw, -PI, PI)
	pitch_deg = clampf(pitch_deg + rad_to_deg(d_pitch), PITCH_MIN_DEG, PITCH_MAX_DEG)


## 見下ろす角度を steps 段階だけ変える(+で高く、-で低く)。
func adjust_pitch(steps: int) -> void:
	orbit(0.0, deg_to_rad(PITCH_STEP_DEG * float(steps)))


## 左右の回り込みを戻し、キューの真後ろから見る(高さは保つ)。
func reset_orbit() -> void:
	_yaw_offset = 0.0


func _process(delta: float) -> void:
	if not _has_focus:
		return
	_center = _center.lerp(_goal_center(), 1.0 - exp(-CENTER_RATE * delta))
	_yaw = lerp_angle(_yaw, _goal_yaw(), 1.0 - exp(-YAW_RATE * delta))
	_pitch = lerpf(_pitch, _goal_pitch(), 1.0 - exp(-PITCH_RATE * delta))
	_distance = lerpf(_distance, _goal_distance(), 1.0 - exp(-DISTANCE_RATE * delta))
	_ahead = lerpf(_ahead, _goal_ahead(), 1.0 - exp(-DISTANCE_RATE * delta))
	_apply_pose()


func _goal_center() -> Vector3:
	if overview:
		return View3DMapping.to_3d(TableGeometry.PLAYFIELD_SIZE * 0.5, 0.0)
	return _target_center


func _goal_yaw() -> float:
	return _overview_yaw if overview else _aim_yaw + _yaw_offset


func _goal_pitch() -> float:
	return deg_to_rad(_overview_pitch_deg if overview else pitch_deg)


func _goal_distance() -> float:
	return OVERVIEW_DISTANCE if overview else DISTANCE


func _goal_ahead() -> float:
	if overview:
		return 0.0
	var t: float = inverse_lerp(PITCH_MIN_DEG, PITCH_MAX_DEG, pitch_deg)
	return lerpf(LOOK_AHEAD_LOW, LOOK_AHEAD_HIGH, clampf(t, 0.0, 1.0))


func _apply_pose() -> void:
	var forward: Vector3 = View3DMapping.dir_to_3d(Vector2.from_angle(_yaw))
	position = _center - forward * (_distance * cos(_pitch)) + Vector3.UP * (_distance * sin(_pitch))
	# ほぼ真上から見るときは、上方向の基準を視線方向にして look_at の特異点を避ける
	var up: Vector3 = Vector3.UP if _pitch < deg_to_rad(80.0) else forward
	look_at(_center + forward * _ahead, up)
