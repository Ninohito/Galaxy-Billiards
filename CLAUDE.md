# GalaxyBilliards 開発ルール(Claude Code向け)

銀河撞球(仮)。真上視点の2Dドット絵9ボール。Godot 4 + GDScript、最終的にWebブラウザ向け。
詳細仕様は `documents/design/prototype_specification.md`(設計書 v0.1)を参照。

## 進め方
1. Godot 4とGDScriptを使用する。Godotのバージョンに合ったAPIを使う。
2. Godot 4で直接開けるプロジェクトを維持する。シーンとスクリプトは実際に作成し、プロジェクトに組み込む。
3. すべてのスクリプトで型を可能な限り明示する。
4. 一度に大量の機能を実装せず、マイルストーンごとに動作確認する。ユーザーが確認するまで次のマイルストーンへ進まない。
5. エラーが出たら原因を調査し、修正してから次へ進む。
6. 変更前に既存のファイルやコードを確認する。
7. 実装していない機能を、実装済みとして説明しない。動作未確認のものは未確認と明記する。
8. 仕様に不明点がある場合や重要な仕様変更は、勝手に決めずユーザーに確認する。
9. 変更内容と実行方法を簡潔に報告する。

## 責任分担(混同しない)
- Physics World: 移動・衝突・クッション・摩擦・ポケット進入判定(`scripts/physics/`)
- Rule Manager: ルール判定のみ。物理計算はしない(`scripts/gameplay/nine_ball_rules.gd`)
- Game Manager: 進行管理・ボール配置・ショット可否・リセット(`scripts/gameplay/game_manager.gd`)
- Shot Controller: ShotDataを受け取り手球に初速・回転を与える
- UI Controller: 入力UIのみ。UIから物理演算を直接操作しない(`scripts/ui/`)
- Renderer: 物理データを参照して表示するだけ。物理状態を変更しない(`scripts/rendering/`)
- 物理上のポケット判定とルール上の合法性判定は必ず分離する。

## 設計上の決定事項
- 物理演算は固定時間刻み(目安120Hz)で、描画FPSに依存させない。
- 論理解像度は暫定で640x360(viewportストレッチ、整数倍表示)。UIの文字は日本語フォントが無いため英語表記。
- テーブル寸法・ボール/ポケットサイズ等の暫定値は `scripts/physics/table_geometry.gd` に集約。未決定事項なので変更時はユーザーに確認する。

## 物理(Milestone 2 時点)
- 固定刻み120Hz。速いボールは内部でサブステップ分割(1サブステップの移動量 ≤ 半径の0.1倍)し、すり抜けを防ぎつつ衝突位置の精度を保つ(照準線の予測との一致のため)。
- 物理パラメータ(暫定): 摩擦 `friction_model.gd`、ボール反発 `ball_collision.gd`、クッション・ツノの反発 `cushion_collision.gd`、ポケット口とツノの形・落ちる深さ `table_geometry.gd`。
- ポケット進入は `BilliardPhysicsWorld.ball_pocketed` シグナルで通知するだけ。合法性判定はRule Managerの仕事。
- 球どうしの接触は、接触し始めた時刻の早い順に解く。`SIMULTANEOUS_WINDOW`(0.25ms、実際の衝突が続く時間の目安)内に始まった接触はまとめて同時に解く(`BallCollision.resolve_group`: 各組が「離れる速さ = 反発係数 × 近づく速さ」になる力積を反復で求める。順番によらず、エネルギーも増えない)。1組ずつ順に解くと、ブレイクで1番が2番・3番に同時に当たるときなどに左右非対称になっていた。

