class_name CameraRig3D
extends Camera3D
## 3D視点のカメラ(表示のみ)。2つの見方を持つ。
##   通常: 手球を中心に回り込む(オービット)。既定は手球の後ろ・斜め上(プレイヤー目線)から照準方向を見る。
##         左右のずれ(yaw_offset)と見下ろす角度(高さ)を変えられる。
##   俯瞰(Shift を押している間): 台全体が収まるよう、台の前(2D画面の下側の長辺)から台の中央を見る。
##         ショット後の自動俯瞰(設定)では、打つ直前のカメラに近い側の長レール沿いから台全体を映す。
##         俯瞰中も、台の中央を中心に回り込める。Shift を押すたびに前からの見え方に戻る。
##   キュー操作モード(アシストON): 入ると視点はキューの真後ろへ戻る。視点は CUE_LOOK_SENSITIVITY 倍の感度で
##         狭い範囲(CUE_LOOK_YAW_LIMIT_DEG・CUE_LOOK_PITCH_LIMIT_DEG)だけ動かせ、操作をやめると
##         ゆっくりまっすぐの目線(キューの真後ろ、入ったときの高さ)へ戻る。アシストOFFなら通常と同じ見え方。
##   手球を動かしている間(set_placing): 少し引いて(PLACING_DISTANCE_SCALE)、上から(PLACING_PITCH_DEG 以上)見る。
##         中心は TableView3D が、持ち上げた位置から手球へ少しだけ寄せて渡す。
## 拡大・縮小(zoom): 通常・キュー操作モード・手球を動かしている間の距離に掛ける(小さいほど近い)。俯瞰は台全体を映すため掛けない。
## 中心・向き・高さ・距離をそれぞれ滑らかに補間するので、見方の切り替えも回り込むように動く
## (向きは角度で補間するので、大きく回してもカメラが台の中央を突き抜けない)。

## 手球の中心からカメラまでの距離(px)。
const DISTANCE: float = 90.0 * TableGeometry.WORLD_SCALE
## 拡大・縮小の範囲(距離の倍率。小さいほど近い)と、1段階の倍率。
const ZOOM_MIN: float = 0.5
const ZOOM_MAX: float = 2.5
const ZOOM_STEP: float = 1.15
## 見下ろす角度(度)。低いほど厚みが見やすく、高いほど全体が見える。
const PITCH_MIN_DEG: float = 3.0
const PITCH_MAX_DEG: float = 85.0
const PITCH_STEP_DEG: float = 4.0
const DEFAULT_PITCH_DEG: float = 16.0
## 注視点: 手球の中心から視線方向へこの距離だけ先。見下ろす角度が高いほど近くを見る
## (高い視点でも手球とキュー先端が画面に収まるように)。
const LOOK_AHEAD_LOW: float = 70.0 * TableGeometry.WORLD_SCALE
const LOOK_AHEAD_HIGH: float = 10.0 * TableGeometry.WORLD_SCALE
## 俯瞰: 台の中央からの距離(px)と、既定の見下ろす角度(度)。台全体(レール込み)が画面に収まる値。
const OVERVIEW_DISTANCE: float = 330.0 * TableGeometry.WORLD_SCALE
const OVERVIEW_PITCH_DEG: float = 58.0
const OVERVIEW_PITCH_MIN_DEG: float = 10.0
## 俯瞰の既定の向き: 台の前(+Z側、2D画面の下側)から奥(-Z)を見る。
const OVERVIEW_YAW: float = -PI * 0.5
## ショット後の自動俯瞰で奥側(2D画面の上側)の長レールから見るのは、カメラが台の中央の線よりこれだけ(px)奥にいるとき。
const OVERVIEW_SIDE_MARGIN: float = 20.0 * TableGeometry.WORLD_SCALE
## キュー操作モードの視点: 感度の倍率、動かせる範囲(度)、まっすぐの高さの範囲(度)、
## 戻り始めるまでの待ち(秒)と戻る速さ(1/秒)。
const CUE_LOOK_SENSITIVITY: float = 0.1
const CUE_LOOK_YAW_LIMIT_DEG: float = 25.0
const CUE_LOOK_PITCH_LIMIT_DEG: float = 10.0
const CUE_BASE_PITCH_MIN_DEG: float = 4.0
const CUE_BASE_PITCH_MAX_DEG: float = 30.0
const CUE_LOOK_RETURN_DELAY: float = 0.4
const CUE_LOOK_RETURN_RATE: float = 1.5
## 手球を動かしている間の見え方: 距離の倍率、見下ろす角度の下限(度)、注視点の先の距離(px)。
## キューを立てたとき、カメラの高さはキューの角度よりこれだけ上にする(度)。
const CUE_ELEVATION_CAMERA_MARGIN_DEG: float = 12.0
## キューを立てたとき、カメラを引く割合(距離 × (1 + これ × sin(角度)))。立てたキューの手前側も映るように。
const CUE_ELEVATION_PULL_BACK: float = 0.8
const PLACING_DISTANCE_SCALE: float = 1.6
const PLACING_PITCH_DEG: float = 45.0
const PLACING_LOOK_AHEAD: float = 12.0 * TableGeometry.WORLD_SCALE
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
## キュー操作モードの視点(アシストON のときだけ使う)。
var _cue_mode: bool = false
var _cue_base_pitch_deg: float = DEFAULT_PITCH_DEG
var _cue_look_yaw: float = 0.0
var _cue_look_pitch_deg: float = 0.0
var _cue_look_idle: float = 0.0
## 手球を動かしている間か。
var _placing: bool = false
## キューの角度(度)。立てたキューを見下ろせるよう、角度が変わったときにカメラの高さを
## キューの角度 + CUE_ELEVATION_CAMERA_MARGIN_DEG まで上げる(その後は上下に自由に動かせる。
## 以前は毎フレーム下限として効かせていたため、JUMP の 30° では上下の視点移動がほとんど効かなかった)。
var cue_elevation_deg: float = 0.0:
	set(value):
		cue_elevation_deg = value
		_raise_pitch_for_cue()
