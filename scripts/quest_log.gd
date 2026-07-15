extends Node
## Mission 002: little stories, not checklists. Journal remembers the tale, not a kill counter.

signal quests_changed
signal quest_accepted(quest_id: String)
signal quest_ready(quest_id: String)
signal quest_completed(quest_id: String)

enum Status { HIDDEN, AVAILABLE, ACTIVE, READY, DONE }

## Set before entering arena for a story fight. Cleared when the fight resolves.
var pending_fight_id: String = ""

## Ordered for journal display.
const QUEST_ORDER: Array[String] = ["ember_berry", "lucky_charm", "thread_thief"]

var _quests: Dictionary = {}


func _ready() -> void:
	_reset_quests()


func _reset_quests() -> void:
	_quests = {
		"ember_berry": {
			"id": "ember_berry",
			"giver": "Mira",
			"giver_title": "the baker",
			"title": "The Ember Berry",
			"place": "the ridge bush",
			"hook": "My father hasn't slept. The last ember-berry on the ridge bush ripened today — the tea eases his fever. A red-eyed beast nested under the bush and won't let me near.\n\nI only need one fruit. Will you go, for him?",
			"accept_line": "Thank you. Be careful on the ridge — it strikes when you get close.",
			"journal_active": "Mira's father is fevered. The last ember-berry waits on the ridge — a beast guards the bush.",
			"journal_ready": "You took the berry from the ridge. Mira is waiting by the oven.",
			"resolve": "You brought it warm. Father drank the tea and his eyes cleared. He asked your name.\n\nI told him: {name}. Emberhollow won't forget who walked the ridge for a sick man.",
			"journal_done": "Tale closed: you brought Mira's father the ember-berry. He knows your name.",
			"enemy_label": "Ridge beast",
			"win_line": "The ridge goes quiet. The ember-berry is yours to carry home.",
			"status": Status.AVAILABLE,
		},
		"lucky_charm": {
			"id": "lucky_charm",
			"giver": "Torin",
			"giver_title": "the old woodsman",
			"title": "Sister's Luck",
			"place": "the stump trail",
			"hook": "Don't laugh. This charm was my sister's. A night-critter snatched it when I flinched by the stump trail.\n\nI can still hear her laugh when I hold it. Bring it back if you find the courage I lost.",
			"accept_line": "Then go. Past the stump. If you freeze — keep walking anyway.",
			"journal_active": "Torin's sister left him a charm. A night-critter took it on the stump trail. He is waiting for it — and for courage he thinks he spent.",
			"journal_ready": "The charm is cold in your hand. Torin waits by the well.",
			"resolve": "You didn't mock an old man. That's rarer than gold.\n\nKeep a shred of this luck, {name}. When fear bites, remember Torin's sister wouldn't have run.",
			"journal_done": "Tale closed: you returned Torin's sister's charm. He shared her courage with you.",
			"enemy_label": "Night-critter",
			"win_line": "The critter scatters. The charm rests in the leaves — still warm with an old laugh.",
			"status": Status.AVAILABLE,
		},
		"thread_thief": {
			"id": "thread_thief",
			"giver": "Lina",
			"giver_title": "the weaver",
			"title": "The Thread Thief",
			"place": "the dusk loom-yard",
			"hook": "Something with paper-thin wings shreds my cloth at dusk. Not for food — for spite, I think.\n\nMy daughter needs a cloak before the cold. Stop the thief, and I'll stitch your colors into something that says you belong here.",
			"accept_line": "Go at dusk-light. It hates firm steps. Make yours firm.",
			"journal_active": "Lina's cloth is ruined each dusk by a winged thief. Her daughter needs a cloak. The loom-yard waits for a hero who will stand still for craft.",
			"journal_ready": "The thief is gone. Lina's loom is waiting for your colors.",
			"resolve": "The moth is gone. Look — your cloak colors are on this badge: {look}.\n\nWear it, {name}, so Emberhollow knows whose hands kept us warm.",
			"journal_done": "Tale closed: you stopped the thread thief. Lina stitched your colors into a village badge.",
			"enemy_label": "Thread thief",
			"win_line": "Wings tear on thorns. The loom-yard is quiet enough to hear thread again.",
			"status": Status.AVAILABLE,
		},
	}
	pending_fight_id = ""
	quests_changed.emit()


func get_quest(quest_id: String) -> Dictionary:
	return _quests.get(quest_id, {})


