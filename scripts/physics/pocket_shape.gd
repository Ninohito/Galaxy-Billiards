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


func _init(
		p_mouth_center: Vector2 = Vector2.ZERO,
		p_outward: Vector2 = Vector2.DOWN,
		p_hole_polygon: PackedVector2Array = PackedVector2Array()) -> void:
	mouth_center = p_mouth_center
	outward = p_outward
	hole_polygon = p_hole_polygon


## ボール中心が口の線を十分に越えて、穴に落ちたと見なせるか。
## 口の外側にいる限り、ツノ(ナックル・ジョー)が通せんぼするので、口を通らずにここへ来ることはない。
func is_dropped(position: Vector2) -> bool:
	return (position - mouth_center).dot(outward) >= TableGeometry.POCKET_DROP_DEPTH
