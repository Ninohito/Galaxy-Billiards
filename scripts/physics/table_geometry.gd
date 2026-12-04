class_name TableGeometry
extends RefCounted
## テーブル形状の定義(暫定値)。データのみで、処理は持たない。
## 座標は「プレイフィールド左上を原点」とするローカル座標。
## 寸法は未決定事項のため、すべて暫定。変更する場合はユーザーに確認する。
## ポケット口・ツノの形は、ここの値から RailGeometry が組み立てる。

## プレイフィールド(クロス面)のサイズ。縦横比 2:1。
const PLAYFIELD_SIZE: Vector2 = Vector2(416.0, 208.0)
## レールの幅。プレイフィールドの外周に付く(描画用)。
const RAIL_WIDTH: float = 16.0
## ボールの半径(直径12px、描画上は13px)。
const BALL_RADIUS: float = 6.0
## 実寸基準(インチ): ボール直径 2.25" (約5.715cm)、キュー全長 58" (約147.3cm、ボール直径の約25.8倍)。
const BALL_DIAMETER_INCHES: float = 2.25
const CUE_LENGTH_INCHES: float = 58.0

## ポケットのツノ(ジョー)。クッションの先端(ナックル)と、先端から奥へ向かう傾いた面。
## 実際の卓に倣い、クッション面とジョーの面がなす角(内角)は コーナー142°・サイド103°。
## ナックルの半径(先端の丸み)。クッションの厚みもこの2倍になる。
const JAW_RADIUS: float = 2.0
## ジョーの面の長さ(ポケットの奥へ向かう)。
const JAW_LENGTH: float = 14.0
## コーナー: 角からナックルの頂点までの、クッション面に沿った距離。口の広さは約1.9球分。
const CORNER_MOUTH_OFFSET: float = 12.75
## サイド: ポケット中心からナックルの頂点までの、クッション面に沿った距離(口の半幅)。口の広さは約2.3球分。
const SIDE_MOUTH_HALF: float = 10.8
## クッション面とジョーの面がなす内角(ラジアン)。142° と 103°。
const CORNER_JAW_INTERIOR_ANGLE: float = 2.4784
const SIDE_JAW_INTERIOR_ANGLE: float = 1.7977

## ボール中心が口の線(ナックルの頂点どうしを結ぶ線)を、この距離だけ越えると落ちる。
## 大きいほど、ジョーに当たって跳ね返される余地(ガタつき)が増える。暫定値。
const POCKET_DROP_DEPTH: float = 5.0
## 口の縁(リップ): ボール中心が口の線を越えていて、速さがこれ以下なら落ちる(重心が穴の上に出たら重さで落ちる)。
## 速いボールは POCKET_DROP_DEPTH まで入らないと落ちないので、ジョーで跳ね返される余地は残る。暫定値(px/s)。
const POCKET_LIP_FALL_SPEED: float = 80.0
## 穴の奥の丸みの膨らみ(描画用)。
const POCKET_BACK_BULGE: float = 3.0


static func get_playfield_origin() -> Vector2:
	return Vector2(RAIL_WIDTH, RAIL_WIDTH)


static func get_outer_size() -> Vector2:
	return PLAYFIELD_SIZE + Vector2(RAIL_WIDTH * 2.0, RAIL_WIDTH * 2.0)


## 物理ボール直径(BALL_RADIUS * 2)を基準にした、1インチあたりのゲーム内ピクセル数。
static func get_pixels_per_inch() -> float:
	return (BALL_RADIUS * 2.0) / BALL_DIAMETER_INCHES


## 実寸比率(58インチ / 2.25インチ ≒ 25.8倍)に基づくキュー全長(px)。
static func get_cue_length() -> float:
	return CUE_LENGTH_INCHES * get_pixels_per_inch()


## 手球を置くヘッドスポット(長辺の1/4)。
static func get_head_spot() -> Vector2:
	return Vector2(PLAYFIELD_SIZE.x * 0.25, PLAYFIELD_SIZE.y * 0.5)


## ラックの頂点を置くフットスポット(長辺の3/4)。
static func get_foot_spot() -> Vector2:
	return Vector2(PLAYFIELD_SIZE.x * 0.75, PLAYFIELD_SIZE.y * 0.5)
