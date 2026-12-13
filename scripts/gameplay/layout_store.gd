class_name LayoutStore
extends RefCounted
## REFRAIN の LAYOUT(配置の記録): 盤面(GameManager.capture_snapshot の形)を SLOT_COUNT 個の枠に保存し、呼び出す。
## user://layouts.cfg に保存するので、ゲームを閉じても残る。物理・ルールは扱わない(盤面を戻すのは RefrainManager)。

const SLOT_COUNT: int = 5
const SECTION: String = "layouts"

## 保存先(テストでは差し替える)。
static var path: String = "user://layouts.cfg"


## 枠 slot の記録({ "snapshot", "saved_at"(Unix 時刻・秒) })。空なら {}。
static func load_slot(slot: int) -> Dictionary:
	var config: ConfigFile = _open()
	var value: Variant = config.get_value(SECTION, _key(slot), {})
	if typeof(value) != TYPE_DICTIONARY or not (value as Dictionary).has("snapshot"):
		return {}
	return value


## すべての枠の記録(空の枠は {})。
static func load_all() -> Array[Dictionary]:
	var config: ConfigFile = _open()
	var result: Array[Dictionary] = []
	for i in range(SLOT_COUNT):
		var value: Variant = config.get_value(SECTION, _key(i), {})
		result.append(value if typeof(value) == TYPE_DICTIONARY and (value as Dictionary).has("snapshot") else {})
	return result


## 枠 slot に盤面を保存する(前の記録は上書き)。保存できたら true。
static func save_slot(slot: int, snapshot: Dictionary) -> bool:
	if slot < 0 or slot >= SLOT_COUNT or snapshot.is_empty():
		return false
	var stored: Dictionary = snapshot.duplicate(true)
	# 手球を戻すのを待っている途中の状態は残さない
	stored["respawn_pending"] = false
	var config: ConfigFile = _open()
	config.set_value(SECTION, _key(slot), {"snapshot": stored, "saved_at": int(Time.get_unix_time_from_system())})
	return config.save(path) == OK


## 枠 slot の記録を消す。
static func clear_slot(slot: int) -> void:
	var config: ConfigFile = _open()
	if config.has_section_key(SECTION, _key(slot)):
		config.erase_section_key(SECTION, _key(slot))
		config.save(path)


## 盤面に残っている的球の数(手球と落ちた球を除く)。
static func balls_left(snapshot: Dictionary) -> int:
	var count: int = 0
	for entry in snapshot.get("balls", []):
		if int(entry["id"]) != 0 and not bool(entry["pocketed"]):
			count += 1
	return count


static func _open() -> ConfigFile:
	var config: ConfigFile = ConfigFile.new()
	if FileAccess.file_exists(path):
		config.load(path)
	return config


static func _key(slot: int) -> String:
	return "slot_%d" % (slot + 1)
