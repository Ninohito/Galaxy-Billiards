class_name UIController
extends CanvasLayer
## UI Controller: AIM・SPIN・POWER・SHOOT・SHOT PREVIEW の入力と表示を担当する。
## UIは物理を直接操作しない。ショットでは ShotData を作り、Shot Controller に渡すだけ。
##
## 操作:
##   AIM    : 台の上でカーソルを動かすと照準が追従。台をクリックで方向を固定/解除。
##            固定中はマウスホイールで0.5度ずつ微調整。
##   ASSIST : ゴーストボールと分離角の表示をオン/オフ(照準線そのものは常に表示)。
##   SPIN   : 円をクリック/ドラッグで撞点を指定。右クリックで中心に戻す。
##   POWER  : SHOOT(または Enter)でゲージが動き出す。クリック(または Enter)で止めて、その強さで即発射。
##            ゲージは 0〜200% を往復し、高い値ほど速く動く。右クリック・Esc・ESC: CANCEL ボタンのクリックで中止。
##            ゲージ中は照準を固定する。
##   CUE    : POWER モジュールの CUE ボタン(または 1/2/3 キー)でキューを PLAY / BREAK / JUMP(仮)に切り替える。
##            BREAK は初速が高く、180%以上でさらに強くなる(CueType)。ゲージ・ストローク中は変えられない。
##            強さの上限: PLAY 125%(既定。POWERバーをドラッグして5%刻みで変えられる)、JUMP 200%、BREAK 200%。
##            ゲージは常に 0〜200% を動き、上限を超えた分は暗く表示され、撃つ強さは上限で頭打ちになる。
##            ラックを組んだとき(ブレイク)は BREAK キューを選んだ状態にし、ブレイクの球が止まったら自動で PLAY に戻す。
##   手球を動かす: 手球の周りに黄緑のリングが出ている間(ブレイク・ファウルの後・SETTINGS の MOVE CUE BALL)、
##            手球をクリックすると持ち上がってカーソルに付いてくる。もう一度クリック(または Esc)で置く(2D・3Dとも)。
##            置ける位置かどうかは GameManager が判定する(ブレイクはヘッドストリングより手前だけ)。持っている間は打てない。
##   REFRAIN : REFRAIN ボタン(本番では Backspace でも)でメニュー。1〜3つ前のショットを選ぶと REFRAIN モード(練習場)。
##            モード中は REFRAIN の UI が青くなり、ボタンの下にタイムラインの左右の矢印(←→ / Backspace)・REPLAY・APPLY・TRAIL などが出る。
##            EXIT REFRAIN で本番の盤面と UI の状態に戻る。モード中は R(ラックの組み直し)は効かない。
##            本番の2回目のショットの後、REFRAIN をまだ開いていなければ REFRAIN ボタンが弱く明滅する。
##   R キー : ボールを初期配置に戻す(簡易リセット。正式なリセットは Milestone 5)。
##   TAB / VIEWボタン : 主画面を 2D(俯瞰)と 3D(プレイヤー目線)で入れ替える(ViewModeController)。
##
## 3D表示のとき(2つのモード):
##   視点モード(既定):
##     右ドラッグ / 中ボタンドラッグ / トラックパッド2本指 : 手球を中心に視点を回す(左右=回り込み、上下=視点の高さ)。
##     ホイール : 視点の高さ(左右スクロールは回り込み)。↑↓ : 視点の高さ。C : キューの真後ろに戻す。
##   拡大・縮小(どちらのモードでも): トラックパッドのピンチ / Ctrl(Cmd)+ホイール / + - キー。俯瞰には効かない。
##     台の上をクリック : キュー操作モードへ(AIMモジュールがオレンジ色になり、CUE と表示)。台の外のクリックでは入らない。
##     カーソルを合わせた的球には番号タグと NEXT を表示する(BallHover / BallTagOverlay3D、不透明度80%)。
##   キュー操作モード(マウスは画面に固定、カーソルは消える。感度は以前の半分):
##     マウス移動              : 左右 = 手球を中心にキューを回す(照準)。上下は何もしない(撞点がずれないように)。
##     ドラッグ(左ボタン)      : キューを平行移動 = 撞点(SPIN)を上下左右にずらす。SPINの円と連動。
##     中ボタンドラッグ / 2本指 : ブリッジ(アーチ)をキューの中央に置いたつもりで、そこを支点にキューを回す。
##                                手元を右へ→先端は左へ(照準と左右の撞点が変わる)、手元を上へ→先端は下へ。
##     ホイール : 照準の0.5度微調整。Alt(Option) : すべて1/4の細かさ。クリック / Esc : 視点モードへ戻る。
##     右ドラッグ / 矢印キー : 視点を動かす。SETTINGS の CUE CAMERA ASSIST が ON(既定)なら、入ると視点がキューの
##                             真後ろへ戻り、視点は感度0.1倍・狭い範囲だけ動き、離すとゆっくりまっすぐの目線へ戻る。
##   Shift を押している間 : 俯瞰(台全体を前から見る)。中ボタンドラッグ / 2本指 / ホイールで台の周りを回れる。
##   ショットの後、ボールが止まると視点は新しい手球の真後ろへ戻る(高さは保つ)。
##   MAP ボタン(AIMモジュール) : 2Dの台全体を補色で画面に重ねる表示のオン/オフ。
##   キューは構えている間はワイヤーフレーム、SHOOT を押した後(ゲージ・ストローク中)は通常の表示。
##   ショットの後(ボールが動いている間)は自動で俯瞰になる(手前側の長レール沿いから台全体を映す)。SETTINGS でオン/オフ。
##
## AI 対戦(MatchManager / AiPlayer): AI の番ではプレイヤーは打てない(照準・撞点・キュー・手球を動かす操作も効かない)。
##   AI は aim_requested で構え(照準・撞点・キュー)を見せ、shot_requested でストロークを始めるよう頼む(打つのは Shot Controller)。
##   プレイヤーの撞点・キューの角度・キューは、AI の番の間だけ預かって戻す。対戦中は R・MOVE CUE BALL・REFRAIN の APPLY は効かない。
##   得点・手番・ラックの決着の表示は MatchHud。
##
## 画面上部: 歯車ボタン = SETTINGS 画面、REFRAIN ボタン = REFRAIN 画面(中身は今後)。開いている間はゲームを一時停止。
##
## SPIN の矢印ボタン : 撞点の X・Y を SPIN_BUTTON_STEP ずつ増減(2D・3Dとも)。WASD キーで撞点の上下左右(SPIN_KEY_STEP)。
## キューの角度 : E(立てる)/ Q(寝かせる)キー、ANGLE の図の矢印ボタン、キュー操作モードの中ボタンの上下ドラッグ(PLAY・JUMP。BREAK は立てられない)。

## 照準が動くために必要な、手球からカーソルまでの最小距離(px)。

## パワーゲージが動き出した / 中止された(音など表示側の読み取り用)。
signal charge_started
signal charge_cancelled
## キューを持ち替えた(音など表示側の読み取り用)。
signal cue_swapped(kind: CueType.Kind)

const MIN_AIM_DISTANCE: float = 4.0 * TableGeometry.WORLD_SCALE
## 固定中のホイール微調整の角度(ラジアン。約0.5度)。
const AIM_FINE_STEP: float = 0.008727
## Alt(Option)を押している間の感度の倍率(Shift は俯瞰に使う)。
const FINE_FACTOR: float = 0.25
## SPIN の矢印ボタン1回あたりの撞点の増減(ユーザー指示で細かく。以前は 0.1)。
const SPIN_BUTTON_STEP: float = 0.05
## A / D キー1回(押しっぱなしで連続)で動かす撞点の左右。Alt で1/4(ユーザー指示で細かく。以前は 0.05)。
const SPIN_KEY_STEP: float = 0.025
## キュー操作モード中の AIM モジュールの色(緑の補色寄りのオレンジ)。
const CUE_MODE_BG: Color = Color(0.33, 0.14, 0.03, 1.0)
const CUE_MODE_BORDER: Color = Color(1.0, 0.6, 0.2, 1.0)
## クリックとドラッグを分ける、押している間の移動量の上限(画面px)。
const CLICK_SLOP: float = 4.0
## マウスの固定(ブラウザの Pointer Lock)は非同期で、要求してから効くまで数フレームかかることがある。
## 効くまで待つ最長の時間(秒)と、待っている間に要求し直す間隔(秒)。
const CAPTURE_TIMEOUT: float = 1.5
const CAPTURE_RETRY_INTERVAL: float = 0.4
## 固定した直後のマウス移動は、ブラウザによって大きく跳ぶことがあるので、この時間(ミリ秒)の間の大きすぎる移動は捨てる。
const CAPTURE_SETTLE_MSEC: int = 150
const CAPTURE_SPIKE_PX: float = 120.0
## 手球を持ち上げてから、マウスがこれだけ(論理解像度のpx)動いたら手球が付いてき始める。
const HOLD_START_SLOP: float = 2.0 * TableGeometry.WORLD_SCALE
## 3D視点モード: 中ボタンドラッグ1pxあたりの視点の回転(ラジアン、約0.34度)。
const ORBIT_DRAG_SENSITIVITY: float = 0.006
## 3D視点モード: ホイール1段あたりの視点の回転(ラジアン、約3度)。
const ORBIT_WHEEL_STEP: float = 0.05
## 3D: トラックパッド2本指(パンジェスチャー)の量1あたりの回転(視点 / キュー支点回転)。暫定値。
const ORBIT_PAN_SENSITIVITY: float = 0.03
const PIVOT_PAN_SENSITIVITY: float = 0.0008
## 3Dキュー操作モード: 矢印キー1回(押しっぱなしは連続)あたりの視点の回転(ラジアン。アシストON なら CameraRig3D 側でさらに0.1倍)。
const CUE_LOOK_KEY_STEP: float = 0.15
## 3Dキュー操作モード: マウス移動1pxあたりのキューの回転(ラジアン、約0.017度。以前の半分)。
const CUE_AIM_SENSITIVITY: float = 0.0003
## 3Dキュー操作モード: ドラッグ1pxあたりの撞点の移動量(撞点 -1〜1 に対して。ユーザー指示で細かく。以前は 0.004)。
const CUE_SHIFT_SENSITIVITY: float = 0.0025
## 3Dキュー操作モード: 中ボタンドラッグ1pxあたりの、支点まわりのキューの回転(ラジアン)。
## 手元が 1px あたり約0.025px(ゲーム内)動く量。支点が中央なので先端も同じだけ逆へ振れる。
const CUE_PIVOT_SENSITIVITY: float = 0.00016
## 3Dキュー操作モード: 中ボタンの上下ドラッグ1pxあたりのキューの角度の変化(度。上へドラッグで立てる)。
## 立てられないキュー(BREAK)では、上下は従来どおり支点まわりの回転(撞点Y)。
const CUE_ELEVATION_SENSITIVITY: float = 0.15
## トラックパッド2本指の上下1あたりのキューの角度の変化(度)。
const CUE_ELEVATION_PAN_SENSITIVITY: float = 0.75
## キューの角度の図(CueElevationView)の置き場所(画面右の、台(マップ)の外の列。REFRAIN のツールバーの下、POWER モジュールの上。
## ユーザー指示: 台を隠さない。以前は POWER の上で、右下のポケットにかかっていた)。
const ELEVATION_VIEW_RECT: Rect2 = Rect2(818.0, 258.0, 136.0, 140.0)
## 角度の矢印ボタン1回・E/Q キー1回(押しっぱなしで連続)で変える角度(度)。Alt で E/Q は1/4。
const ELEVATION_BUTTON_STEP_DEG: float = 5.0
const ELEVATION_KEY_STEP_DEG: float = 1.0
## 支点(ブリッジ)の位置: キュー先端からキュー全長のこの割合だけ手前。0.5 = キューの中央。
const PIVOT_POSITION_RATIO: float = 0.5
## キューを持ち替えるアニメーション: 全体の時間(秒)と、引いて戻す距離(px)。半分の時点で見た目が新しいキューになる。
const CUE_SWAP_DURATION: float = 0.36
const CUE_SWAP_PULL: float = 40.0 * TableGeometry.WORLD_SCALE

