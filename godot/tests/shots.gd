# Renders key screens to PNG for visual review. Needs a display:
#   xvfb-run -a godot --path godot --rendering-driver opengl3 --script res://tests/shots.gd
extends SceneTree

var out_dir := ""
var ui

func _initialize() -> void:
	out_dir = ProjectSettings.globalize_path("res://").path_join("../shots").simplify_path()
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run()

func snap(name: String, scroll_to: int = 0) -> void:
	var sc: ScrollContainer = ui.find_child("scroll", false, false)
	await process_frame
	sc.scroll_vertical = scroll_to
	for k in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)

func _run() -> void:
	ui = load("res://ui/main.tscn").instantiate()
	root.add_child(ui)
	ui.build()
	Prefs.tutorial_offered = false
	Prefs.tutorial_done = false
	ui.show_lobby()
	await snap("00_first_launch")
	Prefs.tutorial_offered = true
	ui.show_lobby()
	await snap("01_lobby")
	ui.toggle_drawer("settings")
	await snap("01b_settings")
	ui.toggle_drawer("settings")
	var seats := [{"name": "Ana", "pet": "cat", "cls": "wizard"}, {"name": "Bob", "pet": "dog", "cls": "knight"}, {"name": "Cy", "pet": "fox", "cls": "rogue"}]
	ui.start_game(9, seats, 1582125694, 3, 32, "even")
	await snap("02_pass")
	ui.show_game()
	var g: Game = ui.game
	var p := g.current()
	p.gold = 12
	ui._on_roll()
	ui._on_die(0)
	ui._on_die(2)
	await snap("03_rolling")
	ui._on_lock()
	for i in p.df.size():
		if g.can_pick(i)["ok"]:
			ui._on_die(i)
			break
	await snap("04_placing")
	ui.open_drawer("shop")
	await snap("05_shop")
	ui.open_drawer("party")
	await snap("06_party")
	ui.toggle_drawer("party")
	# phone-sized window: every grid line must still show
	root.size = Vector2i(390, 844)
	await snap("08_board_phone")
	root.size = Vector2i(720, 1280)
	ui.show_tuner()
	await snap("09_tuner")
	# every language on the home screen, and a game screen + tutorial in Chinese (checks the CJK font)
	for c in Lang.LANGS:
		Lang.set_lang(c)
		ui.show_lobby()
		await snap("10_lobby_%s" % c)
	Lang.set_lang("zh_CN")
	ui.start_tutorial()
	ui._on_tut_next()
	ui._on_roll()
	await snap("11_tutorial_zh_CN")
	Lang.set_lang("pt_BR")
	ui.show_game()
	await snap("12_tutorial_pt_BR")
	ui.tut = -1
	Lang.set_lang("en")
	ui.game = g
	ui.show_game()
	ui.show_game()
	g.over = true
	g.players[0].done = true
	g.players[0].turn = 18
	g.players[1].done = true
	g.players[1].turn = 18
	g.players[1].gold = g.players[0].gold
	g.players[1].mis = g.players[0].mis
	g.players[2].lost = true
	ui.refresh()
	await snap("07_results")
	# Blitz: second board, extra-large text in Spanish (longest labels)
	Lang.set_lang("es")
	Prefs.text_size = 2
	Kit.text_scale = 1.3
	ui.redraw_all()
	ui.start_game(4, seats.slice(0, 2), 77, 5, -1, "", 3)
	var bp: PlayerState = ui.game.current()
	for j in bp.grid.size():
		if bp.grid[j] == 0:
			bp.grid[j] = bp.sol[j]
	bp.board_ix = 0
	ui.show_game()
	ui._on_roll()
	ui._on_die(0)
	await snap("13_blitz_es_xl")
	ui.open_drawer("shop")
	await snap("14_shop4x4_es_xl")
	ui.toggle_drawer("shop")
	ui.show_lobby()
	await snap("15_lobby_es_xl")
	Prefs.text_size = 0
	Kit.text_scale = 1.0
	Lang.set_lang("en")
	ui.clear_save()
	quit(0)
