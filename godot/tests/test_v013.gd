extends RefCounted
# v0.13 fixes: fair ties, Blitz boards, 4x4 shop, save/continue, settings, first run, accessibility, board reuse.

func seats(k: int) -> Array:
	var out := []
	for i in k:
		out.append({"name": ["Ana", "Bob", "Cy", "Di"][i], "pet": Rules.PETS[i], "cls": Rules.CLASSES[i]})
	return out

func make_ui(t):
	var ui = load("res://ui/main.tscn").instantiate()
	t.root.add_child(ui)
	ui.build()
	return ui

## Places the right number on every empty tile of the current board (testing shortcut).
func fill_board(g: Game, p: PlayerState) -> void:
	for j in p.grid.size():
		if p.grid[j] == 0:
			p.grid[j] = p.sol[j]

# ---------- fair ties ----------

func test_places_share_ties(t) -> void:
	var g := Game.new(4, 3, seats(3), 9)
	for k in 3:
		var p: PlayerState = g.players[k]
		p.done = true
		p.turn = 6
		p.mis = 0
		p.gold = 4
	g.players[2].gold = 2
	var pl := g.places()
	t.check(pl[0][1] == 1 and pl[1][1] == 1, "equal score, mistakes and gold share 1st place")
	t.check(pl[2][0] == 2 and pl[2][1] == 3, "less gold left ranks 3rd (places 1, 1, 3)")
	g.players[1].mis = 1
	g.players[1].turn = 4
	pl = g.places()
	t.check(pl[2][0] == 1 and pl[2][1] == 3, "same score (6): more mistakes ranks last")
	t.check(pl[0][0] == 0 and pl[1][0] == 2 and pl[1][1] == 2, "then more gold left wins")
	g.players[2].turn = 5
	t.check(g.places()[0][0] == 2, "lower score still beats everything")

func test_finish_order_does_not_matter(t) -> void:
	var g := Game.new(4, 3, seats(2), 9)
	for k in 2:
		g.players[k].done = true
		g.players[k].turn = 5
	var pl := g.places()
	t.check(pl[0][1] == 1 and pl[1][1] == 1, "two players with equal results both win, whoever finished first")

# ---------- Blitz 3 boards ----------

func test_blitz_three_boards(t) -> void:
	var g := Game.new(4, 11, seats(2), 5, -1, "", 3)
	var p := g.current()
	t.check(p.boards.size() == 3 and p.board_ix == 0, "Blitz seat has 3 boards")
	t.check(p.boards[0]["sol"] != p.boards[1]["sol"] or p.boards[1]["sol"] != p.boards[2]["sol"], "boards are different puzzles")
	t.check(g.players[0].boards[1]["sol"] != g.players[1].boards[1]["sol"] or g.players[0].boards[1]["puz"] != g.players[1].boards[1]["puz"], "each seat gets its own layout of board 2")
	for b in 3:
		var empties := []
		for j in p.grid.size():
			if p.grid[j] == 0:
				empties.append(j)
		var last: int = empties.pop_back()
		for j in empties:
			p.grid[j] = p.sol[j]
		p.gold = 7 + b
		var dice_before := p.df.size()
		p.df = [4]
		p.dk = ["std"]
		p.dv = [p.sol[last]]
		p.du = [false]
		p.dh = [false]
		p.lk = true
		var res := g.apply({"a": "place", "i": 0, "c": last})
		t.check(res.get("ok", false), "last tile of board %d accepted" % (b + 1))
		if b < 2:
			t.check(p.board_ix == b + 1 and not p.done and p.grid.has(0), "board %d done: next board starts" % (b + 1))
			t.check(p.gold >= 7 + b, "gold carries over")
			var has_fx := false
			for e in res.get("fx", []):
				if e.get("t", "") == "board":
					has_fx = true
			t.check(has_fx, "board change has its own effect")
			t.check(p.memo.is_empty(), "memos cleared on the new board")
		else:
			t.check(p.done, "after the third board the player is done")
		dice_before = dice_before

func test_blitz_lobby_mode(t) -> void:
	var ui = make_ui(t)
	ui.lobby["mode"] = 0
	ui.lobby["count"] = 1
	ui.lobby["types"] = [0, 0, 0, 0]
	ui.clear_save()
	ui.start_from_lobby()
	t.check(ui.game.size == 4 and ui.game.current().boards.size() == 3, "Blitz from the lobby plays 3 boards")
	ui.clear_save()
	ui.queue_free()

# ---------- 4x4 shop ----------

func test_small_shop(t) -> void:
	for turn in range(1, 150):
		var o := Rules.offers(77, turn, 4)
		t.check(o[0].has("x") or o[0]["id"] == "ward", "4x4: versus item first, no whetstone")
		for it in o:
			t.check(it["id"] != "whet", "no whetstone on 4x4")
			if it.has("f"):
				t.check(int(it["f"]) == 4, "4x4 dice are d4 (%s)" % it["id"])
	var big := Rules.offers(77, 5, 9)
	t.check(big[0]["id"] == "whet" and big == Rules.offers(77, 5), "9x9 shop unchanged")