## 表示(Milestone 2 追加分)
- ボールは球面を1ピクセルずつサンプリングして描画し、`BallState.orientation` に従って数字・ストライプ・目印が回転する。向きは回転(`BallState.spin`)の分だけ回る(`ball_rotation.gd`)。滑っている間は移動と回転がずれて見える。
- ポケットはツノ(ジョー)つき。形は `rail_geometry.gd` が `table_geometry.gd` の数値から組み立て、物理と描画が共有する(見た目と当たり判定が一致)。
- UIモジュールの配色は緑背景+黄色文字(SF的な雰囲気)。数字タグ(`ball_selection_tag.gd`)とUIブロックで共通。
- 的球の番号タグはホバー表示(`ball_hover.gd`)。旧 `ball_selector.gd`(クリック選択)は廃止済み。
- 「正式ターゲット(最小番号の的球)」の算出は `NineBallRules.get_lowest_target()` に一本化。表示側はこれを読むだけ。

## Milestone 3a 時点の操作と構成
- UIは `ui_controller.gd`(AIM/SPIN/POWER/SHOOTの入力と表示)。SHOOTで `ShotData` を作り、`shot_controller.gd` に渡す。UIは物理を直接操作しない。
- 打てる状態は `GameManager.can_shoot()`(ボール停止中かつ手球が盤上)。全ボール停止で自動的に打てる状態へ戻る。
- AIMは台の上でカーソルに追従し、クリックで固定/解除、固定中はホイールで0.5度ずつ微調整。照準線と最初の衝突点は `shot_prediction.gd`(幾何計算のみ)で求め、`aiming_guide.gd` が表示する。
- 的球の数字は、カーソルが重なっている間だけ球の少し上に表示する(`ball_hover.gd` + `ball_selection_tag.gd`)。
- SPINは円の入力。物理に反映するのは縦(Y)だけ(Milestone 3b-2)。横(X)はキューの見た目にだけ使い、横回転・スロー・スクワートは入れない。
- 簡易リセットは R キー(正式なリセットはMilestone 5)。

## 仕様変更(ユーザー指示)
- ショット強度は 0〜200%(`ShotData.MAX_POWER` = 2.0。キューごとの上限あり、下記「キューの切り替え」)。設計書 4-4 の「0.0〜1.0」から拡張。100% = 初速400px/s、200% = 800px/s(`shot_controller.gd`)。
- 強さの指定は、上下するタイミングゲージ(`power_gauge.gd`)を止める方式。SHOOT(またはEnter)で動き出し、クリック(またはEnter)で止めて即発射。値が高いほどゲージが速く動く。
- ゴーストボールと分離角の表示はON/OFF切替(AIMブロックの ASSIST ボタン)。OFFでも手球が描く照準線(最初の接触点まで)は常に表示する。

## ポケットのツノ(ジョー)
- クッション面・ナックル(先端の丸み)・ジョー面を、カプセル(`rail_capsule.gd`)18個で表す。ボールは接触面の法線方向に反射する(反発係数0.8)ので、当たる位置と角度で反射が変わる。
- 実際の卓に倣い、クッション面とジョー面の内角はコーナー142°・サイド103°。口の広さは約1.9球分(コーナー)・約2.3球分(サイド)。
- 落ちる判定は、ボール中心が口の線(ナックル頂点どうしを結ぶ線)を `POCKET_DROP_DEPTH`(5px)越えたとき(`pocket_shape.gd`)。以前の「ポケット中心からの距離」判定は廃止。
- 壁から半径以上離れたボールはカプセル判定を飛ばす(負荷対策)。
- 照準線の予測(`shot_prediction.gd`)は、壁は直線として扱う簡易版で、ツノは考慮しない。
- パワーゲージ(`power_gauge.gd`): 0→200%が約0.7秒(速さは0%で毎秒140%、200%で490%)。おおよそのパワーしか狙えない難しさにしている。

