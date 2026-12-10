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
- 論理解像度は 960x540(viewportストレッチ。ウィンドウ既定 1920x1080)。以前は 640x360。UIの文字は英語 / 日本語を切り替えられる(下の「言語」)。
- フォント(ユーザー指示): 本文・数値・ボタンは DotGothic16(16px)、英語の見出し(タイトル・モジュール名・画面の題・SHOOT)は Silkscreen Bold(16px)。どちらも OFL 1.1(`assets/fonts/` にライセンス文、README と SETTINGS の CREDITS に記載)。
  - テーマ `assets/ui/ui_theme.tres`(project.godot の gui/theme/custom)。既定のフォントと大きさ16、行間 -4。見出しは型の派生 `HeadingLabel` / `HeadingButton`(`theme_type_variation`)。シーンやスクリプトで font_size を個別に上書きしない。
  - ドット絵として描くため、インポートはアンチエイリアス・ヒンティング・サブピクセル配置をすべてオフ。DotGothic16 は 16px(の整数倍)以外では崩れるので、他の大きさを使わない。DotGothic16 は日本語を含むため約2MB(Web 版が少し重くなる)。
  - 日本語のときは見出しも DotGothic16 にする(Silkscreen は英字だけ。`Localization.apply` がテーマの HeadingLabel / HeadingButton のフォントを差し替える)。
- 世界の縮尺 `TableGeometry.WORLD_SCALE`(1.5、ユーザー指示 B: 解像度を上げ、台・ボール・物理を1.5倍にして、ドット絵を高い解像度でそのまま描く)。
  - 長さ(px)・速さ(px/s)・加速度(px/s²)の定数はすべて「縮尺1.0のときの値 × WORLD_SCALE」で書く(物理・ショットの初速・摩擦・ポケット・ラック・音のしきい値・カメラ距離・3Dの寸法・描画の隙間など)。時間と角度は掛けない。こうすると動きが相似になり、打ち心地(時間・強さ・回転の効き)は変わらない。
  - 描画の目盛り・隙間など整数ピクセルにしたいものは `TableGeometry.px(縮尺1.0のpx)`。1px の線の太さはそのまま(細かく描ける)。
  - 確認: `tests/scale_equivalence.gd`(盤面を台に対する割合で決めた200ショットを打ち、止まった位置を縮尺で割って `build/scale_equivalence_<縮尺>.txt` に出す)。1.0 と 1.5 で、落ちた球はすべて一致、7割のショットで止まった位置の差 0.01px 未満(縮尺1.0のpx換算)。残りの差はブレイクなどの浮動小数の丸めによるもので、縮尺を 1.000001 にしただけでも同じ程度ずれる。break_shots・spin_shots の結果も一致(縮尺で割った値)。
  - UIは 960x540 の座標で直接配置している(拡大しない。以前の 640x360 の配置を1.5倍にし、16px の文字に合わせて各モジュールを幅300pxに広げた)。UIのドット絵アイコン(`pixel_icons.gd`)は1ドット2px。UIは WORLD_SCALE とは別なので、縮尺を戻すときは UI の配置も戻す必要がある(main の 640x360 版のシーンを使う)。
  - 3D画面・マップの大きさと台の位置は、起動時に画面の大きさから合わせる(`ViewModeController._fit_to_screen`。3D画面の高さ = 画面の高さ × 266/360)。
  - 戻し方: 台・物理・3Dは `WORLD_SCALE` を 1.0 にし、project.godot の `viewport_width/height` を 640/360(ウィンドウ 1280/720)に戻すだけ(main.tscn の値は起動時に上書きされる。確認済み)。UI は新しいフォントに合わせて 960x540 で配置し直したので、UI まで含めて戻すときは main ブランチ(640x360・既定フォント)へ戻す。縮尺の変更は branch `resolution-960x540` に入っている。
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
- AIMは台の上でカーソルに追従し、クリックで固定/解除、固定中はホイールで0.5度ずつ微調整(2D表示でのこの操作は REFRAIN モード中だけ。下の「本番の2D表示」)。照準線と最初の衝突点は `shot_prediction.gd`(幾何計算のみ)で求め、`aiming_guide.gd` が表示する。
- 的球の数字は、カーソルが重なっている間だけ球の少し上に表示する(`ball_hover.gd` + `ball_selection_tag.gd`)。
- SPINは円の入力。縦(Y)は縦回転(Milestone 3b-2)、横(X)は横回転とスクワート(下の「横回転」)。スロー(球どうしの摩擦)は入れない。
- 簡易リセットは R キー(正式なリセットはMilestone 5)。

## 仕様変更(ユーザー指示)
- ショット強度は 0〜200%(`ShotData.MAX_POWER` = 2.0。キューごとの上限あり、下記「キューの切り替え」)。設計書 4-4 の「0.0〜1.0」から拡張。100% = 初速400px/s、200% = 800px/s(縮尺1.0での値。px の値はこの文書ではすべて縮尺1.0のとき。`shot_controller.gd`)。
- 強さの指定は、上下するタイミングゲージ(`power_gauge.gd`)を止める方式。SHOOT(またはEnter)で動き出し、クリック(またはEnter)で止めて即発射。値が高いほどゲージが速く動く。
- ゴーストボールと分離角の表示はON/OFF切替(AIMブロックの ASSIST ボタン)。OFFでも手球が描く照準線(最初の接触点まで)は常に表示する。JUMP キューは ASSIST によらずゴーストボールと分離角を出さない(下の「ジャンプ」)。

## ポケットのツノ(ジョー)
- クッション面・ナックル(先端の丸み)・ジョー面を、カプセル(`rail_capsule.gd`)18個で表す。ボールは接触面の法線方向に反射する(反発係数0.8)ので、当たる位置と角度で反射が変わる。
- 実際の卓に倣い、クッション面とジョー面の内角はコーナー142°・サイド103°。口の広さは約1.7球分(コーナー、`CORNER_MOUTH_OFFSET` 14.25)・約2.0球分(サイド、`SIDE_MOUTH_HALF` 12.2)。
  - もう少し入りやすく(ユーザー指示の案B。以前は約1.5球分・約1.8球分(12.75・10.8))。`tests/pocket_rate.gd`(ランダムな400本でゴーストボールを狙い、照準に誤差を足す)で、照準の誤差(標準偏差)0.5° の成功率が PLAY 100% で 27→35%、1° で 15→21%。ブレイクで入る的球(180本の平均)は BREAK 200% で 0.28→0.35個。完璧に狙っても PLAY 100% で約7割なのは、主に的球が届かないため(口の広さでは変わらない)。
  - ブレイクで入る的球が平均0.20個前後になるよう狭めた(ユーザー指示。以前は約1.9球分・約2.3球分で平均0.48)。測り方は `tests/break_shots.gd` と同じ30通りの打ち方 × 照準5通り × ラック8種 = 1200本(break_shots.gd 自体は150本で、ブレが大きく目安にならない)。
- 落ちる判定は、ボール中心が口の線(ナックル頂点どうしを結ぶ線)を `POCKET_DROP_DEPTH`(5px)越えたとき(`pocket_shape.gd`)。以前の「ポケット中心からの距離」判定は廃止。
  - 口の縁(リップ): 中心が口の線を越えて口の幅の内側にあり、速さが `POCKET_LIP_FALL_SPEED`(80px/s、暫定)以下なら落ちる(`PocketShape.should_drop`)。見かけ上ほとんど落ちているのに縁で止まる問題への対処(ユーザー指示)。判定はサブステップの摩擦の後にも行う(止まりかけた球を拾う)。速い球は従来どおり 5px 越えないと落ちず、ツノで跳ね返る余地は残る。
- 落ちる動き(表示のみ、`scripts/rendering/pocket_drop.gd`): 物理では落ちた瞬間に止まるが、表示では約0.42秒かけて、入ってきた向きに少し進みながら穴の奥(口の中央からジョーの長さ×0.55)へ寄り、沈んで消える。2D(`BallRenderer`)は小さく暗く、3D(`TableView3D._sync_balls`)はクロスの下へ沈む(影は消す)。沈む間は回転もする: 表示上の移動ぶん転がり、縁を越えて穴の奥へ倒れ込むように `TIP_OVER_ANGLE`(約160°)前へ回る(見た目用で、実際の回転には忠実でない)。落ちる直前の速度は表示側が位置の変化から見積もる。盤面を戻したとき(REFRAIN・R)は位置が飛ぶので動きを出さない(`PocketDrop.Tracker`)。
- 壁から半径以上離れたボールはカプセル判定を飛ばす(負荷対策)。
- 照準線の予測(`shot_prediction.gd`)は、壁は直線として扱う簡易版で、ツノは考慮しない。
- パワーゲージ(`power_gauge.gd`): 0→200%が約0.7秒(速さは0%で毎秒140%、200%で490%)。おおよそのパワーしか狙えない難しさにしている。

## Milestone 3b-2: 縦回転の物理(ユーザー指示: 縦回転のみ)
- 回転は `BallState.spin`(Vector2、px/s)=「回転による接点の速さ」。`spin == velocity` で自然な転がり、0 で無回転、逆向きで引き。横回転は `BallState.side_spin`(下の「横回転」)。
- 撞点: `ShotController.spin_for()` で spin = 初速 × 5/2 × (sign(y)·|y|^`SPIN_CURVE_EXPONENT` × `MAX_TIP_OFFSET_RATIO`) × キューの回転倍率。中央付近は効きにくい曲線(指数2.0: ±0.1 → 0.01の効き)。撞点Y ≒ +0.82 で自然な転がり。3Dのキュー先端の位置は撞点どおり(比例)のまま。
- 摩擦(`friction_model.gd`): 滑り(velocity ≠ spin)の間は `SLIDING_DECELERATION`(400px/s²、暫定)、回転はその5/2倍で変わる。滑りが無くなると転がり(`ROLLING_DECELERATION` 90px/s²)。
  - このため無回転で撞いた球や、当てられた的球は、最初に滑って速さの約2/7を失ってから転がる(以前より転がる距離が短い)。
- 球どうしの衝突では回転は変わらない(球どうしの摩擦・スローは無視)。手球の押し・引きは、衝突後に滑り摩擦で効いてくる。
- クッション・ツノ: 回転のうちクッションに向かう成分を `CUSHION_SPIN_RETAIN`(0.5、暫定)倍に減らし、沿う成分は残す。簡易モデル。
- `is_any_moving()` は回転(縦・横)が残っている球も「動いている」とみなす。

