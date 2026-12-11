class_name CueSpec
extends Resource
## 1本のキューの性能と見た目(データのみ)。キューの種類(CueType.Kind)ごとに1つ持ち、CueType.spec(kind) で引く。
## キューを足す・カスタムするときは、このデータを作って CueType に登録するだけで、物理・UI・描画が読む値がそろう。
## Resource なので、将来カスタムしたキューを .tres やセーブデータに保存できる(今は保存しない)。
## 数値はすべて暫定値。長さ・速さの単位は使っていない(すべて倍率か角度)ので、WORLD_SCALE には依存しない。

## 表示名(英語。画面では tr で訳す)。
@export var display_name: String = "PLAY"

@export_group("Power")
## 初速の倍率(PLAY の初速 = ShotController.power_to_speed に掛ける)。
@export var speed_scale: float = 1.0
## 強さがこれ以上(1.0 = 100%)で初速をさらに上乗せする。上乗せしないなら ShotData.MAX_POWER 以上にする。
@export var boost_start: float = ShotData.MAX_POWER
## 強さ ShotData.MAX_POWER での上乗せの倍率(boost_start から直線で増える)。
@export var boost_at_max: float = 1.0
## 強さの上限の既定値(1.0 = 100%)。
@export var power_limit: float = 1.25
## 強さの上限をプレイヤーが POWER バーで動かせるか。
@export var power_limit_adjustable: bool = false

@export_group("Spin")
## 撞点の縦による回転(押し・引き)の倍率。
@export var spin_scale: float = 1.0
## 撞点の横による回転(横回転・マッセ)の倍率。
@export var side_spin_scale: float = 1.0
## スクワート: 撞点の横の限界で撞いたとき、手球が狙った向きからずれる角度(度)。細く軽いキューほど小さい。
@export var squirt_deg: float = 1.5

@export_group("Elevation")
## キューの角度(度)の上限。0 なら立てられない。
@export var max_elevation_deg: float = 80.0
## キューの角度(度)の初期値(ラックを組んだとき)。
@export var default_elevation_deg: float = 0.0
## 角度の図を右クリックしたときの角度(度)。今の角度が i 番目なら次へ、どれでもなければ最初へ。空なら何もしない。
@export var elevation_presets: PackedFloat32Array = PackedFloat32Array([0.0])
## ジャンプ: 立てたキューが手球を台へ押し付けた速さ(初速 × sinθ)のうち、台で跳ね返って上向きになる割合。
@export var jump_lift: float = 0.3

@export_group("Aim")
## 照準の補助: true なら、ゴーストボールと分離角を出さず、ほかの球を無視して手球が台の面に沿って進む線だけを引く
## (跳び越えた先を狙えるように)。ASSIST の設定より優先する。
@export var aim_table_line_only: bool = false

@export_group("Look")
## 見た目の全長の倍率(TableGeometry のキュー全長に掛ける)。
@export var length_scale: float = 1.0
## 見た目の太さの倍率(CueRenderer の太さに掛ける)。
@export var thickness_scale: float = 1.0
## 3Dのカメラの距離の倍率(引いて見たいキュー)。
@export var camera_distance_scale: float = 1.0
## 構えている間の3Dのワイヤーフレームの色。
@export var wire_color: Color = Color(0.3, 0.92, 1.0, 1.0)
## 部位ごとの色の差し替え(部位の名前 -> Color。CueRenderer.COLORS の名前)。書いていない部位は既定の色のまま。
@export var colors: Dictionary = {}


## 強さ power(0〜ShotData.MAX_POWER)のときの初速の倍率。
func speed_scale_at(power: float) -> float:
	if boost_start >= ShotData.MAX_POWER:
		return speed_scale
	var t: float = clampf((power - boost_start) / (ShotData.MAX_POWER - boost_start), 0.0, 1.0)
	return speed_scale * lerpf(1.0, boost_at_max, t)


## 立てられるか。
func can_elevate() -> bool:
	return max_elevation_deg > 0.0