## Milestone 3b-2: 縦回転の物理(ユーザー指示: 縦回転のみ)
- 回転は `BallState.spin`(Vector2、px/s)=「回転による接点の速さ」。`spin == velocity` で自然な転がり、0 で無回転、逆向きで引き。横回転(ひねり)は持たない。
- 撞点: `ShotController.spin_for()` で spin = 初速 × 5/2 × (sign(y)·|y|^`SPIN_CURVE_EXPONENT` × `MAX_TIP_OFFSET_RATIO`) × キューの回転倍率。中央付近は効きにくい曲線(指数2.0: ±0.1 → 0.01の効き)。撞点Y ≒ +0.82 で自然な転がり。3Dのキュー先端の位置は撞点どおり(比例)のまま。
- 摩擦(`friction_model.gd`): 滑り(velocity ≠ spin)の間は `SLIDING_DECELERATION`(400px/s²、暫定)、回転はその5/2倍で変わる。滑りが無くなると転がり(`ROLLING_DECELERATION` 90px/s²)。
  - このため無回転で撞いた球や、当てられた的球は、最初に滑って速さの約2/7を失ってから転がる(以前より転がる距離が短い)。
- 球どうしの衝突では回転は変わらない(球どうしの摩擦・スローは無視)。手球の押し・引きは、衝突後に滑り摩擦で効いてくる。
- クッション・ツノ: 回転のうちクッションに向かう成分を `CUSHION_SPIN_RETAIN`(0.5、暫定)倍に減らし、沿う成分は残す。簡易モデル。
- `is_any_moving()` は回転が残っている球も「動いている」とみなす。

## キューの切り替え(ユーザー指示)
- 種類は `CueType.Kind`(`scripts/gameplay/cue_type.gd`): PLAY / BREAK / JUMP。`ShotData.cue_kind` で Shot Controller に渡し、初速は `ShotController.shot_speed(power, kind)` = PLAY の初速 × `CueType.speed_scale()`。
- 強さの上限: PLAY 100%(既定。POWERバーをドラッグして5%刻み・5〜200%で変えられる。ゲージ・ストローク中は不可)/ JUMP 150% / BREAK 200%(固定。`CueType.DEFAULT_POWER_LIMIT`)。上限の値は `UIController._power_limits` が持つ(保存はしない)。
  - ゲージ中は POWER モジュールの右下に ESC: CANCEL ボタンが出る。そこをクリックすると中止(それ以外の場所のクリックは発射。判定は `_input` でボタンの矩形を見る)。
  - ゲージは上限によらず常に 0〜200% を同じ動きで往復する。撃つ強さは上限で頭打ち(ゲージを止めたときに UI で `minf`)。バーは上限までを暗いオレンジ(PLAYはつまみに合わせて変わる)、上限より上を暗い斜線、ゲージが上限を超えた分を暗い色で示す。
  - POWERバーの目盛りは非線形(`PowerControl.SCALE_EXPONENT` 0.515: 位置 = (値/200%)^0.515)。値が高いほど間隔が狭く、100% はバーの7割の位置。
- BREAK: 全体に1.3倍、強さ180%以上でさらに上乗せ(200%で1.25倍 → 初速1300px/s)。JUMP は仮(初速0.85倍、撞点による回転1.15倍。物理は2Dなのでジャンプはしない)。数値は暫定。
- 切り替え: POWER モジュールの CUE ボタン(押すたびに順送り)/ 1・2・3 キー。ゲージ・ストローク中は不可。
- 自動の切り替え: ラックを組んだとき(起動時・R キー)は BREAK を選んだ状態にし、ブレイクの球が止まったら(最初の `shot_evaluated`)PLAY に戻す(`ui_controller.gd` の `_prepare_break` / `_return_to_play_cue`)。
- 見た目: 色は `CueRenderer.KIND_COLORS`(PLAY = 元のデザイン(黒に青緑)、BREAK = 黒にところどころ金の装飾、JUMP = 銀を基調に黒と青。3Dも同じ色。ワイヤーフレームは PLAY 水色 / BREAK 金 / JUMP 銀青)。大きさは `CueType.LENGTH_SCALE` / `THICKNESS_SCALE`(PLAY 細身、BREAK 太く少し長い、JUMP 短い)。3Dは種類を変えるたびにキューの形を作り直す。支点(ブリッジ)の位置も種類ごとの長さで計算する。
- 持ち替えのアニメーション: キューを少し引いて戻し(`CUE_SWAP_DURATION` / `CUE_SWAP_PULL`)、半分の時点で見た目が替わる。
- 最高速が上がったので `MAX_SUBSTEPS` を24に(BREAK 200% の1300px/sでも足りる)(1サブステップの移動 ≤ 半径×0.1 を保つ)。

