class_name SoundSynth
extends RefCounted
## 効果音をコードで合成する(ファイルを使わない)。ドット絵に合うレトロ・SF寄りの短い音。
## build_all() で名前 -> AudioStreamWAV の辞書を作る(起動時に1回)。
## 本物の音のファイルに差し替えるときは、SoundManager の _streams に同じ名前で AudioStream を入れればよい。
## ノイズの乱数は種を固定しているので、毎回同じ音になる(物理・ショットの乱数とは無関係)。

const MIX_RATE: int = 22050


static func build_all() -> Dictionary:
	return {
		"cue": _cue(),
		"ball": _ball(),
		"cushion": _cushion(),
		"pocket": _pocket(),
		"click": _click(),
		"toggle": _toggle(),
		"gauge_start": _sweep(0.07, 420.0, 980.0, 0.35, true),
		"cancel": _sweep(0.10, 760.0, 280.0, 0.35, true),
		"cue_swap": _cue_swap(),
		"foul": _foul(),
	}


# --- 球の音 -------------------------------------------------------------------

## キューで撞く音: 先端の「コッ」(短い中音+低い胴鳴り+ごく短いノイズ)。
static func _cue() -> AudioStreamWAV:
	var n: int = _len(0.09)
	var out: PackedFloat32Array = _empty(n)
	var rng: RandomNumberGenerator = _rng(11)
	var lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / MIX_RATE
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.35
		out[i] = (sin(TAU * 980.0 * t) * exp(-t / 0.012) * 0.6
				+ sin(TAU * 210.0 * t) * exp(-t / 0.035) * 0.7
				+ lp * exp(-t / 0.004) * 0.8)
	return _to_stream(out)


## 球どうしの音: 硬く澄んだ「カチッ」(非整数倍の高い2音+ごく短いノイズ)。
static func _ball() -> AudioStreamWAV:
	var n: int = _len(0.07)
	var out: PackedFloat32Array = _empty(n)
	var rng: RandomNumberGenerator = _rng(23)
	for i in range(n):
		var t: float = float(i) / MIX_RATE
		out[i] = (sin(TAU * 2450.0 * t) * exp(-t / 0.010) * 0.7
				+ sin(TAU * 3970.0 * t) * exp(-t / 0.006) * 0.4
				+ sin(TAU * 1180.0 * t) * exp(-t / 0.018) * 0.25
				+ rng.randf_range(-1.0, 1.0) * exp(-t / 0.0015) * 0.5)
	return _to_stream(out)


## クッションの音: こもった「ドッ」(下がっていく低音+こもったノイズ)。
static func _cushion() -> AudioStreamWAV:
	var n: int = _len(0.13)
	var out: PackedFloat32Array = _empty(n)
	var rng: RandomNumberGenerator = _rng(37)
	var lp: float = 0.0
	var phase: float = 0.0
	for i in range(n):
		var t: float = float(i) / MIX_RATE
		var freq: float = lerpf(190.0, 95.0, minf(t / 0.08, 1.0))
		phase += TAU * freq / MIX_RATE
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.08
		out[i] = sin(phase) * exp(-t / 0.045) * 0.9 + lp * exp(-t / 0.02) * 1.6
	return _to_stream(out)


## ポケットの音: 縁で数回カタカタ鳴ってから、SFっぽく下がる「ポゥン」。
static func _pocket() -> AudioStreamWAV:
	var n: int = _len(0.42)
	var out: PackedFloat32Array = _empty(n)
	var rng: RandomNumberGenerator = _rng(41)
	var rattles: Array[float] = [0.0, 0.032, 0.058, 0.077]
	var phase: float = 0.0
	for i in range(n):
		var t: float = float(i) / MIX_RATE
		var v: float = 0.0
		for k in range(rattles.size()):
			var dt: float = t - rattles[k]
			if dt >= 0.0 and dt < 0.03:
				var amp: float = 0.55 * pow(0.65, k)
				v += (sin(TAU * 1650.0 * dt) * exp(-dt / 0.006) + rng.randf_range(-1.0, 1.0) * exp(-dt / 0.002) * 0.5) * amp
		var ts: float = t - 0.07
		if ts >= 0.0:
			var freq: float = lerpf(520.0, 150.0, minf(ts / 0.3, 1.0))
			phase += TAU * freq / MIX_RATE
			var env: float = minf(ts / 0.015, 1.0) * exp(-ts / 0.13)
			v += (sin(phase) * 0.8 + sin(phase * 2.0) * 0.15) * env * 0.6
		out[i] = v
	return _to_stream(out)