## 使っているキューによる距離の倍率(JUMP は引いて見る。CueType.camera_distance_scale)。
var cue_distance_scale: float = 1.0

var _center: Vector3 = Vector3.ZERO
var _yaw: float = 0.0
var _pitch: float = deg_to_rad(DEFAULT_PITCH_DEG)
var _distance: float = DISTANCE
## 拡大・縮小の倍率(距離に掛ける。1.0 = 既定)。
var zoom: float = 1.0
var _ahead: float = LOOK_AHEAD_LOW
var _has_focus: bool = false


func _ready() -> void:
	fov = 45.0
	near = 0.5 * TableGeometry.WORLD_SCALE
	far = 3000.0 * TableGeometry.WORLD_SCALE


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
## 今のカメラに近い側の長レール沿い(2D画面の下側か上側)から台全体を映す(向きが急に裏返らないように)。オンになるたびに(前からに切り替わったときも)既定の見え方に戻す。
func set_overview(value: bool, from_front: bool = true) -> void:
	var was_from_front: bool = _overview_from_front
	_overview_from_front = from_front
	if not value:
		overview = false
		return
	if overview and (was_from_front or not from_front):
		return
	overview = true
	_overview_yaw = OVERVIEW_YAW if from_front else _nearest_long_rail_yaw()
	_overview_pitch_deg = OVERVIEW_PITCH_DEG


## キュー操作モード(アシストON)のオン/オフ。入るとキューの真後ろへ戻り、高さはそのときの高さ(範囲内に収める)を基準にする。
func set_cue_mode(active: bool) -> void:
	if active == _cue_mode:
		return
	_cue_mode = active
	if active:
		_yaw_offset = 0.0
		_cue_base_pitch_deg = clampf(pitch_deg, CUE_BASE_PITCH_MIN_DEG,
				maxf(CUE_BASE_PITCH_MAX_DEG, _cue_pitch_floor()))
		_cue_look_yaw = 0.0
		_cue_look_pitch_deg = 0.0
	else:
		# 出るときは、まっすぐの目線の高さを通常の高さとして引き継ぐ
		pitch_deg = _cue_base_pitch_deg


## キューを立てたときのカメラの高さの目安(度)。水平なら 0。
func _cue_pitch_floor() -> float:
	if cue_elevation_deg <= 0.0:
		return 0.0
	return minf(cue_elevation_deg + CUE_ELEVATION_CAMERA_MARGIN_DEG, PITCH_MAX_DEG)


## キューの角度が変わったとき、通常とキュー操作モードの高さを目安まで上げる(低いときだけ)。
func _raise_pitch_for_cue() -> void:
	var floor_deg: float = _cue_pitch_floor()
	if floor_deg <= 0.0:
		return
	pitch_deg = maxf(pitch_deg, floor_deg)
	if _cue_mode and _cue_base_pitch_deg + _cue_look_pitch_deg < floor_deg:
		_cue_base_pitch_deg = floor_deg - _cue_look_pitch_deg


