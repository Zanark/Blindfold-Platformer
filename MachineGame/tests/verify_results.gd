extends "verify_brothers.gd"

const Mix = preload("res://campaign/Mix.gd")

var _actions: Array[String] = []


func _run() -> void:
	if "--transient" not in OS.get_cmdline_user_args():
		printerr("Use --transient for the results fixture.")
		quit(2)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--frames="):
			_frames = arg.trim_prefix("--frames=")
			if DisplayServer.get_name() == "headless" or not _frames.is_absolute_path() \
					or DirAccess.dir_exists_absolute(_frames) or DirAccess.make_dir_recursive_absolute(_frames) != OK:
				printerr("A new absolute folder and a graphical renderer are required.")
				quit(2)
				return
	for phone in [false, true]:
		_open(phone)
		var normal := _view.size
		var hud := _game._hud
		hud.invoked.disconnect(_game._act)
		hud.invoked.connect(_actions.append)
		for size in [Vector2i(1024, 640), Vector2i(960, 270), Vector2i(390, 844),
				Vector2i(320, 568), Vector2i(280, 260)]:
			_fit(size, 3 if size.x == 320 else 1)
			_results()
			_scenes()
			if size == normal:
				await _snap("last-line")
			_losses()
			_controls()
			_difficulty_controls()
			_rescue_layout()
			_upgrade_cards()
			if size == normal:
				await _snap("draft-fixture")
			elif size == Vector2i(280, 260):
				await _snap("draft-compact")
		await _close_view()
	print("Results: %d layouts, %d failures." % [_checks, _failures])
	quit(int(_failures > 0))


func _results() -> void:
	var hud := _game._hud
	var model := {
		"screen": "clear", "kai": Vector2(0.81, 0.18 if _phone else 0.25),
		"milo": Vector2(0.72, 0.40 if _phone else 0.62), "endless": false,
		"floors": 16 if _phone else 8, "paired": _phone, "bars": 7, "record": 8,
	}
	for card: Array in Route.STORY.values():
		model.subtitle = card[2]
		_layout(model, card[2])
	_no_progress_input()

	model.merge({"score": 9999999, "run_duets": 79999992, "best_duets": 2147483647})
	model.endless = true
	for options: Array in Mix.BANTER.values():
		for line: String in options:
			model.subtitle = "%d cleared   /   %s" % [model.score, line]
			_layout(model, line)
	_check("9999999 cleared" in hud.accessibility_description and "Best 2147483647" in hud.accessibility_description,
		"Endless lost the clear count or record")
	model = {"screen": "lesson_done", "kai": Vector2(0.81, 0.29), "milo": Vector2(0.68, 0.62)}
	for card: Dictionary in Brothers.Practice.LESSONS:
		model.lesson_result = card.result
		_layout(model, card.result)
	_no_progress_input()
	model.screen = "lesson_fall"
	model.lesson_result = "1 practice life left. Retrying the lesson."
	_layout(model, model.lesson_result)
	_no_progress_input()


func _scenes() -> void:
	var scene := _game._bedroom
	var aspect := Vector2(_view.size).aspect()
	for shot in ["start", "home"]:
		var lines: Array = Brothers.OPENING if shot == "start" else Brothers.HOMECOMING
		for i in lines.size():
			var line: String = lines[i][1]
			var t := float(i) / maxi(1, lines.size() - 1)
			scene.present(shot, t, lines[i][0], aspect, false)
			var model := scene.dialogue_anchors()
			model.merge({"screen": "moving", "speaker": "kai", "subtitle": line, "skip": shot == "start"})
			_layout(model, line)
	scene.present("home", 1.0, 10, aspect, false)
	var end := scene.dialogue_anchors()
	end.merge({"screen": "end", "speaker": "milo", "subtitle": Brothers.REUNION,
		"endless": false, "bars": 7, "record": 16, "floors": 16})
	_layout(end, "Milo: I saved you a spot.")
	_no_progress_input()


func _no_progress_input() -> void:
	_actions.clear()
	for key in [KEY_ENTER, KEY_R]:
		_key(key, true)
		_key(key, false)
	var point := Vector2(_view.size) * Vector2(0.5, 0.9)
	_pointer(point, true)
	_pointer(point, false)
	_check(_actions.is_empty(), "result accepted a progression input")


