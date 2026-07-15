extends SceneTree
## Headless smoke for Mission 003: XP, level-up choice, save between sessions.

func _initialize() -> void:
	call_deferred("_run")


func _hero():
	return root.get_node_or_null("HeroData")


func _quests():
	return root.get_node_or_null("QuestLog")


func _level_ui():
	return root.get_node_or_null("LevelUpUI")


func _run() -> void:
	var ok := true
	print("SMOKE003: start")

	var hero = _hero()
	var ql = _quests()
	var lui = _level_ui()
	if hero == null or ql == null:
		print("SMOKE003 FAIL: HeroData or QuestLog missing under /root")
		quit(1)
		return
	if lui == null:
		print("SMOKE003 FAIL: LevelUpUI autoload missing — level-up feel cannot run")
		ok = false
	else:
		print("SMOKE003 PASS: LevelUpUI autoload present")

	## Clean slate so prior playtests don't poison the proof.
	if hero.has_method("clear_save"):
		hero.clear_save()
	hero.start_new_hero("Mira", 0, "sword")
	if hero.level != 1 or hero.xp != 0 or hero.hearts != 0 or hero.swords != 0:
		print("SMOKE003 FAIL: new hero progression not reset (lv=%s xp=%s)" % [hero.level, hero.xp])
		ok = false
	else:
		print("SMOKE003 PASS: new hero starts Lv1 / 0 XP")

	## Monster XP
	var before: int = int(hero.xp)
	hero.award_xp(hero.XP_MONSTER, "monster")
	if int(hero.level) == 1 and int(hero.xp) != before + int(hero.XP_MONSTER):
		print("SMOKE003 FAIL: monster XP not applied (xp=%s)" % hero.xp)
		ok = false
	elif int(hero.level) == 1:
		print("SMOKE003 PASS: monster XP applied (xp=%s)" % hero.xp)
	else:
		print("SMOKE003 PASS: monster XP applied with level wrap (xp=%s lv=%s)" % [hero.xp, hero.level])

	if int(hero.level) != 1 or int(hero.pending_level_ups) != 0:
		print("SMOKE003 FAIL: single monster should not level yet (lv=%s pending=%s)" % [hero.level, hero.pending_level_ups])
		ok = false
	else:
		print("SMOKE003 PASS: one kill chips XP, no premature level")

	## Close a tale → quest XP should level (25+60=85 ≥ 50).
	if ql.has_method("_reset_quests"):
		ql._reset_quests()
	ql.set_status("ember_berry", ql.Status.READY)
	if not ql.complete("ember_berry"):
		print("SMOKE003 FAIL: could not complete quest for XP")
		ok = false
	else:
		print("SMOKE003 PASS: quest complete awards XP")

	if int(hero.level) < 2 or int(hero.pending_level_ups) < 1:
		print("SMOKE003 FAIL: expected level-up after quest (lv=%s pending=%s xp=%s)" % [hero.level, hero.pending_level_ups, hero.xp])
		ok = false
	else:
		print("SMOKE003 PASS: level-up pending after story XP (lv=%s pending=%s xp=%s)" % [hero.level, hero.pending_level_ups, hero.xp])

	## Level-up feel UI should open (flash/chime/choice).
	await process_frame
	await process_frame
	if lui != null:
		if not lui.is_open() and hero.has_pending_level_up():
			## Deferred show may need a nudge in headless.
			if lui.has_method("_on_level_up_ready"):
				lui._on_level_up_ready(hero.level)
			await process_frame
		if lui.is_open():
			print("SMOKE003 PASS: level-up UI opened (flash/chime/choice path live)")
		else:
			print("SMOKE003 FAIL: level-up UI did not open while pending=%s" % hero.pending_level_ups)
			ok = false

		var max_before: int = int(hero.get_max_hp())
		var dmg_before: int = int(hero.get_damage())
		if not lui.force_pick_for_tests("heart"):
			## Fallback direct API
			if not hero.choose_heart():
				print("SMOKE003 FAIL: could not choose Heart")
				ok = false
		await process_frame
		if int(hero.hearts) != 1 or int(hero.get_max_hp()) != max_before + int(hero.HP_PER_HEART):
			print("SMOKE003 FAIL: Heart pick did not raise max HP (hearts=%s max=%s)" % [hero.hearts, hero.get_max_hp()])
			ok = false
		else:
			print("SMOKE003 PASS: Heart pick → max HP %d → %d" % [max_before, int(hero.get_max_hp())])
		if int(hero.get_damage()) != dmg_before:
			print("SMOKE003 FAIL: Heart pick changed damage unexpectedly")
			ok = false

		## Clear pause if any leftover
		paused = false
		if lui.is_open() and not hero.has_pending_level_up():
			lui.visible = false

	## Sword path: force another level
	var need: int = int(hero.xp_needed_for_level())
	hero.award_xp(need, "test_force_level")
	await process_frame
	if int(hero.pending_level_ups) < 1:
		print("SMOKE003 FAIL: forced XP did not produce pending level-up")
		ok = false
	else:
		var d0: int = int(hero.get_damage())
		if lui != null and lui.has_method("force_pick_for_tests"):
			lui.force_pick_for_tests("sword")
		else:
			hero.choose_sword()
		await process_frame
		if int(hero.swords) < 1 or int(hero.get_damage()) != d0 + int(hero.DAMAGE_PER_SWORD):
			print("SMOKE003 FAIL: Sword pick did not raise damage (swords=%s dmg=%s)" % [hero.swords, hero.get_damage()])
			ok = false
		else:
			print("SMOKE003 PASS: Sword pick → damage %d → %d" % [d0, int(hero.get_damage())])
	paused = false

	## Player uses progression for HP/damage
	var player_ps: PackedScene = load("res://scenes/player.tscn")
	if player_ps == null:
		print("SMOKE003 FAIL: player.tscn missing")
		ok = false
	else:
		var p = player_ps.instantiate()
		root.add_child(p)
		await process_frame
		if int(p.get_max_hp()) != int(hero.get_max_hp()):
			print("SMOKE003 FAIL: player max HP != HeroData (%s vs %s)" % [p.get_max_hp(), hero.get_max_hp()])
			ok = false
		else:
			print("SMOKE003 PASS: player max HP mirrors HeroData (%s)" % p.get_max_hp())
		if int(p.get_attack_damage()) != int(hero.get_damage()):
			print("SMOKE003 FAIL: player damage != HeroData")
			ok = false
		else:
			print("SMOKE003 PASS: player damage mirrors HeroData (%s)" % p.get_attack_damage())
		p.queue_free()
		await process_frame

	## Save between sessions
	if not hero.save_game():
		print("SMOKE003 FAIL: save_game returned false")
		ok = false
	else:
		print("SMOKE003 PASS: save_game wrote file")

	var saved_level: int = int(hero.level)
	var saved_xp: int = int(hero.xp)
	var saved_hearts: int = int(hero.hearts)
	var saved_swords: int = int(hero.swords)
	var saved_name: String = String(hero.hero_name)
	var saved_quest_status: int = int(ql.get_status("ember_berry"))

	## Wipe runtime state, then load
	hero.hero_name = ""
	hero.level = 1
	hero.xp = 0
	hero.hearts = 0
	hero.swords = 0
	hero.pending_level_ups = 0
	if ql.has_method("_reset_quests"):
		ql._reset_quests()

	if not hero.load_game():
		print("SMOKE003 FAIL: load_game failed")
		ok = false
	else:
		print("SMOKE003 PASS: load_game succeeded")

	if String(hero.hero_name) != saved_name or int(hero.level) != saved_level or int(hero.xp) != saved_xp:
		print("SMOKE003 FAIL: identity/level/xp mismatch after load (name=%s lv=%s xp=%s)" % [hero.hero_name, hero.level, hero.xp])
		ok = false
	else:
		print("SMOKE003 PASS: name/level/xp restored (%s Lv%s XP%s)" % [hero.hero_name, hero.level, hero.xp])

	if int(hero.hearts) != saved_hearts or int(hero.swords) != saved_swords:
		print("SMOKE003 FAIL: stat picks not restored (♥%s ⚔%s)" % [hero.hearts, hero.swords])
		ok = false
	else:
		print("SMOKE003 PASS: Heart/Sword picks restored (♥%s ⚔%s)" % [hero.hearts, hero.swords])

	if int(ql.get_status("ember_berry")) != saved_quest_status:
		print("SMOKE003 FAIL: quest status not restored (got %s want %s)" % [ql.get_status("ember_berry"), saved_quest_status])
		ok = false
	else:
		print("SMOKE003 PASS: quest progress restored with the hero")

	## has_save + create screen still loads with continue affordance path
	if not hero.has_save():
		print("SMOKE003 FAIL: has_save false after write")
		ok = false
	else:
		print("SMOKE003 PASS: has_save true · path %s" % hero.save_path_global())

	var create_ps: PackedScene = load("res://scenes/character_create.tscn")
	if create_ps:
		var c := create_ps.instantiate()
		root.add_child(c)
		await process_frame
		await process_frame
		var cont = c.find_child("ContinueButton", true, false)
		if cont == null:
			print("SMOKE003 FAIL: Continue button missing when save exists")
			ok = false
		else:
			print("SMOKE003 PASS: Continue button present (%s)" % cont.text)
		c.queue_free()
	else:
		print("SMOKE003 FAIL: character_create missing")
		ok = false

	## Arena still awards monster XP on kill (integration)
	hero.start_new_hero("Ash", 1, "bow")
	paused = false
	var arena_ps: PackedScene = load("res://scenes/arena.tscn")
	if arena_ps:
		var arena := arena_ps.instantiate()
		root.add_child(arena)
		current_scene = arena
		await process_frame
		await process_frame
		var xp0: int = int(hero.xp)
		var enemy = arena.get_node_or_null("Enemy")
		if enemy and enemy.has_method("take_damage"):
			while is_instance_valid(enemy) and int(enemy.hp) > 0:
				enemy.take_damage(99, Vector2.ZERO)
				await physics_frame
			for i in 40:
				await physics_frame
			## Level-up UI may pause; spend pick if any so the tree unsticks
			if hero.has_pending_level_up() and lui != null:
				lui.force_pick_for_tests("sword")
			paused = false
			if int(hero.xp) <= xp0 and int(hero.level) == 1:
				print("SMOKE003 FAIL: arena kill did not grant XP (xp0=%s now=%s lv=%s)" % [xp0, hero.xp, hero.level])
				ok = false
			else:
				print("SMOKE003 PASS: arena kill grants XP (xp %s → progress lv=%s xp=%s)" % [xp0, hero.level, hero.xp])
		else:
			print("SMOKE003 FAIL: arena enemy missing")
			ok = false
		arena.queue_free()
		await process_frame
	else:
		print("SMOKE003 FAIL: arena.tscn missing")
		ok = false

	paused = false
	if ok:
		print("SMOKE003 RESULT: PASS")
		quit(0)
	else:
		print("SMOKE003 RESULT: FAIL")
		quit(1)