# --- UIの音 -------------------------------------------------------------------

## ボタンの「ピッ」(柔らかい矩形波)。
static func _click() -> AudioStreamWAV:
	var n: int = _len(0.035)
	var out: PackedFloat32Array = _empty(n)
	for i in range(n):
		var t: float = float(i) / MIX_RATE
		out[i] = _soft_square(TAU * 1250.0 * t) * exp(-t / 0.012) * 0.5
	return _to_stream(out)


## 切り替えの「ピポッ」(2音)。
static func _toggle() -> AudioStreamWAV:
	var n: int = _len(0.075)
	var out: PackedFloat32Array = _empty(n)
	for i in range(n):
		var t: float = float(i) / MIX_RATE
		var freq: float = 900.0 if t < 0.035 else 1350.0
		var local: float = t if t < 0.035 else t - 0.035
		out[i] = _soft_square(TAU * freq * t) * exp(-local / 0.02) * 0.45
	return _to_stream(out)


## 上がる/下がる短い音(ゲージ開始・中止)。
static func _sweep(length: float, from_hz: float, to_hz: float, amp: float, square: bool) -> AudioStreamWAV:
	var n: int = _len(length)
	var out: PackedFloat32Array = _empty(n)
	var phase: float = 0.0
	for i in range(n):
		var u: float = float(i) / float(n)
		phase += TAU * lerpf(from_hz, to_hz, u) / MIX_RATE
		var wave: float = _soft_square(phase) if square else sin(phase)
		out[i] = wave * amp * (1.0 - u) * minf(u * 20.0, 1.0)
	return _to_stream(out)


## キューの持ち替え: 「シュッ」(こもったノイズの山)。
static func _cue_swap() -> AudioStreamWAV:
	var n: int = _len(0.16)
	var out: PackedFloat32Array = _empty(n)
	var rng: RandomNumberGenerator = _rng(53)
	var lp: float = 0.0
	for i in range(n):
		var u: float = float(i) / float(n)
		lp += (rng.randf_range(-1.0, 1.0) - lp) * lerpf(0.05, 0.3, u)
		out[i] = lp * sin(PI * u) * 1.4
	return _to_stream(out)


## ファウル: 低い「ブブッ」(うなる矩形波を2回)。
static func _foul() -> AudioStreamWAV:
	var n: int = _len(0.3)
	var out: PackedFloat32Array = _empty(n)
	for i in range(n):
		var t: float = float(i) / MIX_RATE
		var on: bool = t < 0.11 or (t > 0.15 and t < 0.27)
		if not on:
			continue
		var local: float = t if t < 0.11 else t - 0.15
		var env: float = minf(local / 0.005, 1.0) * (1.0 - local / 0.12)
		out[i] = (_soft_square(TAU * 150.0 * t) + _soft_square(TAU * 158.0 * t)) * 0.25 * env
	return _to_stream(out)


# --- 共通 ---------------------------------------------------------------------

static func _len(seconds: float) -> int:
	return int(seconds * MIX_RATE)


static func _empty(n: int) -> PackedFloat32Array:
	var a: PackedFloat32Array = PackedFloat32Array()
	a.resize(n)
	return a


static func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


## 角を少し丸めた矩形波(耳に痛くないように)。
static func _soft_square(phase: float) -> float:
	return clampf(sin(phase) * 3.0, -1.0, 1.0)


## 最大値を 0.9 にそろえて、16bit モノラルの AudioStreamWAV にする。
static func _to_stream(samples: PackedFloat32Array) -> AudioStreamWAV:
	var peak: float = 0.0001
	for v in samples:
		peak = maxf(peak, absf(v))
	var gain: float = 0.9 / peak
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		bytes.encode_s16(i * 2, int(clampf(samples[i] * gain, -1.0, 1.0) * 32767.0))
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = bytes
	return stream