## ヘッドレス検証(tests/)
- `tests/physics_soak.gd`: ランダム300ショットで、すり抜け・NaN・停止しない・静止時の重なりを検出する。
- `tests/game_flow.gd`: main.tscn を使い、正しいブレイク / 空振り / スクラッチ復帰 / 違う球へのファーストタッチを確認する。
- `tests/spin_shots.gd`: 手球と的球を一直線に置き、撞点の縦だけを変えて当てる。押しほど前・引きほど手前に止まること(単調)、近距離のフル引きが戻ることを確認する。
- `tests/break_shots.gd`: まっすぐ・サイドブレイク(手球の位置5通り)× キュー・強さ・撞点で、照準を少しずつずらして打ち、入った球・スクラッチ・ファーストタッチ・停止時間と、物理の異常を確認する。照準 ±0.2°・±0.4° のブレイクが左右反転の結果になること(同時衝突の処理)も確認する。
- `tests/refrain_retry.gd`: REFRAIN モード(履歴、2つ前のショットに入る、同じショットが同じ結果になること、RETRY・REPLAY・ショット中の RETRY、軌跡のトグル、モード中の R 無効、EXIT で本番に戻ること、R で履歴が消えること)を確認する。
- 実行: `<Godot実行ファイル> --headless --path . -s res://tests/physics_soak.gd`(game_flow も同様)。物理・ルールを変えたら全部流す。

## Milestone 3b-1: 3D視点(ユーザー指示)
- 物理は2Dのまま(ジャンプなし)。3Dは表示だけで、ボールは常にクロス面上(高さ=半径)として描く。
- 主画面を TAB(または右上の VIEW ボタン)で 2D⇔3D 入れ替え(`scripts/ui/view_mode_controller.gd`)。起動時は3D表示(ユーザー指示)。
- 3D表示中のマップ表示: 2Dの台(Table ノード)を透明背景の `MapViewport` へ移して描き、`MapOverlay` が補色・半透明で画面全体に重ねる(`shaders/map_overlay.gdshader`、風来のシレン風)。AIMモジュールの MAP ボタンでオン/オフ。2Dに戻すと Table を元の位置へ戻す。CanvasGroup は Compatibility レンダラーで台の描画が消えたため不採用。
  - マップ上のボールも基本は補色・半透明。カーソルを合わせた球とその NEXT の球だけ、`MapBallHighlight`(`scripts/rendering/map_ball_highlight.gd`、Main の MapOverlay の直後)が通常の色で上に重ねる。どの球かは SelectionTag の target / next_target を読むだけ。
  - ホバー判定(`ball_hover.gd`)は、3Dではまず3D画面の球(`TableView3D.pick_ball`、レイと球の交差)を調べ、無ければマップ表示中のときだけマップ上の球を調べる。キュー操作モード(カーソル固定)中は出さない。
  - 3D画面のタグ: `BallTagOverlay3D`(`scripts/rendering/view3d/ball_tag_overlay_3d.gd`、Main の MapBallHighlight の次)が SelectionTag の target / next_target を読み、`TableView3D.project_ball` で画面へ投影して同じ見た目(番号タグ・NEXT)を不透明度80%で描く。タグの枠は重ね塗りしない(`BallSelectionTag._framed_rect`)。
