class_name NineBallRules
extends RefCounted
## Rule Manager: 9ボールのルール判定のみを担当する(物理演算・UI表示は行わない)。
## Phase C 時点: ファーストタッチ判定(NO BALL CONTACT / WRONG FIRST CONTACT)とスクラッチ判定(SCRATCH)。
## 対戦(MatchManager)用: ショットで落ちた的球の記録と、手番の結果(続けて打つ・交代・勝ち・9番を戻す)、3回続けてのファウル負け。

enum FoulReason {
	NO_BALL_CONTACT,
	WRONG_FIRST_CONTACT,
	SCRATCH,
}

var target_ball_id: int = -1
var first_contact_ball_id: int = -1
var scratched: bool = false
var last_fouls: Array[FoulReason] = []
## このショットで落ちた的球(1〜9)の番号。落ちた順。
var pocketed_ids: Array[int] = []

## 続けてファウルするとそのラックは負けになる回数(ユーザー指示: 基本ルール + 3ファウル負け)。
const FOULS_TO_LOSE: int = 3
## 9ボールの9番。
const NINE_BALL_ID: int = 9

var _shot_in_progress: bool = false


## 盤上に残っている最小番号の的球(1〜9)を返す。無ければ null。
## 表示側(TargetIndicator / BallHover)も「正式ターゲット」をここから読み取る(読み取り専用)。
static func get_lowest_target(balls: Array[BallState]) -> BallState:
	var best: BallState = null
	for state in balls:
		if state.ball_id < 1 or state.is_pocketed:
			continue
		if best == null or state.ball_id < best.ball_id:
			best = state
	return best


## 盤上に残っている最小番号の的球(1〜9)の番号を返す。無ければ -1。
static func get_lowest_target_id(balls: Array[BallState]) -> int:
	var best: BallState = get_lowest_target(balls)
	return best.ball_id if best != null else -1


## ファウル理由の配列をUI表示用の文字列に変換する。合法ショットなら空文字。
static func format_foul_message(fouls: Array[FoulReason]) -> String:
	if fouls.is_empty():
		return ""
	var parts: PackedStringArray = []
	for reason in fouls:
		match reason:
			FoulReason.NO_BALL_CONTACT:
				parts.append("NO BALL CONTACT")
			FoulReason.WRONG_FIRST_CONTACT:
				parts.append("WRONG FIRST CONTACT")
			FoulReason.SCRATCH:
				parts.append("SCRATCH")
	return "FOUL : " + " / ".join(parts)


## ショット開始時にその時点の正式ターゲットを確定し、接触・スクラッチ記録を初期化する。
func begin_shot(balls: Array[BallState]) -> void:
	target_ball_id = get_lowest_target_id(balls)
	first_contact_ball_id = -1
	scratched = false
	last_fouls.clear()
	pocketed_ids.clear()
	_shot_in_progress = true


## 物理世界から球同士の接触通知を受ける。最初の的球接触のみ記録し上書きしない。
func on_balls_collided(ball_a_id: int, ball_b_id: int) -> void:
	if not _shot_in_progress or first_contact_ball_id != -1:
		return
	if ball_a_id == 0 and ball_b_id >= 1:
		first_contact_ball_id = ball_b_id
	elif ball_b_id == 0 and ball_a_id >= 1:
		first_contact_ball_id = ball_a_id


## 物理世界からポケットイン通知を受ける。手球(0)ならスクラッチとして記録する。
func on_ball_pocketed(ball_id: int) -> void:
	if not _shot_in_progress:
		return
	if ball_id == 0:
		scratched = true
	elif not pocketed_ids.has(ball_id):
		pocketed_ids.append(ball_id)


## 全ボール停止時にショット結果を確定し、発生したファウル一覧を返す。
func finish_shot() -> Array[FoulReason]:
	if not _shot_in_progress:
		return last_fouls
	_shot_in_progress = false
	last_fouls.clear()

	if target_ball_id != -1:
		if first_contact_ball_id == -1:
			last_fouls.append(FoulReason.NO_BALL_CONTACT)
		elif first_contact_ball_id != target_ball_id:
			last_fouls.append(FoulReason.WRONG_FIRST_CONTACT)

	if scratched:
		last_fouls.append(FoulReason.SCRATCH)

	return last_fouls


## ルール状態を初期化する(リセット時)。
func reset() -> void:
	target_ball_id = -1
	first_contact_ball_id = -1
	scratched = false
	last_fouls.clear()
	pocketed_ids.clear()
	_shot_in_progress = false


## 対戦の手番の結果。fouls: そのショットのファウル、pocketed: そのショットで落ちた的球。
## 返り値 {"win": 9番を正しく落とした(ブレイク・コンビネーションも含む),
##   "continue": 同じ人が続けて打つ(ファウルなしで的球を1つ以上落とした。勝ったときも true),
##   "respot_nine": ファウルで9番が落ちたので台に戻す}。
## ファウルで落ちた9番以外の的球は戻さない(落ちたまま)。
static func turn_result(fouls: Array[FoulReason], pocketed: Array[int]) -> Dictionary:
	var legal: bool = fouls.is_empty()
	var nine_down: bool = pocketed.has(NINE_BALL_ID)
	return {
		"win": legal and nine_down,
		"continue": legal and not pocketed.is_empty(),
		"respot_nine": not legal and nine_down,
	}


## 続けてのファウルの回数 streak で、そのラックが負けになるか。
static func loses_by_fouls(streak: int) -> bool:
	return streak >= FOULS_TO_LOSE
