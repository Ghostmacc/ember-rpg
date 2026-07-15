extends Node
## The hero you create — identity, growth, and the save that keeps them real between sessions.

signal hero_changed
signal xp_changed(current_xp: int, needed: int, level: int)
signal xp_gained(amount: int, source: String)
signal level_up_ready(new_level: int)
signal stats_changed
signal save_completed(ok: bool)
signal load_completed(ok: bool)

const LOOK_COLORS: Array[Color] = [
	Color(0.30, 0.55, 0.95), # blue cloak
	Color(0.30, 0.78, 0.40), # green cloak
	Color(0.92, 0.48, 0.18), # ember cloak
]
const LOOK_LABELS: Array[String] = ["Blue cloak", "Green cloak", "Ember cloak"]
const CLASSES: Array[String] = ["sword", "bow"]

const SAVE_PATH := "user://ember_hero_save.json"
const SAVE_VERSION := 1

## Graybox economy: one closed tale should feel like a level. Kills chip in.
const XP_MONSTER := 25
const XP_QUEST := 60
const BASE_MAX_HP := 5
const HP_PER_HEART := 2
const BASE_DAMAGE := 1
const DAMAGE_PER_SWORD := 1

var hero_name: String = ""
var look_index: int = 0
var hero_class: String = "sword"

var level: int = 1
var xp: int = 0
## Stat picks from level-ups. Heart = more life. Sword = harder hits.
var hearts: int = 0
var swords: int = 0
## Unspent level-ups waiting for the Heart / Sword choice.
var pending_level_ups: int = 0


func set_hero_name(value: String) -> void:
	hero_name = value.strip_edges()
	hero_changed.emit()


func set_look(index: int) -> void:
	look_index = clampi(index, 0, LOOK_COLORS.size() - 1)
	hero_changed.emit()


func set_class(class_id: String) -> void:
	if class_id in CLASSES:
		hero_class = class_id
		hero_changed.emit()


func get_look_color() -> Color:
	return LOOK_COLORS[look_index]


func get_look_label() -> String:
	return LOOK_LABELS[look_index]


func get_class_label() -> String:
	return "Sword" if hero_class == "sword" else "Bow"


func is_complete() -> bool:
	return hero_name.length() > 0 and hero_class in CLASSES


func display_title() -> String:
	if hero_name.is_empty():
		return "Unnamed hero"
	return "%s the %s" % [hero_name, get_class_label()]


func xp_needed_for_level(at_level: int = -1) -> int:
	## Level 1→2 costs 50. Each next step +30. Honest, readable growth.
	var lv := level if at_level < 0 else at_level
	return 50 + maxi(0, lv - 1) * 30


func get_max_hp() -> int:
	return BASE_MAX_HP + hearts * HP_PER_HEART


func get_damage() -> int:
	return BASE_DAMAGE + swords * DAMAGE_PER_SWORD


func xp_progress_label() -> String:
	return "Lv %d · XP %d / %d" % [level, xp, xp_needed_for_level()]


func stats_summary() -> String:
	return "♥%d  ⚔%d  dmg %d  HP %d" % [hearts, swords, get_damage(), get_max_hp()]


func reset_progression() -> void:
	level = 1
	xp = 0
	hearts = 0
	swords = 0
	pending_level_ups = 0
	xp_changed.emit(xp, xp_needed_for_level(), level)
	stats_changed.emit()


func start_new_hero(p_name: String, p_look: int, p_class: String) -> void:
	set_hero_name(p_name)
	set_look(p_look)
	set_class(p_class)
	reset_progression()
	if QuestLog != null and QuestLog.has_method("reset_for_new_hero"):
		QuestLog.reset_for_new_hero()
	save_game()


func award_xp(amount: int, source: String = "unknown") -> void:
	if amount <= 0:
		return
	xp += amount
	xp_gained.emit(amount, source)
	var leveled := false
	while xp >= xp_needed_for_level():
		xp -= xp_needed_for_level()
		level += 1
		pending_level_ups += 1
		leveled = true
	xp_changed.emit(xp, xp_needed_for_level(), level)
	if leveled:
		level_up_ready.emit(level)
	## Save XP gains even if the player quits mid-choice; pending choices re-open.
	save_game()


func has_pending_level_up() -> bool:
	return pending_level_ups > 0


func choose_heart() -> bool:
	return _apply_level_choice("heart")


func choose_sword() -> bool:
	return _apply_level_choice("sword")


func _apply_level_choice(kind: String) -> bool:
	if pending_level_ups <= 0:
		return false
	if kind == "heart":
		hearts += 1
	elif kind == "sword":
		swords += 1
	else:
		return false
	pending_level_ups -= 1
	stats_changed.emit()
	hero_changed.emit()
	save_game()
	return true


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game() -> bool:
	var payload := {
		"version": SAVE_VERSION,
		"hero": {
			"name": hero_name,
			"look_index": look_index,
			"hero_class": hero_class,
			"level": level,
			"xp": xp,
			"hearts": hearts,
			"swords": swords,
			"pending_level_ups": pending_level_ups,
		},
		"quests": {},
		"pending_fight_id": "",
	}
	if QuestLog != null and QuestLog.has_method("export_state"):
		var qstate: Dictionary = QuestLog.export_state()
		payload["quests"] = qstate.get("quests", {})
		payload["pending_fight_id"] = qstate.get("pending_fight_id", "")
	var json := JSON.stringify(payload, "\t")
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("HeroData: save failed (%s)" % FileAccess.get_open_error())
		save_completed.emit(false)
		return false
	f.store_string(json)
	f.close()
	save_completed.emit(true)
	return true


func load_game() -> bool:
	if not has_save():
		load_completed.emit(false)
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		load_completed.emit(false)
		return false
	var text := f.get_as_text()
	f.close()
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		load_completed.emit(false)
		return false
	var d: Dictionary = data
	var hero: Dictionary = d.get("hero", {})
	hero_name = String(hero.get("name", ""))
	look_index = clampi(int(hero.get("look_index", 0)), 0, LOOK_COLORS.size() - 1)
	var cls := String(hero.get("hero_class", "sword"))
	hero_class = cls if cls in CLASSES else "sword"
	level = maxi(1, int(hero.get("level", 1)))
	xp = maxi(0, int(hero.get("xp", 0)))
	hearts = maxi(0, int(hero.get("hearts", 0)))
	swords = maxi(0, int(hero.get("swords", 0)))
	pending_level_ups = maxi(0, int(hero.get("pending_level_ups", 0)))
	if QuestLog != null and QuestLog.has_method("import_state"):
		QuestLog.import_state({
			"quests": d.get("quests", {}),
			"pending_fight_id": d.get("pending_fight_id", ""),
		})
	hero_changed.emit()
	xp_changed.emit(xp, xp_needed_for_level(), level)
	stats_changed.emit()
	load_completed.emit(true)
	return true


func clear_save() -> void:
	if has_save():
		DirAccess.remove_absolute(SAVE_PATH)


## Absolute path for smoke tests / receipts (user:// may be under app data).
func save_path_global() -> String:
	return ProjectSettings.globalize_path(SAVE_PATH)