var aim_direction: Vector2 = Vector2.RIGHT
var aim_locked: bool = false
## 3D表示で、キュー操作モードか(マウスは画面に固定され、カーソルは消える)。
var mouse_aiming: bool = false
## キュー操作モードに入ってマウスの固定を待っている時間(秒)。固定できたら -1。
var _capture_wait: float = -1.0
## マウスを固定できず、カーソルを見せたままキュー操作モードを続けているか(ブラウザが固定を断ったとき)。
var cue_mode_uncaptured: bool = false
var _capture_retry: float = 0.0
## マウスの固定が効いた時刻(ミリ秒)。
var _captured_at_msec: int = 0
var assist_enabled: bool = true
var spin_x: float = 0.0
var spin_y: float = 0.0
## 最後に発射したときの強さ。まだ打っていなければ未確定。
var power: float = 0.0
## 使うキュー。
var cue_kind: CueType.Kind = CueType.Kind.PLAY
## キューごとの強さの上限(PLAY はプレイヤーが変えられる)。
var _power_limits: Dictionary = _per_cue(CueType.default_power_limit)
## キューごとの角度(度。0 = 水平)。中ボタンの上下で変える。ラックを組むと初期値(JUMP は少し立てる)に戻る。保存はしない。
var _elevations: Dictionary = _per_cue(CueType.default_elevation)
var _elevation_view: CueElevationView = null
var _elevation_buttons: Array[Button] = []
## キュー持ち替えアニメーションの経過時間(負なら動いていない)と、表示中のキュー。
## 次のショットがブレイク(ラックを組んでから最初のショット)か。
var _is_break_shot: bool = false
## ブレイクが終わり、PLAYキューへ戻すのを待っているか(ストロークの演出が終わってから替える)。
var _return_to_play_cue: bool = false
var _cue_swap_time: float = -1.0
var _shown_cue_kind: CueType.Kind = CueType.Kind.PLAY

var _power_known: bool = false
var _locked_before_charge: bool = false
## 3Dで左ボタンを押している最中か(押したのが盤面上=どのUIにも取られていないときだけ true)と、その間の移動量。
var _left_pressed: bool = false
var _left_drag: float = 0.0
## REFRAIN ボタンの明滅(チュートリアルの案内): TutorialAdvisor が案内の理由を出してから、REFRAIN を開くまで。
## 周期(秒)、いちばん明るいときの色、ボタンの周りに光る枠の色と太さ(px)・ボタンからの離れ(px)。
const REFRAIN_BLINK_PERIOD: float = 1.2
const REFRAIN_BLINK_COLOR: Color = Color(1.6, 1.6, 1.3, 1.0)
const REFRAIN_HALO_COLOR: Color = Color(1.0, 0.92, 0.3, 1.0)
const REFRAIN_HALO_WIDTH: int = 2
const REFRAIN_HALO_GAP: float = 2.0
## REFRAIN モード中は常に、控えめに明滅させる(モード中であることを示す)。上より遅く、弱く、枠なし。
const REFRAIN_MODE_BLINK_PERIOD: float = 2.6
const REFRAIN_MODE_BLINK_COLOR: Color = Color(1.25, 1.25, 1.25, 1.0)
## REFRAIN を開いたときの案内の番号(TutorialAdvisor.serial)。同じ案内では開いた後は明滅しない。
var _refrain_seen_serial: int = 0
var _refrain_blink_time: float = 0.0
var _refrain_halo: Panel = null
## 手球を持ち上げている最中か(手球を動かせる状態で手球をクリックすると true、もう一度クリックで置く)。
var _holding_cue: bool = false
## 持ち上げたときのカーソル位置と、カーソルの下の点から手球までのずれ(マウスを動かし始めたときに決める)。
## 持ち上げた瞬間に手球が飛ばないよう、マウスが動くまでは手球を動かさない(3Dはカメラが引くので下の点が変わる)。
var _hold_mouse_start: Vector2 = Vector2.ZERO
var _hold_offset: Variant = null
## 3D視点モードで中ボタンドラッグにより視点を回している最中か。
var _orbiting: bool = false
## Ctrl+左ドラッグ中(中ボタンドラッグとして扱う)。
var _ctrl_drag: bool = false
## 3Dキュー操作モードで右ドラッグにより視点を動かしている最中か。
var _looking: bool = false
## ショット後の自動俯瞰中か(ボールが止まって打てる状態に戻ると解除)。
var _auto_overview: bool = false
var _aim_style_normal: StyleBox = null
var _aim_style_cue: StyleBoxFlat = null
var _aim_style_is_cue: bool = false
var _gauge: PowerGauge = PowerGauge.new()
var _stroke: CueStrokeAnimator = CueStrokeAnimator.new()

@onready var _game: GameManager = $"../GameManager"
@onready var _physics: BilliardPhysicsWorld = $"../PhysicsWorld"
@onready var _shot_controller: ShotController = $"../ShotController"
@onready var _balls_layer: Node2D = $"../Table/Balls"
@onready var _guide: AimingGuide = $"../Table/AimingGuide"
@onready var _cue: CueRenderer = $"../Table/Cue"
@onready var _view_mode: ViewModeController = $"../ViewModeController"
@onready var _view3d: TableView3D = $"../View3D/SubViewport/TableView3D"

@onready var _aim_angle_label: Label = $Layout/AimBlock/AngleLabel
@onready var _aim_state_label: Label = $Layout/AimBlock/StateLabel
@onready var _assist_button: Button = $Layout/AimBlock/AssistButton
@onready var _spin_control: SpinControl = $Layout/SpinBlock/SpinControl
@onready var _spin_value_label: Label = $Layout/SpinBlock/SpinValueLabel
@onready var _power_control: PowerControl = $Layout/PowerBlock/PowerControl
@onready var _power_value_label: Label = $Layout/PowerBlock/PowerValueLabel
@onready var _power_hint_label: Label = $Layout/PowerBlock/PowerHintLabel
@onready var _preview: ShotPreview = $Layout/ShotPreviewBox/ShotPreviewLabel
@onready var _shoot_button: Button = $Layout/ShootButton
@onready var _view_button: Button = $Layout/ViewButton
@onready var _cue_button: Button = $Layout/PowerBlock/CueButton
@onready var _cancel_button: Button = $Layout/PowerBlock/CancelButton
@onready var _aim_block: Panel = $Layout/AimBlock
@onready var _aim_title: Label = $Layout/AimBlock/AimBlockTitle
@onready var _map_button: Button = $Layout/AimBlock/MapButton
@onready var _spin_buttons: Array[Button] = [
	$Layout/SpinBlock/SpinXDec, $Layout/SpinBlock/SpinXInc,
	$Layout/SpinBlock/SpinYDec, $Layout/SpinBlock/SpinYInc,
]
@onready var _foul_panel: Panel = $Layout/FoulPanel
@onready var _foul_label: Label = $Layout/FoulPanel/FoulLabel
@onready var _settings_button: Button = $Layout/SettingsButton
@onready var _refrain_button: Button = $Layout/RefrainButton
@onready var _settings_panel: SettingsPanel = $SettingsPanel
@onready var _refrain_panel: RefrainPanel = $RefrainPanel
@onready var _refrain: RefrainManager = $"../RefrainManager"
@onready var _tutorial: TutorialAdvisor = $"../TutorialAdvisor"
@onready var _refrain_toolbar: RefrainToolbar = $RefrainToolbar
@onready var _refrain_apply_dialog: RefrainApplyDialog = $RefrainApplyDialog
@onready var _match: MatchManager = $"../MatchManager"
@onready var _ai: AiPlayer = $"../AiPlayer"

## AI の番の間、預かっているプレイヤーの撞点・キューの角度・キュー(空なら預かっていない)。
var _human_ui: Dictionary = {}
var _match_hud: MatchHud = null
## ラックの振り返りの画面(AI 対戦の決着後。MatchHud の REVIEW から開く)。
var _review_panel: ReviewPanel = null
## 振り返りの TRY で練習している打ち方(null ならあなたのショットのまま)と、練習を抜けたら戻る振り返りのページ・タブ
## (x < 0 なら戻らない)。
var _try_data: ShotData = null
var _review_return: Vector2i = Vector2i(-1, 0)
## REFRAIN の LAYOUT(配置の記録)の画面。
var _layout_panel: LayoutPanel = null
@onready var _match_review: MatchReview = $"../MatchReview"


## キューの種類ごとの値の表(CueType.ORDER のすべての種類について value_of(kind))。
static func _per_cue(value_of: Callable) -> Dictionary:
	var out: Dictionary = {}
	for kind in CueType.ORDER:
		out[kind] = value_of.call(kind)
	return out


func _ready() -> void:
	_spin_control.spin_changed.connect(_on_spin_changed)
	_assist_button.toggled.connect(_on_assist_toggled)
	_shoot_button.pressed.connect(_on_shoot_pressed)
	_game.shot_evaluated.connect(_on_shot_evaluated)
	_game.shot_started.connect(_clear_foul_banner)
	_game.shot_started.connect(_on_shot_started)
	_game.balls_reset.connect(_clear_foul_banner)
	_game.balls_reset.connect(_on_balls_reset)
	_view_button.pressed.connect(_view_mode.toggle)
	_view_mode.mode_changed.connect(_on_view_mode_changed)
	_map_button.toggled.connect(_on_map_toggled)
	_assist_button.button_pressed = assist_enabled
	_map_button.button_pressed = _view_mode.map_visible
	_map_button.visible = _view_mode.is_3d
	_sync_view_mode_ui(_view_mode.is_3d)  # 起動時は3D表示(ViewModeController の既定)
	_foul_panel.visible = false
	_setup_aim_styles()
	_setup_spin_buttons()
	GameSettings.ensure_loaded()
	# 最初のラックは GameManager の _ready で組まれる(ここより先)ので、ブレイクの準備をここでも行う
	_prepare_break(false)
	_settings_button.icon = PixelIcons.gear()
	_settings_button.pressed.connect(_open_panel.bind(_settings_panel))
	_refrain_button.pressed.connect(_open_panel.bind(_refrain_panel))
	_cue_button.pressed.connect(func() -> void: set_cue_kind(CueType.next(cue_kind)))
	_power_control.limit_dragged.connect(_on_power_limit_dragged)
	_settings_panel.move_cue_ball_requested.connect(_on_move_cue_ball_requested)
	_refrain_panel.shot_selected.connect(_on_refrain_shot_selected)
	_refrain_panel.exit_requested.connect(_on_refrain_exit_requested)
	_refrain.mode_changed.connect(_on_refrain_mode_changed)
	_refrain_toolbar.back_pressed.connect(_timeline_back)
	_refrain_toolbar.forward_pressed.connect(_timeline_forward)
	_refrain_toolbar.replay_pressed.connect(_replay)
	_refrain_toolbar.apply_pressed.connect(_confirm_apply_refrain)
	_refrain_apply_dialog.confirmed.connect(_apply_refrain)
	_refrain_toolbar.trails_toggled.connect(_refrain.set_trails_visible)
	_refrain_toolbar.slow_pressed.connect(_refrain.cycle_slow)
	_refrain_toolbar.pause_pressed.connect(_toggle_refrain_pause)
	_refrain_toolbar.step_pressed.connect(_step_refrain_frame)
	_refrain_toolbar.layout_pressed.connect(_open_layout_panel)
	_layout_panel = (load("res://scenes/ui/layout_panel.tscn") as PackedScene).instantiate() as LayoutPanel
	add_child(_layout_panel)
	_layout_panel.save_requested.connect(_save_layout)
	_layout_panel.load_requested.connect(_load_layout)
	_refrain_panel.layout_requested.connect(func() -> void:
		_refrain_panel.close()
		_open_layout_panel())
	_build_refrain_halo()
	_build_elevation_view()
	_ai.aim_requested.connect(_on_ai_aim)
	_ai.shot_requested.connect(_on_ai_shot)
	_match.turn_changed.connect(_on_turn_changed)
	_match.mode_changed.connect(func(_m: MatchManager.Mode) -> void: _restore_human_ui())
	_match_hud = MatchHud.new()
	$Layout.add_child(_match_hud)
	_match_hud.setup(_match, _ai, $Layout/TitlePanel, next_rack, open_review)
	_review_panel = (load("res://scenes/ui/review_panel.tscn") as PackedScene).instantiate() as ReviewPanel
	add_child(_review_panel)
	_review_panel.set_review(_match_review)
	_review_panel.try_requested.connect(_on_review_try)
	_match_hud.try_back_requested.connect(_exit_refrain)
	_settings_panel.title_requested.connect(_on_title_requested)