## 横回転(ひねり)(ユーザー指示。段階 ① 横回転 → ② キューの角度とマッセ → ③ ジャンプ の①)
- 入れる効果(ユーザー指示): クッションで曲がる・スクワート。スロー(球どうしの摩擦)は入れない。照準線には反映しない(ユーザー指示)。
- `BallState.side_spin`(float、px/s)=「赤道の表面の速さ」(鉛直軸まわりの角速度 × 半径)。+ は上から見て反時計回り = 右を撞いた回転(右ひねり)。
- 撞点: `ShotController.side_spin_for()` で side_spin = 初速 × 5/2 × 効き(縦と同じ曲線 `tip_effect`)× `MAX_TIP_OFFSET_RATIO` × キューの横回転の倍率 `CueType.SIDE_SPIN_SCALE`(ユーザー指示: PLAY の横回転を強く、JUMP はさらに強く。PLAY 1.4 / BREAK 1.0 / JUMP 1.6、暫定。以前はすべて縦と同じ 1.0 / 1.0 / 1.15)。横の倍率はマッセ(進む向きの軸まわりの回転)にも効く。縦回転の倍率は JUMP 1.25(以前 1.15)、PLAY・BREAK 1.0。
- スクワート: `ShotController.squirt_direction()`。右を撞くと手球は狙った向きから左へずれて走る。ずれ = `CueType.SQUIRT_DEG`(撞点の限界で PLAY 1.5° / BREAK 3.0° / JUMP 2.5°、暫定)× 効き。
- 台の上: 横回転は進む向きを変えない(キューが水平なので。曲がるのは②のマッセで)。`FrictionModel.SIDE_SPIN_DECELERATION`(250px/s²、暫定)で一定に減る。PLAY 125% のフルひねりで約4.2秒(横回転を強くする前は約3秒)。止まった球もその場で回り続け、回り終わるまで次は打てない。
- クッション・ツノ(`cushion_collision.gd` の `_apply_friction`): 接点(赤道のクッション側)のこすれ(沿う速度 + 横回転の表面の速さ)と逆向きに摩擦の力積。大きさは、こすれが止まる量(沿う速度は1倍・横回転は5/2倍変わる)と `CUSHION_FRICTION`(0.14、暫定)× 押し返す力積の小さいほう。
  - 順ひねりで跳ね返りが広く、逆ひねりで狭く、垂直に当てるとひねった側へ戻る。ひねりなしで斜めに当てても少し狭まり(45°で約43°)、横回転が生まれる。
  - 45°前後ではひねりなしでも摩擦が上限に達するので、逆ひねりはひねりなしとほぼ同じ。半分のひねり(効き0.25)は弱い。
  - この摩擦でブレイクで入る的球が少し減った(1200本の平均 0.179 → 0.154。スクラッチはほぼ同じ)。
- 表示: `BallRotation.twist` で向きを鉛直軸まわりに回す(数字・ストライプが回る)。2D・3Dとも。
- 確認: `tests/side_spin_shots.gd`。

## キューの角度とマッセ(ユーザー指示。段階②)
- キューの角度 `ShotData.cue_elevation`(度、0 = 水平)。上限 `CueType.MAX_ELEVATION_DEG`(PLAY 80° / JUMP 70° / BREAK 0 = 立てられない、暫定)。角度はキューごとに `UIController._elevations` が持つ(持ち替えても各キューの角度は残る。保存はしない)。REFRAIN の本番の UI の状態にも入る。
- 角度の矢印ボタンと W / S キー(ユーザー指示: ブラウザではトラックパッドの2本指がホイールとして届き、キュー操作モードでは照準の微調整になって角度を変えられなかったため): ANGLE の図の左下の ▼▲ で5°ずつ、W(立てる)/ S(寝かせる)で1°ずつ(押しっぱなしで連続、Alt で1/4)。キュー操作モードでなくても使える(SPIN の矢印と同じ。ゲージ・ストローク中・ボールが動いている間は不可。`UIController._step_elevation` / `_can_adjust_elevation`)。水平のときは図が消え、矢印と ANGLE だけの小さな枠になる(立てられるキューで、打てるときだけ。BREAK では出ない。`CueElevationView.set_available`)。ブラウザで W と ▲ が効くことを確認済み。
- 操作: キュー操作モードの中ボタンの上下ドラッグ(トラックパッド2本指の上下。ブラウザでは2本指は効かない)= キューの角度(上へで立てる。`CUE_ELEVATION_SENSITIVITY` 0.15°/px)。左右は従来どおり支点まわりの回転。BREAK は立てられないので、上下は従来どおり支点まわりの回転(撞点Y)。AIM の案内は「CUE  DRAG:SPIN  MID:TURN/ANGLE」。2本指の向きは実機未確認。
- 物理(`ShotController.shot_state`): キューの力積を3次元で考える。台に沿う速度 = 初速 × cosθ(下向きの分は台が受ける。ジャンプは段階③)。縦のずれの回転(押し・引き)は θ によらない。横のずれは、鉛直軸まわり(横回転 × cosθ)と、進む向きの軸まわり(× sinθ。`BallState.spin` の横向きの成分)になる。
  - 進む向きの軸まわりの回転で接点が横へこすれ、既存の滑り摩擦(`FrictionModel`)で撞いた側へ曲がる(マッセ。右を撞けば右へ)。転がりになると真っすぐ進む。PLAY 60%・撞点の横0.85で、30°で約65px、60°で約94px 曲がる(縮尺1.0、クッションに届く前。横回転を強くする前の横いっぱいとほぼ同じ。今の横いっぱいでは台の中央から長いクッションまで曲がる)。
  - θ = 0 なら従来の `spin_for` / `side_spin_for` と同じ。照準線には反映しない。
- 表示: 角度の図 `scripts/ui/cue_elevation_view.gd`(横から見た台・手球・キューと角度。POWER モジュールの上、`ELEVATION_VIEW_RECT`。0° のときはフェードで消える)。キューは種類ごとの色・太さ(`CueRenderer.colors_for`、握りが見えるよう実物より短く)で描き、先端を撞点(縦)に当てる。撞点はオレンジの点、手球の中心を通るキューの向きの点線と比べて上下がわかる(ユーザー指示。横は SPIN モジュール)。3Dのキューは角度どおり立てて描き(見た目の最低 `CUE_ELEVATION_DEG` 3°)、撞点はキューに垂直な面の中で取る。2Dのキューは上から見た長さ(cosθ 倍)。
  - カメラ(`CameraRig3D.cue_elevation_deg`): キューを立てると、角度が変わったときにカメラを角度 + 12° の高さまで上げ(その後は上下に自由に動かせる。以前は毎フレームの下限で、JUMP の 30° では上下の視点移動がほぼ効かなかった。ユーザー指示で修正)、距離 × (1 + 0.8 × sinθ) に引いて見る。
- 確認: `tests/masse_shots.gd`(物理の式・曲がる向きと量・左右対称・転がりで真っすぐ、矢印ボタンと W/S・A/D、中ボタンの操作・上限・BREAK・図・REFRAIN)、`tests/capture_screens.gd` の `screen_masse.png`。

## ジャンプ(ユーザー指示。段階③: 手球が実際に跳ぶ)
- `BallState.height`(台からの高さ px、0 = 台の上)と `vertical_velocity`(上向き px/s)。`is_airborne()`。止める処理(ポケット・盤面を戻す・手球を戻す)では 0 にする。
- 跳ぶ速さ(`ShotController.shot_state` の `vertical_velocity`): 立てたキューが手球を台へ押し付ける速さ(初速 × sinθ)× `CueType.JUMP_LIFT`(JUMP 0.6 / PLAY 0.3 / BREAK 0、暫定)。台で跳ね返ったものとして、撞いた瞬間から上向きに動く。
  - いちばん高いところ(直径単位、強さ: JUMP 200%・PLAY 125%): JUMP 30° 1.40 / 45° 2.81 / 60° 4.21、PLAY 45° 0.22 / 80° 0.42。直径を越えると手前の球を跳び越えられる。
  - 道を塞がれたとき(ユーザー指示: ジャンプである程度解決できるように。JUMP を強くした: 初速 0.85→1.1倍、上限 150→200%、JUMP_LIFT 0.65→0.6、角度の上限 60→70°): 的球が手前の球の6直径以上奥なら、手前の球までの距離 1.5〜12直径のどれでも、強さと角度を選べば跳び越えて直接当てられる。近い球は 150%・急な角度、遠い球は 200%。100% で跳べるのは近い球だけ。強すぎると的球も跳び越える(`tests/jump_shots.gd` の blocked path の表)。
- 物理(`BilliardPhysicsWorld._fly`): 重力 `GRAVITY`(実物の 9.8m/s² を球の直径に合わせた 2060px/s²(縮尺1.0))。台に着くと `LANDING_RESTITUTION`(0.5)で跳ね、`LANDING_SETTLE_SPEED`(40px/s)未満なら台の上に戻る。着くたびに `ball_landed(id, 落ちてきた速さ)`(音はクッションの音で代用)。
  - 浮いている間はクロスの摩擦(滑り・転がり・横回転の減り)が効かず、台に沿う速さは変わらない。ポケットにも落ちない(台に着いてから判定)。
  - クッション・ツノには高さによらず当たる(台の外へ飛び出すことはない。簡易化)。
  - 球どうし: どちらかが浮いていれば、高さを入れた3次元の球として当たる(`BallCollision.resolve_3d`。台の上の球は下向きには動かない)。台の上の球どうしは従来の処理のまま(ジャンプしないショットの結果は変わらない。physics_soak で確認)。
- JUMP キュー(ユーザー指示): ラックを組むと `CueType.DEFAULT_ELEVATION_DEG`(30°)だけ立てた状態から始まる(PLAY・BREAK は 0°)。3Dのカメラは距離 × `CueType.CAMERA_DISTANCE_SCALE`(1.35)で引いて見る。
- 表示: 3Dはボールを高さの分だけ上に描き、影は台に残して光の向きへずらし小さくする。2Dは上から見るので、高いほど大きく(`BallRenderer.AIRBORNE_SCALE_PER_PX`)、影をずらし、ほかの球より上に描く。
- 照準(ユーザー指示): JUMP キューのときは ASSIST によらずゴーストボールと分離角を出さず、手球が台の面に沿って進む線だけを、ほかの球を無視してクッションまで引く(跳び越えた先を狙えるように。`AimingGuide.table_line_only` / `TableView3D.set_aim` の `table_line_only`、UI はキューの種類だけで決める)。跳ぶ軌道は描かない。
- 確認: `tests/jump_shots.gd`(高さ・浮いている間・着地と跳ね返り・手前の球を跳び越える・道を塞がれたときの表・ランダム200本・決定的・JUMP の初期角度とカメラ・ゲームの中で跳び越えて当ててもファウルにならない)、`tests/capture_screens.gd` の `screen_jump.png`。

