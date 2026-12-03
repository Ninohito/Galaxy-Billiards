class_name View3DMapping
extends RefCounted
## 2D物理座標と3D表示座標の対応(表示用の変換のみ。物理は2Dのまま)。
##
## 3D座標: X = 2Dのx、Y = 台からの高さ(上向き)、Z = 2Dのy。1単位 = 1px。クロス面は Y = 0。
## ボールの向き: 2D側のボール座標系(X=右, Y=画面上, Z=手前=台の上方向)を
##   3D では X→X, Y→-Z, Z→Y に対応させる(右手系どうしの回転なので鏡像にならない)。


## プレイフィールド座標 p(高さ height)を3D座標にする。
static func to_3d(p: Vector2, height: float = 0.0) -> Vector3:
	return Vector3(p.x, height, p.y)


## 台の上の向き(2D)を、水平な3Dの向きにする。
static func dir_to_3d(d: Vector2) -> Vector3:
	return Vector3(d.x, 0.0, d.y)


## 2D側の座標系 → 3D座標系 の回転。
static func convert_basis() -> Basis:
	return Basis(Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, -1.0), Vector3(0.0, 1.0, 0.0))


## BallState.orientation(2D側の座標系)を、3Dメッシュの回転にする。
static func orientation_to_3d(orientation: Basis) -> Basis:
	var c: Basis = convert_basis()
	return c * orientation * c.inverse()


## 3Dメッシュのローカル方向を、2D側のボール座標系の方向にする(convert_basis の逆)。
static func dir_to_2d_local(d3: Vector3) -> Vector3:
	return Vector3(d3.x, -d3.z, d3.y)