## キュー操作モードの視点を動かす(感度 CUE_LOOK_SENSITIVITY 倍、範囲あり)。引数は orbit と同じ単位。
func look(d_yaw: float, d_pitch: float) -> void:
	if overview or not _cue_mode:
		orbit(d_yaw, d_pitch)
		return
	var yaw_limit: float = deg_to_rad(CUE_LOOK_YAW_LIMIT_DEG)
	_cue_look_yaw = clampf(_cue_look_yaw + d_yaw * CUE_LOOK_SENSITIVITY, -yaw_limit, yaw_limit)
	_cue_look_pitch_deg = clampf(_cue_look_pitch_deg + rad_to_deg(d_pitch) * CUE_LOOK_SENSITIVITY,
			-CUE_LOOK_PITCH_LIMIT_DEG, CUE_LOOK_PITCH_LIMIT_DEG)
	_cue_look_idle = 0.0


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


## 距離の倍率を factor 倍にする(1 より小さいと近づく = 拡大)。ZOOM_MIN〜ZOOM_MAX に収める。
func zoom_by(factor: float) -> void:
	if factor > 0.0:
		zoom = clampf(zoom * factor, ZOOM_MIN, ZOOM_MAX)


## 拡大・縮小を steps 段階(+で拡大 = 近づく、-で縮小)。
func zoom_steps(steps: float) -> void:
	zoom_by(pow(ZOOM_STEP, -steps))


## 見下ろす角度を steps 段階だけ変える(+で高く、-で低く)。
func adjust_pitch(steps: int) -> void:
	orbit(0.0, deg_to_rad(PITCH_STEP_DEG * float(steps)))


## 今のカメラに近い側の長レールから台の中央を見る向き。下側(+Z)なら OVERVIEW_YAW、上側なら逆向き。
## カメラが台の中央の線に近い(長辺に沿って打つ)ときは、台の前(下側)から。
func _nearest_long_rail_yaw() -> float:
	var center_z: float = TableGeometry.PLAYFIELD_SIZE.y * 0.5
	return -OVERVIEW_YAW if position.z < center_z - OVERVIEW_SIDE_MARGIN else OVERVIEW_YAW


## 手球を動かしている間の見え方(少し引いて上から)のオン/オフ。
func set_placing(active: bool) -> void:
	_placing = active


## 左右の回り込みを戻し、キューの真後ろから見る(高さは保つ)。
func reset_orbit() -> void:
	_yaw_offset = 0.0


func _process(delta: float) -> void:
	if not _has_focus:
		return
	if _cue_mode:
		# 操作をやめて少し経ったら、ゆっくりまっすぐの目線へ戻す
		_cue_look_idle += delta
		if _cue_look_idle > CUE_LOOK_RETURN_DELAY:
			var k: float = exp(-CUE_LOOK_RETURN_RATE * delta)
			_cue_look_yaw *= k
			_cue_look_pitch_deg *= k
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
	if overview:
		return _overview_yaw
	if _cue_mode:
		return _aim_yaw + _cue_look_yaw
	return _aim_yaw + _yaw_offset


func _goal_pitch() -> float:
	if overview:
		return deg_to_rad(_overview_pitch_deg)
	if _placing:
		return deg_to_rad(maxf(pitch_deg, PLACING_PITCH_DEG))
	var pitch: float = pitch_deg
	if _cue_mode:
		pitch = _cue_base_pitch_deg + _cue_look_pitch_deg
	return deg_to_rad(clampf(pitch, PITCH_MIN_DEG, PITCH_MAX_DEG))


func _goal_distance() -> float:
	if overview:
		return OVERVIEW_DISTANCE
	if _placing:
		return DISTANCE * PLACING_DISTANCE_SCALE * zoom
	return DISTANCE * (1.0 + CUE_ELEVATION_PULL_BACK * sin(deg_to_rad(cue_elevation_deg))) * cue_distance_scale * zoom


func _goal_ahead() -> float:
	if overview:
		return 0.0
	if _placing:
		return PLACING_LOOK_AHEAD
	var t: float = inverse_lerp(PITCH_MIN_DEG, PITCH_MAX_DEG, rad_to_deg(_goal_pitch()))
	return lerpf(LOOK_AHEAD_LOW, LOOK_AHEAD_HIGH, clampf(t, 0.0, 1.0))


func _apply_pose() -> void:
	var forward: Vector3 = View3DMapping.dir_to_3d(Vector2.from_angle(_yaw))
	position = _center - forward * (_distance * cos(_pitch)) + Vector3.UP * (_distance * sin(_pitch))
	# ほぼ真上から見るときは、上方向の基準を視線方向にして look_at の特異点を避ける
	var up: Vector3 = Vector3.UP if _pitch < deg_to_rad(80.0) else forward
	look_at(_center + forward * _ahead, up)