# ---------- save and continue ----------

func test_save_and_continue(t) -> void:
	var ui = make_ui(t)
	ui.clear_save()
	ui.start_game(9, seats(2), 31, 32, 36, "even")
	ui.show_game()
	ui._on_roll()
	ui._on_die(0)
	ui._on_roll()
	ui._on_lock()
	var d: Dictionary = ui.read_save()
	t.check(not d.is_empty() and d["acts"].size() >= 4, "actions saved as they happen")
	var p: PlayerState = ui.game.current()
	var snap := [ui.game.cur, p.dv.duplicate(), p.gold, p.rolls, p.lk]
	ui.show_lobby()
	t.check(ui.find_child("btn_continue", true, false) != null, "lobby offers Continue game")
	ui.continue_game()
	var q: PlayerState = ui.game.current()
	t.check([ui.game.cur, q.dv, q.gold, q.rolls, q.lk] == snap, "continued game is exactly where it was")
	ui.game.over = true
	ui.refresh()
	t.check(ui.read_save().is_empty(), "save removed when the game ends")
	ui.show_lobby()
	t.check(ui.find_child("btn_continue", true, false) == null, "no Continue button without a save")
	ui.queue_free()

func test_tutorial_not_saved(t) -> void:
	var ui = make_ui(t)
	ui.clear_save()
	ui.start_tutorial()
	ui._on_tut_next()
	ui._on_roll()
	t.check(ui.read_save().is_empty(), "the tutorial is never saved")
	ui._on_tut_finish()
	# a real saved game survives playing the tutorial
	ui.start_game(4, seats(2), 5, 6)
	ui.show_game()
	ui._on_roll()
	var before: Dictionary = ui.read_save()
	ui.show_lobby()
	ui.start_tutorial()
	ui._on_tut_finish()
	t.check(ui.read_save() == before and not before.is_empty(), "tutorial does not touch the saved game")
	# starting a new game over a save needs a second tap
	ui.lobby["count"] = 1
	ui.lobby["types"] = [0, 0, 0, 0]
	ui.start_from_lobby()
	t.check(ui.screen == "lobby" and ui.read_save() == before, "first tap only warns")
	ui.start_from_lobby()
	t.check(ui.screen != "lobby" and ui.read_save() != before, "second tap replaces the saved game")
	ui.clear_save()
	ui.queue_free()

func test_rematch_rotates_first_seat(t) -> void:
	var ui = make_ui(t)
	ui.start_game(4, seats(3), 5, 6)
	t.check(ui.game.players[0].name == "Ana", "Ana starts")
	ui.rematch()
	t.check(ui.game.players[0].name == "Bob" and ui.game.players[2].name == "Ana", "rematch: next player starts")
	ui.game.over = true
	ui.refresh()
	t.check(ui.find_child("btn_rematch", true, false) != null, "results offer a rematch")
	ui.queue_free()

# ---------- settings, first run, tips ----------

func test_settings_and_first_run(t) -> void:
	var saved := [Prefs.tutorial_done, Prefs.tutorial_offered, Prefs.text_size, Prefs.sfx_volume, Prefs.music_volume, Prefs.reduce_motion, Prefs.tips_seen.duplicate()]
	var ui = make_ui(t)
	Prefs.tutorial_done = false
	Prefs.tutorial_offered = false
	ui.show_lobby()
	t.check(ui.find_child("first_run", true, false) != null, "first launch offers the tutorial")
	ui._on_first_run(false)
	t.check(Prefs.tutorial_offered and ui.find_child("first_run", true, false) == null, "asked only once")
	ui.toggle_drawer("settings")
	t.check(ui.find_child("settings_panel", true, false) != null, "settings open from the lobby")
	var sv: SettingsView = ui.settings_view
	sv.on_text_size(2)
	t.check(is_equal_approx(Kit.text_scale, 1.3) and Kit.fs(17) >= 22, "extra large text scales fonts")
	sv.on_sfx(0.0, Label.new())
	sv.on_music(40.0, Label.new())
	sv.on_motion(true)
	Prefs.load_all()
	t.check(Prefs.text_size == 2 and Prefs.sfx_volume == 0.0 and is_equal_approx(Prefs.music_volume, 0.4) and Prefs.reduce_motion, "settings saved on the device")
	t.check(ui.fx.music != null and (ui.fx.music.stream as AudioStreamOggVorbis).loop, "music loops")
	ui.start_game(9, seats(2), 7, 7, 36, "even")
	ui.show_game()
	t.check(ui.find_child("btn_settings", true, false) != null, "settings button in the game")
	ui.toggle_drawer("settings")
	t.check(ui.drawer.visible and ui.find_child("settings_panel", true, false) != null, "settings open in the game")
	sv.on_text_size(0)
	Prefs.tutorial_done = saved[0]
	Prefs.tutorial_offered = saved[1]
	Prefs.text_size = saved[2]
	Kit.text_scale = Prefs.TEXT_SIZES[saved[2]]
	Prefs.sfx_volume = saved[3]
	Prefs.music_volume = saved[4]
	Prefs.reduce_motion = saved[5]
	Prefs.tips_seen = saved[6]
	Prefs.save_all()
	ui.clear_save()
	ui.queue_free()

