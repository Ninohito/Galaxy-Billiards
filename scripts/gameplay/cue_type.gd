class_name CueType
extends RefCounted
## キューの種類と性能(データのみ)。どれを使うかは UI で選び、ShotData.cue_kind で Shot Controller に渡す。
##   PLAY : 通常のキュー。強さ→初速は ShotController.power_to_speed のとおり。
##   BREAK: ブレイク用。全体に初速が高く(BREAK_SPEED_SCALE 倍)、強さ BREAK_BOOST_START(180%)以上では
##          さらに上乗せされる(200% で BREAK_BOOST_AT_MAX 倍)。
##   JUMP : ジャンプ用(仮)。物理は2Dのままなのでジャンプはしない。今は初速が少し低いだけ。
## 数値はすべて暫定値。

enum Kind { PLAY, BREAK, JUMP }

const BREAK_SPEED_SCALE: float = 1.2
const BREAK_BOOST_START: float = 1.8
const BREAK_BOOST_AT_MAX: float = 1.25
const JUMP_SPEED_SCALE: float = 0.85

const ORDER: Array[Kind] = [Kind.PLAY, Kind.BREAK, Kind.JUMP]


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


static func next(kind: Kind) -> Kind:
	return ORDER[(ORDER.find(kind) + 1) % ORDER.size()]