## キューの切り替え(ユーザー指示)
- 種類は `CueType.Kind`(`scripts/gameplay/cue_type.gd`): PLAY / BREAK / JUMP。`ShotData.cue_kind` で Shot Controller に渡し、初速は `ShotController.shot_speed(power, kind)` = PLAY の初速 × `CueType.speed_scale()`。
- 強さの上限: PLAY 125%(既定。ユーザー指示で100%から変更。POWERバーをドラッグして5%刻み・5〜200%で変えられる。ゲージ・ストローク中は不可)/ JUMP 200% / BREAK 200%(固定。`CueType.DEFAULT_POWER_LIMIT`)。上限の値は `UIController._power_limits` が持つ(保存はしない)。
  - ゲージ中は POWER モジュールの右下に ESC: CANCEL ボタンが出る。そこをクリックすると中止(それ以外の場所のクリックは発射。判定は `_input` でボタンの矩形を見る)。
  - ゲージは上限によらず常に 0〜200% を同じ動きで往復する。撃つ強さは上限で頭打ち(ゲージを止めたときに UI で `minf`)。バーは上限までを暗いオレンジ(PLAYはつまみに合わせて変わる)、上限より上を暗い斜線、ゲージが上限を超えた分を暗い色で示す。
  - POWERバーの目盛りは非線形(`PowerControl.SCALE_EXPONENT` 0.515: 位置 = (値/200%)^0.515)。値が高いほど間隔が狭く、100% はバーの7割の位置。
- BREAK: 全体に1.3倍、強さ180%以上でさらに上乗せ(200%で1.25倍 → 初速1300px/s)。JUMP は初速1.1倍(200%で880px/s)、撞点による回転は縦1.25倍・横1.6倍(PLAY は横1.4倍。JUMP の方が PLAY より回転がかかる)。立てて撞くと跳ぶ(下の「ジャンプ」)。数値は暫定。
- 切り替え: POWER モジュールの CUE ボタン(押すたびに順送り)/ 1・2・3 キー。ゲージ・ストローク中は不可。
- 自動の切り替え: ラックを組んだとき(起動時・R キー)は BREAK を選んだ状態にし、ブレイクの球が止まったら(最初の `shot_evaluated`)PLAY に戻す(`ui_controller.gd` の `_prepare_break` / `_return_to_play_cue`)。ラックを組んだときは撞点も中央に戻す(ユーザー指示: 前のラックのひねりが残ると、BREAK のスクワート(最大3°、照準線には出ない)でブレイクの照準が許容(約±2°)を外れて割れにくかった。AI の番の間に預かっているプレイヤーの撞点も中央にする)。
- 見た目: 色は `CueRenderer.KIND_COLORS`(PLAY = 元のデザイン(黒に青緑)、BREAK = 黒にところどころ金の装飾、JUMP = 銀を基調に黒と青。3Dも同じ色。ワイヤーフレームは PLAY 水色 / BREAK 金 / JUMP 銀青)。大きさは `CueType.LENGTH_SCALE` / `THICKNESS_SCALE`(PLAY 細身、BREAK 太く少し長い、JUMP 短い)。3Dは種類を変えるたびにキューの形を作り直す。支点(ブリッジ)の位置も種類ごとの長さで計算する。
- 持ち替えのアニメーション: キューを少し引いて戻し(`CUE_SWAP_DURATION` / `CUE_SWAP_PULL`)、半分の時点で見た目が替わる。
- 最高速が上がったので `MAX_SUBSTEPS` を24に(BREAK 200% の1300px/sでも足りる)(1サブステップの移動 ≤ 半径×0.1 を保つ)。

## ラックの不揃い(ユーザー指示: ブレイクの散り方が左右対称で不自然)
- ラックを組むたびに、的球それぞれを `GameManager.RACK_JITTER`(0.25px、暫定)以内でランダムにずらす(`_create_initial_layout(jitter, seed_value)`)。RACK_GAP(0.5px)の半分以下なので重ならない。
- 乱数は物理・ショットには入れない(REFRAIN の REPLAY が同じ結果になるように)。ずれは打つ直前の状態に含まれるので REFRAIN でも同じラックになる。
- 完全に揃ったラックでも計算の丸めでわずかに非対称(止まった位置で約5px)だが、見た目はほぼ左右対称だった。不揃いにすると 90〜250px ほど非対称になる(`tests/break_shots.gd` の rack jitter)。

## ヘッドレス検証(tests/)
- `tests/scale_equivalence.gd`: 縮尺を変えても動きが相似か確かめる記録(上の「設計上の決定事項」の世界の縮尺)。縮尺を変えて2回流し、出力を比べる。
- `tests/localization.gd`: 日本語表示(訳されていない英語・枠からのはみ出し・英語に戻せること)。
- `tests/capture_screens.gd`: ウィンドウを開いて 3D・キューを立てた構え(masse)・JUMP 60° の構え(jump)・水平の PLAY(角度の矢印だけの枠、cue_level)・2D・SETTINGS・ブレイク後の REFRAIN(軌跡 2D/3D・メニュー・APPLY の確認)・ファウル表示・REFRAIN メニューの ADVICE・タイトル・AI 対戦・ラックの決着・ラックの振り返り(review・別の打ち方 review_option2・YOUR SHOT review_yours・TRY の練習 review_try)の画面を `build/screen_*.png` に保存する(末尾に `-- ja` で日本語、`build/screen_ja_*.png`。--headless では描画されない。モーダルを開いている間は tree が止まるので、ボタンの弾むアニメーションが途中で写ることがある)。
- `tests/view_switch.gd`: 本番の2Dではキューを操作できず3Dに切り替わること、REFRAIN 中は2Dで操作できること、Shift の俯瞰でマップを隠すことを確認する。
- `tests/physics_soak.gd`: ランダム300ショットで、すり抜け・NaN・停止しない・静止時の重なりを検出する。
- `tests/game_flow.gd`: main.tscn を使い、正しいブレイク / 空振り / スクラッチ復帰 / 違う球へのファーストタッチを確認する。
- `tests/spin_shots.gd`: 手球と的球を一直線に置き、撞点の縦だけを変えて当てる。押しほど前・引きほど手前に止まること(単調)、近距離のフル引きが戻ることを確認する。
- `tests/masse_shots.gd`: キューを立てたショット(上の「キューの角度とマッセ」)。
- `tests/jump_shots.gd`: ジャンプ(上の「ジャンプ」)。
- `tests/side_spin_shots.gd`: 手球だけを打ち、撞点の横を変えてクッションに当てる。垂直ならひねった側へ戻ること、斜め(45°・20°)で順ひねりは広く逆ひねりは狭いこと、スクワートの角度、その場の回転が止まり向きが鉛直軸まわりだけ回ること、決定的なことを確認する。
- `tests/pocket_rate.gd`: ポケットへの入りやすさ(ランダムな盤面で口の中央を狙い、照準の誤差ごとの成功率・カットの角度とポケットの種類ごと)と、ブレイクで入る的球の平均・スクラッチの記録。合否は判定しない。口の広さなどを変えるときに流す。
- `tests/break_shots.gd`: まっすぐ・サイドブレイク(手球の位置5通り)× キュー・強さ・撞点で、照準を少しずつずらして打ち、入った球・スクラッチ・ファーストタッチ・停止時間と、物理の異常を確認する。照準 ±0.2°・±0.4° のブレイクが左右反転の結果になること(同時衝突の処理。完全に揃ったラックで。打って1秒後の位置で比べる。止まるまで待つとクッションを何度も経て丸めの差が数px に広がるため、止まった位置のずれは参考表示のみ)と、不揃いのラックでまっすぐのブレイクが非対称になりラックごとに結果が変わることも確認する。統計の表は本番と同じ不揃いのラック(種は固定)で打つ。
- `tests/ai_match.gd`: AI 対戦(上の「AI 対戦」)。
- `tests/tutorial_advice.gd`: チュートリアルの案内の理由とブレイクの評価、REFRAIN 画面の ADVICE のページ(下の「チュートリアル」)。
- `tests/tutorial_scenes.gd`: ランダムな盤面(400本、種は固定)で打ち、理由ごとに最初の例の盤面と ADVICE を `build/tutorial_<理由>.png` に保存し、判定に使った値(遮られた割合・ポケットごとのカットの角度・転がった道のり)を出す(ウィンドウを開いて実行)。案内が場面に合っているかを目で確かめる用。
- `tests/refrain_retry.gd`: REFRAIN モード(履歴、2つ前のショットに入る、同じショットが同じ結果になること、左矢印・REPLAY・ショット中の左矢印、軌跡のトグル、モード中の R 無効、EXIT で本番に戻ること、タイムラインの左右(本番の古いショットの前まで遡る・右で結果へ進む)、軌跡が打った直後に切り替わること、REPLAY で遡ることと上限、REPLAY のスクラッチで手球が待ち台のクリックで戻ること、APPLY の確認と反映・履歴の置き換え、R で履歴が消えること)を確認する。
- 実行: `<Godot実行ファイル> --headless --path . -s res://tests/physics_soak.gd`(game_flow も同様)。物理・ルールを変えたら全部流す。

## Milestone 3b-1: 3D視点(ユーザー指示)
- 物理は台の面の2D(ジャンプの高さだけ別に持つ。上の「ジャンプ」)。3Dは表示だけで、ボールはクロス面上(高さ=半径)+ ジャンプの高さで描く。
- 主画面を TAB(または右上の VIEW ボタン)で 2D⇔3D 入れ替え(`scripts/ui/view_mode_controller.gd`)。起動時は3D表示(ユーザー指示)。
- 本番の2D表示(ユーザー指示: 2Dでのキュー操作は簡単すぎるので本番ではやめる): 2Dは盤面を見るマップとして使い、照準はカーソルに追従しない。キューを操作しようとすると3Dに切り替わる(`UIController._can_cue_in_2d` / `_switch_to_3d_cue`)。
  - 台の上のクリック → 3Dに切り替えてキュー操作モードへ(3Dで台をクリックしたときと同じ)。ホイール → 3Dに切り替えるだけ(照準は変えない)。SHOOT / Enter → 3Dに切り替えてゲージを動かす。台の外のクリックは何もしない。
  - 手球を動かす(ボールインハンド)のは2Dでもできる(キュー操作ではないため)。SPIN・POWER などの UI もそのまま使える。
  - REFRAIN モード中は従来どおり2Dでキューを操作できる(カーソル追従・クリックで固定・ホイールで微調整)。
  - AIM モジュールの案内は本番の2Dでは「MAP  CLICK TABLE: 3D CUE」。
  - 確認: `tests/view_switch.gd`(本番の2Dのクリック・台の外・ホイール・SHOOT、REFRAIN 中の2Dの固定、Shift の俯瞰でのマップ非表示)。
