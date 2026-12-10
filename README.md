# Galaxy Billiards(銀河撞球)

宇宙に浮かぶビリヤード台で遊ぶ、ドット絵の9ボール。
真上からの2D表示と、プレイヤー目線の3D表示を切り替えながら、狙いを定めて撞きます。

<p align="center">
  <a href="https://ninohito.github.io/Galaxy-Billiards/">
    <img src="documents/readme/play_button.svg" alt="クリックしてプレイ(ブラウザで開きます)" width="360">
  </a>
</p>

<p align="center">
  <img src="documents/readme/screenshot.png" alt="ゲーム画面(3D表示のブレイク)" width="640">
</p>

> 開発中のデモです。PCのブラウザ(マウスまたはトラックパッド)で遊んでください。

## 遊び方

起動するとタイトル画面(仮)が出ます。**PRACTICE**(1人で練習)か **VS CPU**(コンピューターと対戦)を選びます。
VS CPU の右のボタンで強さ(EASY / NORMAL / HARD)を選べます。タイトルには設定(歯車)の GAME タブの TITLE SCREEN から戻れます。

1. **狙う** … 3D画面で台をクリックしてキューを構え、マウスで撞く向きを決める
2. **撞点を決める** … 手球のどこを撞くか(押し・引き・ひねり)を選ぶ
3. **キューを選ぶ** … PLAY(通常)/ BREAK(ブレイク用)/ JUMP(ジャンプ用)。キューを立てるとマッセやジャンプになる
4. **撞く** … SHOOT でパワーゲージが動き出し、クリックで止めた強さで撞く

ルールは9ボール。いちばん小さい番号の球に最初に当て、最後に9番を落とします。
ファウルの後は手球を好きな位置に置けます(手球の周りに黄緑のリングが出ている間)。

**VS CPU** … ファウルせずに的球を落とせば続けて打ち、外すかファウルで交代。9番を正しく落とせばそのラックの勝ち、
3回続けてファウルすると負け。ファウル中に9番が落ちたら台に戻します。ブレイクはラックごとに交互です。CPU は、あなたが直前に打ったブレイクとは別の位置から打ちます。
画面上に得点と手番が出ます。CPU の番は操作できません。対戦中は R と REFRAIN は使えません。
ラックが決着したら **REVIEW**(または V キー)でそのラックを振り返れます。あなたのショットから改善の余地の大きいものを3本まで選び、何が起きたかと改善点、別の打ち方(チャンスから逆算・トラブル・スキャン・ゆとりのあるポジショニング・接点のイメージング・90度ベースのライン・自分にできそうな動き のうち合うもの)とその軌跡を出します。**TRY** を押すと、そのショットの盤面から選んだ打ち方で REFRAIN の練習ができ、画面上の練習の枠の BACK TO REVIEW で振り返りに戻ります。

**キューを立てる** … キューを立てて撞点の左右をずらすと、手球が曲がります(マッセ)。
JUMP キューを立てて強めに撞くと手球が跳び、手前の球を跳び越えられます(JUMP キューのときは照準線だけが出ます)。

## 基本操作

### ショット

| 操作 | 内容 |
|---|---|
| SHOOT / Enter | パワーゲージを動かす |
| クリック / Enter | ゲージを止めて撞く |
| Esc / ESC: CANCEL | ゲージを中止 |
| 1 / 2 / 3 / CUE ボタン | キューの持ち替え(PLAY / BREAK / JUMP) |
| 手球をクリック | 手球を持ち上げて動かす(リングが出ているとき) |

### 撞点とキューの角度

| 操作 | 内容 |
|---|---|
| SPIN の円 | 撞点を選ぶ(右クリックで中央に戻す) |
| SPIN の矢印 | 撞点を上下左右に少しずつ動かす |
| A / D | 撞点を左右に動かす(押しっぱなしで連続) |
| W / S | キューを立てる / 寝かせる(押しっぱなしで連続) |
| ANGLE の ▲▼ | キューを立てる / 寝かせる |
| Alt(Option)を押しながら | A / D / W / S を細かく |