- 3D描画は `scripts/rendering/view3d/`: `table_view_3d.gd`(台・ボール・キュー・照準線。SubViewport `View3D` 内、背景透過で2Dの星空が見える)、`camera_rig_3d.gd`、`view_3d_mapping.gd`(2D⇔3D座標。3D: X=2Dのx, Y=上, Z=2Dのy, 1単位=1px)、`ball_texture_3d.gd` + `shaders/ball_3d.gdshader`(模様は `BallRenderer.surface_color` を共有し、`orientation` で転がる)。
- 台の形は `RailGeometry` を2Dと共有(クッション・ツノは同じカプセルを壁として立てる)。配色は2Dと同じ値。
- 3Dのキュー: 構えている間はワイヤーフレーム(水色、キュー越しに厚みが見える)、SHOOT を押した後(ゲージ・ストローク中)は通常の表示。撞点の位置を突くように描く(撞点1.0 = 半径×`ShotData.MAX_TIP_OFFSET_RATIO`(0.6))。カメラに近い部分はディザで透かす。
- 3Dの操作(`ui_controller.gd` 先頭のコメントと定数):
  - 視点モード(既定): 中ボタンドラッグ / トラックパッド2本指で手球中心に視点を回す(左右=回り込み、上下=高さ 3〜85°)、ホイール・↑↓で高さ、Cでキューの真後ろへ。ショット後にボールが止まると真後ろへ戻る(高さは保つ)。
  - 台の上(レール・球を含む。`TableView3D.is_on_table`)をクリックでキュー操作モード(台の外のクリックでは入らない)(マウス固定・感度は以前の半分。AIMモジュールがオレンジになり「CUE」表示)。移動: 左右=手球中心にキューを回す、上下=先端の上下(撞点Y。感度は `CUE_TIP_Y_SENSITIVITY` 0.0016/px でドラッグの0.4倍)。左ドラッグ=キューの平行移動=撞点を上下左右に。中ボタンドラッグ / 2本指=キュー中央をブリッジ(支点)とした回転(手元を右へ→先端は左へ、手元を上へ→先端は下へ。撞点の限界で止まる)。ホイール=0.5度微調整、クリック / Esc=視点モードへ。
  - Shift を押している間は俯瞰(台の前=2D画面の下側から台全体)。俯瞰中の中ボタンドラッグ / 2本指 / ホイールは台の周りを回る(キュー操作モード中でも)。
  - 細かい操作は Alt(Option)で1/4(Shift は俯瞰に使うため変更)。
  - クリックとドラッグは、押している間の移動量 `CLICK_SLOP`(4px)で区別する(離したときに判定)。
  - トラックパッド2本指(パンジェスチャー)・ホイールの回転の向きと量は実機未確認。逆なら符号・感度定数を調整する。
  - キュー操作モード中の視点: 右ドラッグ / 矢印キー(キューは動かさない)。SETTINGS の「CUE CAMERA ASSIST」(`GameSettings.cue_camera_assist`、既定ON)がONなら、キュー操作モードに入ると視点がキューの真後ろへ戻り(高さは4〜30°に収める)、視点は感度0.1倍(`CameraRig3D.CUE_LOOK_SENSITIVITY`)で左右±25°・上下±10°だけ動き、操作をやめて0.4秒後からゆっくり(毎秒1.5の割合で)まっすぐの目線へ戻る(`camera_rig_3d.gd` の `set_cue_mode` / `look`)。OFFなら視点モードと同じ感度で自由に回る。
- 手球の手前の球を透かす: 3Dで、手球よりカメラ側にある球のうち、手球を隠している部分だけ不透明度を最低0.3まで下げる(`shaders/ball_3d.gdshader` の `focus_*`、`depth_prepass_alpha`。毎フレーム `TableView3D._update_ball_fade` が手球の位置を渡す)。手球自身・手球が無いときは透かさない。
- SPINモジュールの矢印ボタンで撞点の X・Y を 0.1 ずつ増減(2D・3Dとも)。
- ショット後の自動俯瞰: 手球を撞いた瞬間(`GameManager.shot_started`)から、ボールが止まって打てる状態に戻るまで、打つ直前のカメラに近い側の長レール沿い(2D画面の下側か上側)から台全体を映す(ユーザー指示。以前は打つ直前の向きのまま引いていた)。SETTINGS でオン/オフ(既定オン)。Shift の俯瞰(台の前から)が優先。

