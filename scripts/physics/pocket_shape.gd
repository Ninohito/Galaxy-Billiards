class_name PocketShape
extends RefCounted
## ポケット1つ分の形(データ+判定)。口の線(ナックルの頂点どうしを結ぶ線)と、穴の輪郭を持つ。
## 座標はプレイフィールドのローカル座標。

## 口の中央(ナックルの頂点どうしの中点)。
var mouth_center: Vector2
## 口から台の外側(ポケットの奥)へ向かう単位ベクトル。
var outward: Vector2
## 穴の輪郭(描画用)。口の線から奥へ、ジョーの面に挟まれた領域。
var hole_polygon: PackedVector2Array
## 口の半分の幅(ナックルの頂点から口の中央まで)。
var mouth_half_width: float = 0.0


func _init(
		p_mouth_center: Vector2 = Vector2.ZERO,
		p_outward: Vector2 = Vector2.DOWN,
		p_hole_polygon: PackedVector2Array = PackedVector2Array()) -> void:
	mouth_center = p_mouth_center
	outward = p_outward
	hole_polygon = p_hole_polygon
	if hole_polygon.size() >= 2:
		mouth_half_width = hole_polygon[0].distance_to(hole_polygon[hole_polygon.size() - 1]) * 0.5


## ボール中心が口の線を十分に越えて、穴に落ちたと見なせるか。
## 口の外側にいる限り、ツノ(ナックル・ジョー)が通せんぼするので、口を通らずにここへ来ることはない。
func is_dropped(position: Vector2) -> bool:
	return depth(position) >= TableGeometry.POCKET_DROP_DEPTH


## ボール中心が口の線から奥へどれだけ入っているか(px。手前ならマイナス)。
func depth(position: Vector2) -> float:
	return (position - mouth_center).dot(outward)


## ボール中心が口の線を越えて、穴の上(口の幅の内側)にあるか。
func is_over_lip(position: Vector2) -> bool:
	var rel: Vector2 = position - mouth_center
	return rel.dot(outward) > 0.0 and absf(rel.dot(outward.orthogonal())) <= mouth_half_width


## 落ちるか: 十分に奥まで入った(速さによらず)、または穴の上にあって遅い(縁から重さで落ちる)。
func should_drop(position: Vector2, speed: float) -> bool:
	return is_dropped(position) or (speed <= TableGeometry.POCKET_LIP_FALL_SPEED and is_over_lip(position))