- 3D表示中のマップ表示: 2Dの台(Table ノード)を透明背景の `MapViewport` へ移して描き、`MapOverlay` が補色・半透明で画面全体に重ねる(`shaders/map_overlay.gdshader`、風来のシレン風)。AIMモジュールの MAP ボタンでオン/オフ。2Dに戻すと Table を元の位置へ戻す。CanvasGroup は Compatibility レンダラーで台の描画が消えたため不採用。
  - マップ上のボールも基本は補色・半透明。カーソルを合わせた球とその NEXT の球だけ、`MapBallHighlight`(`scripts/rendering/map_ball_highlight.gd`、Main の MapOverlay の直後)が通常の色で上に重ねる。どの球かは SelectionTag の target / next_target を読むだけ。
  - ホバー判定(`ball_hover.gd`)は、3Dではまず3D画面の球(`TableView3D.pick_ball`、レイと球の交差)を調べ、無ければマップ表示中のときだけマップ上の球を調べる。キュー操作モード(カーソル固定)中は出さない。
  - 3D画面のタグ: `BallTagOverlay3D`(`scripts/rendering/view3d/ball_tag_overlay_3d.gd`、Main の MapBallHighlight の次)が SelectionTag の target / next_target を読み、`TableView3D.project_ball` で画面へ投影して同じ見た目(番号タグ・NEXT)を不透明度80%で描く。タグの枠は重ね塗りしない(`BallSelectionTag._framed_rect`)。
- 3D描画は `scripts/rendering/view3d/`: `table_view_3d.gd`(台・ボール・キュー・照準線。SubViewport `View3D` 内、背景透過で2Dの星空が見える)、`camera_rig_3d.gd`、`view_3d_mapping.gd`(2D⇔3D座標。3D: X=2Dのx, Y=上, Z=2Dのy, 1単位=1px)、`ball_texture_3d.gd` + `shaders/ball_3d.gdshader`(模様は `BallRenderer.surface_color` を共有し、`orientation` で転がる)。
- 台の形は `RailGeometry` を2Dと共有(クッション・ツノは同じカプセルを壁として立てる)。配色は2Dと同じ値。
- 3Dのキュー: 構えている間はワイヤーフレーム(水色、キュー越しに厚みが見える)、SHOOT を押した後(ゲージ・ストローク中)は通常の表示。撞点の位置を突くように描く(撞点1.0 = 半径×`ShotData.MAX_TIP_OFFSET_RATIO`(0.6))。キューの角度(上の「キューの角度とマッセ」)どおりに立てる。カメラに近い部分はディザで透かす。
- 3Dの操作(`ui_controller.gd` 先頭のコメントと定数):
  - 視点モード(既定): 中ボタンドラッグ / Ctrl+左ドラッグ / トラックパッド2本指で手球中心に視点を回す(左右=回り込み、上下=高さ 3〜85°)、↑↓で高さ、ホイールで拡大・縮小(ユーザー指示。以前はホイールで高さ)、Cでキューの真後ろへ。ショット後にボールが止まると真後ろへ戻る(高さは保つ)。
  - 台の上(レール・球を含む。`TableView3D.is_on_table`)をクリックでキュー操作モード(台の外のクリックでは入らない)(マウス固定・感度は以前の半分。AIMモジュールがオレンジになり「CUE」表示)。移動: 左右=手球中心にキューを回す、上下=先端の上下(撞点Y。感度は `CUE_TIP_Y_SENSITIVITY` 0.0016/px でドラッグの0.4倍)。左ドラッグ=キューの平行移動=撞点を上下左右に。中ボタンドラッグ / 2本指=左右はキュー中央をブリッジ(支点)とした回転(手元を右へ→先端は左へ。撞点の限界で止まる)、上下はキューの角度(BREAK は支点まわりの上下 = 撞点Y)。ホイール=0.5度微調整、クリック / Esc=視点モードへ。
  - Ctrl+左ドラッグは中ボタンドラッグと同じ(ユーザー指示。視点モードは視点を回す、キュー操作モードは支点まわりの回転・キューの角度。`UIController._ctrl_drag`)。Mac のブラウザで Ctrl+クリックが右クリック扱いにならないかは未確認。
  - 拡大・縮小(ユーザー指示): 視点モードのホイール / トラックパッドのピンチ / Ctrl(Cmd)+ホイール(キュー操作モードはこれ。ホイールだけは照準の微調整)/ + - キー(日本語配列の「;+」キーも Shift なしで効く。Shift を押すと俯瞰になりズームが効かないため)。カメラの距離に倍率 `CameraRig3D.zoom`(0.5〜2.5、1段階1.15倍)を掛ける。通常・キュー操作モード・手球を動かしている間に効き、俯瞰(Shift・ショット後の自動俯瞰)は台全体を映すため効かない。保存はしない。ピンチの向きと量は実機未確認。
  - Shift を押している間は俯瞰(台の前=2D画面の下側から台全体)。俯瞰中の中ボタンドラッグ / 2本指 / ホイールは台の周りを回る(キュー操作モード中でも)。俯瞰中は2Dのマップ表示を隠す(ユーザー指示。フェードで消え、離すと戻る。`ViewModeController.set_map_suppressed`)。
  - 細かい操作は Alt(Option)で1/4(Shift は俯瞰に使うため変更)。
  - クリックとドラッグは、押している間の移動量 `CLICK_SLOP`(4px)で区別する(離したときに判定)。
  - トラックパッド2本指(パンジェスチャー)・ホイールの回転の向きと量は実機未確認。逆なら符号・感度定数を調整する。
  - キュー操作モード中の視点: 右ドラッグ / 矢印キー(キューは動かさない。REFRAIN 中の ←→ はタイムライン)。SETTINGS の「CUE CAMERA ASSIST」(`GameSettings.cue_camera_assist`、既定ON)がONなら、キュー操作モードに入ると視点がキューの真後ろへ戻り(高さは4〜30°に収める)、視点は感度0.1倍(`CameraRig3D.CUE_LOOK_SENSITIVITY`)で左右±25°・上下±10°だけ動き、操作をやめて0.4秒後からゆっくり(毎秒1.5の割合で)まっすぐの目線へ戻る(`camera_rig_3d.gd` の `set_cue_mode` / `look`)。OFFなら視点モードと同じ感度で自由に回る。
- 狙う球(最小番号の的球、`NineBallRules.get_lowest_target`)の3D表示(ユーザー指示: 3Dでもわかりやすく、うっすら明滅): 足元の細い白い輪(不透明度0.25〜0.7で明滅)、2Dの `TargetIndicator` と同じ広がる波紋(`TargetIndicator.pulse`)、球自体のかすかな光(`shaders/ball_3d.gdshader` の `highlight`、最大0.3)。明滅の周期は2Dの波紋と同じ2.7秒で、波紋の出始めがいちばん明るい。ボールが動いている間は出さない(`TableView3D._update_target_marks`)。確認: `tests/view_switch.gd`。
- 手球の手前の球を透かす: 3Dで、手球よりカメラ側にある球のうち、手球を隠している部分だけ不透明度を最低0.3まで下げる(`shaders/ball_3d.gdshader` の `focus_*`、`depth_prepass_alpha`。毎フレーム `TableView3D._update_ball_fade` が手球の位置を渡す)。手球自身・手球が無いときは透かさない。
- SPINモジュールの矢印ボタンで撞点の X・Y を 0.05 ずつ増減(2D・3Dとも)。 A / D キーで撞点の左右を 0.025 ずつ(押しっぱなしで連続、Alt で1/4。ユーザー指示。`UIController.SPIN_KEY_STEP`。SPIN の矢印と同じく、ストローク中は不可)。キュー操作モードのドラッグの撞点の感度も細かくした(`CUE_SHIFT_SENSITIVITY` 0.004→0.0025、`CUE_TIP_Y_SENSITIVITY` 0.0016→0.001)。ユーザー指示: 撞点をより細かく。
- ショット後の自動俯瞰: 手球を撞いた瞬間(`GameManager.shot_started`)から、ボールが止まって打てる状態に戻るまで、打つ直前のカメラに近い側の長レール沿い(2D画面の下側か上側)から台全体を映す(ユーザー指示。以前は打つ直前の向きのまま引いていた)。SETTINGS でオン/オフ(既定オン)。Shift の俯瞰(台の前から)が優先。

## 切り替えのアニメーション
- 切り替え系のボタン(ASSIST・MAP・VIEW・CUE・設定の ON/OFF)は、押すと一瞬大きく光って弾むように戻る(`scripts/ui/toggle_fx.gd`)。
- 2D⇔3D の切り替えでは、新しく出た画面(3D画面 / 2Dの台)をフェードインする。マップ表示の ON/OFF もフェード(`map_overlay.gdshader` の `fade`)。
- 3Dでショット中(ストローク開始〜全ボール停止)にマップ表示を隠すかは SETTINGS の「HIDE MAP DURING SHOT」(`GameSettings.hide_map_during_shot`、既定はON = 隠す。ユーザー指示)。ONならフェードアウトして隠す(`ViewModeController.set_map_suppressed`)。

## 設定画面・REFRAIN画面
- 画面上部: 左上の歯車ボタン = SETTINGS、右上の REFRAIN ボタン = REFRAIN(下の「REFRAIN」の節)。
- 共通部分は `scripts/ui/modal_panel.gd`(開いている間は `get_tree().paused`、パネルだけ `PROCESS_MODE_ALWAYS`。CLOSE / Esc / 外側クリックで閉じる)。シーンは `scenes/ui/settings_panel.tscn` と `refrain_panel.tscn`。
- 設定値は `scripts/settings/game_settings.gd`(static 変数、`user://settings.cfg` に保存)。表示・音・軽量化の好みだけを置き、物理・ルールの値は置かない。`save()` で `GameSettings.revision` が進み、反映する側(SoundManager など)はその変化を見て読み直す。
- SETTINGS 画面はタブ(ユーザー指示): GAME(TUTORIAL・LANGUAGE)/ DISPLAY(表示: AUTO OVERVIEW・HIDE MAP DURING SHOT・CUE CAMERA ASSIST)/ SOUND(MASTER・SOUND EFFECTS・MUSIC のつまみ、0〜100 を5刻み)/ PERFORMANCE(軽量化)/ CREDITS(音源とGodotのライセンス表記。CREDITS.md と内容を合わせる)。MOVE CUE BALL は設定ではなく操作なので、タブの外(下)に置く。
  - 各タブの行はシーンに置かず `settings_panel.gd` の `_build_pages` で組み立てる(`_add_switch` / `_add_choice` / `_add_slider`)。項目を増やすときは GameSettings と `_build_pages` に足す。シーン(`settings_panel.tscn`)は枠・タブ・ページ・下の MOVE だけ。