func _losses() -> void:
	var hud := _game._hud
	var model := {"screen": "death", "endless": false, "lives": 2, "subtitle": "Previous room"}
	var quips := []
	for i in Brothers.HUD.OUTTAKES.size():
		model.index = i
		hud.present(model)
		var quip := hud.accessibility_description
		_check(quip.begins_with("Kai: ") and quip.count(": ") == 1 and hud.geometry().buttons.is_empty(),
			"unexpected fall speaker or buttons: " + quip)
		quips.append(quip)
	model.bridge_left = true
	hud.present(model)
	_check(hud.accessibility_description == "Kai: At least the beam landed."
		and hud.accessibility_description not in quips, "beam-only landing needs Kai's own line")
	_no_progress_input()
	model.merge({"score": 2, "best": 3, "run_duets": 5})
	model.endless = true
	hud.present(model)
	_check(hud.accessibility_description.begins_with("Mixes 2") and "Duets 5" in hud.accessibility_description
		and hud.geometry().buttons.is_empty(),
		"Endless loss must announce the run instead of a story quip")


func _controls() -> void:
	var hud := _game._hud
	var model := {"screen": "running", "practice": false, "endless": true, "lives": 3, "best": 7,
		"paired": _phone, "floors": 16 if _phone else 8, "floor_index": 4, "score": 2}
	for count in [0, 3]:
		model.shields = count
		hud.present(model)
		var ui := hud.geometry()
		_targets(["PAUSE"])
		_check(ui.buttons.keys() == ["PAUSE"] and not ui.bubble.has_area() and not ui.score.has_area(),
			"live controls should only offer Pause")
		_check(ui.shields.has_area() and not ui.shields.intersects(ui.buttons.PAUSE)
			and "%d shields" % count in hud.accessibility_description, "shield meter")
		var rows := {}
		for tick: Rect2 in ui.ticks:
			rows[tick.position.y] = rows.get(tick.position.y, 0) + 1
		_check(rows.size() == 8 and rows.values().all(func(n: int) -> bool: return n == (2 if _phone else 1)),
			"wrong number of crossings per row")
	model.screen = "paused"
	model.powers = "Net3  Breath3  Scout3  Beat3  Patch3"
	hud.present(model)
	_targets(["RESUME", "SETTINGS", "RETRY", "MENU"])
	_check(model.powers in hud.accessibility_description, "pause omitted powers")


func _difficulty_controls() -> void:
	var hud := _game._hud
	var model := {"screen": "settings"}
	var settings := ["MUSIC", "EFFECTS", "SOUND", "CRT", "PACE", "MOTION", "BACK"]
	hud.present(model)
	var paused_layout: Dictionary = hud.geometry().buttons
	_targets(settings)
	model.allow_difficulty = true
	for mode in ["Easy", "Normal", "Hard"]:
		model.difficulty = mode
		hud.present(model)
		_targets(settings + ["DIFFICULTY"])
		var button: Button = hud._buttons.DIFFICULTY
		_check(button.accessibility_name == "Difficulty: " + mode and not button.disabled,
			"bedroom difficulty button mislabelled")
		_actions.clear()
		_press("DIFFICULTY")
		_check(_actions == ["DIFFICULTY"], "difficulty action")
	model.allow_difficulty = false
	hud.present(model)
	_check(hud.geometry().buttons == paused_layout, "paused settings exposed difficulty or moved controls")

	model = {"screen": "ready", "practice": true, "lesson_hint": "Hold the beam.", "lives": 2}
	hud.present(model)
	_check(hud.geometry().life_ticks.size() == 3 and not hud.geometry().rescue_meter.has_area(),
		"legacy model with lives should default to Normal without inventing rescues")
	for mode in ["Easy", "Normal", "Hard"]:
		model.difficulty = mode
		model.show_lives = mode != "Easy"
		for count: int in ([-1] if mode == "Easy" else ([0, 1, 6] if mode == "Normal" else [0])):
			model.rescues = count
			hud.present(model)
			var ui := hud.geometry()
			_targets(["PAUSE"])
			_check(ui.buttons.keys() == ["PAUSE"] and (ui.life_ticks.size() == 3) == model.show_lives,
				"practice lives or live controls")
			_check(ui.rescue_meter.has_area() == (mode != "Hard")
				and not ui.rescue_meter.intersects(ui.buttons.PAUSE), "rescue meter visibility or overlap")
			if ui.rescue_meter.has_area():
				_check(ui.rescue_meter.size.x <= 30 * hud._unit
					and ui.buttons.PAUSE.position.y <= ui.rescue_meter.position.y
					and ui.rescue_meter.end.y <= ui.buttons.PAUSE.end.y,
					"rescue indicator took a second HUD row")
			for tick: Rect2 in ui.life_ticks:
				_check(not tick.intersects(ui.rescue_meter), "rescue meter covers life marks")
			var detail: String = hud.accessibility_description
			_check("Hold the beam." in detail and ("2 lives." in detail) == model.show_lives
				and ("Difficulty: %s." % mode) in detail, "practice description")
			var expected := "Unlimited crane rescues." if mode == "Easy" else \
				"%d crane %s left." % [count, "rescue" if count == 1 else "rescues"]
			_check((expected in detail) == (mode != "Hard"), "incorrect rescue description: " + detail)

	model = {"screen": "rescue", "subtitle": "Kai: Hold on. I've got you.",
		"difficulty": "Normal", "rescues": 1, "show_lives": true, "lives": 3, "hooked": true}
	hud.present(model)
	_targets(["PAUSE"])
	_check(hud.geometry().buttons.keys() == ["PAUSE"] and hud.accessibility_description.begins_with(model.subtitle),
		"active rescue should announce Kai and offer only Pause")
	_actions.clear()
	hud._buttons.PAUSE.release_focus()
	for code: Key in [KEY_R, KEY_SPACE, KEY_RIGHT, KEY_P, KEY_ESCAPE]:
		_key(code, true)
		_key(code, false)
	_check(_actions == ["PAUSE", "PAUSE"], "rescue inputs or Pause shortcuts: " + str(_actions))
	_actions.clear()
	_press("PAUSE")
	_check(_actions == ["PAUSE"], "rescue Pause button")
	model.screen = "paused"
	model.retry_allowed = false
	hud.present(model)
	_targets(["RESUME", "SETTINGS", "MENU"])
	_check(not hud.geometry().buttons.has("RETRY"), "rescue pause offered Retry")


