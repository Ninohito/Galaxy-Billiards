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

1. **狙う** … 手球を撞く向きを決める
2. **撞点を決める** … SPIN の円で、手球のどこを撞くか(押し・引き)を選ぶ
3. **撞く** … SHOOT でパワーゲージが動き出し、クリックで止めた強さで撞く

ルールは9ボール。いちばん小さい番号の球に最初に当て、最後に9番を落とします。
ファウルの後は手球を好きな位置に置けます(手球の周りに黄緑のリングが出ている間)。

## 基本操作

### ショット

| 操作 | 内容 |
|---|---|
| SHOOT / Enter | パワーゲージを動かす |
| クリック / Enter | ゲージを止めて撞く |
| 右クリック / Esc | ゲージを中止 |
| SPIN の円 | 撞点を選ぶ(右クリックで中央に戻す) |
| 1 / 2 / 3 | キューの持ち替え(PLAY / BREAK / JUMP) |
| 手球をクリック | 手球を持ち上げて動かす(リングが出ているとき) |

### 3D表示(起動時)

| 操作 | 内容 |
|---|---|
| 台をクリック | キュー操作モードに入る(もう一度クリック / Esc で戻る) |
| マウス移動(キュー操作中) | 左右で狙い、上下で撞点 |
| 中ボタンドラッグ / 2本指 | 視点を回す |
| ピンチ / Ctrl+ホイール / + − | 拡大・縮小 |
| Shift(押している間) | 台全体を見渡す |
| C | キューの真後ろに視点を戻す |

### 2D表示

| 操作 | 内容 |
|---|---|
| カーソル移動 | 狙いがカーソルに追従 |
| クリック | 狙いを固定 / 解除 |
| ホイール | 固定中の狙いを微調整 |

### その他

| 操作 | 内容 |
|---|---|
| TAB | 2D ⇔ 3D の切り替え |
| R | ラックを組み直す |
| Backspace | REFRAIN(練習モード)を開く |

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