- ドット絵アイコン(歯車・矢印)は `scripts/ui/pixel_icons.gd`。

## 手球を動かす(ボールインハンド)(ユーザー指示)
- 動かせるとき: ラックを組んだとき(ブレイク。ヘッドストリング = ヘッドスポットの x より手前だけ)、ファウルの後(台のどこでも)、SETTINGS の MOVE CUE BALL(ブレイク前ならヘッドストリングより手前、それ以外はどこでも)。次のショットを打つまで続く。
- 状態と置ける位置の判定・置く処理は GameManager(`ball_in_hand` / `ball_in_hand_behind_head_string` / `cue_ball_held`、`start_ball_in_hand` / `start_manual_ball_in_hand` / `move_cue_ball` / `clamp_cue_position` / `is_valid_cue_position`)。ファウルかどうかは Rule Manager の結果(`finish_shot` の fouls が空でない)を見るだけ。
- 操作(UI): 手球をクリックで持ち上げ、カーソルに付いてくる(置ける範囲に収め、他の球と重なる位置では止まる)。もう一度クリック / Esc で置く。2D・3Dとも(3Dは高さ = 半径の水平面とカーソルの交点)。持っている間は打てない(`can_shoot` が false)。3Dでは持っている間、カメラは少し引いて上から見る(距離1.6倍・見下ろす角度45°以上、`CameraRig3D.set_placing`)。中心は持ち上げた位置から手球へ3割だけ寄る(`TableView3D.PLACING_FOLLOW`)。
- 表示: 手球の周りに黄緑のリング+外へ広がる波紋(持っている間は波紋なしで明るく)。置ける範囲は強調しない(ユーザー指示。台の見た目はそのまま)。2D = `cue_ball_in_hand_indicator.gd`(Table の Balls の下)、3D = `TableView3D._update_in_hand_marks`(UI が `set_ball_in_hand` で状態を渡す)。
- SETTINGS の MOVE CUE BALL ボタン: 押すと画面を閉じて手球を動かせる状態にする(ボールが止まっているときだけ押せる)。

## REFRAIN(ユーザー了承済みの方針: 同じショットに戻って、くり返して身につける)
- REFRAIN は特定のモード(練習場)。REFRAIN ボタン(本番では Backspace でも)でメニューを開き、本番の1〜3つ前のショットを選ぶとモードに入る。
  - モードに入ると、選んだショットを打つ前の盤面・照準・撞点・キューになる。タイムラインを行き来して何度でも打ち直し・見返し(REPLAY)ができる。
  - タイムライン(ユーザー指示。以前の RETRY を置き換え): ツールバーの左右の矢印(文字なし)。モードに入ると本番の履歴(最大3本)でタイムラインを作る。
    - キーボード: ← / → でも操作できる(REFRAIN 中のみ。キュー操作モード中も ←→ はタイムラインになり、視点は右ドラッグで動かす。押しっぱなしでは進まない)。
    - 左矢印(Backspace): 1つ前の盤面へ戻る(照準・撞点・キューはそこから打ったショットのもの)。練習を始めた盤面より前、本番の古いショットの前まで遡れる。ショット中なら、そのショットを打つ前に戻る。
    - 右矢印(Shift+Backspace): 戻したショットを1つ先へ進め、結果の盤面へすぐ切り替える(打ち直さない。動きを見るのは REPLAY)。進んだときはそのショットのファウルを表示する。
    - 途中の盤面から新しく打つと、そこより先のショットは捨てて新しいショットを足す(元に戻す/やり直しと同じ)。本番のショットを上書きした後にメニューでそのショットを選ぶと、タイムラインを本番の履歴から作り直す(練習のショットは捨てる)。
    - ツールバーの表示: 本番のショットの前なら「SHOT -n 位置/本数」、練習のショットの上なら「STEP 位置/本数」、REPLAY 中は「REPLAY 遡った数/本数」。
  - REPLAY(ユーザー指示): 押すたびにショットを1つ遡って打ち直す(1回目 = モード中に直前に打ったショット、2回目 = 2つ前 …、一番古いのはモードに入ったときに選んだ本番のショット)。照準・撞点・キューと、表示する軌跡もそのショットのもの。終わるとタイムライン上のそのショットの後へ移る(タイムラインから外れていたショットなら、その打つ前の盤面から打ち直したものとして足す)。遡れるのは元のショットを含めて10本(`RefrainManager.MAX_ATTEMPTS`。元のショットは常に残す)。新しく打つと最初から。ツールバーの表示は「REPLAY 遡った数/本数」。
  - REPLAY でスクラッチしたら、手球はすぐ戻さず落ちたまま待つ(`GameManager.defer_scratch_respawn` / `cue_respawn_pending`)。台をクリックするとヘッドスポット付近に戻り、そのまま動かせる状態(ユーザー指示)。モード中に新しく打ったショットのスクラッチは従来どおりすぐ戻す。
  - APPLY(ユーザー指示): モード中に打ったショットの結果の盤面にいるとき押せる(右矢印で進んだ場合も)。確認の画面(`scenes/ui/refrain_apply_dialog.tscn` + `refrain_apply_dialog.gd`)で APPLY すると、その盤面がそのまま本番になってモードを抜ける。本番の履歴は、タイムラインの今の位置までの直近3本になる(上書きした本番のショットは捨てる。確認の画面に本数を出す)。照準・撞点・キュー・ファウルの表示は今のまま。手球が落ちたまま待っていれば戻す。
  - モード中は REFRAIN ボタン・メニュー・ツールバーが青(`scripts/ui/refrain_style.gd`)。REFRAIN ボタンの下にツールバー(`scenes/ui/refrain_toolbar.tscn` + `refrain_toolbar.gd`): 位置の表示、左右の矢印(タイムライン)、REPLAY、APPLY、TRAIL ON/OFF。SLOW・STEP(コマ送り)・MARKS(印)・LAYOUT(配置記録)は置き場所だけ(押せない。ユーザー指示で中身は後)。
  - メニューの EXIT REFRAIN で、モードに入る前の本番の盤面と UI の状態(照準・撞点・キュー・ブレイクかどうか・ファウル表示)に戻る。モード中のショットは本番の履歴に入らない。モード中は R(ラックの組み直し)は効かない。
  - 本番のボールが動いている間はモードに入れない(モード中の切り替え・EXIT はいつでも)。
- 明滅(`UIController._update_refrain_attention`、`self_modulate`):
  - チュートリアルの案内(下の「チュートリアル」。WEAK_BREAK だけのときは除く)が出てから、REFRAIN メニューを開くまで、はっきり明滅する(周期1.2秒・明るさ最大1.6倍、ボタンの周りに黄色の枠 `_refrain_halo`)。開くと、その案内では止まる(`_refrain_seen_serial`)。以前の「2回目のショットの後」は廃止(ユーザー指示)。
  - REFRAIN モード中は常に、それより控えめに明滅する(周期2.6秒、明るさ最大1.25倍、枠なし。ユーザー指示)。確認: `tests/refrain_retry.gd`。
- 構成: `scripts/gameplay/refrain_manager.gd`(Main の RefrainManager)。
  - 本番の直近3本を `history` に持つ(打つ直前の状態・ShotData・軌跡・ファウル)。打つ直前の状態は `GameManager.pre_shot(snapshot, data)` で受け取る(`capture_snapshot`: 球の位置・向き・ポケット済みか、手球を動かせる状態、ブレイク前か)。盤面を戻すのは `GameManager.restore_snapshot`(全ボールを止め、ルールの途中経過は捨てる)。
  - `enter(index, live_ui)` / `exit()` / `back()` / `forward()` / `start_replay()`(遡ったショットの記録を返す)/ `apply()` / `can_back()` / `can_forward()` / `can_apply()` / `node_info()`(今の盤面から打つショットと、この盤面になったショット)。タイムラインは `timeline`(古い順。各項目は打つ前・打った後の盤面、ShotData、軌跡、ファウル、本番か)と `position`。REPLAY 用のモード中のショットの記録は `attempts`(新しい順、最後がモードに入ったときのショット)、遡った数は `replay_step`。本番の UI の状態は UI から預かって `exit()` で返す。照準などを戻すのは UI(`UIController._enter_refrain` / `_timeline_back` / `_timeline_forward` / `_sync_to_timeline` / `_replay` / `_exit_refrain`)。
  - 盤面の記録(`capture_snapshot`)には、REPLAY のスクラッチで手球を戻すのを待っているか(`respawn_pending`)も入る。
  - REPLAY は盤面を戻して、遡ったショットの ShotData をストロークの演出から打ち直す(再計算)。物理は固定刻みで決定的なので、同じ実行中なら元と同じ結果になる(テストで確認)。R1 の案では位置の記録から再生する予定だったが、回転の見た目・スローやコマ送り(今後)との相性から再計算にした。
  - 軌跡は `BilliardPhysicsWorld.stepped`(動いている間、固定刻みごと)で、動いた球の位置を1px以上動くたびに記録する。表示するのは常に直前のショットの軌跡(ユーザー指示): モードに入ったときは選んだショット、打ったらその結果が出た時点でそのショット、REPLAY では遡ったショット、左右の矢印では行き来したショット。本番(モードの外)では表示しない。表示は `shown_trails()`(モード中・TRAIL ON のときだけ)。
- 表示: 2D = `scripts/rendering/refrain_trail_renderer.gd`(Table の一番下。手球は白、的球はその色の線、止まった位置に点線の輪、落ちた球は×。マップ表示の中では描かない)、3D = `TableView3D._rebuild_trails`。
  - 色(ユーザー指示: 色付きの球の軌跡が見づらい): 色付きの球は球の色を白へ45%寄せた明るいパステル調で、不透明度は線0.8・止まった位置0.9(手球の白は0.45・0.55のまま)。8番は白と区別できるよう薄い藤色(`RefrainTrailRenderer.trail_color` / `trail_alpha`。3Dも同じ)。
- メニュー: `scripts/ui/refrain_panel.gd` + `scenes/ui/refrain_panel.tscn`(1〜3つ前のショットのボタンと説明 "BREAK 200%  OK" など、モード中は EXIT REFRAIN)。
- 今後: R2 = 何を変えたかの表示・軌跡を複数回分 / R3 = SLOW・STEP・MARKS / R4 = LAYOUT(配置の記録)。

