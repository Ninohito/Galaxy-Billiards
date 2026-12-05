class_name TutorialHints
extends RefCounted
## チュートリアルの案内の文(REFRAIN 画面の ADVICE に出す)。TutorialAdvisor の理由をジャンルに分け、題と解説を返す。
## 簡易版(ユーザー指示: 後で設計し直す)。文は英語で書き、日本語は assets/i18n/ja.po の訳を表示する(1行23字まで)。
## 1行は約46文字まで(ADVICE の幅 372px、16px の文字の半角は 8px)。3行まで。

enum Genre { FOUL, POCKETING, SPEED, POSITION, BREAK }

const GENRE_NAMES: Array[String] = ["FOUL", "POCKETING", "SPEED", "POSITION", "BREAK"]

## 理由ごとの [ジャンル, 題, 解説]。
const HINTS: Dictionary = {
	TutorialAdvisor.Reason.SCRATCH: [Genre.FOUL, "SCRATCH",
		"THE CUE BALL FELL INTO A POCKET.\nUSE LESS POWER, OR HIT BELOW CENTER (SPIN)\nTO STOP OR DRAW THE CUE BALL."],
	TutorialAdvisor.Reason.WRONG_FIRST: [Genre.FOUL, "WRONG BALL FIRST",
		"THE CUE BALL HIT ANOTHER BALL FIRST.\nIN 9-BALL, ALWAYS HIT THE LOWEST NUMBER FIRST.\nTHE BLINKING RING MARKS THAT BALL."],
	TutorialAdvisor.Reason.NO_CONTACT: [Genre.FOUL, "NO BALL HIT",
		"THE CUE BALL TOUCHED NO OBJECT BALL.\nAIM AT THE LOWEST NUMBER BALL. IF THE WAY IS\nBLOCKED, BOUNCE OFF A CUSHION."],
	TutorialAdvisor.Reason.NO_POCKET: [Genre.POCKETING, "NO BALL IN",
		"NO BALL WENT INTO A POCKET.\nCHECK THE GHOST BALL AND THE OBJECT BALL'S\nLINE (ASSIST), THEN TRY THE SAME SHOT AGAIN."],
	TutorialAdvisor.Reason.TOO_STRONG: [Genre.SPEED, "TOO STRONG",
		"A BALL ROLLED OVER A TABLE LENGTH, AND\nNOTHING WENT IN. SOFTER SHOTS ARE EASIER TO\nAIM, AND THE CUE BALL STAYS UNDER CONTROL."],
	TutorialAdvisor.Reason.BLOCKED_PATH: [Genre.POSITION, "BLOCKED PATH",
		"ANOTHER BALL BLOCKS THE WAY TO THE NEXT BALL.\nRETRY AND THINK WHERE THE CUE BALL STOPS:\nCHANGE THE POWER OR THE SPIN."],
	TutorialAdvisor.Reason.RAIL_STRAIGHT: [Genre.POSITION, "STRAIGHT AT A RAIL BALL",
		"THE NEXT BALL IS ON A RAIL, AND THE CUE BALL\nFACES THAT RAIL FROM FAR AWAY. HARD TO POCKET.\nLEAVE THE CUE BALL CLOSER, ALONG THE RAIL."],
	TutorialAdvisor.Reason.THIN_CUT: [Genre.POSITION, "THIN CUT",
		"THE NEXT BALL NEEDS A VERY THIN CUT (70 DEG+)\nINTO EVERY POCKET. LEAVE THE CUE BALL WHERE\nTHE SHOT IS STRAIGHTER."],
	TutorialAdvisor.Reason.WEAK_BREAK: [Genre.BREAK, "WEAK BREAK",
		"THE RACK DID NOT SPREAD MUCH.\nUSE THE BREAK CUE WITH MORE POWER, AND HIT\nTHE 1 BALL FULL."],
}
## 表示の順(ジャンルの順): ファウル → 入れる → 強さ → 位置取り。
const ORDER: Array[Genre] = [Genre.FOUL, Genre.POCKETING, Genre.SPEED, Genre.POSITION, Genre.BREAK]


static func genre_of(reason: TutorialAdvisor.Reason) -> Genre:
	return HINTS[reason][0]


static func title_of(reason: TutorialAdvisor.Reason) -> String:
	return HINTS[reason][1]


static func text_of(reason: TutorialAdvisor.Reason) -> String:
	return HINTS[reason][2]


## REFRAIN 画面に出す理由(明滅させない理由 = ブレイクの案内は除く)を、ジャンルの順に並べて返す。
static func for_refrain(reasons: Array) -> Array[TutorialAdvisor.Reason]:
	var result: Array[TutorialAdvisor.Reason] = []
	for genre in ORDER:
		for reason in reasons:
			if genre_of(reason) == genre and not reason in TutorialAdvisor.NO_BLINK_REASONS:
				result.append(reason)
	return result
