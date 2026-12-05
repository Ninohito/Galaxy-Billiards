extends SceneTree
## チュートリアルの案内が場面に合っているかを目で確かめるためのキャプチャ(ウィンドウを開いて実行する)。
## ランダムな盤面から、狙う球(最小番号)をポケットへ狙ったショット(狙いのぶれ・強さ・撞点はランダム)を物理だけで打ち、
## 案内の理由(TutorialAdvisor.analyze)ごとに例を集める。例ごとに、止まった盤面(2D)と REFRAIN 画面の ADVICE を
## 1枚にまとめて build/tutorial_<理由>.png に保存し、判定に使った値を標準出力に出す。
## 実行: <Godot> --path . -s res://tests/tutorial_scenes.gd

const TRIALS: int = 400

var _examples: Dictionary = {}


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_simulate()
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(20)
	var view: ViewModeController = main.get_node("ViewModeController")
	var gm: GameManager = main.get_node("GameManager")
	var ui: UIController = main.get_node("GameUI")
	var advisor: TutorialAdvisor = main.get_node("TutorialAdvisor")
	var panel: RefrainPanel = main.get_node("GameUI/RefrainPanel")
	GameSettings.ensure_loaded()
	GameSettings.tutorial_mode = true
	view.set_3d(false)
	await _frames(30)
	for reason in range(TutorialAdvisor.REASON_NAMES.size()):
		if not _examples.has(reason):
			print("%-14s: no example in %d trials" % [TutorialAdvisor.REASON_NAMES[reason], TRIALS])
			continue
		var ex: Dictionary = _examples[reason]
		print("%-14s: trial %d  %s" % [TutorialAdvisor.REASON_NAMES[reason], ex["trial"], ex["info"]])
		gm.restore_snapshot(ex["after"])
		advisor.reasons.assign(ex["reasons"])
		await _frames(6)
		var board: Image = root.get_texture().get_image()
		ui._sync_refrain_panel()
		panel.open()
		# この理由のページまでめくる
		for k in range(panel.advice_count()):
			if panel.shown_advice() == reason:
				break
			panel._turn_advice(1)
		await _frames(4)
		var shot: Image = root.get_texture().get_image()
		panel.close()
		var window: Rect2i = Rect2i(panel.get_node("Window").get_global_rect())
		var sheet: Image = Image.create(board.get_width(), board.get_height() + window.size.y, false, board.get_format())
		sheet.blit_rect(board, Rect2i(Vector2i.ZERO, board.get_size()), Vector2i.ZERO)
		sheet.blit_rect(shot, window, Vector2i(0, board.get_height()))
		var name: String = TutorialAdvisor.REASON_NAMES[reason].to_lower().replace(" ", "_")
		sheet.save_png(ProjectSettings.globalize_path("res://build/tutorial_%s.png" % name))
	quit()


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