## AI 対戦(ユーザー指示: 対戦形式より先に AI 対戦。ルールは基本 + 3ファウル負け、強さ3段階、ブレイクは交互)
- タイトル画面(仮。ユーザー指示: 後で正式なものを入れる予定なので最小限): `scripts/ui/title_screen.gd`(Main の TitleScreen、CanvasLayer。中身はスクリプトで組み立てる)。起動時に出し、PRACTICE か VS CPU(強さ EASY / NORMAL / HARD を選ぶ。`GameSettings.ai_level`、`[game]` に保存)を選ぶ。出している間は `get_tree().paused`。SETTINGS の GAME タブの TITLE SCREEN(OPEN)からも出せる(対戦は捨てる)。テスト(`-s` でスクリプトを実行し SceneTree にスクリプトがあるとき)は出さずに練習で始める(既存のテストのため)。
- 進行 `scripts/gameplay/match_manager.gd`(Main の MatchManager): モード PRACTICE / VS_AI、手番 `current`(0 = プレイヤー、1 = AI)、得点(取ったラックの数)、続けてのファウル `foul_streaks`、ブレイクする人 `breaker`(最初はプレイヤー、ラックごとに交互)、決着 `rack_over`。`is_ai_turn()` / `is_human_turn()`(REFRAIN モード中は常にプレイヤー)。練習のときは従来どおり(手番なし)。
- ルール(Rule Manager。`NineBallRules.turn_result` / `loses_by_fouls`): ファウルなしで的球を1つ以上落とせば続けて打つ、それ以外は交代。9番を正しく落とせば勝ち(ブレイク・コンビネーションも)。ファウル中に9番が落ちたら台に戻す(`GameManager.respot_ball`: フットスポット、空いていなければフットレール側へ)。ほかの的球は落ちたまま。3回続けてファウルしたらそのラックは負け。ファウルの後は相手が手球を動かせる(従来の処理)。プッシュアウト・ブレイクの条件(4球がクッションへ)は入れていない。落ちた的球は `NineBallRules.pocketed_ids`(`GameManager.last_pocketed_ids`)。
- AI `scripts/gameplay/ai_player.gd`(Main の AiPlayer)と `ai_shot_planner.gd`: AI の番になると、考える → 構えを見せる(`aim_requested`、UI が照準・撞点・キューを合わせ3Dの視点をキューの後ろへ)→ 打つ(`shot_requested`、UI のストローク → Shot Controller)。AI も ShotData を渡すだけで物理を直接動かさない。考える時間は毎回5〜7秒からランダム(`think_seconds_range`。計算が早く終わってもそこまで待つ)、最長10秒(`max_think_seconds`。ユーザー指示。下の「考える時間」)。構えは0.9秒。テストでは考える時間を0.7秒にする。
  - 考え方(ユーザー指示: 考える時間を減らしつつファウルを避け、やさしいショットを確実に入れる。シュートよりタッチ(狙う球に正しく当てる)を優先): 盤面を写した見えない物理世界(AiPlayer の子の BilliardPhysicsWorld)で候補を実際に打ち、点を付けて選ぶ。段階(`AiShotPlanner.Stage`): ① EASY_POT: 塞がれていないポケットをゴーストボールの幾何でやさしい順に並べ、届く強さ・撞点の中心で1本ずつ打つ。入ったらすぐ照準を左右にずらして2本打ち直し(確かめ。ずらし幅は照準の誤差の2倍か robust_deg の大きいほう)、ずらしても入れば「確実に入る」として残りのポケットは試さない。② POSITION: そのポケットだけで撞点の縦と強さを変えて次の位置を比べる(確実なものが無くても、確かめでファウルにならず片側で入る「ほぼ入る」ポケットがあればそれで)。③ RICH: 次の狙いやすさが `RICH_QUALITY` 0.5 未満のときだけ、撞点の縦横(横回転を含む)と強さの組み合わせ。④ TOUCH: 確実に入るポケットが無いときだけ。正面・薄め・クッション1回・道が塞がれていればジャンプで正面、塞がれたポケットはジャンプ、届かなかったポケットは強めに、どれも入らなければ狙いやすいポケットで強さと撞点の縦を変えたもの。⑤ RESCUE: 正しく当たるショットがまだ無いときだけ。クッション1回の当て先を左右にずらしたもの・クッション2回・ジャンプの全部の組み合わせ・全周32方向。⑥ VERIFY: 確かめていない正しいショットのうち、確かめ済みの最良より点が高いものを順に確かめる(`robust_checks` 回まで)。選び方は `touch_rank`: 確かめてもファウルにならない > 確かめていない正しいショット > ファウル、同じ段階の中で点の高いもの。ジャンプは跳ぶ軌道を式で求め、手前の球の上を越えて的球の手前に着くか、浮いたまま低い高さで的球に当たる強さと角度だけを試す(`_jump_candidates`。同じくらいの点なら普通のショット `JUMP_PENALTY`)。点: ファウル -100、9番 1000、的球を落とす 100 + 次の位置の良さ、落とさなければ相手の狙いにくさ(守り)。
  - 考える時間(ユーザー指示: 端末によって速さが違うので十分な時間を見積もる。最長10秒): 1本試すのにかかった実際の時間(フレームの合間を含む)を測り、残りの見込みの本数(`estimate_remaining`)から終わる時刻を見積もる(`AiPlayer._update_think_estimate`)。上限までに終わらない見込みなら1フレームに使う時間を10ms(`THINK_BUDGET_USEC`)から最大25msまで増やし、確かめの見込みの時間 × 1.4 だけ上限より前に残りの候補を捨てて確かめへ進む(`wrap_up`。正しく当たるショットがまだ無ければ当てる候補へ)。ネイティブで考える計算は HARD で平均約0.5秒・最大約2秒、Web はその約10倍の見込み(Web での実際の待ち時間は未確認)。
  - 強さ(`AiPlayer.PARAMS`、暫定。ユーザー指示で強くした): 照準の誤差(標準偏差)EASY 0.8° / NORMAL 0.28° / HARD 0.15°、ジャンプを試す数(EASY は使わない)、試す候補の数、次の位置・守りを考えるか、確かめの数、ブレイクの強さ(160 / 185 / 200%)、ファウルの後に手球の置き場所を選ぶか(NORMAL・HARD。狙う球をポケットへまっすぐ近く入れられる位置)。ブレイクは下の「AI のブレイク」。AI は PLAY(ブレイクは BREAK、塞がれたときは JUMP)を使う。横回転は第3段階だけ使い、マッセは使わない。
  - AI のブレイク(ユーザー指示: 複数の打ち方から、プレイヤーが直前に打ったブレイクとは別の打ち方を選ぶ): `AiPlayer.BREAK_PATTERNS` の6通り(CENTER・CENTER DRAW(引き)・QUARTER TOP / BOTTOM(短い辺の1/4)・SIDE TOP / BOTTOM(縁の近く))。手球はヘッドストリング上に置き、1番の正面を BREAK キューで撞く。プレイヤーのブレイクの手球の位置(`MatchManager.last_human_break_position`、REFRAIN 中は数えない)を上・中央・下の区分(`AiPlayer.break_zone`、短い辺の 0.4 / 0.6 で分ける)にし、違う区分の打ち方からランダムに選ぶ。プレイヤーがまだブレイクしていなければ全部から。どの打ち方も1番に最初に当たり、8ラックでスクラッチなし、入る的球は平均0〜0.6個(`tests/ai_match.gd` の表)。
  - AI はラックを組み直したとき・手番が替わったときに、考え途中・構え途中のショットを捨てる(古い狙いで打たないように)。
  - `tests/ai_match.gd` のランダムな60盤面(的球3〜9個。決めたショットを照準の誤差を変えて8回ずつ打つ): 入る EASY 22% / NORMAL 47% / HARD 63%、当てられない(最初に違う球・空振り)EASY 11% / NORMAL 2.5% / HARD 1.2%、考える本数 NORMAL 20 / HARD 28(前の版は入る 23 / 52 / 64%、当てられない 14 / 3.1 / 3.3%、本数 23 / 33)。手前を塞がれた盤面30で、HARD は正しく当てたのが26・入ったのが26(前は23・19)、NORMAL は24・18(前は22・7)。遅い端末のつもりで30本で時間切れにしても、入る・当てられない割合はほぼ同じ。
- UI(`ui_controller.gd`): AI の番はプレイヤーの操作(照準・撞点・キュー・手球を動かす・SHOOT)が効かない(`_player_can_shoot`、`_can_change_cue` など)。プレイヤーの撞点・キューの角度・キューは AI の番の間だけ預かって戻す(`_human_ui`)。対戦中は R・MOVE CUE BALL・REFRAIN は使えない(ユーザー指示: 対戦中の試し打ちをなくし、ラックの決着後の振り返りにする。REFRAIN ボタンは押せず、Backspace も効かず、チュートリアルの明滅もしない。下の「ラックの振り返り」)。チュートリアルは AI のショットを見ない。AI の構え・ショットの撞点は SPIN の図に出る(`tests/ai_match.gd` で打った撞点と図が一致するか確かめる)。3D表示中は AI の番の間(考える〜打った球が止まるまで)、設定によらず2Dのマップを隠す(ユーザー指示)。
- 表示 `scripts/ui/match_hud.gd`(読み取るだけ): 題の枠に「YOU 0 - 0 CPU」、その下に手番(AI の番は桃色の枠、考え中の表示、続けてのファウルの回数。2回で文字が明滅)、決着したら画面中央に勝ち負けと理由。クリック / Enter で次のラック。
- 確認: `tests/ai_match.gd`(手番の判定の表、AI のブレイクの打ち方ごとの結果と選び方、AI の成功率と考える時間、手球の置き場所、main.tscn での流れ: プレイヤーの番に AI が打たない・交代・AI が打つ・9番を戻す・3ファウル負け・ブレイクが交互・9番で勝ち・対戦中は REFRAIN を使えない・振り返りの記録と分析と画面・プレイヤーが中央からブレイクしたら AI は別の区分から・塞がれた盤面で AI が JUMP キューで跳ぶ・AI どうしで3ラック最後まで)。
- 今後: 2人で交代の対戦、ネット対戦(サーバーが要る)、プッシュアウト。