## 切り替えのアニメーション
- 切り替え系のボタン(ASSIST・MAP・VIEW・CUE・設定の ON/OFF)は、押すと一瞬大きく光って弾むように戻る(`scripts/ui/toggle_fx.gd`)。
- 2D⇔3D の切り替えでは、新しく出た画面(3D画面 / 2Dの台)をフェードインする。マップ表示の ON/OFF もフェード(`map_overlay.gdshader` の `fade`)。
- 3Dでショット中(ストローク開始〜全ボール停止)にマップ表示を隠すかは SETTINGS の「HIDE MAP DURING SHOT」(`GameSettings.hide_map_during_shot`、既定はON = 隠す。ユーザー指示)。ONならフェードアウトして隠す(`ViewModeController.set_map_suppressed`)。

## 設定画面・REFRAIN画面
- 画面上部: 左上の歯車ボタン = SETTINGS、右上の REFRAIN ボタン = REFRAIN(下の「REFRAIN」の節)。
- 共通部分は `scripts/ui/modal_panel.gd`(開いている間は `get_tree().paused`、パネルだけ `PROCESS_MODE_ALWAYS`。CLOSE / Esc / 外側クリックで閉じる)。シーンは `scenes/ui/settings_panel.tscn` と `refrain_panel.tscn`。
- 設定値は `scripts/settings/game_settings.gd`(static 変数、`user://settings.cfg` に保存)。表示・操作の好みだけを置き、物理・ルールの値は置かない。設定項目を増やすときはここと `settings_panel.gd/.tscn` に追加する。
- ドット絵アイコン(歯車・矢印)は `scripts/ui/pixel_icons.gd`。

## 手球を動かす(ボールインハンド)(ユーザー指示)
- 動かせるとき: ラックを組んだとき(ブレイク。ヘッドストリング = ヘッドスポットの x より手前だけ)、ファウルの後(台のどこでも)、SETTINGS の MOVE CUE BALL(ブレイク前ならヘッドストリングより手前、それ以外はどこでも)。次のショットを打つまで続く。
- 状態と置ける位置の判定・置く処理は GameManager(`ball_in_hand` / `ball_in_hand_behind_head_string` / `cue_ball_held`、`start_ball_in_hand` / `start_manual_ball_in_hand` / `move_cue_ball` / `clamp_cue_position` / `is_valid_cue_position`)。ファウルかどうかは Rule Manager の結果(`finish_shot` の fouls が空でない)を見るだけ。
- 操作(UI): 手球をクリックで持ち上げ、カーソルに付いてくる(置ける範囲に収め、他の球と重なる位置では止まる)。もう一度クリック / Esc で置く。2D・3Dとも(3Dは高さ = 半径の水平面とカーソルの交点)。持っている間は打てない(`can_shoot` が false)。3Dでは持っている間、カメラは少し引いて上から見る(距離1.6倍・見下ろす角度45°以上、`CameraRig3D.set_placing`)。中心は持ち上げた位置から手球へ3割だけ寄る(`TableView3D.PLACING_FOLLOW`)。
- 表示: 手球の周りに黄緑のリング+外へ広がる波紋(持っている間は波紋なしで明るく)。置ける範囲は強調しない(ユーザー指示。台の見た目はそのまま)。2D = `cue_ball_in_hand_indicator.gd`(Table の Balls の下)、3D = `TableView3D._update_in_hand_marks`(UI が `set_ball_in_hand` で状態を渡す)。
- SETTINGS の MOVE CUE BALL ボタン: 押すと画面を閉じて手球を動かせる状態にする(ボールが止まっているときだけ押せる)。