## ランダムな盤面で打ち、理由ごとに最初の例を集める。
func _simulate() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2026
	var size: Vector2 = TableGeometry.PLAYFIELD_SIZE
	var r: float = TableGeometry.BALL_RADIUS
	var pockets: Array[PocketShape] = RailGeometry.build_pockets()
	var world: BilliardPhysicsWorld = BilliardPhysicsWorld.new()
	for trial in range(TRIALS):
		var states: Array[BallState] = []
		var count: int = rng.randi_range(3, 9)
		var ids: Array[int] = [0]
		for id in range(10 - count, 10):
			ids.append(id)
		for id in ids:
			var p: Vector2
			var ok: bool = false
			while not ok:
				p = Vector2(rng.randf_range(r * 1.05, size.x - r * 1.05), rng.randf_range(r * 1.05, size.y - r * 1.05))
				ok = true
				for s in states:
					if s.position.distance_to(p) < r * 2.2:
						ok = false
			states.append(BallState.new(id, p))
		world.setup(states)
		var cue: BallState = states[0]
		var target: BallState = NineBallRules.get_lowest_target(states)
		# いちばん薄くないポケットへのゴーストボールを、少しぶらして狙う
		var best_dir: Vector2 = (target.position - cue.position).normalized()
		var best_cut: float = PI
		for pocket in pockets:
			var to_pocket: Vector2 = (pocket.mouth_center - target.position).normalized()
			var ghost: Vector2 = target.position - to_pocket * r * 2.0
			var cut: float = absf((ghost - cue.position).angle_to(to_pocket))
			if cut < best_cut:
				best_cut = cut
				best_dir = (ghost - cue.position).normalized()
		var aim: Vector2 = best_dir.rotated(deg_to_rad(rng.randf_range(-4.0, 4.0)))
		if rng.randf() < 0.1:
			aim = Vector2.from_angle(rng.randf() * TAU)  # たまに全然違う向き(空振り・違う球)
		var power: float = rng.randf_range(0.15, 1.25)
		var snapshot: Dictionary = _snapshot(states, false)
		var rules: NineBallRules = NineBallRules.new()
		rules.begin_shot(states)
		var on_hit: Callable = func(a: int, b: int) -> void: rules.on_balls_collided(a, b)
		var on_pocket: Callable = func(id: int) -> void: rules.on_ball_pocketed(id)
		world.balls_collided.connect(on_hit)
		world.ball_pocketed.connect(on_pocket)
		cue.velocity = aim * ShotController.shot_speed(power, CueType.Kind.PLAY)
		cue.spin = ShotController.spin_for(cue.velocity, rng.randf_range(-1.0, 1.0), CueType.Kind.PLAY)
		var travel: Dictionary = {}
		var last: Dictionary = {}
		for s in states:
			travel[s.ball_id] = 0.0
			last[s.ball_id] = s.position
		var steps: int = 0
		while world.is_any_moving() and steps < 120 * 60:
			world.step(BilliardPhysicsWorld.FIXED_DT)
			steps += 1
			for s in states:
				travel[s.ball_id] = float(travel[s.ball_id]) + s.position.distance_to(last[s.ball_id])
				last[s.ball_id] = s.position
		world.balls_collided.disconnect(on_hit)
		world.ball_pocketed.disconnect(on_pocket)
		var fouls: Array[NineBallRules.FoulReason] = rules.finish_shot()
		var in_hand: bool = not fouls.is_empty()
		var result: Dictionary = TutorialAdvisor.analyze(snapshot, states, fouls, in_hand, travel)
		var reasons: Array = result["reasons"]
		for reason in reasons:
			if _examples.has(reason):
				continue
			var longest: float = 0.0
			for id in travel:
				longest = maxf(longest, float(travel[id]))
			var info: String = "reasons=%s power=%d%% longest=%.2f lengths" % [
					_names(reasons), roundi(power * 100.0), longest / size.x]
			var t: BallState = NineBallRules.get_lowest_target(states)
			if not cue.is_pocketed and t != null:
				var others: Array[Vector2] = []
				for s in states:
					if s != cue and s != t and not s.is_pocketed:
						others.append(s.position)
				info += " next=%d blocked=%.2f cut=%.1f" % [t.ball_id,
						TutorialAdvisor.blocked_fraction(cue.position, t.position, others),
						rad_to_deg(TutorialAdvisor.best_cut_angle(cue.position, t.position))]
				var cuts: PackedStringArray = []
				for pocket in pockets:
					var tp: Vector2 = (pocket.mouth_center - t.position).normalized()
					var g: Vector2 = t.position - tp * r * 2.0
					cuts.append("%.0f" % rad_to_deg(absf((g - cue.position).angle_to(tp))))
				info += "\n      cue=%s next=%s pockets(TL,TS,TR,BL,BS,BR)=%s" % [str(cue.position.round()), str(t.position.round()), ",".join(cuts)]
			var after: Dictionary = _snapshot(states, in_hand)
			_examples[reason] = {"trial": trial, "info": info, "reasons": reasons.duplicate(), "after": after}
	world.free()


func _names(reasons: Array) -> String:
	var parts: PackedStringArray = []
	for reason in reasons:
		parts.append(TutorialAdvisor.REASON_NAMES[reason])
	return ", ".join(parts)


## GameManager.capture_snapshot と同じ形(この盤面を main に読み込む)。足りない球は落ちたことにする。
func _snapshot(states: Array[BallState], in_hand: bool) -> Dictionary:
	var balls: Array[Dictionary] = []
	for id in range(10):
		var found: BallState = null
		for s in states:
			if s.ball_id == id:
				found = s
		if found != null:
			balls.append({"id": id, "position": found.position, "orientation": found.orientation, "pocketed": found.is_pocketed})
		else:
			balls.append({"id": id, "position": Vector2.ZERO, "orientation": Basis.IDENTITY, "pocketed": true})
	return {"balls": balls, "ball_in_hand": in_hand, "behind_head_string": false, "break_pending": false, "respawn_pending": false}