## ラックの振り返り(ユーザー指示: CPU 対戦では REFRAIN の代わりに、ラックの決着後に試合を振り返る。改善の余地のあるショットを3つまで選び、別の選択肢を数パターン見せる)
- 段階: ① 記録・3本の選び方・振り返りの画面(済み)→ ② 別の打ち方(済み。下の「別の打ち方」)(数パターン。参考にする考え方: 戦略を立てる = チャンスから逆算・トラブル・スキャン・ゆとりのあるポジショニング、ショットを設計する = 接点のイメージング・90度ベースのライン・自分にできそうな動き)とその軌跡 → ③ TRY でその盤面から練習(済み。下の「TRY」)。段階ごとにユーザーが確認する。
- 記録と分析 `scripts/gameplay/match_review.gd`(Main の MatchReview): AI 対戦のラックのショット(AI のも)を、打つ前の盤面・ShotData・ファウル・落ちた球・軌跡で記録する(ラックを組むと捨てる)。プレイヤーのショット(ブレイクを除く)を1本ずつ、見えない物理世界で分析する: 実際のショットを打って点を付け(`AiShotPlanner.start_single`)、同じ盤面で AI(HARD の値)が選ぶ最良のショットの点(`effective_score`)と比べる。点の差 `gap` が `MIN_GAP`(30、暫定)以上のものから、差の大きい順に3本(`picks()`、ラックの中の順に並べる)。
  - 種類 `MatchReview.Kind`: FOUL(ファウル)/ MISSED_POT(入らなかったが入れるショットがあった)/ POSITION(入ったが次の位置が悪い。位置だけの差は最大50点なので大きく悪いときだけ)/ SAFETY(どちらも入らないが、もっと良い守りがあった)。
  - 分析は対戦の途中から1フレーム4ms ずつ進める(AI が考えている間は休む)。振り返りの画面を開いている間は急ぐ(20ms、`rush`。画面はゲームを止めるので MatchReview は `PROCESS_MODE_ALWAYS`)。1本の分析はネイティブで約0.2秒。
- 画面 `scripts/ui/review_panel.gd` + `scenes/ui/review_panel.tscn`(ModalPanel)と小さな台 `scripts/ui/review_table_view.gd`: 決着の表示(MatchHud)の REVIEW ボタン / V キーで開く(`UIController.open_review`、ラックが決着しているときだけ)。1本ずつページ(左右の矢印・←→キー): 何本目か、小さな台に打つ前の盤面(狙う球に輪)と実際の軌跡、何が起きたか、種類ごとの題と解説(英語2行)。分析中は「ANALYZING... 終わった数/本数」、選ぶものが無ければ「大きなミスはなかった」。
- 別の打ち方(②): 分析で AI が試した候補(`AiShotPlanner.results()`)から、考え方 `MatchReview.Pattern` ごとに当てはまる最良のものを選ぶ(`choose_options`)。正しく当たり(確かめでファウルにならない)、実際のショットより5点以上高いものだけ。似たショット(照準3°・強さ0.2・撞点0.3以内)は1本だけ。改善の種類ごとに見せる順(`PATTERN_ORDER`、足りなければ残りの考え方)で3本まで:
  - FOUL: 接点のイメージング → 自分にできそうな動き → トラブル・スキャン。MISSED_POT: 接点 → ゆとり → チャンスから逆算。POSITION: チャンス → 90度ベース → ゆとり。SAFETY: トラブル → 自分にできそう → 接点。
  - 当てはめ方(暫定): チャンスから逆算 = 入るショットで点(次の位置)が最高。ゆとりのあるポジショニング = 入り、確かめ(照準をずらした打ち直し)の最悪の点が最高。接点のイメージング = 撞点が中心の PLAY。90度ベースのライン = 入り、撞点の縦が ±0.35 以内(効き約0.12以下)。トラブル・スキャン = 入らない守りで点が最高。自分にできそうな動き = PLAY・強さ80%以下・横回転なし・縦 ±0.5 以内で、確かめ済みを優先。
  - 選んだ打ち方と実際のショットを見えない台でもう一度打ち、軌跡と、手球が最初に当たった位置・球を求める(`simulate`。最長12秒)。
  - 画面(窓は 900×500): 左に小さな台、右にあなたのショット(強さ・撞点・何が起きたか・改善の種類)、下に考え方の名前のタブ(YOUR SHOT と3本まで)と、選んだ打ち方の強さ・撞点・照準の違い(あなたより右・左へ何度)・結果(入る / 先に当たる、次のショットの狙いやすさ: 次の狙いやすさ 0.6 以上 SIMPLE、0.3 以上 MODERATE、それ未満 TOUGH)・考え方の解説(英語2行)。台には選んだ打ち方の軌跡を明るく、実際の軌跡を薄く描き、手球が最初に当たった位置に白い輪(ゴーストボール)、球どうしの接点にオレンジの点。
- TRY(③): 振り返りの画面の TRY ボタンで、今のページのショットを打つ前の盤面から REFRAIN の練習に入る(`UIController._on_review_try` → `RefrainManager.enter_review`。ラックの決着後だけ)。
  - タイムラインはそのショット1本(打つ前 → 実際の結果)から始まる(`review_mode`。本番の履歴は使わず残す)。左右の矢印・REPLAY(あなたの実際のショットを打ち直す)・TRAIL は通常の REFRAIN と同じ。REFRAIN メニューの本番のショットは選べない。対戦中なので APPLY・R は効かない。練習のショットは得点・手番・振り返りの記録に入らない。
  - 最初の盤面では、選んでいる別の打ち方の照準・撞点・キュー・角度にする(YOUR SHOT ならあなたのショットのまま。強さはゲージで撃つ)。左矢印で最初の盤面に戻っても同じ。画面上に練習する打ち方の枠(MatchHud の `set_try_hint`: 「TRY: 考え方の名前」と強さ・撞点)を出し、決着の表示は隠す。
  - 練習の枠の BACK TO REVIEW ボタン(`MatchHud.try_back_requested`)か、REFRAIN メニューの EXIT REFRAIN で決着した盤面に戻り、振り返りの同じページ・タブを開き直す(`_return_to_review`)。ユーザー指示: 戻る場所がわかりにくかったのでボタンを足した。
- 確認: `tests/ai_match.gd`(ファウルを記録して FOUL として選ぶ・決着前は開かない・決着後に画面に出る・種類の判定・別の打ち方に軌跡があり1番に当たる・選び方の表・TRY で盤面と照準・撞点がそろう・練習は数えない・戻ると振り返りに戻る)、`tests/localization.gd`(種類と考え方の文をすべて日本語で出して枠に収まるか)、`tests/capture_screens.gd` の `screen_review*.png`。

## 言語(ユーザー指示: 日本語版との切り替え)
- SETTINGS の GAME タブの LANGUAGE(ENGLISH / 日本語。`GameSettings.language` "en" / "ja"、既定 "en"、`[game]` に保存)。反映は `scripts/settings/localization.gd`(`GameSettings.apply_engine` から。`TranslationServer.set_locale` と見出しのフォント)。
- 訳は `assets/i18n/ja.po`(project.godot の `internationalization/locale/translations`)。msgid は英語の表記そのもの。Label・Button の文字は Godot が自動で訳す(text が msgid と一致するとき)ので、シーンやスクリプトの英語はそのまま書く。数値を入れる文字は書式を先に訳す(`tr("REPLAY %d/%d") % [...]`)。キューの名前(PLAY など)・ファウルの名前も `tr`(ファウルの表示は `UIController._foul_message`)。
- 文字を足すときは ja.po にも足す。日本語は全角が 16px(半角2文字分)なので、枠に収まるよう改行を入れる(ADVICE は1行23字、設定の説明は32字まで)。
- 確認: `tests/localization.gd`(日本語にして各画面・ADVICE の全文を開き、訳されていない英語と枠からのはみ出しを調べ、英語に戻せることを確かめる)、`tests/capture_screens.gd -- ja`(`build/screen_ja_*.png`)。Web 版の pck に ja.po が入ることを確認済み。クレジットは英語のまま。

## チュートリアル(ユーザー指示: ビリヤードを始めたての人向け。今は REFRAIN ボタンの明滅だけ。案内の中身は今後)
- `scripts/gameplay/tutorial_advisor.gd`(Main の TutorialAdvisor)。本番のショットが終わるたびに、案内の理由 `reasons` を求める(REFRAIN モード中のショットは見ない)。次の本番のショットを打つと消え、R でも消える。明滅させる案内が新しく出るたびに `serial` が進む(`should_blink`)。盤面と結果を読むだけで、物理・ルールは変えない(ファウルは Rule Manager の結果を使う)。
  - 打ったショットについて:
    - NO_POCKET: ブレイク以外で的球が1つも落ちなかった。
    - TOO_STRONG: ブレイク以外で的球が落ちず、どれかの球が台の長い辺の0.9倍以上転がった(`TOO_STRONG_LENGTHS`。道のりは `BilliardPhysicsWorld.stepped` ごとに足す)。手球だけを打つと PLAY 100% で約0.7、125% で約1.0、BREAK 200% で約3.0。
    - WEAK_BREAK: ブレイクの評価が WEAK(下)。ブレイクでは NO_POCKET・TOO_STRONG は出さない。REFRAIN の明滅はしない(ユーザー指示: ブレイクの案内は REFRAIN を使わない。`NO_BLINK_REASONS`)。
    - ファウルは種類ごとに区別する(ユーザー指示): SCRATCH(手球が落ちた)・WRONG_FIRST(最初に違う球へ当てた)・NO_CONTACT(どの的球にも当たらなかった)。
  - 止まった後の盤面(次のショット)について。手球を動かせる状態(ファウルの後)では出さない:
    - BLOCKED_PATH: 手球から狙う球(最小番号)への当て方(ゴーストボールの位置を ±75° に31通り)の半分以上(`BLOCKED_FRACTION`)が、ほかの球に遮られている(まっすぐの経路のみ。クッションは見ない)。
    - RAIL_STRAIGHT: 狙う球がレールに沿っていて(球の端からクッションまで半径以内)、手球がそのレールにほぼ垂直(20°以内)で遠い(台の短い辺の半分以上)。
    - THIN_CUT: どのポケット(口の中央)へ入れるにも、カットの角度が70°以上(`THIN_CUT_DEG`、`best_cut_angle`。途中の球・ツノは見ない)。
  - 理由は重なることがある(RAIL_STRAIGHT のときは THIN_CUT も出やすい)。どれを案内するかは今後の表示側で決める。数値はすべて暫定。
  - クッションに張り付いた手球の案内は入れない(ユーザー指示: 一旦不要)。打ち方の基本は別の方法で導入する(ユーザー指示)。