func _rescue_layout() -> void:
	var hud := _game._hud
	for anchor in [Vector2(0.81, 0.25), Vector2(0.91, 0.57)]:
		_checks += 1
		var model := {"screen": "rescue", "subtitle": "Kai: Hold on. I've got you.",
			"kai": anchor, "milo": Vector2(0.49, 0.69), "difficulty": "Normal",
			"show_lives": true, "lives": 3, "rescues": 1, "endless": true, "shields": 2}
		hud.present(model)
		var ui := hud.geometry()
		var face: Vector2 = anchor * ui.viewport
		var box: Rect2 = ui.bubble
		var speech := box.expand(ui.bubble_tip)
		_check(box.has_area() and Rect2(Vector2.ZERO, ui.viewport).encloses(speech)
			and box.size.x <= 172 * hud._unit and box.end.y < ui.viewport.y * 0.8
			and ui.bubble_tip.distance_to(face) < 10 * hud._unit,
			"rescue speech left Kai or became a footer")
		_check(not speech.intersects(ui.buttons.PAUSE) and not speech.intersects(ui.rescue_meter)
			and not speech.intersects(ui.shields) and ui.bubble_text == "Hold on. I've got you.",
			"rescue speech overlaps the HUD or lost its line")
		_check(ui.shields.has_area() and not ui.shields.intersects(ui.rescue_meter),
			"shield and rescue counts overlap")
		for tick: Rect2 in ui.life_ticks:
			_check(not speech.intersects(tick), "rescue speech overlaps the life pips")
		model.practice = true
		model.subtitle = "Rescue crane at work."
		hud.present(model)
		_check(not hud.geometry().bubble.has_area() and hud.accessibility_description.begins_with(model.subtitle),
			"practice rescue should use a notice, not give Milo dialogue")