キューを立てられるのは PLAY と JUMP だけです。立てると、横から見た図にキューの角度と撞点が出ます。

### 3D表示(起動時)

| 操作 | 内容 |
|---|---|
| 台をクリック | キュー操作モードに入る(もう一度クリック / Esc で戻る) |
| マウス移動(キュー操作中) | 左右で狙い、上下で撞点 |
| 左ドラッグ(キュー操作中) | 撞点を上下左右にずらす |
| 中ボタンドラッグ / Ctrl+ドラッグ(キュー操作中) | 左右でキューの中ほどを支点に回す、上下でキューの角度 |
| ホイール(キュー操作中) | 狙いを0.5度ずつ微調整 |
| 右ドラッグ / 矢印キー(キュー操作中) | 視点を動かす |
| 中ボタンドラッグ / Ctrl+ドラッグ / 2本指 | 視点を回す |
| ↑ ↓ | 視点の高さ |
| ホイール / ピンチ / Ctrl+ホイール / + − | 拡大・縮小(キュー操作中は Ctrl+ホイール) |
| Shift(押している間) | 台全体を見渡す |
| C | キューの真後ろに視点を戻す |

ブラウザでは、トラックパッドの2本指でキューの角度は変えられません。W / S か ANGLE の ▲▼ を使ってください。

### 2D表示(マップ)

2D表示は盤面を見渡すマップです。台をクリックすると3D表示に切り替わってキューを構えます。
REFRAIN 中は2D表示でも狙えます(カーソルに追従、クリックで固定、ホイールで微調整)。

### その他

| 操作 | 内容 |
|---|---|
| TAB / VIEW ボタン | 2D ⇔ 3D の切り替え |
| MAP ボタン | 3D画面にマップ(2Dの台)を重ねる / 消す |
| ASSIST ボタン | ゴーストボールと分離角の表示 |
| R | ラックを組み直す(練習のときだけ) |
| Backspace / REFRAIN ボタン | REFRAIN(練習モード)を開く |
| 歯車ボタン | 設定(言語・表示・音量など) |

**REFRAIN** … 直前のショットに戻って、同じ配置から何度でも打ち直せる練習モード。
← → でショットを行き来し、REPLAY で見返し、APPLY で練習の結果を本番に反映します。

## ダウンロード版

過去のバージョンは [Releases](https://github.com/Ninohito/Galaxy-Billiards/releases) から、Mac / Windows / Web 版をダウンロードできます。

## クレジット

効果音はフリー音源を使っています(詳細は [assets/audio/CREDITS.md](assets/audio/CREDITS.md))。

- ビリヤードの音: [Pool And Billiards SFX Pack](https://papapleygames.itch.io/pool-and-billiards) by SURAJ KISPOTTA(CC0)
- UIの音: [Interface Sounds](https://kenney.nl/assets/interface-sounds) by Kenney(CC0)
- Freesound(CC0): [snooker cue put on table](https://freesound.org/people/Caitlin_100/sounds/365536/)・[adding chalk to a snooker cue](https://freesound.org/people/Caitlin_100/sounds/365477/) by Caitlin_100、[hitting two wooden canes together](https://freesound.org/people/black_trillium/sounds/869018/) by black_trillium、[pool_break.wav](https://freesound.org/people/reg7783/sounds/204187/) by reg7783
- "[pool ball hit](https://freesound.org/people/kelsey_w/sounds/467054/)" by kelsey_w, licensed under [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/)(切り出して使用)

フォントは SIL Open Font License 1.1 のものを使っています(ライセンス文は [assets/fonts/](assets/fonts/))。

- 本文: [DotGothic16](https://github.com/fontworks-fonts/DotGothic16) by The DotGothic16 Project Authors
- 英語の見出し: [Silkscreen](https://github.com/googlefonts/silkscreen) by The Silkscreen Project Authors(Bold)

## 開発

- Godot 4.7.2(GDScript)
- main に push すると、Web 版が自動で [GitHub Pages](https://ninohito.github.io/Galaxy-Billiards/) に公開されます。
- `v0.1` のようなタグを push すると、その時点の Mac / Windows / Web 版が Releases に追加されます。
