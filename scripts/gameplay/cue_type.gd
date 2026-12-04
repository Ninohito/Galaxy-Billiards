class_name CueType
extends RefCounted
## キューの種類と性能(データのみ)。どれを使うかは UI で選び、ShotData.cue_kind で Shot Controller に渡す。
##   PLAY : 通常のキュー。強さ→初速は ShotController.power_to_speed のとおり。
##   BREAK: ブレイク用。全体に初速が高く(BREAK_SPEED_SCALE 倍)、強さ BREAK_BOOST_START(180%)以上では
##          さらに上乗せされる(200% で BREAK_BOOST_AT_MAX 倍)。
##   JUMP : ジャンプ用(仮)。物理は2Dのままなのでジャンプはしない。今は初速が少し低く、回転が少しかかりやすい
##          (撞点による回転が JUMP_SPIN_SCALE 倍)。
## 強さの上限もキューごとに違う: PLAY 125%(既定値。プレイヤーがPOWERバーのドラッグで10%刻みに変えられる)、
## JUMP 150%、BREAK 200%(固定)。ゲージ自体は常に 0〜200% を動き、上限を超えた分は撃つ強さに入らない。
## 見た目の大きさ(長さ・太さの倍率)も種類ごとに少し変える: PLAY は細身、BREAK は太く少し長い、JUMP は短い。
## 数値はすべて暫定値。

enum Kind { PLAY, BREAK, JUMP }

const BREAK_SPEED_SCALE: float = 1.3
const BREAK_BOOST_START: float = 1.8
const BREAK_BOOST_AT_MAX: float = 1.25
const JUMP_SPEED_SCALE: float = 0.85
const JUMP_SPIN_SCALE: float = 1.15
## 強さの上限の既定値(1.0 = 100%)。
const DEFAULT_POWER_LIMIT: Dictionary = {Kind.PLAY: 1.25, Kind.BREAK: 2.0, Kind.JUMP: 1.5}

const ORDER: Array[Kind] = [Kind.PLAY, Kind.BREAK, Kind.JUMP]

## 見た目の長さ・太さの倍率(TableGeometry のキュー全長、CueRenderer の太さに掛ける)。
const LENGTH_SCALE: Dictionary = {Kind.PLAY: 1.0, Kind.BREAK: 1.03, Kind.JUMP: 0.72}
const THICKNESS_SCALE: Dictionary = {Kind.PLAY: 0.92, Kind.BREAK: 1.2, Kind.JUMP: 1.08}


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


static func next(kind: Kind) -> Kind:
	return ORDER[(ORDER.find(kind) + 1) % ORDER.size()]