func _process(delta: float) -> void:
	# REFRAIN の SLOW・一時停止: ストロークの演出も同じ速さで(一時停止中は STEP で進める)
	_advance_stroke(0.0 if _physics.playback_paused else delta * _physics.playback_scale)
	# 一時停止はショット中だけ。止まったら(コマ送りで止まりきったときなど)戻す
	if _refrain.is_paused() and not _stroke.is_active() and not _physics.is_any_moving():
		_refrain.set_paused(false)
	_game.set_cue_animating(_stroke.is_active())
	_update_cue_ball_hold()
	_update_refrain_attention(delta)
	if _refrain.mode_active:
		_refrain_toolbar.set_status(_refrain.position, _refrain.timeline.size(), _refrain.mode_index,
				_refrain.replay_step, _refrain.attempts.size(), _refrain.can_back(), _refrain.can_forward(),
				_refrain.can_apply() and not _stroke.is_active() and not _match.is_match())
		_refrain_toolbar.set_playback(_refrain.slow_scale(), _refrain.is_paused(), _shot_in_motion())
		_refrain_toolbar.set_replay_enabled(_refrain.can_replay())
	_advance_cue_swap(delta)
	if _return_to_play_cue and _can_change_cue():
		_return_to_play_cue = false
		set_cue_kind(CueType.Kind.PLAY)

	var can_shoot: bool = _player_can_shoot()
	# AI が構えている間も、キューは見せる(照準線などの案内は出さない)
	var ai_aiming: bool = _match.is_ai_turn() and _game.can_shoot()
	if _gauge.running and not can_shoot:
		_cancel_charge()
	# 打てない状態になった場合や、マウスの固定が外から解除された場合(ブラウザの Esc・フォーカスが外れた等)は終える
	if mouse_aiming:
		if not can_shoot:
			_end_mouse_aim()
		else:
			_update_mouse_capture(delta)
	elif Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		# モードを終えた後に、遅れて固定が効いた(ブラウザ)。カーソルを戻す
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_gauge.advance(delta)
	if can_shoot and not aim_locked and not _view_mode.is_3d and _can_cue_in_2d():
		_update_aim_from_mouse()
	# JUMP キューはゴーストボールを出さず、台の面に沿った線だけ(ユーザー指示)
	var table_line_only: bool = CueType.aim_table_line_only(cue_kind)
	_guide.set_aim(aim_direction, can_shoot, aim_locked, assist_enabled, table_line_only)
	_view3d.set_aim(aim_direction, can_shoot, assist_enabled, table_line_only)
	if can_shoot:
		_auto_overview = false
	var shift_overview: bool = Input.is_key_pressed(KEY_SHIFT)
	var shift_overview_3d: bool = _view_mode.is_3d and shift_overview
	_view3d.set_overview(_view_mode.is_3d and (shift_overview or _auto_overview), shift_overview)
	_view3d.set_cue_camera(_view_mode.is_3d and mouse_aiming and GameSettings.cue_camera_assist)
	# 3Dでショット中(ストローク〜ボールが止まるまで。設定でオン/オフ)と、Shift の俯瞰中は、2Dのマップ表示を隠す。
	# CPU の番(考える〜構え〜打った球が止まるまで)も隠す(ユーザー指示。設定によらない)
	_view_mode.set_map_suppressed(shift_overview_3d or _match.is_ai_turn() or
			(GameSettings.hide_map_during_shot and (_stroke.is_active() or _physics.is_any_moving())))
	_update_cue_visual(can_shoot or ai_aiming)
	var spin_locked: bool = _stroke.is_active() or not _match.is_human_turn()
	_spin_control.input_enabled = not spin_locked
	for button in _spin_buttons:
		button.disabled = spin_locked
	var can_adjust: bool = _can_adjust_elevation()
	_elevation_view.set_available(can_adjust)
	# ショット中は角度の図を半透明に(右下の台が見えるように。ユーザー指示)
	_elevation_view.set_dimmed(_stroke.is_active() or _physics.is_any_moving())
	for button in _elevation_buttons:
		button.disabled = not can_adjust
	_shoot_button.disabled = not can_shoot
	_cue_button.disabled = not _can_change_cue()
	# AI 対戦中は REFRAIN を使わない(ユーザー指示: ラックの決着後の振り返りにする)
	_refrain_button.disabled = _match.is_match() and not _refrain.mode_active
	_shoot_button.text = "STOP" if _gauge.running else "SHOOT"
	_refresh_labels()


## ゲージを止める操作は、ボタンなど他のUIより先に受け取る(タイミングを正確にするため)。
## 3Dのマウス移動・ボタンを離す操作・2本指ジェスチャーも、ここで先に受け取る。
func _input(event: InputEvent) -> void:
	if _view_mode.is_3d and _input_3d(event):
		get_viewport().set_input_as_handled()
		return
	if not _gauge.running:
		return
	var mouse: InputEventMouseButton = event as InputEventMouseButton
	if mouse != null and mouse.pressed:
		if mouse.button_index == MOUSE_BUTTON_LEFT:
			# ESC: CANCEL ボタンの上なら中止、それ以外の場所なら止めて発射
			if _cancel_button.visible and _cancel_button.get_global_rect().has_point(_cancel_button.get_global_mouse_position()):
				_cancel_charge()
				ToggleFx.play(_cancel_button)
			else:
				_stop_and_fire()
			get_viewport().set_input_as_handled()
		elif mouse.button_index == MOUSE_BUTTON_RIGHT:
			_cancel_charge()
			get_viewport().set_input_as_handled()
		return
	var key: InputEventKey = event as InputEventKey
	if key != null and key.pressed and not key.echo:
		if key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
			_stop_and_fire()
			get_viewport().set_input_as_handled()
		elif key.keycode == KEY_ESCAPE:
			_cancel_charge()
			get_viewport().set_input_as_handled()


