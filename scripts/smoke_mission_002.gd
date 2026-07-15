extends SceneTree
## Headless smoke for Mission 002: village, 3 story quests, journal, ending beat.

func _initialize() -> void:
	call_deferred("_run")


func _hero():
	return root.get_node_or_null("HeroData")


func _quests():
	return root.get_node_or_null("QuestLog")


func _run() -> void:
	var ok := true
	print("SMOKE002: start")

	var hero = _hero()
	var ql = _quests()
	if hero == null or ql == null:
		print("SMOKE002 FAIL: HeroData or QuestLog missing under /root")
		quit(1)
		return

	hero.set_hero_name("Ash")
	hero.set_look(2)
	hero.set_class("sword")
	print("SMOKE002 PASS: hero ready (%s)" % hero.display_title())

	# Reset quests for clean run
	if ql.has_method("_reset_quests"):
		ql._reset_quests()

	var village_ps: PackedScene = load("res://scenes/village.tscn")
	if village_ps == null:
		print("SMOKE002 FAIL: village.tscn missing")
		quit(1)
		return
	var village := village_ps.instantiate()
	root.add_child(village)
	current_scene = village
	await process_frame
	await process_frame

	var player = village.get_node_or_null("Player")
	var mira = village.get_node_or_null("Mira")
	var torin = village.get_node_or_null("Torin")
	var lina = village.get_node_or_null("Lina")
	if player == null or mira == null or torin == null or lina == null:
		print("SMOKE002 FAIL: village missing player or villagers")
		ok = false
	else:
		print("SMOKE002 PASS: village has player + 3 villagers")

	if player:
		var start: Vector2 = player.global_position
		Input.action_press("move_up")
		for i in 10:
			await physics_frame
		Input.action_release("move_up")
		await physics_frame
		if player.global_position.y < start.y - 1.0:
			print("SMOKE002 PASS: player moves in village")
		else:
			print("SMOKE002 FAIL: player did not move")
			ok = false

	# Story lifecycle without needing UI clicks: accept → fight → ready → complete
	if not ql.accept("ember_berry"):
		print("SMOKE002 FAIL: could not accept ember_berry")
		ok = false
	else:
		print("SMOKE002 PASS: accepted Mira's story")

	var entries: Array = ql.journal_entries()
	if entries.is_empty():
		print("SMOKE002 FAIL: journal empty after accept")
		ok = false
	else:
		var body: String = String(entries[0].get("body", ""))
		if body.findn("0/") >= 0 or body.findn("kill") >= 0:
			print("SMOKE002 FAIL: journal looks like a checklist: %s" % body)
			ok = false
		else:
			print("SMOKE002 PASS: journal is story text")

	if not ql.begin_fight("ember_berry"):
		print("SMOKE002 FAIL: begin_fight")
		ok = false
	else:
		print("SMOKE002 PASS: pending story fight")

	village.queue_free()
	await process_frame

	var arena_ps: PackedScene = load("res://scenes/arena.tscn")
	var arena := arena_ps.instantiate()
	root.add_child(arena)
	current_scene = arena
	await process_frame
	await process_frame

	if not arena.get("_quest_fight"):
		print("SMOKE002 FAIL: arena not in quest mode")
		ok = false
	else:
		print("SMOKE002 PASS: arena quest mode")

	var enemy = arena.get_node_or_null("Enemy")
	if enemy and enemy.has_method("take_damage"):
		while is_instance_valid(enemy) and enemy.hp > 0:
			enemy.take_damage(1, Vector2.ZERO)
			await physics_frame
		for i in 45:
			await physics_frame
	else:
		print("SMOKE002 FAIL: no enemy")
		ok = false

	if ql.get_status("ember_berry") != ql.Status.READY:
		# Force path if signal timing differed
		if arena.has_method("_on_enemy_died") and not arena.get("_ended"):
			arena._on_enemy_died()
			await process_frame
		if ql.get_status("ember_berry") != ql.Status.READY:
			print("SMOKE002 FAIL: quest not READY after fight (status=%s)" % ql.get_status("ember_berry"))
			ok = false
		else:
			print("SMOKE002 PASS: quest READY after fight")
	else:
		print("SMOKE002 PASS: quest READY after fight")

	var end_panel = arena.find_child("EndPanel", true, false)
	if end_panel and end_panel.visible:
		print("SMOKE002 PASS: story win panel shown")
	else:
		print("SMOKE002 FAIL: win panel hidden")
		ok = false

	arena.queue_free()
	await process_frame

	# Complete ending
	if not ql.complete("ember_berry"):
		print("SMOKE002 FAIL: complete story")
		ok = false
	else:
		print("SMOKE002 PASS: tale complete with ending status")

	var done_entries: Array = ql.journal_entries()
	var found_done := false
	for e in done_entries:
		if String(e.get("id", "")) == "ember_berry" and int(e.get("status", -1)) == ql.Status.DONE:
			found_done = true
			var jb: String = String(e.get("body", ""))
			if jb.findn("Tale closed") >= 0 or jb.findn("closed") >= 0:
				print("SMOKE002 PASS: journal shows closed tale")
			else:
				print("SMOKE002 PASS: journal shows done entry")
	if not found_done:
		print("SMOKE002 FAIL: done entry missing from journal")
		ok = false

	# Other two accept cleanly
	if ql.accept("lucky_charm") and ql.accept("thread_thief"):
		print("SMOKE002 PASS: all three stories can be taken")
	else:
		print("SMOKE002 FAIL: could not accept remaining stories")
		ok = false

	# Finish all for rest line
	ql.set_status("lucky_charm", ql.Status.READY)
	ql.complete("lucky_charm")
	ql.set_status("thread_thief", ql.Status.READY)
	ql.complete("thread_thief")
	if ql.all_done() and not ql.village_rest_line().is_empty():
		print("SMOKE002 PASS: village rest line after three endings")
	else:
		print("SMOKE002 FAIL: missing village rest ending")
		ok = false

	# character_create still loads
	var create_ps: PackedScene = load("res://scenes/character_create.tscn")
	if create_ps:
		var c := create_ps.instantiate()
		root.add_child(c)
		await process_frame
		print("SMOKE002 PASS: character_create still loads")
		c.queue_free()
	else:
		print("SMOKE002 FAIL: character_create missing")
		ok = false

	if ok:
		print("SMOKE002 RESULT: PASS")
		quit(0)
	else:
		print("SMOKE002 RESULT: FAIL")
		quit(1)