func _upgrade_cards() -> void:
	# Exercise the current offers without making the layout fixture enforce deck composition.
	var hud := _game._hud
	var deck := Brothers.PowerDeck.new(321)
	var sizes := {}
	var clear := 1
	while true:
		var offers := deck.draft(clear)
		if offers.is_empty():
			break
		var actions := Brothers.PICKS.slice(0, offers.size())
		hud.present({"screen": "draft", "endless": true, "offers": offers})
		_targets(actions)
		_check(hud.geometry().buttons.keys() == actions, "draft should only have upgrade choices")
		for j in offers.size():
			var button: Button = hud._buttons[actions[j]]
			_check(offers[j].name in button.accessibility_name and offers[j].description in button.accessibility_name
				and button.get_node("Rank").text == "%d / 3" % offers[j].rank, "card identity, rank or description")
			var occupied: Array[Rect2] = []
			for label: Label in button.get_children():
				_check(Rect2(Vector2.ZERO, button.size).encloses(label.get_rect())
					and label.get_line_count() == label.get_visible_line_count(),
					"clipped %s: %s in %s, %d/%d lines" % [label.text, label.get_rect(), button.size,
						label.get_visible_line_count(), label.get_line_count()])
				for other in occupied:
					_check(not label.get_rect().intersects(other), "card text overlap: " + label.text)
				occupied.append(label.get_rect())
		if not sizes.has(offers.size()):
			sizes[offers.size()] = true
			_actions.clear()
			_press(actions.back())
			_key(KEY_TAB, true)
			_key(KEY_TAB, false)
			_key(KEY_ENTER, true)
			_key(KEY_ENTER, false)
			_check(_actions == [actions.back(), "PICK_0"], "upgrade pointer, focus order or Enter")
		if not _check(deck.pick(clear, 0), "fixture could not select its offer"):
			break
		clear += 1
	_check(sizes.size() == 3, "missing full or short drafts")
	if not _frames.is_empty():
		hud.present({"screen": "draft", "endless": true, "offers": Brothers.PowerDeck.new(321).draft(1)})


func _layout(model: Dictionary, text: String) -> void:
	_checks += 1
	var hud := _game._hud
	hud.present(model)
	var ui := hud.geometry()
	var bounds := Rect2(Vector2.ZERO, ui.viewport)
	var bubble: Rect2 = ui.bubble
	var score: Rect2 = ui.score
	_check(bubble.has_area() and bounds.encloses(bubble) and bounds.has_point(ui.bubble_tip)
		and not bubble.has_point(model.kai * ui.viewport) and not bubble.has_point(model.milo * ui.viewport),
		"speech obscured an actor or left the screen: " + text)
	_check(score.has_area() == model.has("bars") and bounds.encloses(score) and not score.intersects(bubble),
		"score collision: " + text)
	_check(hud.accessibility_description.get_slice("\n", 0) == text, "speaker lost: " + text)
	if model.get("skip", false):
		_check(ui.buttons.keys() == ["SKIP"] and not bubble.expand(ui.bubble_tip).intersects(ui.buttons.SKIP),
			"speech obscured Skip: " + text)
	else:
		_check(ui.buttons.is_empty(), "automatic result had buttons: " + text)
	if model.screen in ["moving", "end"]:
		var face: Vector2 = model[model.speaker] * ui.viewport
		_check(absf(ui.bubble_tip.x - face.x) < 1, "tail points to the wrong brother: " + text)
		var scene := _game._bedroom
		for actor: Sprite3D in [scene._kai, scene._milo]:
			var pixels := actor.texture.get_image().get_used_rect()
			var points := PackedVector2Array()
			for corner: Vector2i in [pixels.position, pixels.end]:
				var local := Vector3(corner.x - 16, 16 - corner.y, 0) * actor.pixel_size
				if actor.flip_h:
					local.x *= -1
				var point := scene._camera.unproject_position(actor.to_global(local))
				points.append(point * ui.viewport / Vector2(_game._theatre.size))
			var sprite := Rect2(points[0], points[1] - points[0]).abs()
			_check(not sprite.intersects(bubble), "%s covered %s %s in %s" % [bubble, actor.name, sprite, text])
	if model.screen in ["clear", "moving", "end"]:
		var prefix := "Milo: " if model.screen == "end" else "Kai: "
		_check(text.begins_with(prefix) and text.count(": ") == 1 and ui.bubble_text == text.trim_prefix(prefix),
			"unexpected speaker or repeated label: " + text)
	else:
		_check(ui.bubble_text == text, "practice instructions changed: " + text)
	var paragraph := hud._speech
	var last := paragraph.get_line_count() - 1
	_check(last >= 0 and paragraph.get_line_range(last).y == ui.bubble_text.length()
		and paragraph.get_size().y + 10 * hud._unit <= bubble.size.y, "truncated dialogue: " + text)
	for i in paragraph.get_line_count():
		_check(paragraph.get_line_width(i) + 20 * hud._unit <= bubble.size.x, "wide line: " + text)
	if score.has_area():
		_check(hud._counts.get_size().y <= score.size.y and score.position.y < 30 * hud._unit,
			"clipped or misplaced record")
