class_name MapBallHighlight
extends Node2D
## 3Dのマップ表示(補色・半透明)の上に、カーソルを合わせた球とその NEXT の球だけを通常の色で重ねて描く。
## どの球かは SelectionTag(BallHover が設定する)の target / next_target を読むだけ。
## 表示のみ。物理状態は読み取るだけで変更しない。表示/非表示は ViewModeController が切り替える。

const BALL_SCENE: PackedScene = preload("res://scenes/ball.tscn")

## ball_id -> 重ねて描いている BallRenderer
var _shown: Dictionary = {}

@onready var _tag: BallSelectionTag = $"../Table/SelectionTag"
@onready var _balls_layer: Node2D = $"../Table/Balls"


func _process(_delta: float) -> void:
	var wanted: Array[BallState] = []
	if visible:
		if _tag.target != null:
			wanted.append(_tag.target)
		if _tag.next_target != null and _tag.next_target != _tag.target:
			wanted.append(_tag.next_target)
	var wanted_ids: Array[int] = []
	for state in wanted:
		wanted_ids.append(state.ball_id)
	for id in _shown.keys():
		if not wanted_ids.has(id):
			(_shown[id] as Node).queue_free()
			_shown.erase(id)
	for state in wanted:
		if not _shown.has(state.ball_id):
			var ball: BallRenderer = BALL_SCENE.instantiate() as BallRenderer
			ball.bind_state(state)
			add_child(ball)
			_shown[state.ball_id] = ball
	# 2Dの台と同じ画面位置(Table は MapViewport の中でも同じ位置・等倍)
	global_position = _balls_layer.get_global_transform().origin