func get_status(quest_id: String) -> int:
	var q: Dictionary = get_quest(quest_id)
	if q.is_empty():
		return Status.HIDDEN
	return int(q.get("status", Status.HIDDEN))


func set_status(quest_id: String, status: int) -> void:
	if not _quests.has(quest_id):
		return
	_quests[quest_id]["status"] = status
	quests_changed.emit()
	match status:
		Status.ACTIVE:
			quest_accepted.emit(quest_id)
		Status.READY:
			quest_ready.emit(quest_id)
		Status.DONE:
			quest_completed.emit(quest_id)


func accept(quest_id: String) -> bool:
	if get_status(quest_id) != Status.AVAILABLE:
		return false
	set_status(quest_id, Status.ACTIVE)
	return true


func begin_fight(quest_id: String) -> bool:
	var st := get_status(quest_id)
	if st != Status.ACTIVE and st != Status.READY:
		# Allow re-fight only while active (before ready).
		if st != Status.ACTIVE:
			return false
	if st == Status.READY:
		return false
	pending_fight_id = quest_id
	return true


func mark_fight_won() -> void:
	if pending_fight_id.is_empty():
		return
	var qid := pending_fight_id
	pending_fight_id = ""
	if get_status(qid) == Status.ACTIVE:
		set_status(qid, Status.READY)


func mark_fight_lost() -> void:
	# Keep the quest active; story is not failed by one fall.
	pending_fight_id = ""


func complete(quest_id: String) -> bool:
	if get_status(quest_id) != Status.READY:
		return false
	set_status(quest_id, Status.DONE)
	## Closing a tale pays XP — stories grow the hero, not kill counters.
	if HeroData != null and HeroData.has_method("award_xp"):
		HeroData.award_xp(HeroData.XP_QUEST, "quest:%s" % quest_id)
	return true


func format_story(text: String) -> String:
	return text.format({
		"name": HeroData.hero_name if not HeroData.hero_name.is_empty() else "hero",
		"look": HeroData.get_look_label(),
		"class": HeroData.get_class_label(),
	})


func journal_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for qid in QUEST_ORDER:
		var q: Dictionary = get_quest(qid)
		if q.is_empty():
			continue
		var st: int = int(q["status"])
		if st == Status.HIDDEN or st == Status.AVAILABLE:
			continue
		var body := ""
		match st:
			Status.ACTIVE:
				body = String(q["journal_active"])
			Status.READY:
				body = String(q["journal_ready"])
			Status.DONE:
				body = String(q["journal_done"])
		out.append({
			"id": qid,
			"title": q["title"],
			"giver": q["giver"],
			"status": st,
			"status_label": _status_label(st),
			"body": format_story(body),
		})
	return out


func done_count() -> int:
	var n := 0
	for qid in QUEST_ORDER:
		if get_status(qid) == Status.DONE:
			n += 1
	return n


func all_done() -> bool:
	return done_count() >= QUEST_ORDER.size()


func village_rest_line() -> String:
	if not all_done():
		return ""
	return "Emberhollow sleeps safer tonight because of you, %s. Three little stories. Your name on all of them." % (
		HeroData.hero_name if not HeroData.hero_name.is_empty() else "hero"
	)


func _status_label(st: int) -> String:
	match st:
		Status.ACTIVE:
			return "In progress"
		Status.READY:
			return "Ready to close"
		Status.DONE:
			return "Tale complete"
		_:
			return ""


func is_in_quest_fight() -> bool:
	return not pending_fight_id.is_empty()


func current_fight_quest() -> Dictionary:
	if pending_fight_id.is_empty():
		return {}
	return get_quest(pending_fight_id)


func reset_for_new_hero() -> void:
	_reset_quests()


func export_state() -> Dictionary:
	var qs: Dictionary = {}
	for qid in QUEST_ORDER:
		qs[qid] = get_status(qid)
	return {
		"quests": qs,
		"pending_fight_id": pending_fight_id,
	}


func import_state(state: Dictionary) -> void:
	_reset_quests()
	var qs: Dictionary = state.get("quests", {})
	for qid in QUEST_ORDER:
		if qs.has(qid):
			var st := int(qs[qid])
			if _quests.has(qid):
				_quests[qid]["status"] = clampi(st, Status.HIDDEN, Status.DONE)
	pending_fight_id = String(state.get("pending_fight_id", ""))
	## Never leave a mid-fight arm after a cold load — send them home clean.
	pending_fight_id = ""
	quests_changed.emit()