## REFRAIN(ユーザー了承済みの方針: 同じショットに戻って、くり返して身につける)
- REFRAIN は特定のモード(練習場)。REFRAIN ボタン(本番では Backspace でも)でメニューを開き、本番の1〜3つ前のショットを選ぶとモードに入る。
  - モードに入ると、選んだショットを打つ前の盤面・照準・撞点・キューになる。何度でも打ち直し(RETRY)・元のショットの見返し(REPLAY)ができる。
  - モード中は REFRAIN ボタン・メニュー・ツールバーが青(`scripts/ui/refrain_style.gd`)。REFRAIN ボタンの下にツールバー(`scenes/ui/refrain_toolbar.tscn` + `refrain_toolbar.gd`): SHOT -n 表示、RETRY(Backspace)、REPLAY、TRAIL ON/OFF。SLOW・STEP(コマ送り)・MARKS(印)・LAYOUT(配置記録)は置き場所だけ(押せない。ユーザー指示で中身は後)。
  - メニューの EXIT REFRAIN で、モードに入る前の本番の盤面と UI の状態(照準・撞点・キュー・ブレイクかどうか・ファウル表示)に戻る。モード中のショットは本番の履歴・試合の数に入らない。モード中は R(ラックの組み直し)は効かない。
  - 本番のボールが動いている間はモードに入れない(モード中の切り替え・EXIT はいつでも)。
- 明滅: 本番の試合の2回目のショットが終わってから、REFRAIN メニューを一度開くまで、REFRAIN ボタンが弱く明滅する(`self_modulate`)。R で組み直すとまた2回目の後から。
- 構成: `scripts/gameplay/refrain_manager.gd`(Main の RefrainManager)。
  - 本番の直近3本を `history` に持つ(打つ直前の状態・ShotData・軌跡・ファウル)。打つ直前の状態は `GameManager.pre_shot(snapshot, data)` で受け取る(`capture_snapshot`: 球の位置・向き・ポケット済みか、手球を動かせる状態、ブレイク前か)。盤面を戻すのは `GameManager.restore_snapshot`(全ボールを止め、ルールの途中経過は捨てる)。
  - `enter(index, live_ui)` / `exit()` / `retry()` / `start_replay()`。本番の UI の状態は UI から預かって `exit()` で返す。照準などを戻すのは UI(`UIController._enter_refrain` / `_retry` / `_replay` / `_exit_refrain`)。
  - REPLAY は盤面を戻して同じ ShotData をストロークの演出から打ち直す(再計算)。物理は固定刻みで決定的なので、同じ実行中なら元と同じ結果になる(テストで確認)。R1 の案では位置の記録から再生する予定だったが、回転の見た目・スローやコマ送り(今後)との相性から再計算にした。
  - 軌跡は `BilliardPhysicsWorld.stepped`(動いている間、固定刻みごと)で、動いた球の位置を1px以上動くたびに記録する。モードに入ると選んだショットの元の軌跡を表示し、打ち直してから RETRY すると、そのとき打った軌跡が前回の軌跡になる(REPLAY は変えない)。表示は `shown_trails()`(モード中・TRAIL ON のときだけ)。
- 表示: 2D = `scripts/rendering/refrain_trail_renderer.gd`(Table の一番下。手球は白、的球はその色の線、止まった位置に点線の輪、落ちた球は×。マップ表示の中では描かない)、3D = `TableView3D._rebuild_trails`。
- メニュー: `scripts/ui/refrain_panel.gd` + `scenes/ui/refrain_panel.tscn`(1〜3つ前のショットのボタンと説明 "BREAK 200%  OK" など、モード中は EXIT REFRAIN)。
- 今後: R2 = 何を変えたかの表示・軌跡を複数回分 / R3 = SLOW・STEP・MARKS / R4 = LAYOUT(配置の記録)。
