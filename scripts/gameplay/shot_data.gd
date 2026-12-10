class_name ShotData
extends RefCounted
## ショット1回分の設定(AIM・SPIN・POWER)。UIが作り、Shot Controllerへ渡す。

## 打つ方向(単位ベクトル)。
var aim_direction: Vector2 = Vector2.RIGHT
## 撞点。-1.0〜1.0。x: 左(-)〜右(+)、y: 下(-、引き球)〜上(+、押し球)。
var spin_x: float = 0.0
var spin_y: float = 0.0
## キューの角度(度。0 = 水平、上げるほど立てる)。上限はキューごと(CueType.max_elevation)。
var cue_elevation: float = 0.0
## ショット強度の上限(2.0 = 200%)。1.0(100%)を超える分は、ブレイク向けの強打。
const MAX_POWER: float = 2.0
## 撞点 1.0 が、手球の中心から何ずれた位置か(半径に対する比)= 撞点の限界。3D表示と撞点の操作が共有する。
## 実際の球では半径の0.5倍(約14mm)を超えるとミスキューになる(Dr. Dave。実測の最大は約0.55倍)ので、0.5 にした
## (ユーザー指示。以前は 0.6)。キューの回転の倍率(CueSpec.spin_scale / side_spin_scale)はこの上に掛かる。
const MAX_TIP_OFFSET_RATIO: float = 0.5

## ショット強度。0.0〜MAX_POWER(1.0 = 100%)。
var power: float = 0.0
## 使うキュー(CueType)。初速の出方が変わる。
var cue_kind: CueType.Kind = CueType.Kind.PLAY
