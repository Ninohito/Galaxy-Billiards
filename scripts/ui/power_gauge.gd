class_name PowerGauge
extends RefCounted
## 上下するパワーゲージの動き(ロジックのみ。表示は PowerControl)。
## 0 から上昇して上限で折り返し、0 まで下降して折り返す、を繰り返す。
## 動く速さは現在値が大きいほど速く、高パワー側ほどタイミングが難しくなる。

const MAX_VALUE: float = ShotData.MAX_POWER
## 値が 0 のときの速さ(1.0 = 100% / 秒)。
const BASE_SPEED: float = 1.4
## 値が 1.0 増えるごとに加わる速さ。上限(200%)での速さは BASE_SPEED + ACCEL * MAX_VALUE。
## おおよそのパワーしか狙えないくらいの速さにして、難易度を高めにしている(暫定値)。
const ACCEL: float = 1.75
## 速さが値に依存するので、長いフレームは小分けにして積分する(秒)。
const MAX_STEP: float = 0.005

var value: float = 0.0
var running: bool = false

var _direction: float = 1.0


## 0 から上昇を始める(キューの上限によらず、常に 0〜MAX_VALUE を往復する)。
func start() -> void:
	value = 0.0
	_direction = 1.0
	running = true


## 止めて、そのときの値を返す。
func stop() -> float:
	running = false
	return value


func advance(delta: float) -> void:
	if not running:
		return
	var remaining: float = delta
	while remaining > 0.0:
		var step: float = minf(remaining, MAX_STEP)
		value += _direction * (BASE_SPEED + ACCEL * value) * step
		if value >= MAX_VALUE:
			value = MAX_VALUE
			_direction = -1.0
		elif value <= 0.0:
			value = 0.0
			_direction = 1.0
		remaining -= step