## 3D表示の入力(マウス移動・ボタンを離す・2本指・Esc)。処理したら true。
## ボタンを押す操作は、UIのボタンを優先するため _unhandled_input で受ける。
func _input_3d(event: InputEvent) -> bool:
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null:
		var rel: Vector2 = motion.screen_relative
		var fine: float = FINE_FACTOR if motion.alt_pressed else 1.0
		var overview: bool = motion.shift_pressed or Input.is_key_pressed(KEY_SHIFT)
		# Ctrl+左ドラッグは中ボタンドラッグと同じ(ユーザー指示)
		var middle_drag: bool = (motion.button_mask & MOUSE_BUTTON_MASK_MIDDLE) != 0 \
				or (_ctrl_drag and (motion.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0)
		var right_drag: bool = (motion.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0 and (_looking or _orbiting)
		# 俯瞰中の中ボタン・右ドラッグは、キュー操作モードでも視点(台の周り)を回す
		if overview and (middle_drag or right_drag):
			_view3d.orbit_camera(-rel.x * ORBIT_DRAG_SENSITIVITY * fine, rel.y * ORBIT_DRAG_SENSITIVITY * fine)
			return true
		if mouse_aiming:
			if _is_capture_spike(rel):
				return true
			if _looking and motion.button_mask & MOUSE_BUTTON_MASK_RIGHT:
				# 右ドラッグ: 視点を動かす(キューは動かさない)
				_view3d.look_camera(-rel.x * ORBIT_DRAG_SENSITIVITY * fine, rel.y * ORBIT_DRAG_SENSITIVITY * fine)
			elif middle_drag:
				_pivot_cue(-rel.x * CUE_PIVOT_SENSITIVITY * fine)
				if can_elevate_cue():
					_elevate_cue(-rel.y * CUE_ELEVATION_SENSITIVITY * fine)
				else:
					_pivot_cue_vertical(rel.y * CUE_PIVOT_SENSITIVITY * fine)
			elif _left_pressed and motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
				_left_drag += rel.length()
				if _left_drag > CLICK_SLOP:
					_shift_cue(Vector2(rel.x, -rel.y) * CUE_SHIFT_SENSITIVITY * fine)
			else:
				# 左右: 右へ動かすと、後ろから見て右へ回る(画面座標は Y が下向きなので + 回転)
				# 上下は何もしない(ユーザー指示 案1: 照準を合わせている間に撞点がずれないように。撞点は左ドラッグ・WASD・SPIN)
				aim_direction = aim_direction.rotated(rel.x * CUE_AIM_SENSITIVITY * fine)
			return true
		if _left_pressed:
			_left_drag += rel.length()
		if _orbiting:
			# つかんで回す感覚: 右へドラッグで視点は左へ回り込み、下へドラッグで視点が高くなる
			_view3d.orbit_camera(-rel.x * ORBIT_DRAG_SENSITIVITY * fine, rel.y * ORBIT_DRAG_SENSITIVITY * fine)
			return true
		return false

	var magnify: InputEventMagnifyGesture = event as InputEventMagnifyGesture
	if magnify != null:
		# トラックパッドのピンチ: 広げると拡大
		_view3d.zoom_camera_by(magnify.factor)
		return true

	var pan: InputEventPanGesture = event as InputEventPanGesture
	if pan != null:
		var pan_fine: float = FINE_FACTOR if pan.alt_pressed else 1.0
		var pan_overview: bool = pan.shift_pressed or Input.is_key_pressed(KEY_SHIFT)
		if mouse_aiming and not pan_overview:
			_pivot_cue(-pan.delta.x * PIVOT_PAN_SENSITIVITY * pan_fine)
			if can_elevate_cue():
				_elevate_cue(-pan.delta.y * CUE_ELEVATION_PAN_SENSITIVITY * pan_fine)
			else:
				_pivot_cue_vertical(pan.delta.y * PIVOT_PAN_SENSITIVITY * pan_fine)
		else:
			_view3d.orbit_camera(-pan.delta.x * ORBIT_PAN_SENSITIVITY * pan_fine,
					-pan.delta.y * ORBIT_PAN_SENSITIVITY * pan_fine)
		return true

	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and not button.pressed:
		if button.button_index == MOUSE_BUTTON_LEFT and _ctrl_drag:
			_ctrl_drag = false
			_orbiting = false
			return true
		if button.button_index == MOUSE_BUTTON_MIDDLE:
			_orbiting = false
			_looking = false
		elif button.button_index == MOUSE_BUTTON_RIGHT and (_looking or _orbiting):
			_looking = false
			_orbiting = false
			return true
		elif button.button_index == MOUSE_BUTTON_LEFT and _left_pressed:
			_left_pressed = false
			if _left_drag <= CLICK_SLOP:
				_toggle_mouse_aim()
			return true
		return false

	var key: InputEventKey = event as InputEventKey
	if mouse_aiming and key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		_end_mouse_aim()
		return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	var mouse: InputEventMouseButton = event as InputEventMouseButton
	if mouse != null and mouse.pressed:
		if _view_mode.is_3d:
			_unhandled_press_3d(mouse)
			return
		match mouse.button_index:
			MOUSE_BUTTON_LEFT:
				if _handle_cue_ball_click(mouse.position):
					pass
				elif _can_cue_in_2d():
					_toggle_aim_lock(mouse.position)
				else:
					_switch_to_3d_cue(mouse.position)
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if _can_cue_in_2d():
					_fine_adjust_aim(-1.0 if mouse.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0)
				else:
					_switch_to_3d_cue(mouse.position, false)
		return
	var key: InputEventKey = event as InputEventKey
	if key != null and key.pressed:
		# REFRAIN 中の ←→ はタイムライン(キュー操作モード中も。視点は右ドラッグで動かせる)。押しっぱなしでは進まない
		if _refrain.mode_active and (key.keycode == KEY_LEFT or key.keycode == KEY_RIGHT):
			if not key.echo:
				if key.keycode == KEY_LEFT:
					_timeline_back()
				else:
					_timeline_forward()
			return
		if _refrain.mode_active and key.keycode == KEY_P and not key.echo:
			_toggle_refrain_pause()  # P: 一時停止 / 再開
			return
		if _refrain.mode_active and key.keycode == KEY_PERIOD:
			_step_refrain_frame()  # .: コマ送り(押しっぱなしで連続)
			return
		if _view_mode.is_3d and mouse_aiming and _is_arrow_key(key.keycode):
			_look_with_key(key.keycode)  # 押しっぱなしで連続
			return
		if _view_mode.is_3d and (key.keycode == KEY_UP or key.keycode == KEY_DOWN):
			_view3d.adjust_camera_pitch(1 if key.keycode == KEY_UP else -1)  # 押しっぱなしで連続
			return
		var plain_key: bool = not key.ctrl_pressed and not key.meta_pressed
		if (key.keycode == KEY_E or key.keycode == KEY_Q) and plain_key:
			# E / Q: キューを立てる・寝かせる(押しっぱなしで連続。ユーザー指示 案1で W/S から移した)
			var key_step: float = ELEVATION_KEY_STEP_DEG * (FINE_FACTOR if key.alt_pressed else 1.0)
			_step_elevation(key_step if key.keycode == KEY_E else -key_step)
			return
		if key.keycode in [KEY_W, KEY_A, KEY_S, KEY_D] and plain_key:
			# WASD: 撞点を上下左右へ動かす(押しっぱなしで連続。ユーザー指示 案1)
			var tip_step: float = SPIN_KEY_STEP * (FINE_FACTOR if key.alt_pressed else 1.0)
			var tip_dir: Vector2 = {KEY_W: Vector2.UP, KEY_S: Vector2.DOWN, KEY_A: Vector2.LEFT, KEY_D: Vector2.RIGHT}[key.keycode]
			# 撞点の Y は上が + (画面の向きと逆)
			_on_spin_step(Vector2(tip_dir.x, -tip_dir.y) * tip_step)
			return
		if key.echo:
			return
		if _holding_cue and key.keycode == KEY_ESCAPE:
			_set_holding_cue(false)
		elif key.keycode == KEY_BACKSPACE:
			# REFRAIN モード中はタイムラインを戻す(Shift で進める)、本番では REFRAIN メニューを開く
			if _refrain.mode_active:
				if key.shift_pressed:
					_timeline_forward()
				else:
					_timeline_back()
			else:
				_open_panel(_refrain_panel)
		elif _view_mode.is_3d and key.keycode in [KEY_EQUAL, KEY_PLUS, KEY_SEMICOLON, KEY_KP_ADD, KEY_MINUS, KEY_KP_SUBTRACT]:
			# + / - : 拡大・縮小
			_view3d.zoom_camera(-1.0 if key.keycode in [KEY_MINUS, KEY_KP_SUBTRACT] else 1.0)
		elif _view_mode.is_3d and key.keycode == KEY_C:
			_view3d.reset_camera_orbit()
		elif key.keycode == KEY_R and not _refrain.mode_active and not _match.is_match():  # REFRAIN 中・対戦中は無効
			_set_holding_cue(false)
			_end_mouse_aim()
			_cancel_charge()
			_stroke.cancel()
			_game.set_cue_animating(false)
			_game.setup_balls()
			aim_locked = _view_mode.is_3d
		elif key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
			_on_shoot_pressed()
		elif key.keycode >= KEY_1 and key.keycode <= KEY_3:
			set_cue_kind(CueType.ORDER[key.keycode - KEY_1])


## 3D表示で、どのUIにも取られなかったボタンを押す操作。
func _unhandled_press_3d(mouse: InputEventMouseButton) -> void:
	var factor: float = mouse.factor if mouse.factor > 0.0 else 1.0
	match mouse.button_index:
		MOUSE_BUTTON_LEFT:
			if mouse.ctrl_pressed:
				# Ctrl+左ドラッグ: 中ボタンドラッグと同じ(視点モードは視点を回す、キュー操作モードは支点まわり・キューの角度)
				_ctrl_drag = true
				_orbiting = not mouse_aiming
				return
			if not mouse_aiming:
				if _handle_cue_ball_click(mouse.position):
					return
				# キュー操作モードに入るのは、台の上をクリックしたときだけ
				if not _view3d.is_on_table(mouse.position):
					return
				# 押した瞬間に入る(ユーザー指示 B。視点モードの左ドラッグは使っていないため)。
				# ブラウザではボタンを押す操作の中でマウスの固定を頼むことになり、断られにくい
				_toggle_mouse_aim()
				return
			# キュー操作モード中: クリック(ほぼ動かさずに離す)かどうかは、離したときに判定する
			_left_pressed = true
			_left_drag = 0.0
		MOUSE_BUTTON_MIDDLE:
			_orbiting = not mouse_aiming
		MOUSE_BUTTON_RIGHT:
			# 右ドラッグ = 視点(ユーザー指示 案1: どのモードでも同じ。視点モードは回り込み、キュー操作モードは見回す)
			_looking = mouse_aiming
			_orbiting = not mouse_aiming
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			var wheel_dir: float = -1.0 if mouse.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0
			var shift_held: bool = Input.is_key_pressed(KEY_SHIFT)
			if mouse.ctrl_pressed or mouse.meta_pressed or (not mouse_aiming and not shift_held):
				# 拡大・縮小(上へ回すと拡大): 視点モードはホイールだけで(ユーザー指示)、キュー操作モードは Ctrl(Cmd)+ホイール。
				# 視点の高さは ↑↓・中ボタンドラッグで変える
				_view3d.zoom_camera(-wheel_dir * factor)
			elif mouse_aiming and not shift_held:
				_fine_adjust_aim(wheel_dir)
			else:
				# 俯瞰中: ホイールを上へ回すと視点が高くなる
				_view3d.orbit_camera(0.0, -wheel_dir * ORBIT_WHEEL_STEP * factor)
		MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT:
			if not mouse_aiming or Input.is_key_pressed(KEY_SHIFT):
				var side: float = -1.0 if mouse.button_index == MOUSE_BUTTON_WHEEL_LEFT else 1.0
				_view3d.orbit_camera(side * ORBIT_WHEEL_STEP * factor, 0.0)


func _is_arrow_key(code: Key) -> bool:
	return code == KEY_UP or code == KEY_DOWN or code == KEY_LEFT or code == KEY_RIGHT


## キュー操作モードで矢印キーにより視点を動かす(←→ = 左右、↑ = 視点を高く、↓ = 低く)。
func _look_with_key(code: Key) -> void:
	var step: float = CUE_LOOK_KEY_STEP * (FINE_FACTOR if Input.is_key_pressed(KEY_ALT) else 1.0)
	match code:
		KEY_LEFT:
			_view3d.look_camera(step, 0.0)
		KEY_RIGHT:
			_view3d.look_camera(-step, 0.0)
		KEY_UP:
			_view3d.look_camera(0.0, step)
		KEY_DOWN:
			_view3d.look_camera(0.0, -step)


## キューを平行移動する(向きは変えず、先端が手球に当たる位置 = 撞点をずらす)。delta は撞点の単位。
func _shift_cue(delta: Vector2) -> void:
	if not _can_handle_cue():
		return
	_spin_control.set_spin(spin_x + delta.x, spin_y + delta.y)


## ブリッジ(支点)をキューの中央に置いたつもりで、キューを angle だけ回す(+で上から見て時計回り)。
## 支点は動かないので、先端は横に振れ、照準の向きと左右の撞点が一緒に変わる。
## 先端が撞点の限界(ShotData.MAX_TIP_OFFSET_RATIO)を越える分は回さない。
func _pivot_cue(angle: float) -> void:
	if not _can_handle_cue() or is_zero_approx(angle):
		return
	var r: float = TableGeometry.BALL_RADIUS
	var max_offset: float = r * ShotData.MAX_TIP_OFFSET_RATIO
	var offset: float = spin_x * max_offset
	var new_offset: float = _pivot_offset(angle, offset, r)
	var limit: float = max_offset * signf(new_offset)
	if absf(new_offset) > max_offset and not is_equal_approx(new_offset, offset):
		# 限界までの分だけ回す(小さな角度ではずれは角度にほぼ比例する)
		angle *= clampf((limit - offset) / (new_offset - offset), 0.0, 1.0)
		new_offset = clampf(_pivot_offset(angle, offset, r), -max_offset, max_offset)
	aim_direction = aim_direction.rotated(angle)
	_spin_control.set_spin(new_offset / max_offset, spin_y)


## 支点(キュー中央)を中心にキューを上下に回す(手元を上げると先端が下がる)。angle は支点まわりの回転(ラジアン、+で手元が下がる)。
## 先端の上下 = 撞点のYだけを変える(キューの角度は変えない)。立てられないキュー(BREAK)の中ボタンの上下で使う。
func _pivot_cue_vertical(angle: float) -> void:
	if not _can_handle_cue() or is_zero_approx(angle):
		return
	var max_offset: float = TableGeometry.BALL_RADIUS * ShotData.MAX_TIP_OFFSET_RATIO
	var pivot_distance: float = CueType.cue_length(cue_kind) * PIVOT_POSITION_RATIO
	# 手元が下がる(+)と、支点の反対側の先端は同じだけ上がる
	_spin_control.set_spin(spin_x, spin_y + pivot_distance * angle / max_offset)


## 今のキューの角度(度。0 = 水平)。
func cue_elevation() -> float:
	return float(_elevations[cue_kind])


## 今のキューを立てられるか(BREAK は立てられない)。
func can_elevate_cue() -> bool:
	return CueType.max_elevation(cue_kind) > 0.0


## キューの角度を delta 度だけ変える(0〜キューごとの上限)。中ボタンの上下ドラッグ。
func _elevate_cue(delta: float) -> void:
	if not _can_handle_cue() or is_zero_approx(delta):
		return
	_elevations[cue_kind] = clampf(cue_elevation() + delta, 0.0, CueType.max_elevation(cue_kind))


func _build_elevation_view() -> void:
	_elevation_view = CueElevationView.new()
	_elevation_view.position = ELEVATION_VIEW_RECT.position
	_elevation_view.size = ELEVATION_VIEW_RECT.size
	$Layout.add_child(_elevation_view)
	_elevation_view.set_frame_style(($Layout/SpinBlock as Panel).get_theme_stylebox("panel"))
	# 矢印ボタンは SPIN の矢印と同じ見た目(複製して向きと処理を変える)
	var template: Button = $Layout/SpinBlock/SpinYInc
	var down: Button = template.duplicate(0) as Button
	var up: Button = template.duplicate(0) as Button
	down.icon = PixelIcons.arrow(Vector2i.DOWN)
	up.icon = PixelIcons.arrow(Vector2i.UP)
	down.pressed.connect(func() -> void: _step_elevation(-ELEVATION_BUTTON_STEP_DEG))
	up.pressed.connect(func() -> void: _step_elevation(ELEVATION_BUTTON_STEP_DEG))
	_elevation_buttons = [down, up]
	_elevation_view.set_buttons(down, up)
	_elevation_view.preset_requested.connect(_apply_elevation_preset)


## 角度の図の右クリック: PLAY は 0° に戻す、JUMP は 30° ⇔ 60°(ユーザー指示。CueSpec.elevation_presets)。
func _apply_elevation_preset() -> void:
	if not _can_adjust_elevation():
		return
	var target: float = CueType.next_elevation_preset(cue_kind, cue_elevation())
	_elevations[cue_kind] = clampf(target, 0.0, CueType.max_elevation(cue_kind))


## キューの角度を変えられるか(矢印ボタン・E/Q キー)。キュー操作モードでなくてもよい(SPIN の矢印と同じ)。
func _can_adjust_elevation() -> bool:
	return can_elevate_cue() and not _stroke.is_active() and not _gauge.running and _player_can_shoot()


## 矢印ボタン・E/Q キーでキューの角度を step 度だけ変える。
func _step_elevation(step: float) -> void:
	if not _can_adjust_elevation():
		return
	_elevations[cue_kind] = clampf(cue_elevation() + step, 0.0, CueType.max_elevation(cue_kind))


## 支点まわりに angle 回した後の、キューの線と手球の中心の左右のずれ(px、右が+)。
## 座標は手球の中心が原点、現在の照準方向を +X とする。
func _pivot_offset(angle: float, offset: float, r: float) -> float:
	var tip: Vector2 = Vector2(-sqrt(maxf(r * r - offset * offset, 0.0)), offset)
	var pivot_distance: float = CueType.cue_length(cue_kind) * PIVOT_POSITION_RATIO
	var bridge: Vector2 = tip - Vector2.RIGHT * pivot_distance
	var new_dir: Vector2 = Vector2.RIGHT.rotated(angle)
	var new_right: Vector2 = Vector2(-new_dir.y, new_dir.x)
	# 支点を通り new_dir を向く線の、手球の中心からの左右のずれ
	return bridge.dot(new_right)


func _can_handle_cue() -> bool:
	return mouse_aiming and not _stroke.is_active() and not _gauge.running and _player_can_shoot()


## 現在の設定から ShotData を作る。強さは、ゲージ中は現在値、それ以外は最後に打った値。
func build_shot_data() -> ShotData:
	var data: ShotData = ShotData.new()
	data.aim_direction = aim_direction
	data.spin_x = spin_x
	data.spin_y = spin_y
	data.cue_elevation = cue_elevation()
	data.power = minf(_gauge.value if _gauge.running else power, power_limit())
	data.cue_kind = cue_kind
	return data


## キューを切り替える(ゲージ・ストローク中は不可)。
func set_cue_kind(kind: CueType.Kind) -> void:
	if not _can_change_cue():
		return
	if kind != cue_kind:
		cue_kind = kind
		_cue_swap_time = 0.0  # 引いて戻すアニメーション。見た目は半分の時点で替わる
		cue_swapped.emit(kind)
	ToggleFx.play(_cue_button)


## キュー持ち替えアニメーションを進める。半分の時点で表示を新しいキューに替える。
func _advance_cue_swap(delta: float) -> void:
	if _cue_swap_time < 0.0:
		return
	_cue_swap_time += delta
	if _cue_swap_time >= CUE_SWAP_DURATION * 0.5 or _gauge.running or _stroke.is_active():
		_apply_cue_visual(cue_kind)
	if _cue_swap_time >= CUE_SWAP_DURATION or _gauge.running or _stroke.is_active():
		_cue_swap_time = -1.0


func _apply_cue_visual(kind: CueType.Kind) -> void:
	if kind == _shown_cue_kind:
		return
	_shown_cue_kind = kind
	_cue.cue_kind = kind
	_view3d.set_cue_kind(kind)


## 構えたキューを持ち替えのために引く距離(px)。0 → CUE_SWAP_PULL → 0。
func _cue_swap_offset() -> float:
	if _cue_swap_time < 0.0:
		return 0.0
	return CUE_SWAP_PULL * sin(PI * clampf(_cue_swap_time / CUE_SWAP_DURATION, 0.0, 1.0))


## 今のキューの強さの上限。
func power_limit() -> float:
	return float(_power_limits[cue_kind])


## POWERバーのドラッグで上限が変わったとき(PLAYキューのみ)。
func _on_power_limit_dragged(value: float) -> void:
	if not CueType.is_power_limit_adjustable(cue_kind):
		return
	_power_limits[cue_kind] = value


func _can_change_cue() -> bool:
	return not _gauge.running and not _stroke.is_active() and _match.is_human_turn()


func _on_shoot_pressed() -> void:
	if _gauge.running:
		return  # 止める操作は _input で処理済み
	# 本番の2D表示では打たない: 3Dに切り替えてからゲージを動かす
	if not _view_mode.is_3d and not _can_cue_in_2d() and _player_can_shoot() and not _stroke.is_active():
		_view_mode.set_3d(true)
	_start_charge()


## 2D表示でキューを操作できるか(照準がカーソルに追従・クリックで固定・ホイールで微調整)。
## 本番では2Dでのキュー操作はしない(簡単すぎるため。ユーザー指示)。REFRAIN モード中だけ従来どおり使える。
func _can_cue_in_2d() -> bool:
	return _refrain.mode_active


## 本番の2D表示でキューを操作しようとした(台の上のクリック・ホイール)とき、3D表示に切り替える。
## enter_cue_mode: 台の上のクリックなら、そのままキュー操作モードに入る(3Dで台をクリックしたときと同じ)。
## screen_pos: 操作した位置(画面座標)。台の外なら何もしない。
func _switch_to_3d_cue(screen_pos: Vector2, enter_cue_mode: bool = true) -> void:
	if _holding_cue or _stroke.is_active() or _gauge.running or not _player_can_shoot():
		return
	var local: Vector2 = _balls_layer.get_global_transform_with_canvas().affine_inverse() * screen_pos
	if not _table_rect().has_point(local):
		return
	_view_mode.set_3d(true)
	if enter_cue_mode:
		_toggle_mouse_aim()


func _on_assist_toggled(pressed: bool) -> void:
	assist_enabled = pressed
	ToggleFx.play(_assist_button)


func _on_spin_changed(x: float, y: float) -> void:
	spin_x = x
	spin_y = y


## ラックを組み直したとき(R キーなど): ブレイクの準備。
func _on_balls_reset() -> void:
	_review_return = Vector2i(-1, 0)
	_prepare_break(true)


## ブレイクキューを選んだ状態にする。animate = false なら持ち替えの演出なしで即座に替える(起動時)。
## 撞点は中央に戻す(ユーザー指示: 前のラックでひねった撞点が残ると、BREAK キューのスクワート(最大3°)で
## 照準線から外れ、ブレイクが割れにくくなるため)。AI の番の間に預かっているプレイヤーの撞点も中央にする。
func _prepare_break(animate: bool) -> void:
	_is_break_shot = true
	_return_to_play_cue = false
	_spin_control.set_spin(0.0, 0.0)
	if not _human_ui.is_empty():
		_human_ui["spin"] = Vector2.ZERO
	for kind in CueType.ORDER:
		_elevations[kind] = CueType.default_elevation(kind)
	if animate:
		set_cue_kind(CueType.Kind.BREAK)
	else:
		cue_kind = CueType.Kind.BREAK
		_apply_cue_visual(CueType.Kind.BREAK)


func _on_shot_evaluated(fouls: Array[NineBallRules.FoulReason]) -> void:
	# ブレイクの球が止まった: 2回目のショットの準備として PLAY キューへ戻す
	if _is_break_shot:
		_is_break_shot = false
		_return_to_play_cue = true
	var msg: String = _foul_message(fouls)
	if msg.is_empty():
		_clear_foul_banner()
		return
	_foul_label.text = msg
	_foul_panel.visible = true


## ショットが打たれた(手球に当たった)とき。設定がオンなら3Dの視点を自動で俯瞰にする。
func _on_shot_started() -> void:
	_auto_overview = _view_mode.is_3d and GameSettings.auto_overview_after_shot


# --- 手球を動かす(ボールインハンド) -------------------------------------------

## 手球を持ち上げる/置くクリック。処理したら true。screen_pos: 主画面のカーソル位置。
func _handle_cue_ball_click(screen_pos: Vector2) -> bool:
	if _holding_cue:
		_set_holding_cue(false)
		return true
	# REPLAY のスクラッチで落ちたままの手球: 台をクリックすると戻す(そのまま動かせる状態)
	if _game.cue_respawn_pending and not _physics.is_any_moving() and _is_cursor_on_table(screen_pos):
		_game.respawn_pending_cue_ball()
		return true
	if not _game.ball_in_hand or not _player_can_shoot() or _stroke.is_active() or _gauge.running:
		return false
	if not _is_cursor_on_cue_ball(screen_pos):
		return false
	_set_holding_cue(true)
	return true


func _is_cursor_on_table(screen_pos: Vector2) -> bool:
	if _view_mode.is_3d:
		return _view3d.is_on_table(screen_pos)
	var local: Vector2 = _balls_layer.get_global_transform().affine_inverse() * screen_pos
	return Rect2(Vector2.ZERO, TableGeometry.PLAYFIELD_SIZE).grow(TableGeometry.BALL_RADIUS * 2.0).has_point(local)


func _is_cursor_on_cue_ball(screen_pos: Vector2) -> bool:
	var cue: BallState = _physics.get_ball(0)
	if cue == null or cue.is_pocketed:
		return false
	if _view_mode.is_3d:
		return _view3d.pick_ball(screen_pos, true) == cue
	var local: Vector2 = _balls_layer.get_global_transform().affine_inverse() * screen_pos
	return local.distance_to(cue.position) <= cue.radius + BallHover.PICK_MARGIN


func _set_holding_cue(value: bool) -> void:
	_holding_cue = value and _game.ball_in_hand
	_hold_mouse_start = get_viewport().get_mouse_position()
	_hold_offset = null
	_game.set_cue_ball_held(_holding_cue)


## 持ち上げている間、手球をカーソルの下(置ける範囲に収めた位置)へ動かす。置けない位置では動かさない。
func _update_cue_ball_hold() -> void:
	if _holding_cue and not _game.ball_in_hand:
		_set_holding_cue(false)
	if _holding_cue:
		var mouse: Vector2 = get_viewport().get_mouse_position()
		var point: Variant = null
		if _view_mode.is_3d:
			point = _view3d.table_point(mouse, TableGeometry.BALL_RADIUS)
		else:
			point = _balls_layer.get_global_transform().affine_inverse() * mouse
		var cue: BallState = _physics.get_ball(0)
		if point != null and cue != null:
			if _hold_offset == null and mouse.distance_to(_hold_mouse_start) > HOLD_START_SLOP:
				_hold_offset = cue.position - (point as Vector2)
			if _hold_offset != null:
				_game.move_cue_ball(_game.clamp_cue_position(point + _hold_offset))
	# CPU の番に手球を置くのは CPU なので、プレイヤー向けのリングは出さない
	_view3d.set_ball_in_hand(_game.ball_in_hand and not _match.is_ai_turn(), _holding_cue)


## SETTINGS の MOVE CUE BALL: 画面を閉じて、手球を動かせる状態にする。
func _on_move_cue_ball_requested() -> void:
	_settings_panel.close()
	_game.start_manual_ball_in_hand()


# --- REFRAIN -------------------------------------------------------------------

## REFRAIN ボタンの明滅。
## - チュートリアルの案内(TutorialAdvisor の理由)が出てから REFRAIN を開くまで: はっきり明滅し、周りに光る枠を出す。
## - REFRAIN モード中は常に、それより控えめに(枠なし)。
func _update_refrain_attention(delta: float) -> void:
	var period: float = REFRAIN_BLINK_PERIOD
	var peak: Color = REFRAIN_BLINK_COLOR
	var halo: bool = true
	if _refrain.mode_active:
		period = REFRAIN_MODE_BLINK_PERIOD
		peak = REFRAIN_MODE_BLINK_COLOR
		halo = false
	elif not is_refrain_attention():
		_refrain_blink_time = 0.0
		_refrain_button.self_modulate = Color.WHITE
		_refrain_halo.visible = false
		return
	_refrain_blink_time += delta
	var k: float = 0.5 - 0.5 * cos(_refrain_blink_time * TAU / period)
	_refrain_button.self_modulate = Color.WHITE.lerp(peak, k)
	_refrain_halo.visible = halo
	_refrain_halo.modulate.a = 0.25 + 0.75 * k


## チュートリアルの案内で REFRAIN ボタンを明滅させるか(本番で、明滅させる案内が出ていて、その案内で REFRAIN をまだ開いていない)。
func is_refrain_attention() -> bool:
	return (not _refrain.mode_active and not _match.is_match() and TutorialAdvisor.is_enabled() and _tutorial.should_blink()
			and _tutorial.serial != _refrain_seen_serial)


## REFRAIN ボタンの周りに光る枠(明滅用。ボタンの子なのでボタンと一緒に動く)。
func _build_refrain_halo() -> void:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.draw_center = false
	style.border_color = REFRAIN_HALO_COLOR
	style.set_border_width_all(REFRAIN_HALO_WIDTH)
	_refrain_halo = Panel.new()
	_refrain_halo.add_theme_stylebox_override("panel", style)
	_refrain_halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_refrain_halo.position = -Vector2.ONE * (REFRAIN_HALO_GAP + REFRAIN_HALO_WIDTH)
	_refrain_halo.size = _refrain_button.size + Vector2.ONE * (REFRAIN_HALO_GAP + REFRAIN_HALO_WIDTH) * 2.0
	_refrain_halo.visible = false
	_refrain_button.add_child(_refrain_halo)


## REFRAIN メニューの中身(1〜3つ前のショットの説明、選べるか、モード中か)をそろえる。
func _sync_refrain_panel() -> void:
	var infos: Array[String] = []
	for entry in _refrain.history:
		infos.append(_describe_shot(entry))
	# 振り返りの TRY の練習中は本番のショットを選べない(タイムラインは振り返りのショットから)
	var can_pick: bool = not _refrain.review_mode and (_refrain.mode_active or (not _physics.is_any_moving()
			and not _stroke.is_active() and _match.is_human_turn()))
	_refrain_panel.set_entries(infos, can_pick)
	_refrain_panel.set_advice(_tutorial.reasons, TutorialAdvisor.is_enabled())
	_refrain_panel.set_mode(_refrain.mode_active, _refrain.mode_index)


## ファウルの表示(NineBallRules.format_foul_message と同じ並び。言語に合わせて訳す)。合法なら空。
func _foul_message(fouls: Array[NineBallRules.FoulReason]) -> String:
	if fouls.is_empty():
		return ""
	var parts: PackedStringArray = []
	for reason in fouls:
		match reason:
			NineBallRules.FoulReason.NO_BALL_CONTACT:
				parts.append(tr("NO BALL CONTACT"))
			NineBallRules.FoulReason.WRONG_FIRST_CONTACT:
				parts.append(tr("WRONG FIRST CONTACT"))
			NineBallRules.FoulReason.SCRATCH:
				parts.append(tr("SCRATCH"))
	return tr("FOUL : ") + " / ".join(parts)


## 履歴の1本の説明(例: "BREAK 200%  OK"、"PLAY 45%  SCRATCH")。
func _describe_shot(entry: Dictionary) -> String:
	var data: ShotData = entry["data"]
	var result: PackedStringArray = []
	for reason in entry["fouls"]:
		match reason:
			NineBallRules.FoulReason.NO_BALL_CONTACT:
				result.append(tr("NO CONTACT"))
			NineBallRules.FoulReason.WRONG_FIRST_CONTACT:
				result.append(tr("WRONG FIRST"))
			NineBallRules.FoulReason.SCRATCH:
				result.append(tr("SCRATCH"))
	return "%s %d%%  %s" % [tr(CueType.display_name(data.cue_kind)), roundi(data.power * 100.0),
			tr("OK") if result.is_empty() else "+".join(result)]


func _on_refrain_shot_selected(index: int) -> void:
	_refrain_panel.close()
	_enter_refrain(index)


func _on_refrain_exit_requested() -> void:
	_refrain_panel.close()
	_exit_refrain()


## ストロークの演出を dt 秒進め、先端が当たったら Shot Controller に打たせる。
func _advance_stroke(dt: float) -> void:
	if not _stroke.is_active():
		return
	_stroke.advance(dt)
	var impact_shot: ShotData = _stroke.consume_impact_shot()
	if impact_shot != null:
		_shot_controller.fire(impact_shot)
	if not _stroke.is_active():
		# 3Dでは照準は常に固定扱い(マウスに追従させない)
		aim_locked = _view_mode.is_3d


## ショット中(ストロークの演出〜ボールが止まるまで)か。
func _shot_in_motion() -> bool:
	return _stroke.is_active() or _physics.is_any_moving()


## REFRAIN の PAUSE / P: ショット中なら一時停止、止まっていれば再開する。
func _toggle_refrain_pause() -> void:
	if not _refrain.mode_active:
		return
	if _refrain.is_paused():
		_refrain.set_paused(false)
	elif _shot_in_motion():
		_refrain.set_paused(true)


## REFRAIN の STEP / .: 一時停止中にコマ送りする(ストロークの演出中ならその演出を進める)。
func _step_refrain_frame() -> void:
	if not _refrain.mode_active or not _refrain.is_paused():
		return
	if _stroke.is_active():
		_advance_stroke(RefrainManager.STEP_SECONDS)
	else:
		_refrain.step_frame()


## LAYOUT の画面を開く。本番では REFRAIN メニューから(対戦中は振り返りの TRY の中だけ)。
func _open_layout_panel() -> void:
	if _match.is_match() and not _refrain.mode_active:
		return
	var note: String
	if _refrain.review_mode:
		note = tr("LOAD IS NOT AVAILABLE IN TRY PRACTICE.")
	elif _refrain.mode_active:
		note = tr("LOAD REPLACES THE PRACTICE TIMELINE.")
	else:
		note = tr("LOAD STARTS REFRAIN FROM THE LAYOUT.")
	_layout_panel.set_state(_can_save_layout(), _can_load_layout(), _refrain.mode_active, note)
	_open_panel(_layout_panel)


## 今の盤面を保存できるか(ボールが止まっていて、手球が台の上)。
func _can_save_layout() -> bool:
	var cue_ball: BallState = _physics.get_ball(0)
	return not _shot_in_motion() and cue_ball != null and not cue_ball.is_pocketed and not _game.cue_ball_held


## 保存した盤面から練習を始められるか。
func _can_load_layout() -> bool:
	if _refrain.review_mode:
		return false
	if _refrain.mode_active:
		return true
	return not _match.is_match() and not _shot_in_motion() and _match.is_human_turn()


func _save_layout(slot: int) -> void:
	if not _can_save_layout():
		return
	LayoutStore.save_slot(slot, _game.capture_snapshot())
	_layout_panel.refresh()


## 保存した盤面 slot から REFRAIN の練習を始める(モード中ならタイムラインを置き換える)。
func _load_layout(slot: int) -> void:
	var entry: Dictionary = LayoutStore.load_slot(slot)
	if entry.is_empty() or not _can_load_layout():
		return
	_layout_panel.close()
	_stop_for_refrain()
	var snapshot: Dictionary = entry["snapshot"]
	if not _refrain.start_from_layout(snapshot, _live_ui_state()):
		return
	# ブレイク前の盤面なら BREAK キュー、そうでなければ PLAY(BREAK のままにしない)
	_is_break_shot = bool(snapshot.get("break_pending", false))
	_return_to_play_cue = false
	if _is_break_shot:
		_apply_shot_kind(CueType.Kind.BREAK)
	elif cue_kind == CueType.Kind.BREAK:
		_apply_shot_kind(CueType.Kind.PLAY)
	aim_locked = true
	_power_known = false
	_clear_foul_banner()
	_view3d.reset_camera_orbit()


## キューの種類を、持ち替えの演出なしで替える。
func _apply_shot_kind(kind: CueType.Kind) -> void:
	cue_kind = kind
	_cue_swap_time = -1.0
	_apply_cue_visual(cue_kind)


## 操作中のものをすべて止める(REFRAIN で盤面を入れ替える前)。
func _stop_for_refrain() -> void:
	_set_holding_cue(false)
	_end_mouse_aim()
	_cancel_charge()
	_stroke.cancel()
	_game.set_cue_animating(false)
	_auto_overview = false
	_refrain.set_paused(false)


## 照準・撞点・キューを ShotData に合わせる(持ち替えの演出なし)。
func _apply_shot_data(data: ShotData) -> void:
	aim_direction = data.aim_direction.normalized()
	_spin_control.set_spin(data.spin_x, data.spin_y)
	cue_kind = data.cue_kind
	_elevations[cue_kind] = data.cue_elevation
	_cue_swap_time = -1.0
	_apply_cue_visual(cue_kind)


## REFRAIN モードに入る(モード中なら練習するショットを替える)。本番のボールが動いている間は入れない。
func _enter_refrain(index: int) -> void:
	if _refrain.review_mode:
		return
	if not _refrain.mode_active and (_physics.is_any_moving() or _stroke.is_active() or not _match.is_human_turn()
			or _match.is_match()):
		return
	_stop_for_refrain()
	if not _refrain.enter(index, _live_ui_state()):
		return
	_sync_to_timeline(false)


## REFRAIN に入るときに預ける本番の UI の状態(抜けると _exit_refrain で戻す)。
func _live_ui_state() -> Dictionary:
	return {
		"aim": aim_direction,
		"spin": Vector2(spin_x, spin_y),
		"cue_kind": cue_kind,
		"elevations": _elevations.duplicate(),
		"is_break_shot": _is_break_shot,
		"return_to_play_cue": _return_to_play_cue,
		"foul_visible": _foul_panel.visible,
		"foul_text": _foul_label.text,
	}


## 振り返りの TRY: そのショットを打つ前の盤面から REFRAIN で練習する(ラックの決着後だけ)。option_index の打ち方の照準・撞点・
## キューで始め(-1 ならあなたのショットのまま)、練習する打ち方を画面上に出す。EXIT REFRAIN で振り返りの同じページに戻る。
func _on_review_try(shot: Dictionary, option_index: int) -> void:
	if not (_match.is_match() and _match.rack_over) or _refrain.mode_active or _physics.is_any_moving():
		return
	var state: Vector2i = _review_panel.current_state()
	_review_panel.close()
	_stop_for_refrain()
	var entry: Dictionary = {"snapshot": shot["snapshot"], "data": shot["data"], "trails": shot["trails"],
			"fouls": shot["fouls"], "result": shot.get("result", shot["snapshot"])}
	if not _refrain.enter_review(entry, _live_ui_state()):
		return
	var options: Array = (shot["analysis"] as Dictionary).get("options", [])
	var name: String = tr("YOUR SHOT")
	_try_data = null
	var data: ShotData = shot["data"]
	if option_index >= 0 and option_index < options.size():
		_try_data = options[option_index]["data"]
		data = _try_data
		name = tr(ReviewPanel.pattern_texts(int(options[option_index]["pattern"]))[0])
	_match_hud.set_try_hint("%s\n%s" % [tr("TRY: %s") % name, ReviewPanel.shot_numbers(data)])
	_review_return = state
	_sync_to_timeline(false)


## 左矢印(モード中): タイムラインを1つ前の盤面へ戻す(打つ前の照準・撞点・キューになる)。ショット中でも、そのショットの前に戻せる。
func _timeline_back() -> void:
	if not _refrain.mode_active:
		return
	_stop_for_refrain()
	_match.reset_try_turn()
	if _refrain.back():
		_sync_to_timeline(false)


## 右矢印(モード中): 戻したショットを1つ先へ進め、結果の盤面へすぐ切り替える。
func _timeline_forward() -> void:
	if not _refrain.mode_active or not _refrain.can_forward():
		return
	_stop_for_refrain()
	_match.reset_try_turn()
	if _refrain.forward():
		_sync_to_timeline(true)


## タイムラインの今の盤面に UI をそろえる。照準・撞点・キューは、この盤面から打つショットがあればそれ、無ければこの盤面になったショット。
## moved_forward: 右矢印で進んだ(この盤面になったショットのファウルを表示する)。
func _sync_to_timeline(moved_forward: bool) -> void:
	var info: Dictionary = _refrain.node_info()
	var next: Dictionary = info["next"]
	var prev: Dictionary = info["prev"]
	_set_up_refrain_attempt(next if not next.is_empty() else prev)
	# 振り返りの TRY: 最初の盤面では、選んだ別の打ち方の照準・撞点・キューにする
	if _refrain.review_mode and _refrain.position == 0 and _try_data != null:
		_apply_shot_data(_try_data)
	if next.is_empty():
		_is_break_shot = false
		# ブレイクの後の盤面なら、次は PLAY キュー
		_return_to_play_cue = not prev.is_empty() and bool((prev["snapshot"] as Dictionary).get("break_pending", false))
	if moved_forward and not prev.is_empty():
		var fouls: Array[NineBallRules.FoulReason] = []
		fouls.assign(prev["fouls"])
		var msg: String = _foul_message(fouls)
		if not msg.is_empty():
			_foul_label.text = msg
			_foul_panel.visible = true


## REPLAY(モード中): 押すたびに1つ前のショットへ遡り(1回目は直前に打ったショット、最後は元のショット)、
## その盤面に戻して、そのショットをストロークの演出からもう一度打つ。
func _replay() -> void:
	if not _refrain.mode_active:
		return
	_stop_for_refrain()
	_match.reset_try_turn()
	var shot: Dictionary = _refrain.start_replay()
	if shot.is_empty():
		return
	var data: ShotData = shot["data"]
	_set_up_refrain_attempt(shot)
	var cue_ball: BallState = _physics.get_ball(0)
	if cue_ball == null or cue_ball.is_pocketed:
		return
	power = data.power
	_power_known = true
	_stroke.start(data, cue_ball.position)
	_game.set_cue_animating(true)


## ショット shot(RefrainManager.timeline の項目)を打つ前の状態(照準・撞点・キュー・ブレイクかどうか)にそろえる。
func _set_up_refrain_attempt(shot: Dictionary) -> void:
	if shot.is_empty():
		return
	_apply_shot_data(shot["data"])
	_is_break_shot = bool((shot["snapshot"] as Dictionary).get("break_pending", false))
	_return_to_play_cue = false
	aim_locked = true
	_power_known = false
	_clear_foul_banner()
	_view3d.reset_camera_orbit()


## APPLY ボタン: 確認の画面を出す(モード中に打ったショットの結果があるときだけ)。
func _confirm_apply_refrain() -> void:
	if _match.is_match():
		return  # 対戦中は練習の結果を本番にしない
	if not _refrain.can_apply() or _stroke.is_active():
		return
	var note: String = tr("THE RESULT ON THE TABLE BECOMES THE GAME.\nREFRAIN ENDS.")
	var discarded: int = _refrain.discarded_live_shots()
	if discarded == 1:
		note += "\n" + tr("1 LATER SHOT IN THE GAME IS DISCARDED.")
	elif discarded > 1:
		note += "\n" + tr("%d LATER SHOTS IN THE GAME ARE DISCARDED.") % discarded
	_refrain_apply_dialog.set_message(note)
	_open_panel(_refrain_apply_dialog)


## APPLY(確認後): モード中に打ったショットの結果を本番に反映し、モードを抜ける。
## 照準・撞点・キュー・ファウルの表示は今のまま(そのショットの後の状態)で続ける。
func _apply_refrain() -> void:
	_stop_for_refrain()
	if _refrain.apply().is_empty():
		return
	_is_break_shot = false
	aim_locked = true
	_power_known = false
	_view3d.reset_camera_orbit()


## REFRAIN モードを抜けて、本番の盤面と UI の状態に戻す。
func _exit_refrain() -> void:
	if not _refrain.mode_active:
		return
	_stop_for_refrain()
	var ui: Dictionary = _refrain.exit()
	if ui.is_empty():
		return
	aim_direction = ui["aim"]
	var spin: Vector2 = ui["spin"]
	_spin_control.set_spin(spin.x, spin.y)
	cue_kind = ui["cue_kind"]
	_elevations = (ui["elevations"] as Dictionary).duplicate()
	_cue_swap_time = -1.0
	_apply_cue_visual(cue_kind)
	_is_break_shot = ui["is_break_shot"]
	_return_to_play_cue = ui["return_to_play_cue"]
	aim_locked = true
	_power_known = false
	_foul_label.text = ui["foul_text"]
	_foul_panel.visible = ui["foul_visible"]
	_view3d.reset_camera_orbit()
	_return_to_review()


## 振り返りの TRY の練習を抜けたら、振り返りの同じページ・タブに戻る。
func _return_to_review() -> void:
	var state: Vector2i = _review_return
	_review_return = Vector2i(-1, 0)
	_try_data = null
	_match_hud.set_try_hint("")
	if state.x >= 0 and _match.is_match() and _match.rack_over:
		_review_panel.restore_on_open(state)
		open_review.call_deferred()


## REFRAIN モードのオン/オフで、REFRAIN ボタンを青くし、ツールバーを出す。
func _on_refrain_mode_changed(active: bool) -> void:
	if not active:
		_try_data = null
		_match_hud.set_try_hint("")
	RefrainStyle.apply_button(_refrain_button, active)
	_refrain_toolbar.visible = active
	if active:
		_refrain_toolbar.sync(_refrain.trails_visible)
	ToggleFx.play(_refrain_button)


## SETTINGS / REFRAIN 画面を開く。操作中のキュー・ゲージは解除する(開いている間はゲームが止まる)。
func _open_panel(panel: ModalPanel) -> void:
	if _settings_panel.is_open() or _refrain_panel.is_open() or _refrain_apply_dialog.is_open() \
			or (_review_panel != null and _review_panel.is_open()) or (_layout_panel != null and _layout_panel.is_open()):
		return
	if panel == _refrain_panel and _match.is_match():
		return  # AI 対戦中は REFRAIN を使わない(振り返りはラックの決着後の REVIEW)
	_set_holding_cue(false)
	_end_mouse_aim()
	_cancel_charge()
	_settings_panel.set_move_cue_ball_enabled(_game.can_shoot() and not _stroke.is_active() and not _match.is_match())
	if panel == _refrain_panel:
		_refrain_seen_serial = _tutorial.serial
		_sync_refrain_panel()
	_left_pressed = false
	_orbiting = false
	_looking = false
	panel.open()


func _clear_foul_banner() -> void:
	_foul_panel.visible = false
	_foul_label.text = ""


## 主画面が切り替わったとき。3Dでは照準を固定扱いにし、2Dに戻っても照準が飛ばないよう固定のまま渡す。
func _on_view_mode_changed(is_3d: bool) -> void:
	_set_holding_cue(false)
	_end_mouse_aim()
	_left_pressed = false
	_orbiting = false
	_looking = false
	if not _stroke.is_active():
		aim_locked = true
	_sync_view_mode_ui(is_3d)
	ToggleFx.play(_view_button)


## 主画面(2D/3D)に合わせてボタンの文字・表示をそろえる。
func _sync_view_mode_ui(is_3d: bool) -> void:
	if is_3d:
		aim_locked = true  # 3Dでは照準は常に固定扱い
	_view_button.text = "TAB: 2D VIEW" if is_3d else "TAB: 3D VIEW"
	_map_button.visible = is_3d


## 3Dのキュー操作モードのオン/オフ(クリック)。
func _toggle_mouse_aim() -> void:
	if mouse_aiming:
		_end_mouse_aim()
		return
	if _stroke.is_active() or _gauge.running or not _player_can_shoot():
		return
	mouse_aiming = true
	_orbiting = false
	_looking = false
	aim_locked = true
	_capture_wait = 0.0
	_capture_retry = 0.0
	cue_mode_uncaptured = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_on_mouse_captured()


## マウスの固定の状態を見る(毎フレーム、キュー操作モードの間)。
## ブラウザでは固定が非同期で効く(要求した次のフレームではまだ効いていないことがある)ので、
## 「まだ効いていない」と「効いた後に外れた」を区別する。以前は効く前に外れたとみなしてモードを終え、
## その後に固定だけが効いて、もう一度クリックしないとキュー操作モードに入れなかった。
func _update_mouse_capture(delta: float) -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if _capture_wait >= 0.0:
			_on_mouse_captured()
		return
	if cue_mode_uncaptured:
		return
	if _capture_wait < 0.0:
		# 固定できた後に外れた
		_end_mouse_aim()
		return
	_capture_wait += delta
	if _capture_wait >= CAPTURE_TIMEOUT:
		# 固定できなかった(ブラウザに断られた等)。カーソルを見せたままキュー操作モードを続ける(ユーザー指示 A)。
		# マウスを動かした分だけキューが動く(カーソルが画面の外へ出ると止まる)。クリック / Esc で終える
		_capture_wait = -1.0
		cue_mode_uncaptured = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE  # 遅れて固定が効かないよう要求を取り消す
		return
	_capture_retry += delta
	if _capture_retry >= CAPTURE_RETRY_INTERVAL:
		# 断られた場合に備えて要求し直す(Chrome は Esc で外した直後の要求を断ることがある)
		_capture_retry = 0.0
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_mouse_captured() -> void:
	_capture_wait = -1.0
	cue_mode_uncaptured = false
	_captured_at_msec = Time.get_ticks_msec()


## 固定した直後の、大きすぎるマウス移動か(ブラウザによっては最初の移動量が跳ぶ)。
func _is_capture_spike(rel: Vector2) -> bool:
	return Time.get_ticks_msec() - _captured_at_msec < CAPTURE_SETTLE_MSEC and rel.length() > CAPTURE_SPIKE_PX


func _end_mouse_aim() -> void:
	if not mouse_aiming:
		return
	mouse_aiming = false
	_looking = false
	_capture_wait = -1.0
	cue_mode_uncaptured = false
	# 固定の要求中(まだ効いていない)でも取り消す
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## ゲージを動かし始める。照準はこの間固定する。
func _start_charge() -> void:
	if _gauge.running or _stroke.is_active() or not _player_can_shoot():
		return
	_end_mouse_aim()  # ゲージを止めるクリックのため、カーソルを戻す
	_locked_before_charge = aim_locked
	aim_locked = true
	_gauge.start()
	charge_started.emit()


## ゲージを止め、確定した強さでストロークアニメーションを開始する(発射はインパクト時)。
func _stop_and_fire() -> void:
	power = minf(_gauge.stop(), power_limit())  # 上限を超えた分は入らない
	_power_known = true
	_clear_foul_banner()
	var cue_ball: BallState = _physics.get_ball(0)
	if cue_ball == null or cue_ball.is_pocketed:
		aim_locked = false
		return
	_stroke.start(build_shot_data(), cue_ball.position)
	_game.set_cue_animating(true)


## ゲージを中止する(発射しない)。
func _cancel_charge() -> void:
	if not _gauge.running:
		return
	_gauge.stop()
	aim_locked = _locked_before_charge
	charge_cancelled.emit()


func _update_cue_visual(can_shoot: bool) -> void:
	var spin: Vector2 = Vector2(spin_x, spin_y)
	if _stroke.is_active() and _stroke.shot_data != null:
		var data: ShotData = _stroke.shot_data
		_cue.set_cue_state(
			true,
			_stroke.origin_position,
			data.aim_direction,
			_stroke.tip_distance,
			_stroke.dissolve_progress,
			data.cue_elevation
		)
		_view3d.set_cue_state(
			true,
			_stroke.origin_position,
			data.aim_direction,
			_stroke.tip_distance,
			_stroke.dissolve_progress,
			Vector2(data.spin_x, data.spin_y),
			true,
			data.cue_elevation
		)
		return
	var cue_ball: BallState = _physics.get_ball(0)
	if not can_shoot or cue_ball == null or cue_ball.is_pocketed:
		_cue.set_cue_state(false, Vector2.ZERO, aim_direction)
		_view3d.set_cue_state(false, Vector2.ZERO, aim_direction)
		return
	# 3Dでは打てる間は常にキューを構える。2D(ミニマップ含む)は照準を固定したときだけ表示する。
	# 3Dのキューは、構えている間はワイヤーフレーム、SHOOT を押した後(ゲージ中)は通常の表示
	var rest_tip: float = CueRenderer.REST_TIP_DISTANCE + _cue_swap_offset()
	_view3d.set_cue_state(true, cue_ball.position, aim_direction, rest_tip, 0.0, spin, _gauge.running, cue_elevation())
	if aim_locked:
		_cue.set_cue_state(true, cue_ball.position, aim_direction, rest_tip, 0.0, cue_elevation())
	else:
		_cue.set_cue_state(false, Vector2.ZERO, aim_direction)


## 台の矩形(レール込み)。プレイフィールド座標。
func _table_rect() -> Rect2:
	return Rect2(-TableGeometry.get_playfield_origin(), TableGeometry.get_outer_size())


func _update_aim_from_mouse() -> void:
	var cue: BallState = _physics.get_ball(0)
	if cue == null:
		return
	var mouse_pos: Vector2 = _balls_layer.get_local_mouse_position()
	if not _table_rect().has_point(mouse_pos):
		return  # 台の外(UI上など)では、最後の照準を保つ
	var to_mouse: Vector2 = mouse_pos - cue.position
	if to_mouse.length() < MIN_AIM_DISTANCE:
		return
	aim_direction = to_mouse.normalized()


## screen_pos: クリックした位置(画面座標)。台の外なら何もしない。
func _toggle_aim_lock(screen_pos: Vector2) -> void:
	if _stroke.is_active() or not _player_can_shoot():
		return
	if not _table_rect().has_point(_balls_layer.get_global_transform_with_canvas().affine_inverse() * screen_pos):
		return
	aim_locked = not aim_locked


## direction: -1 で反時計回り(画面上)、+1 で時計回り。ゲージ・ストローク中は固定。
func _fine_adjust_aim(direction: float) -> void:
	if aim_locked and not _gauge.running and not _stroke.is_active() and _player_can_shoot():
		aim_direction = aim_direction.rotated(direction * AIM_FINE_STEP)


func _refresh_labels() -> void:
	_aim_angle_label.text = tr("%.1f deg") % ShotPreview.angle_degrees(aim_direction)
	_update_aim_style()
	if _stroke.is_active():
		_aim_state_label.text = "STROKING"
	elif _match.is_match() and _match.rack_over and not _refrain.mode_active:
		_aim_state_label.text = "RACK OVER"
	elif not _match.is_human_turn():
		_aim_state_label.text = "CPU TURN"
	elif _holding_cue:
		_aim_state_label.text = "PLACING  CLICK: PLACE"
	elif _game.ball_in_hand and _player_can_shoot() and not mouse_aiming:
		_aim_state_label.text = "IN HAND  CLICK CUE BALL"
	elif _view_mode.is_3d:
		_aim_state_label.text = (
				(("CUE  WASD:SPIN  Q/E:ANGLE" if can_elevate_cue() else "CUE  WASD/DRAG:SPIN")
						if mouse_aiming else "VIEW  R-DRAG:TURN  CLICK:CUE"))
	elif not _can_cue_in_2d():
		_aim_state_label.text = "MAP  CLICK TABLE: 3D CUE"
	else:
		_aim_state_label.text = "LOCKED  WHEEL: FINE" if aim_locked else "FREE  CLICK: LOCK"
	_assist_button.text = "ASSIST ON" if assist_enabled else "ASSIST OFF"
	_map_button.text = "MAP ON" if _view_mode.map_visible else "MAP OFF"
	_cue_button.text = tr("%s CUE") % tr(CueType.display_name(cue_kind))
	_spin_value_label.text = "X %s\nY %s" % [ShotPreview.signed(spin_x), ShotPreview.signed(spin_y)]
	var stroking: bool = _stroke.is_active() and _stroke.shot_data != null
	_elevation_view.set_elevation(_stroke.shot_data.cue_elevation if stroking else cue_elevation())
	_elevation_view.set_cue(_stroke.shot_data.cue_kind if stroking else cue_kind,
			_stroke.shot_data.spin_y if stroking else spin_y)

	var limit: float = power_limit()
	# ゲージ中は現在値、撃ってから球が止まるまでは撃った強さ、次のショットの準備中は空(前回のゲージを残さない)
	var shot_in_progress: bool = _stroke.is_active() or _physics.is_any_moving()
	var bar_value: float = 0.0
	if _gauge.running:
		bar_value = _gauge.value
	elif shot_in_progress and _power_known:
		bar_value = minf(power, limit)
	_power_control.value = bar_value
	_power_control.limit = limit
	_power_control.charging = _gauge.running
	_power_control.adjustable = (
			CueType.is_power_limit_adjustable(cue_kind) and not _gauge.running and not _stroke.is_active())
	var shown_power: float = minf(_gauge.value if _gauge.running else power, limit)
	var power_text: String = "--"
	if _gauge.running or (shot_in_progress and _power_known):
		power_text = "%d%%" % roundi(shown_power * 100.0)
	_power_value_label.text = power_text
	if _stroke.is_active():
		_power_hint_label.text = "SHOOTING..."
	elif _gauge.running:
		_power_hint_label.text = " CLICK: STOP & FIRE"
	else:
		_power_hint_label.text = (
				tr("SHOOT  /  DRAG: LIMIT %d%%") % roundi(limit * 100.0)
				if CueType.is_power_limit_adjustable(cue_kind) else "SHOOT: START GAUGE")
	# ゲージ中は、案内の右側に ESC: CANCEL ボタンを出す(案内は左寄せ)
	_cancel_button.visible = _gauge.running
	_power_hint_label.horizontal_alignment = (
			HORIZONTAL_ALIGNMENT_LEFT if _gauge.running else HORIZONTAL_ALIGNMENT_CENTER)
	_preview.show_shot(build_shot_data(), power_text)


## AIMモジュールの色: キュー操作モードの間だけオレンジにする。
func _setup_aim_styles() -> void:
	_aim_style_normal = _aim_block.get_theme_stylebox("panel")
	_aim_style_cue = StyleBoxFlat.new()
	_aim_style_cue.bg_color = CUE_MODE_BG
	_aim_style_cue.border_color = CUE_MODE_BORDER
	_aim_style_cue.set_border_width_all(1)


func _update_aim_style() -> void:
	var cue_mode: bool = _view_mode.is_3d and mouse_aiming
	if cue_mode == _aim_style_is_cue:
		return
	_aim_style_is_cue = cue_mode
	_aim_block.add_theme_stylebox_override("panel", _aim_style_cue if cue_mode else _aim_style_normal)
	_aim_title.text = "CUE" if cue_mode else "AIM"


func _on_map_toggled(pressed: bool) -> void:
	_view_mode.set_map_visible(pressed)
	ToggleFx.play(_map_button)


## SPIN の矢印ボタン(X-, X+, Y-, Y+)。矢印はドット絵のアイコンを作って付ける。
func _setup_spin_buttons() -> void:
	var dirs: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.UP]
	var steps: Array[Vector2] = [
		Vector2(-SPIN_BUTTON_STEP, 0.0), Vector2(SPIN_BUTTON_STEP, 0.0),
		Vector2(0.0, -SPIN_BUTTON_STEP), Vector2(0.0, SPIN_BUTTON_STEP),
	]
	for i in range(_spin_buttons.size()):
		var button: Button = _spin_buttons[i]
		button.icon = PixelIcons.arrow(dirs[i])
		button.pressed.connect(_on_spin_step.bind(steps[i]))


func _on_spin_step(step: Vector2) -> void:
	if _stroke.is_active() or not _match.is_human_turn():
		return
	_spin_control.set_spin(clampf(spin_x + step.x, -1.0, 1.0), clampf(spin_y + step.y, -1.0, 1.0))


# --- AI 対戦 -------------------------------------------------------------------------------------

## プレイヤーが打てるか(ボールが止まっていて、AI の番でない)。
func _player_can_shoot() -> bool:
	return _game.can_shoot() and _match.is_human_turn()


## 手番が替わった: AI の番になったらプレイヤーの撞点などを預かり、プレイヤーの番に戻ったら返す。
func _on_turn_changed(player: int) -> void:
	_set_holding_cue(false)
	_end_mouse_aim()
	_cancel_charge()
	if player == MatchManager.AI and not _match.ai_plays_both:
		if _human_ui.is_empty():
			_human_ui = {
				"spin": Vector2(spin_x, spin_y),
				"elevations": _elevations.duplicate(),
				"cue_kind": cue_kind,
			}
	else:
		_restore_human_ui()


func _restore_human_ui() -> void:
	if _human_ui.is_empty():
		return
	var spin: Vector2 = _human_ui["spin"]
	_spin_control.set_spin(spin.x, spin.y)
	_elevations = (_human_ui["elevations"] as Dictionary).duplicate()
	var kind: CueType.Kind = _human_ui["cue_kind"]
	_human_ui = {}
	if _game.is_break_pending():
		kind = CueType.Kind.BREAK
	elif kind == CueType.Kind.BREAK:
		kind = CueType.Kind.PLAY
	_is_break_shot = _game.is_break_pending()
	_return_to_play_cue = false
	_swap_cue_to(kind)


## キューを持ち替える(手番によらない。AI の構え・手番の切り替え用)。
func _swap_cue_to(kind: CueType.Kind) -> void:
	if kind != cue_kind:
		cue_kind = kind
		_cue_swap_time = 0.0
		cue_swapped.emit(kind)


## AI が構えを見せる: 照準・撞点・キュー・キューの角度を合わせ、3Dの視点をキューの真後ろへ。
func _on_ai_aim(data: ShotData) -> void:
	_set_holding_cue(false)
	_end_mouse_aim()
	_cancel_charge()
	aim_direction = data.aim_direction.normalized()
	_spin_control.set_spin(data.spin_x, data.spin_y)
	_swap_cue_to(data.cue_kind)
	_elevations[data.cue_kind] = data.cue_elevation
	_power_known = false
	aim_locked = true
	if _view_mode.is_3d:
		_view3d.reset_camera_orbit()


## AI が打つ: ストロークを始める(当たった瞬間に Shot Controller へ渡る)。
func _on_ai_shot(data: ShotData) -> void:
	if _stroke.is_active() or not _game.can_shoot():
		return
	var cue_ball: BallState = _physics.get_ball(0)
	if cue_ball == null or cue_ball.is_pocketed:
		return
	power = data.power
	_power_known = true
	_clear_foul_banner()
	_stroke.start(data, cue_ball.position)
	_game.set_cue_animating(true)


## SETTINGS の TITLE: 操作中のものを止め、REFRAIN モードなら抜けて、タイトル画面を出す。
func _on_title_requested() -> void:
	_settings_panel.close()
	_exit_refrain()
	_stop_for_refrain()
	var title: TitleScreen = get_node_or_null("../TitleScreen") as TitleScreen
	if title != null:
		title.show_title()


## ラックの振り返りを開く(MatchHud の REVIEW・V キー。ラックが決着しているときだけ)。
func open_review() -> void:
	if _match.is_match() and _match.rack_over:
		_open_panel(_review_panel)


## 次のラックへ(MatchHud のクリック・Enter)。
func next_rack() -> void:
	_stop_for_refrain()
	_match.next_rack()