func test_shop_tips_once(t) -> void:
	var ui = make_ui(t)
	var before: Array = Prefs.tips_seen.duplicate()
	Prefs.tips_seen = []
	ui.start_game(9, seats(1), 7, 7, 36, "even")
	ui.show_game()
	ui.open_drawer("shop")
	t.check(ui.find_child("tip_whet", true, false) != null, "first visit shows a tip for the whetstone")
	t.check(Prefs.tips_seen.has("whet"), "tip remembered")
	ui.toggle_drawer("shop")
	ui.open_drawer("shop")
	t.check(ui.find_child("tip_whet", true, false) == null, "tip not shown again")
	Prefs.tips_seen = before
	Prefs.save_all()
	ui.clear_save()
	ui.queue_free()

# ---------- accessibility and redraw ----------

func test_markers_not_colour_only(t) -> void:
	var ui = make_ui(t)
	ui.start_game(9, seats(1), 7, 7, 36, "even")
	ui.show_game()
	ui._on_roll()
	ui._on_die(0)
	var d0: Button = ui.find_child("die_0", true, false)
	t.check(d0.find_child("badge", true, false) != null, "held die has a badge icon")
	ui._on_lock()
	var g: Game = ui.game
	var p := g.current()
	var pick := -1
	for i in p.dv.size():
		if g.can_pick(i)["ok"] and not g.is_dead(p, i) and not g.is_useless(p, i):
			pick = i
			break
	if pick >= 0:
		ui._on_die(pick)
		var dots := 0
		for j in p.grid.size():
			var c: Button = ui.find_child("cell_%d" % j, true, false)
			if c != null and c.get_node("dot").visible:
				dots += 1
		t.check(dots > 0, "allowed tiles show a dot, not only a glow")
		var dp: Button = ui.find_child("die_%d" % pick, true, false)
		t.check(dp.find_child("badge", true, false) != null, "picked die has a badge icon")
	ui.clear_save()
	ui.queue_free()

func test_board_is_reused(t) -> void:
	var ui = make_ui(t)
	ui.start_game(9, seats(1), 7, 7, 36, "even")
	ui.show_game()
	var bv: BoardView = ui.board_view
	var b0: int = bv.builds
	var node: Node = ui.find_child("board", true, false)
	var t0 := Time.get_ticks_usec()
	for k in 10:
		ui.show_game()
	var ms := (Time.get_ticks_usec() - t0) / 10000.0
	t.check(bv.builds == b0 and ui.find_child("board", true, false) == node, "redraws restyle the same board")
	print("  redraw: %.1f ms per action (board reused)" % ms)
	ui.clear_save()
	ui.queue_free()

## Buttons that got squeezed into thin bars or are wider than the screen (after layout).
func bad_buttons(n: Node, out: Array) -> void:
	if n is Button and n.is_visible_in_tree() and not (n is CheckButton):
		var b: Button = n
		if b.size.x < 36 or b.size.y > 170 or b.get_global_rect().end.x > 722:
			out.append("%s '%s' %dx%d" % [b.name, b.text.left(24), b.size.x, b.size.y])
	for c in n.get_children():
		bad_buttons(c, out)

func layout_frames(t) -> void:
	for k in 3:
		await t.process_frame

## Every language at phone width (720 px layout), normal and extra-large text: nothing wider than the
## window, no button squeezed into a thin bar.
func test_language_overflow(t) -> void:
	var ui = make_ui(t)
	Prefs.tutorial_offered = false
	for c in Lang.LANGS:
		Lang.set_lang(c)
		for big in [0, 2]:
			Kit.text_scale = Prefs.TEXT_SIZES[big]
			ui.theme = Kit.make_theme()
			var bad := []
			ui.show_lobby()
			await layout_frames(t)
			bad_buttons(ui, bad)
			ui.toggle_drawer("settings")
			await layout_frames(t)
			bad_buttons(ui, bad)
			ui.start_game(9, seats(2), 7, 7, 36, "even")
			ui.show_game()
			ui._on_roll()
			await layout_frames(t)
			bad_buttons(ui, bad)
			ui.open_drawer("shop")
			await layout_frames(t)
			bad_buttons(ui, bad)
			ui.game.over = true
			ui.refresh()
			await layout_frames(t)
			bad_buttons(ui, bad)
			t.check(bad.is_empty(), "%s text x%.2f fits 720 px: %s" % [c, Kit.text_scale, bad])
	Lang.set_lang("en")
	Kit.text_scale = Prefs.TEXT_SIZES[Prefs.text_size]
	ui.theme = Kit.make_theme()
	Prefs.load_all()
	ui.clear_save()
	ui.queue_free()