- ブレイクの評価 `scripts/gameplay/break_evaluator.gd`(ユーザー指示: 簡単な評価): 盤上の的球がラックの中心から離れた平均距離(球の直径単位。落ちた球は満点の距離として数える)と落ちた数から 0〜100 点、WEAK(35未満)/ FAIR / GOOD(60以上)。直前のブレイクの評価は `TutorialAdvisor.last_break`。画面にはまだ出していない。
  - 目安(`tests/tutorial_advice.gd` の表、ラック8種): BREAK 200% は 47〜85(WEAK なし)、160% は 31〜48、120% は半分が WEAK、BREAK 80%・PLAY 125% 以下はほぼ WEAK。
- REFRAIN 画面の ADVICE(ユーザー指示: ミスのジャンル分けと解説。簡易版で、後で設計し直す): 直前の本番のショットの理由を、ジャンル(FOUL / POCKETING / SPEED / POSITION。BREAK は REFRAIN に出さない)・題・解説(英語3行まで)で1つずつ出し、複数あれば左右の矢印でページをめくる。ファウルを先に出す。文とジャンルは `scripts/ui/tutorial_hints.gd`、表示は `RefrainPanel.set_advice`(行はスクリプトで組み立てる。窓は縦に広げた)。チュートリアル OFF なら案内は出さず、その旨を出す。
- オン/オフ: SETTINGS の GAME タブの TUTORIAL(`GameSettings.tutorial_mode`、既定ON、`[game]` に保存)。案内を出すかの判定は `TutorialAdvisor.is_enabled()` に集める(今後ストーリーが入ったら、最初の試合だけ特別にする判定をここに足す)。OFF でも理由は求める(表示側が見ない)。
- 確認: `tests/tutorial_advice.gd`(ブレイクの評価の表、強すぎるの目安の表、作った盤面での各理由、ゲームの中で弱いブレイクだけでは明滅しない・ほかの理由で明滅・開くと止まる・OFF なら明滅しない)。

## 効果音(ユーザー指示: 球の音とUIの音。爽快感のあるリアルな音にしたいのでフリー音源。BGMはなし)
- 音のファイルは `assets/audio/sfx/`(CC0 のフリー音源。出典は `assets/audio/CREDITS.md`)。
  - 球の音: itch.io「Pool And Billiards SFX Pack」(SURAJ KISPOTTA)。ball_1〜5(球どうし)・cushion_1〜3・cue_1〜4(撞く)・pocket_1。
  - UIの音: Kenney「Interface Sounds」。click・toggle・gauge_start・cancel・foul。
  - ユーザーが選んだ Freesound の録音(ユーザー指示: キューの持ち替えは電子音でなく重厚な物質音に):
    - cue_swap_1〜3: 木のキューどうしが当たる音(0ms)→ キューを台に置く重い音(約170ms、見た目が替わる時点)→ チョークを短くひねる音(約300ms、小さく)を重ねたもの(`CUE_SWAP_DURATION` 0.36秒に合わせた)。
    - break_1: 実際のブレイクの録音。ショットの最初の球どうしの当たりが `BREAK_SOUND_MIN_SPEED`(650px/s)以上のときだけ、通常の当たりの音に重ねる(BREAK 160% 以上なら鳴り、PLAY 125% では鳴らない)。
    - ball_6・cue_5: 467054(pool ball hit)から切り出し。**CC BY 3.0 なのでクレジット必須**(CREDITS.md と README に記載済み。消さない)。他は CC0。
  - 元の音源から、頭の無音を詰め・2回目の当たり(元の ball_3/4・shoot は約80ms後にもう1回鳴る)と余韻の末尾を切り・モノラル16bit・ピーク -1dB に揃えた。元の ball_collide_ball_6(低い音)は使わない。インポートは既定(QOA 圧縮)。
  - 名前_1, 名前_2 … と複数あれば、鳴らすたびに前回と違うものを選ぶ。ファイルが無い音は `scripts/audio/sound_synth.gd` の合成音で鳴らす(予備)。
- 鳴らすのは `scripts/audio/sound_manager.gd`(Main の SoundManager、`PROCESS_MODE_ALWAYS`)。表示側と同じく読み取るだけで、物理・ルールは変えない。
  - 物理の通知(音用。ルールは使わない): `BilliardPhysicsWorld.ball_hit(a, b, 近づく速さ)`・`cushion_hit(id, 反射で変わった速度の大きさ)`(`CUSHION_HIT_MIN_SPEED` 8px/s 未満は出さない)・`pocket_entered(id, 落ちる直前の速さ)`。音量は速さに応じる(`BALL_FULL_SPEED` などで最大、^0.6 の曲線)。音程も強さで変える(弱い 1.08 倍 → 強い 0.93 倍、±4% ばらつき)。
  - 撞く音は `ShotController.shot_fired`(強さで音量と音程)、ファウルは `GameManager.shot_evaluated`。UI は `UIController.charge_started` / `charge_cancelled` / `cue_swapped`。GameUI の下のボタンは自動でクリック音(toggle_mode のボタンは toggle)。SHOOT・CUE ボタンは別の音があるので鳴らさない。
  - 同時に16音まで。同じ音は `MIN_INTERVAL`(25ms)以内なら前より大きいときだけ鳴らす(ブレイク対策)。
- 音量: SETTINGS の SOUND タブのつまみ(`GameSettings.master_volume` 既定80 / `sfx_volume` 100 / `bgm_volume` 70)。音量 = つまみの位置の2乗(`volume_gain`)。バスは `default_bus_layout.tres`(Master の下に SFX と BGM)。効果音は SFX バスで鳴らす。BGM はまだ無い(つまみとバスだけ先に用意。追加するときは BGM バスで鳴らす)。以前の4段階の設定は、同じ音量になるつまみの位置へ読み替える。つまみを離すと確認の音が鳴る。
- 聞こえ方は実機で未確認(波形の解析とヘッドレスで読み込み・発音の確認のみ)。試聴用に全部の音を並べた WAV を `build/sound_preview.wav` に書き出せる(git に入れない)。

## 軽量化(ユーザー指示: 動作をなるべく変えずに軽く)
- 測り方の目安(M2、ネイティブ): 1フレーム 1.5〜1.9ms、停止中のスクリプト全体 0.1ms。重いのはボールが動いている間の物理(ブレイク直後は1刻み最大約2ms。Web は GDScript がさらに遅い)。
- 結果を変えずに軽くしたもの:
  - ポケット判定(`physics_world.gd` の `_check_pocket`): `PocketShape.should_drop` と同じ式を、配列に写した値でその場で計算する(関数呼び出しが物理の半分以上を占めていた)。摩擦の後の2回目の判定は、縁から落ちうる遅い球だけ見る(摩擦は位置を変えないため)。決まった乱数の200ショットで止まった状態が完全に一致し、物理は約2倍速くなった(physics_soak 18.2秒 → 9.4秒)。
  - 3Dでマップが完全に消えている間は、2Dの台(Table)を非表示にして描かない(見えないのにボールを毎フレーム描き直していた。表示に戻ると今の状態で描き直される)。
  - 3D画面の番号タグ(`BallTagOverlay3D`)は、何も出していない間は描き直さない。
- 軽量化の設定(SETTINGS の PERFORMANCE): FRAME RATE LIMIT(上限なし / 60 / 30。`Engine.max_fps`。物理は固定刻みなので結果は同じ)、MAP REFRESH(FULL / HALF。HALF は3Dのマップを1フレームおきに描き直す)。3D画面はもともと低い解像度(960×399。縮尺1.0では640×266)なので、解像度を下げる設定は置いていない(軽くならず見た目だけ粗くなるため)。

## Web版(GitHub Pages)(ユーザー指示)
- 書き出し設定は `export_presets.cfg` の「Web」(出力 `build/web/index.html`。`build/` は git に入れない)。スレッドなし(`variant/thread_support=false`)なので、GitHub Pages のように COOP/COEP ヘッダーを付けられない場所でも動く。PWA はオフ(キャッシュで更新が遅れるのを避ける)。`tests/` と `documents/` は書き出さない。
- 自動公開: `.github/workflows/pages.yml`。main に push すると、Linux の Godot(`GODOT_VERSION`、ローカルと合わせる)で書き出して GitHub Pages に公開する。Godot と書き出しテンプレート(Web 用だけ)はキャッシュする。テストは CI では流さない(テストは失敗しても終了コードが 0 のため)。
  - 初回だけ、リポジトリの Settings → Pages → Source を「GitHub Actions」にする。
- Godot の用意は `.github/actions/setup-godot`(Linux の Godot と、指定したテンプレートだけを取り出してキャッシュ)。pages.yml と release.yml が共有する。
- 古いバージョンを残す(ユーザー指示): `v*` のタグ(例 `git tag v0.1 && git push origin v0.1`)を push すると `.github/workflows/release.yml` が Web・macOS・Windows を書き出し、GitHub の Releases に `GalaxyBilliards-<タグ>-web/macos/windows.zip` を添付する。説明文は `.github/release/NOTES.md`、Web 版の zip にはローカルサーバーでの遊び方(`.github/release/PLAY_WEB_VERSION.txt`)を同梱する。Mac / Windows のアプリのバージョンはタグから入れる(CI の中だけ export_presets.cfg を書き換える)。
  - 書き出し設定: 「macOS」(universal、Apple の署名なし・アドホック署名(built-in)、`build/macos/GalaxyBilliards.zip`)、「Windows」(x86_64、pck を exe に埋め込む、rcedit を使わない `modify_resources=false`、`build/windows/GalaxyBilliards.exe`)。Mac は初回に右クリック →「開く」、Windows は SmartScreen の警告が出る。
  - ローカルでの確認: macOS(約60MB、universal x86_64+arm64、アドホック署名)と Windows(約110MB)を書き出せた。Mac 版は Apple M2 で起動してエラーなく終了した(画面の見た目は未確認)。Windows 版は起動未確認。テンプレートは CI と同じもの(macos.zip、windows_release_x86_64.exe だけ)で書き出せる。
  - macOS(universal / arm64)の書き出しには `rendering/textures/vram_compression/import_etc2_astc=true` が必要(project.godot で有効化済み。ドット絵は VRAM 圧縮を使わないので見た目は変わらない)。
- ローカルで書き出す: `<Godot> --headless --path . --export-release "Web" build/web/index.html`。`build/` には `.gdignore` を置く(無いと試聴用の WAV などが取り込まれ、ローカルの書き出しに入る)。確かめるときは `build/web` を HTTP で配信して開く(ファイルを直接開くと動かない)。
- ブラウザでの確認(ローカル): 起動・ブレイク・ファウル後の手球・キューの自動切り替えが動き、コンソールにエラーなし。キュー操作モードのマウス固定(ポインタロック)・ピンチ・Cmd/Alt キーはブラウザ側の挙動に左右されるので未確認。
