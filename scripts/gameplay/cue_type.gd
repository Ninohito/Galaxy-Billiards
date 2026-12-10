class_name CueType
extends RefCounted
## キューの種類と性能(データのみ)。どれを使うかは UI で選び、ShotData.cue_kind で Shot Controller に渡す。
##   PLAY : 通常のキュー。強さ→初速は ShotController.power_to_speed のとおり。
##   BREAK: ブレイク用。全体に初速が高く(BREAK_SPEED_SCALE 倍)、強さ BREAK_BOOST_START(180%)以上では
##          さらに上乗せされる(200% で BREAK_BOOST_AT_MAX 倍)。
##   JUMP : ジャンプ用。立てて撞くと手球が跳ぶ(JUMP_LIFT)。持ち替えると DEFAULT_ELEVATION_DEG だけ立てた状態になる。
##          初速が高め(JUMP_SPEED_SCALE 倍。ユーザー指示で強くした)で、回転が PLAY よりかかりやすい
##          (縦回転が JUMP_SPIN_SCALE 倍、横回転が SIDE_SPIN_SCALE。ユーザー指示: JUMP の方が PLAY より強く回転がかかる)。
## 強さの上限もキューごとに違う: PLAY 125%(既定値。プレイヤーがPOWERバーのドラッグで10%刻みに変えられる)、
## JUMP 200%、BREAK 200%(固定)。ゲージ自体は常に 0〜200% を動き、上限を超えた分は撃つ強さに入らない。
## 見た目の大きさ(長さ・太さの倍率)も種類ごとに少し変える: PLAY は細身、BREAK は太く少し長い、JUMP は短い。
## 数値はすべて暫定値。

enum Kind { PLAY, BREAK, JUMP }

const BREAK_SPEED_SCALE: float = 1.3
const BREAK_BOOST_START: float = 1.8
const BREAK_BOOST_AT_MAX: float = 1.25
const JUMP_SPEED_SCALE: float = 1.1
const JUMP_SPIN_SCALE: float = 1.25
## 撞点の横による回転(横回転・マッセ)の倍率(ユーザー指示: PLAY の横回転を強く、JUMP はさらに強く)。以前はすべて
## 縦と同じ(PLAY 1.0 / BREAK 1.0 / JUMP 1.15)。暫定値。
const SIDE_SPIN_SCALE: Dictionary = {Kind.PLAY: 1.4, Kind.BREAK: 1.0, Kind.JUMP: 1.6}
## 強さの上限の既定値(1.0 = 100%)。
const DEFAULT_POWER_LIMIT: Dictionary = {Kind.PLAY: 1.25, Kind.BREAK: 2.0, Kind.JUMP: 2.0}

const ORDER: Array[Kind] = [Kind.PLAY, Kind.BREAK, Kind.JUMP]

## 見た目の長さ・太さの倍率(TableGeometry のキュー全長、CueRenderer の太さに掛ける)。
const LENGTH_SCALE: Dictionary = {Kind.PLAY: 1.0, Kind.BREAK: 1.03, Kind.JUMP: 0.72}
const THICKNESS_SCALE: Dictionary = {Kind.PLAY: 0.92, Kind.BREAK: 1.2, Kind.JUMP: 1.08}
## スクワート: 撞点の横の限界で撞いたとき、手球が狙った向きからずれる角度(度)。細いキューほど小さい。暫定値。
const SQUIRT_DEG: Dictionary = {Kind.PLAY: 1.5, Kind.BREAK: 3.0, Kind.JUMP: 2.5}
## キューの角度(度)の上限。BREAK は立てられない(水平のまま)。暫定値。
const MAX_ELEVATION_DEG: Dictionary = {Kind.PLAY: 80.0, Kind.BREAK: 0.0, Kind.JUMP: 70.0}
## キューの角度(度)の初期値(ラックを組んだとき・持ち替えたとき)。JUMP は少し立てた状態から始まる(ユーザー指示)。
const DEFAULT_ELEVATION_DEG: Dictionary = {Kind.PLAY: 0.0, Kind.BREAK: 0.0, Kind.JUMP: 30.0}
## ジャンプ: 立てたキューが手球を台へ押し付けた速さ(初速 × sinθ)のうち、台で跳ね返って上向きになる割合。
## 軽く硬い JUMP キューほど大きい。PLAY でも立てると少し跳ねる。暫定値。
const JUMP_LIFT: Dictionary = {Kind.PLAY: 0.3, Kind.BREAK: 0.0, Kind.JUMP: 0.6}
## 3Dのカメラの距離の倍率(JUMP は引いて見る。ユーザー指示)。
const CAMERA_DISTANCE_SCALE: Dictionary = {Kind.PLAY: 1.0, Kind.BREAK: 1.0, Kind.JUMP: 1.35}


static func display_name(kind: Kind) -> String:
	match kind:
		Kind.BREAK:
			return "BREAK"
		Kind.JUMP:
			return "JUMP"
	return "PLAY"


## 通常のキューの初速に掛ける倍率(power: 0〜ShotData.MAX_POWER)。
static func speed_scale(kind: Kind, power: float) -> float:
	match kind:
		Kind.BREAK:
			var t: float = clampf(
					(power - BREAK_BOOST_START) / (ShotData.MAX_POWER - BREAK_BOOST_START), 0.0, 1.0)
			return BREAK_SPEED_SCALE * lerpf(1.0, BREAK_BOOST_AT_MAX, t)
		Kind.JUMP:
			return JUMP_SPEED_SCALE
	return 1.0


## キューの全長(px)。
static func cue_length(kind: Kind) -> float:
	return TableGeometry.get_cue_length() * float(LENGTH_SCALE[kind])


static func thickness_scale(kind: Kind) -> float:
	return float(THICKNESS_SCALE[kind])


## 強さの上限の既定値(0〜ShotData.MAX_POWER)。
static func default_power_limit(kind: Kind) -> float:
	return float(DEFAULT_POWER_LIMIT[kind])


## 強さの上限をプレイヤーが動かせるか(PLAYキューだけ)。
static func is_power_limit_adjustable(kind: Kind) -> bool:
	return kind == Kind.PLAY


## 撞点による回転(縦回転)の倍率。
static func spin_scale(kind: Kind) -> float:
	return JUMP_SPIN_SCALE if kind == Kind.JUMP else 1.0


## 撞点の横による回転(横回転・マッセ)の倍率。
static func side_spin_scale(kind: Kind) -> float:
	return float(SIDE_SPIN_SCALE[kind])


## キューの角度(度)の上限。0 なら立てられない。
static func max_elevation(kind: Kind) -> float:
	return float(MAX_ELEVATION_DEG[kind])


static func default_elevation(kind: Kind) -> float:
	return float(DEFAULT_ELEVATION_DEG[kind])


static func jump_lift(kind: Kind) -> float:
	return float(JUMP_LIFT[kind])


static func camera_distance_scale(kind: Kind) -> float:
	return float(CAMERA_DISTANCE_SCALE[kind])


## スクワートの角度(度、撞点の横の限界のとき)。
static func squirt_deg(kind: Kind) -> float:
	return float(SQUIRT_DEG[kind])


static func next(kind: Kind) -> Kind:
	return ORDER[(ORDER.find(kind) + 1) % ORDER.size()]
