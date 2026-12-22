extends Control
## Dicedoku interface: lobby, pass-the-device, game, results, tutorial. Built in code.
## Every action calls the Game rules engine and redraws the screen; the board is restyled in place.
## Components: Kit (look and widgets), Prefs (settings), Fx (animation, sound, music), BoardView,
## SettingsView, TunerView and OnlineView (online room screens).

const C_PARCH := Kit.C_PARCH
const C_PARCH_DARK := Kit.C_PARCH_DARK
const C_INK := Kit.C_INK
const C_WOOD := Kit.C_WOOD
const C_STONE := Kit.C_STONE
const C_MUTED := Kit.C_MUTED
const C_TORCH := Kit.C_TORCH
const C_GLOW := Kit.C_GLOW
const C_CURSE := Kit.C_CURSE
const C_GOLD := Kit.C_GOLD
const C_RED := Kit.C_RED
const C_OK := Kit.C_OK
const DIE_COLORS := Kit.DIE_COLORS
const KIND_TAGS := Kit.KIND_TAGS
const SIZES := [4, 9]
## Lobby modes: Blitz 4x4, or 9x9 with how many numbers start on the board (quota spreads them evenly over the digits).
const MODES := [
	{"name": "Blitz 4x4 (3 boards)", "size": 4, "givens": -1, "q": "", "boards": 3},
	{"name": "9x9 Cozy (42 numbers shown)", "size": 9, "givens": 42, "q": "boost"},
	{"name": "9x9 Adventurer (36 shown)", "size": 9, "givens": 36, "q": "even"},
	{"name": "9x9 Hero (32 shown)", "size": 9, "givens": 32, "q": "even"},
	{"name": "9x9 Legend (28 shown)", "size": 9, "givens": 28, "q": "even"},
]
const HOW_TO := [
	["Goal", "Fill your sudoku board before your rivals. Everyone gets the same puzzle, shuffled so the numbers sit in different places. Lowest turns + 2 x mistakes wins."],
	["Your turn", "Roll your dice up to 3 times. Tap dice to hold them between rolls. Lock when you like your dice (it locks by itself after the last roll)."],
	["Placing", "Tap a die, then an empty tile. Glowing tiles are allowed by sudoku rules. A right number stays; a wrong one is a mistake. 3 mistakes and you are out."],
	["Gold", Rules.GOLD_RULES],
	["Rook's shop", "Whetstones upgrade a die (d4 > d6 > d8 > d10; 9x9 needs d10s for 7, 8, 9). Extra dice: Mirror (value -1, value or +1), Safe (misses are free), Golden (+2 gold), Loaded (rerolls useless faces). Scribe's quill memos the possible numbers on tiles. A d10 shows 0-9: its 0 is wild."],
	["Curses", "Hex: rival loses a roll. Blight: 2 of the rival's dice turn into 1s when they lock. Shackle: rival holds only 1 die. A Ward blocks one curse."],
]
## Shown once per device the first time an item appears in Rook's shop.
const SHOP_TIPS := {
	"whet": "Tip: on 9x9 only a d10 can roll 7, 8 or 9. Sharpen your dice early.",
	"dice": "Tip: more dice means more numbers to place each turn.",
	"mir": "Tip: a Mirror die fits almost anywhere: it counts as its value, one less or one more.",
	"safe": "Tip: use the Safe die when you are not sure where a number goes.",
	"gold": "Tip: the Golden die pays for itself after a few hits.",
	"load": "Tip: the Loaded die rerolls numbers your board no longer needs.",
	"hint": "Tip: a hint shows the right tile for the die you picked.",
	"roll": "Tip: an extra roll helps when one number is still missing.",
	"scribe": "Tip: the quill writes the possible numbers on hard tiles.",
	"hex": "Tip: curses hit the rival you pick at their next turn.",
	"blight": "Tip: Blight is strongest against rivals with many big dice.",
	"shackle": "Tip: Shackle stops a rival from holding their best dice.",
	"ward": "Tip: a Ward waits until a curse comes, then blocks it.",
}
const A := Kit.A
const FIREBASE_URL := "https://dicedoku-ac99f-default-rtdb.firebaseio.com"
var online: Online = null
var online_backend = null   # tests inject a fake backend here
var join_code := ""
var _idle_shown := false

var game: Game
var screen := "lobby"
var sel := -1
var upgrade_mode := false
var memo_mode := false
var target := -1
var shown_cur := -1
var lobby := {"mode": 2, "count": 2, "names": ["Ana", "Bob", "Cy", "Di"], "pets": [0, 1, 2, 3], "classes": [0, 1, 2, 3], "types": [0, 0, 0, 0]}
const SEAT_TYPES := ["Human", "Bot (easy)", "Bot (normal)", "Bot (hard)"]
const BOT_LEVELS := ["", "easy", "normal", "hard"]
const BOT_DELAY := 0.65
var bot_wait := 0.0
var bot_fails := 0
var body: VBoxContainer
## Where panel() adds new panels (body, or an open drawer).
var panel_parent: Control = null
var tabbar: HBoxContainer
var drawer: PanelContainer
var drawer_box: VBoxContainer
var drawer_open := ""
var toast_panel: PanelContainer
var toast_label: Label
var toast_left := 0.0

func _ready() -> void:
	build()

func _enter_tree() -> void:
	if not get_tree().node_added.is_connected(Kit.wrap_wide):
		get_tree().node_added.connect(Kit.wrap_wide)

func _exit_tree() -> void:
	if get_tree().node_added.is_connected(Kit.wrap_wide):
		get_tree().node_added.disconnect(Kit.wrap_wide)

const SETTINGS := Prefs.PATH
var board_view: BoardView
var settings_view: SettingsView
var online_view: OnlineView
var auth: Auth

## Builds the permanent nodes once; safe to call before the node is in a running tree (tests).
func build() -> void:
	if body != null:
		return
	Prefs.load_all()
	theme = Kit.make_theme()
	board_view = BoardView.new(self)
	online_view = OnlineView.new(self)
	auth = Auth.new()
	add_child(auth)
	settings_view = SettingsView.new(self)
	tuner = TunerView.new(self)
	var bg := ColorRect.new()
	bg.color = C_PARCH
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	if tex("board/dungeon_map.svg") != null:
		var map := TextureRect.new()
		map.texture = tex("board/dungeon_map.svg")
		map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		map.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		map.set_anchors_preset(Control.PRESET_FULL_RECT)
		map.modulate = Color(1, 1, 1, 0.6)
		map.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.add_child(map)
	var scroll := ScrollContainer.new()
	scroll.name = "scroll"
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	scroll.add_child(margin)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	margin.add_child(body)
	toast_panel = PanelContainer.new()
	toast_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toast_panel.offset_top = -190
	toast_panel.offset_bottom = -120
	toast_panel.offset_left = -330
	toast_panel.offset_right = 330
	toast_panel.add_theme_stylebox_override("panel", _box(C_INK, 14, C_INK, 0))
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_label = Label.new()
	toast_label.add_theme_color_override("font_color", C_PARCH)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_panel.add_child(toast_label)
	toast_panel.visible = false
	_build_drawer()
	fx = Fx.new(self)
	add_child(fx)
	add_child(toast_panel)
	show_lobby()

func _process(delta: float) -> void:
	if is_online() and screen == "game" and online.can_replace_idle() != _idle_shown:
		_idle_shown = online.can_replace_idle()
		show_game()
	if is_bot_turn() and (screen == "game" or screen == "pass") and (not is_online() or online.bot_runner()):
		bot_wait -= delta
		if bot_wait <= 0.0:
			bot_wait = BOT_DELAY
			bot_step()
	if toast_left > 0.0:
		toast_left -= delta
		if toast_left <= 0.0:
			toast_panel.visible = false

# ---------- helpers (shared look lives in ui/kit.gd) ----------

func tex(rel: String) -> Texture2D:
	return Kit.tex(rel)

func tbox(rel: String, margin: int, content: int, mod: Color = Color.WHITE) -> StyleBoxTexture:
	return Kit.tbox(rel, margin, content, mod)

func _box(bg: Color, radius: int = 8, border: Color = C_INK, bw: int = 0) -> StyleBoxFlat:
	return Kit.box(bg, radius, border, bw)

func portrait(race: String, cls: String, px: int) -> Control:
	return Kit.portrait(race, cls, px)

func hero(q: PlayerState) -> String:
	return Kit.hero(q)

func img(rel: String, px: int) -> TextureRect:
	return Kit.img(rel, px)

func lbl(text: String, size: int = 22, color: Color = C_INK) -> Label:
	return Kit.lbl(text, size, color)

func btn(text: String, cb: Callable, disabled: bool = false) -> Button:
	return Kit.btn(text, cb, disabled)

func row_wrap() -> HFlowContainer:
	return Kit.row_wrap()

func row() -> HBoxContainer:
	return Kit.row()

func pet_name(pet: String) -> String:
	return Kit.pet_name(pet)

## Clears the page. Leaving the game screen also closes any open tab; redrawing the game keeps it open
## (and keeps the board node, which is restyled in place).
func clear(keep_tab: bool = false) -> void:
	if tabbar != null:
		tabbar.visible = false
		drawer.visible = false
		if not keep_tab:
			drawer_open = ""
	if keep_tab:
		board_view.detach()
	else:
		board_view.drop()
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()

func panel(title: String) -> VBoxContainer:
	var pc := PanelContainer.new()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	pc.add_child(v)
	(panel_parent if panel_parent != null else body).add_child(pc)
	if title != "":
		v.add_child(lbl(title, 24, C_WOOD))
	return v

func toast(msg: String) -> void:
	if msg == "":
		return
	toast_label.text = Lang.t(msg)
	toast_label.add_theme_font_size_override("font_size", Kit.fs(22))
	toast_panel.visible = true
	toast_left = 2.8

## Rebuilds the theme and the current screen (after a language or text size change).
func redraw_all() -> void:
	theme = Kit.make_theme()
	board_view.drop()
	if screen == "game" and game != null:
		show_game()
	elif screen == "lobby":
		show_lobby()
	else:
		refresh()

# ---------- lobby ----------

func show_lobby() -> void:
	screen = "lobby"
	game = null
	clear()
	var title := row()
	if tex("ui/logo_dice.svg") != null:
		title.add_child(img("ui/logo_dice.svg", 96))
	title.add_child(lbl("Dicedoku", 52, C_WOOD))
	body.add_child(title)
	var lr := row()
	lr.add_child(lbl("Language", 18, C_STONE))
	var ol := OptionButton.new()
	ol.name = "lang_picker"
	for c in Lang.LANGS:
		ol.add_item(Lang.NATIVE[c])
	ol.select(Lang.LANGS.find(Lang.code))
	ol.item_selected.connect(_on_lang)
	lr.add_child(ol)
	body.add_child(lr)
	body.add_child(lbl("v0.13-dev", 18, C_MUTED))
	var v := panel("New game")
	var r := row()
	r.add_child(lbl("Mode"))
	var og := OptionButton.new()
	for m in MODES:
		og.add_item(Lang.t(m["name"]))
	og.select(lobby["mode"])
	og.item_selected.connect(func(ix: int) -> void: lobby["mode"] = ix)
	r.add_child(og)
	v.add_child(r)
	var r2 := row()
	r2.add_child(lbl("Players"))
	var oc := OptionButton.new()
	for k in range(1, 5):
		oc.add_item(str(k), k)
	oc.select(lobby["count"] - 1)
	oc.item_selected.connect(_on_count)
	r2.add_child(oc)
	v.add_child(r2)
	for i in lobby["count"]:
		var seat := VBoxContainer.new()
		var pr := row()
		pr.add_child(portrait(Rules.PETS[lobby["pets"][i]], Rules.CLASSES[lobby["classes"][i]], 72))
		var le := LineEdit.new()
		le.text = lobby["names"][i]
		le.max_length = 12
		le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		le.text_changed.connect(func(t: String) -> void: lobby["names"][i] = t)
		pr.add_child(le)
		var ot := OptionButton.new()
		for st in SEAT_TYPES:
			ot.add_item(Lang.t(st))
		ot.select(lobby["types"][i])
		ot.item_selected.connect(_on_type.bind(i))
		pr.add_child(ot)
		seat.add_child(pr)
		var pr2 := row()
		if lobby["types"][i] != 0:
			pr2.add_child(lbl("Bots pick a random race and class", 16, C_STONE))
			seat.add_child(pr2)
			v.add_child(seat)
			continue
		pr2.add_child(lbl("Race", 18, C_STONE))
		var op := OptionButton.new()
		for race in Rules.PETS:
			var pt := tex("characters/race_%s.svg" % race)
			if pt != null:
				op.add_icon_item(pt, pet_name(race))
			else:
				op.add_item(pet_name(race))
		op.select(lobby["pets"][i])
		op.item_selected.connect(_on_pet.bind(i))
		pr2.add_child(op)
		pr2.add_child(lbl("Class", 18, C_STONE))
		var oc2 := OptionButton.new()
		for c in Rules.CLASSES:
			oc2.add_item(Lang.t(Rules.CLASS_NAMES[c]))
		oc2.select(lobby["classes"][i])
		oc2.item_selected.connect(_on_class.bind(i))
		pr2.add_child(oc2)
		seat.add_child(pr2)
		v.add_child(seat)
	v.add_child(btn("Start adventure", start_from_lobby))
	if not read_save().is_empty():
		var cb := btn("Continue game", continue_game)
		cb.name = "btn_continue"
		if tex("icons/continue.svg") != null:
			cb.icon = tex("icons/continue.svg")
			cb.add_theme_constant_override("icon_max_width", 34)
		body.add_child(cb)
	if not Prefs.tutorial_done and not Prefs.tutorial_offered:
		var ov := panel("")
		ov.name = "first_run"
		var orow := row()
		if tex("characters/merchant_raccoon.svg") != null:
			orow.add_child(img("characters/merchant_raccoon.svg", 72))
		orow.add_child(lbl("New here? Rook can show you how to play in 2 minutes.", 20, C_WOOD))
		ov.add_child(orow)
		var obr := row_wrap()
		var oy := btn("Show me", _on_first_run.bind(true))
		oy.name = "btn_first_yes"
		obr.add_child(oy)
		obr.add_child(btn("I know how to play", _on_first_run.bind(false)))
		ov.add_child(obr)
		body.move_child(ov.get_parent(), 2)
	var tb := btn("Tutorial: learn to play in 2 minutes", start_tutorial)
	tb.name = "btn_tutorial"
	body.add_child(tb)
	var o := panel("Play online")
	o.add_child(lbl("Uses the first player's name, race and class. Bots can be added in the room.", 16, C_STONE))
	o.add_child(btn("Create online room", _on_create_online))
	var jr := row()
	var ce := LineEdit.new()
	ce.placeholder_text = Lang.t("Room code")
	ce.max_length = 5
	ce.text = join_code
	ce.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ce.text_changed.connect(func(t: String) -> void: join_code = t)
	jr.add_child(ce)
	jr.add_child(btn("Join", _on_join_online))
	o.add_child(jr)
	if OS.is_debug_build() and OS.has_feature("editor"):
		body.add_child(btn("Dice number tuner (dev)", show_tuner))
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 96)
	body.add_child(spacer)
	_fill_lobby_tabs()

func _fill_lobby_tabs() -> void:
	for c in tabbar.get_children():
		tabbar.remove_child(c)
		c.queue_free()
	var bh := btn("How to play", toggle_drawer.bind("howto"))
	bh.name = "tab_howto"
	bh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if tex("icons/hint_scroll.svg") != null:
		bh.icon = tex("icons/hint_scroll.svg")
		bh.add_theme_constant_override("icon_max_width", 34)
	tabbar.add_child(bh)
	var bs := btn("Settings", toggle_drawer.bind("settings"))
	bs.name = "tab_settings"
	bs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if tex("icons/settings.svg") != null:
		bs.icon = tex("icons/settings.svg")
		bs.add_theme_constant_override("icon_max_width", 34)
	tabbar.add_child(bs)
	tabbar.visible = true
	_fill_drawer_body()

func _how_to(parent: Control) -> void:
	panel_parent = parent
	var h := panel("How to play")
	panel_parent = null
	for sec in HOW_TO:
		h.add_child(lbl(sec[0], 20, C_WOOD))
		h.add_child(lbl(sec[1], 17))

## First launch: asked once whether to play the tutorial.
func _on_first_run(yes: bool) -> void:
	Prefs.tutorial_offered = true
	Prefs.save_all()
	if yes:
		start_tutorial()
	else:
		show_lobby()

func _on_lang(ix: int) -> void:
	Lang.set_lang(Lang.LANGS[ix])
	Prefs.save_all()
	redraw_all()

func _on_type(ix: int, seat: int) -> void:
	lobby["types"][seat] = ix
	show_lobby()

func _on_class(ix: int, seat: int) -> void:
	lobby["classes"][seat] = ix
	show_lobby()

func _on_pet(ix: int, seat: int) -> void:
	lobby["pets"][seat] = ix
	show_lobby()

func _on_count(ix: int) -> void:
	lobby["count"] = ix + 1
	show_lobby()

var _replace_ok_until := 0

func start_from_lobby() -> void:
	if not read_save().is_empty() and Time.get_ticks_msec() > _replace_ok_until:
		_replace_ok_until = Time.get_ticks_msec() + 6000
		toast("You have a saved game. Tap Start again to replace it.")
		return
	_replace_ok_until = 0
	var seats := []
	for i in lobby["count"]:
		var pet: String = Rules.PETS[lobby["pets"][i]]
		var nm: String = str(lobby["names"][i]).strip_edges()
		var cls: String = Rules.CLASSES[lobby["classes"][i]]
		if lobby["types"][i] != 0:
			var taken := []
			for st in seats:
				taken.append([st["pet"], st["cls"]])
			var hero := Rules.random_hero(taken)
			pet = hero[0]
			cls = hero[1]
		seats.append({"name": nm if nm != "" else Lang.f("Player {0}", [i + 1]), "pet": pet, "cls": cls, "bot": BOT_LEVELS[lobby["types"][i]]})
	var m: Dictionary = MODES[lobby["mode"]]
	start_game(m["size"], seats, -1, -1, m["givens"], m["q"], int(m.get("boards", 1)))

## Local games always use explicit seeds so they can be saved and replayed exactly.
func start_game(n: int, seats: Array, seed_value: int = -1, dice_seed: int = -1, givens: int = -1, qmode: String = "", boards: int = 1) -> void:
	var s := seed_value if seed_value >= 0 else randi() % 2147483647
	var ds := dice_seed if dice_seed >= 0 else randi() % 2147483647
	game = Game.new(n, s, seats, ds, givens, qmode, boards)
	last_setup = {"n": n, "seed": s, "dice_seed": ds, "givens": givens, "mode": qmode, "boards": boards, "seats": seats.duplicate(true)}
	save_log = []
	write_save()
	sel = -1
	upgrade_mode = false
	memo_mode = false
	target = -1
	shown_cur = -1
	refresh()

# ---------- flow ----------

func active_count() -> int:
	var c := 0
	for p in game.players:
		if p.active():
			c += 1
	return c

## Show the right screen after any action.
func refresh() -> void:
	if game == null:
		show_lobby()
	elif game.over:
		show_results()
	elif game.cur != shown_cur:
		shown_cur = game.cur
		drawer_open = ""
		sel = -1
		upgrade_mode = false
		memo_mode = false
		target = -1
		if not is_online() and not is_bot_turn() and human_count() > 1:
			show_pass()
		else:
			show_game()
			announce_turn()
	else:
		show_game()

func after(res: Dictionary) -> void:
	toast(str(res.get("msg", "")))
	refresh()
	play_fx(res.get("fx", []))

## Every human or bot action goes through here (online play will also send it to the room).
func act(a: Dictionary) -> Dictionary:
	if is_online():
		return online.act(a)
	var res := game.apply(a)
	if res.get("ok", false):
		save_log.append(a)
		write_save()
	return res

# ---------- save & continue (local games, not the tutorial) ----------

const SAVE_PATH := "user://save_game.json"
var last_setup := {}
var save_log: Array = []

func write_save() -> void:
	if is_online() or tut >= 0 or last_setup.is_empty():
		return
	if game == null or game.over:
		clear_save()
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"v": 1, "setup": last_setup, "acts": save_log}))

func clear_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

func read_save() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	return d if d is Dictionary and d.has("setup") else {}

## Rebuilds the saved match by replaying every action (games are deterministic for a given seed).
func continue_game() -> void:
	var d := read_save()
	if d.is_empty():
		return
	var st: Dictionary = d["setup"]
	game = Game.new(int(st["n"]), int(st["seed"]), st["seats"], int(st["dice_seed"]), int(st["givens"]), str(st["mode"]), int(st.get("boards", 1)))
	for a in d["acts"]:
		game.apply(a)
	last_setup = st
	save_log = d["acts"].duplicate()
	sel = -1
	upgrade_mode = false
	memo_mode = false
	target = -1
	shown_cur = -1
	refresh()

## Same settings and seats; the first seat rotates by one each rematch.
func rematch() -> void:
	if last_setup.is_empty():
		show_lobby()
		return
	var seats: Array = last_setup["seats"].duplicate(true)
	seats.push_back(seats.pop_front())
	start_game(int(last_setup["n"]), seats, -1, -1, int(last_setup["givens"]), str(last_setup["mode"]), int(last_setup.get("boards", 1)))

func is_online() -> bool:
	return online != null and online.code != ""

## Human input allowed now: offline = not a bot's turn; online = my own seat's turn.
func can_input() -> bool:
	if game == null or game.over:
		return false
	if is_online():
		return online.my_turn() and game.current().bot == ""
	return not is_bot_turn()

func is_bot_turn() -> bool:
	return game != null and not game.over and game.current().bot != ""

func human_count() -> int:
	var c := 0
	for p in game.players:
		if p.active() and p.bot == "":
			c += 1
	return c

## One bot action. If the game refuses it (should not happen), fall back to lock / end so a bot can never stall.
func bot_step() -> void:
	if not is_bot_turn():
		return
	var p := game.current()
	var a := Bot.next_action(game)
	if bot_fails >= 2:
		a = {"a": "lock"} if not p.lk and not p.dv.is_empty() else ({"a": "roll"} if p.dv.is_empty() else {"a": "end"})
	var res := act(a)
	bot_fails = 0 if res.get("ok", false) else bot_fails + 1
	var m := str(res.get("msg", ""))
	if a["a"] in ["place", "buy", "end"] or "from" in m:
		toast(Lang.f("{0}: {1}", [p.name, m]) if m != "" else "")
	refresh()
	play_fx(res.get("fx", []))

func show_pass() -> void:
	screen = "pass"
	clear()
	var p := game.current()
	body.add_child(lbl("Pass the device to", 26, C_STONE))
	var pc := CenterContainer.new()
	pc.add_child(portrait(p.pet, p.cls, 240))
	body.add_child(pc)
	body.add_child(lbl(p.name, 52, C_WOOD))
	body.add_child(lbl(Lang.f("the {0}", [hero(p)]), 26))
	if not p.pending.is_empty():
		var names := []
		for c in p.pending:
			names.append(Lang.f("{0} from {1}", [Lang.t(Rules.CURSES.get(c["k"], "Curse")), c["from"]]))
		body.add_child(lbl(Lang.f("Curses waiting for you: {0}", [", ".join(PackedStringArray(names))]), 22, C_CURSE))
	body.add_child(btn("I'm ready", _on_ready))

# ---------- game ----------

func show_game() -> void:
	var keep := screen == "game"
	screen = "game"
	clear(keep)
	var p := game.current()
	var who := Lang.f("{0} the {1}  -  turn {2}", [p.name, hero(p), p.turn])
	if p.bot != "":
		who += Lang.f("  (bot, {0})", [Lang.t(p.bot)])
	var banner := row()
	banner.add_child(portrait(p.pet, p.cls, 80))
	banner.add_child(lbl(who, 28, C_WOOD))
	body.add_child(banner)
	if is_online():
		var me_name: String = game.players[online.my_seat].name if online.my_seat >= 0 else "?"
		var line := Lang.f("Online room {0}  ·  you are {1}", [online.code, me_name])
		if not online.my_turn():
			line += Lang.f("  ·  waiting for {0}...", [p.name])
		if online.error != "":
			line += "  ·  " + online.error
		body.add_child(lbl(line, 18, C_CURSE if online.error != "" else C_STONE))
		if online.can_replace_idle():
			body.add_child(btn(Lang.f("{0} seems away: let a bot play their seat", [p.name]), _on_replace_idle))
	if not p.pending.is_empty() and not p.fxd:
		body.add_child(lbl("A curse will hit your first roll!", 20, C_CURSE))
	_tut_panel()
	_board(p)
	_tracker(p)
	_dice(p)
	_fill_drawer()
	var bottom := row_wrap()
	var bset := btn("Settings", toggle_drawer.bind("settings"))
	bset.name = "btn_settings"
	if tex("icons/settings.svg") != null:
		bset.icon = tex("icons/settings.svg")
		bset.add_theme_constant_override("icon_max_width", 30)
	bottom.add_child(bset)
	bottom.add_child(btn("Quit to lobby", _leave_online))
	body.add_child(bottom)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 96)
	body.add_child(spacer)

func _phase(p: PlayerState) -> String:
	if memo_mode:
		return "Scribe: tap an empty tile to memo its possible numbers"
	if p.bot != "":
		return Lang.f("{0} is thinking...", [p.name])
	if upgrade_mode:
		return "Whetstone: tap a die to upgrade it"
	if p.lk:
		return "Tap a die, then a cell"
	if p.dv.is_empty():
		return "Roll your dice"
	return "Tap dice to hold, then Roll again or Lock"

## Board = dark frame; boxes are separated by thick gaps and cells by thin gaps (ui/board_view.gd).
func _board(p: PlayerState) -> void:
	var svs := []
	if sel >= 0 and sel < p.dv.size():
		svs = [10] if game.is_wild(p, sel) else game.die_values(p, sel)
	body.add_child(board_view.view(game, p, svs))

## One of 5 floor tile variants, picked from the cell and seat so the floor looks varied but never changes between redraws.
func tile_path(p: PlayerState, i: int, given: bool) -> String:
	var seat := game.players.find(p)
	var h := (i * 2654435761 + seat * 40503 + game.game_seed) & 0x7FFFFFFF
	var v := (h >> 7) % 5 + 1
	var path := "board/stone_tile%s_v%d.svg" % ["_given" if given else "", v]
	if tex(path) == null:
		return "board/stone_tile_given.svg" if given else "board/stone_tile.svg"
	return path

func _tracker(p: PlayerState) -> void:
	var parts := []
	for k in range(1, game.size + 1):
		parts.append("[%d]" % k if game.count_value(p, k) == game.size else str(k))
	var l := lbl(Lang.f("Numbers:  {0}    ([n] = complete)", ["   ".join(PackedStringArray(parts))]), 20)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(l)

func _dice(p: PlayerState) -> void:
	var v := panel("")
	var flow := HFlowContainer.new()
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	for i in p.df.size():
		var f: int = p.df[i]
		var val: int = p.dv[i] if i < p.dv.size() else 0
		var b := Button.new()
		b.name = "die_%d" % i
		b.custom_minimum_size = Vector2(92, 92)
		var tag: String = KIND_TAGS.get(p.dk[i], "")
		var extra := ""
		if val > 0 and game.is_wild(p, i):
			extra = " wild"
		elif game.is_useless(p, i):
			extra = " done"
		b.text = Rules.face_label(val, f)
		var col: Color = DIE_COLORS.get(f, C_WOOD)
		if game.is_dead(p, i) or game.is_useless(p, i):
			col = C_STONE
		var border := C_INK
		var bw := 2
		if i < p.dh.size() and p.dh[i] and not p.lk:
			border = C_GOLD
			bw = 6
		if i == sel:
			border = C_OK
			bw = 6
		var sb: StyleBox = _box(col, 12, border, bw)
		var gem := tbox("dice/gem_d%d.svg" % f, 0, 0, Color(0.55, 0.55, 0.55) if col == C_STONE else Color.WHITE)
		if gem != null:
			sb = gem
		for st in ["normal", "hover", "pressed", "disabled"]:
			b.add_theme_stylebox_override(st, sb)
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		Kit.style_die_number(b, sb, f)
		for c in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(c, Color.WHITE)
		b.add_theme_color_override("font_outline_color", C_INK)
		b.add_theme_constant_override("outline_size", 6)
		if i < p.du.size() and p.du[i]:
			b.modulate = Color(1, 1, 1, 0.3)
		var badge := ""
		if i == sel:
			badge = "icons/selected.svg"
		elif i < p.dh.size() and p.dh[i] and not p.lk:
			badge = "icons/held.svg"
		if badge != "" and tex(badge) != null:
			var bi := TextureRect.new()
			bi.name = "badge"
			bi.texture = tex(badge)
			bi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			bi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			bi.size = Vector2(32, 32)
			bi.position = Vector2(62, -4)
			bi.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(bi)
		b.pressed.connect(_on_die.bind(i))
		# ring shows held (gold) and selected (green)
		var ring := PanelContainer.new()
		var rs := StyleBoxFlat.new()
		rs.bg_color = Color(0, 0, 0, 0)
		rs.border_color = border if bw > 2 else Color(0, 0, 0, 0)
		rs.set_border_width_all(4)
		rs.set_corner_radius_all(14)
		rs.set_content_margin_all(3)
		ring.add_theme_stylebox_override("panel", rs)
		var dv := VBoxContainer.new()
		dv.add_theme_constant_override("separation", 0)
		dv.add_child(b)
		var state := ""
		if i == sel:
			state = Lang.t(" picked")
		elif i < p.dh.size() and p.dh[i] and not p.lk:
			state = Lang.t(" held")
		var cap := lbl("d%d%s%s%s" % [f, Lang.t(tag) if tag != "" else "", Lang.t(extra) if extra != "" else "", state], 15, C_INK)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dv.add_child(cap)
		ring.add_child(dv)
		flow.add_child(ring)
	flow.name = "dice_row"
	v.add_child(flow)
	v.add_child(lbl(_phase(p), 20, C_WOOD))
	var info := Lang.f("Rolls left {0}  ·  Mistakes {1}/{2}  ·  Hints {3}  ·  Gold {4}", [p.rolls, p.mis, Rules.MAXMIS, p.hints, p.gold])
	if p.ward > 0:
		info += Lang.f("  ·  Wards {0}", [p.ward])
	if p.shk > 0:
		info += Lang.f("  ·  Shackled (hold {0})", [p.shk])
	var info_l := lbl(info, 18)
	info_l.name = "gold_info"
	v.add_child(info_l)
	var r := row_wrap()
	var rolled := not p.dv.is_empty()
	var bt := p.bot != ""
	var b_roll := btn("Roll", _on_roll, bt or p.lk or p.rolls < 1)
	b_roll.name = "btn_roll"
	r.add_child(b_roll)
	var b_lock := btn("Lock", _on_lock, bt or not rolled or p.lk)
	b_lock.name = "btn_lock"
	r.add_child(b_lock)
	var b_end := btn("End turn", _on_end, bt or not rolled)
	b_end.name = "btn_end"
	r.add_child(b_end)
	r.add_child(btn("Hint", _on_hint, bt or p.hints < 1 or not p.lk or sel < 0))
	if p.scribe > 0 or memo_mode:
		r.add_child(btn("Done" if memo_mode else Lang.f("Scribe ({0})", [p.scribe]), _on_scribe, bt))
	v.add_child(r)

func _shop(p: PlayerState) -> void:
	var v := panel("")
	var head := row()
	if tex("characters/merchant_raccoon.svg") != null:
		head.add_child(img("characters/merchant_raccoon.svg", 96))
	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_child(lbl("Rook the Raccoon's shop", 26, C_WOOD))
	hv.add_child(lbl(Lang.f("How to earn gold: {0}", [Lang.t(Rules.GOLD_RULES)]), 16, C_WOOD))
	head.add_child(hv)
	v.add_child(head)
	var rv := game.rivals()
	var offers := game.offers()
	var has_curse := false
	for o in offers:
		if o.has("x"):
			has_curse = true
	if has_curse and rv.size() > 1:
		var r := row()
		r.add_child(lbl("Curse target", 20))
		var op := OptionButton.new()
		var pick := 0
		for k in rv.size():
			op.add_item(game.players[rv[k]].name, rv[k])
			if rv[k] == target:
				pick = k
		op.select(pick)
		target = rv[pick]
		op.item_selected.connect(func(ix: int) -> void: target = rv[ix])
		r.add_child(op)
		v.add_child(r)
	var new_tips := []
	for o in offers:
		var r := row()
		var tip_id: String = "dice" if str(o["id"]) in ["d4", "d6", "d8", "d10"] else str(o["id"])
		var sold: bool = o["id"] != "whet" and p.bt.has(o["id"])
		var text := "%s - %s" % [Lang.t(o["n"]), Lang.t(o["d"])]
		if o.has("x") and rv.size() == 1:
			text += Lang.f(" (to {0})", [game.players[rv[0]].name])
		var col := C_CURSE if (o.has("x") or o["id"] == "ward") else C_INK
		if tex("icons/%s.svg" % o.get("icon", "")) != null:
			r.add_child(img("icons/%s.svg" % o["icon"], 40))
		r.add_child(lbl(text, 18, col))
		var off: bool = p.gold < o["c"] or sold or (o["id"] == "roll" and p.lk) or (o.has("x") and rv.is_empty())
		var label := "Sold" if sold else Lang.f("{0}g", [o["c"]])
		if o["id"] == "whet" and upgrade_mode:
			label = "Cancel"
			off = false
		var b := btn(label, _on_buy.bind(o["id"]), off)
		b.custom_minimum_size = Vector2(96, 0)
		r.add_child(b)
		v.add_child(r)
		if SHOP_TIPS.has(tip_id) and not Prefs.tips_seen.has(tip_id) and not new_tips.has(tip_id):
			new_tips.append(tip_id)
			var tr := row()
			tr.name = "tip_" + tip_id
			if tex("icons/tip.svg") != null:
				tr.add_child(img("icons/tip.svg", 28))
			tr.add_child(lbl(SHOP_TIPS[tip_id], 16, C_GLOW))
			v.add_child(tr)
	if not new_tips.is_empty() and p.bot == "":
		Prefs.tips_seen.append_array(new_tips)
		Prefs.save_all()

func _players() -> void:
	var v := panel("Party")
	var n := game.size * game.size
	for j in game.players.size():
		var q: PlayerState = game.players[j]
		var s := ("> " if j == game.cur else "") + Lang.f("{0} the {1}  -  {2}/{3} cells  ·  mistakes {4}", [q.name, hero(q), Puzzle.filled(q.grid), n, q.mis])
		if q.done:
			s += "  ·  cleared!"
		if q.lost:
			s += "  ·  out"
		if not q.pending.is_empty():
			s += Lang.f("  ·  {0} curse(s) waiting", [q.pending.size()])
		var pr := row()
		pr.add_child(portrait(q.pet, q.cls, 52))
		pr.add_child(lbl(s, 18, C_CURSE if not q.pending.is_empty() else C_INK))
		v.add_child(pr)

# ---------- results ----------

func show_results() -> void:
	screen = "results"
	clear()
	clear_save()
	body.add_child(lbl("The dungeon is quiet", 40, C_WOOD))
	var v := panel("Results")
	for pl in game.places():
		var q: PlayerState = game.players[pl[0]]
		var place: int = pl[1]
		var s := "%d. " % place + Lang.f("{0} the {1}", [q.name, hero(q)])
		if q.done:
			s += Lang.f("  -  score {0} ({1} turns, {2} mistakes)", [q.score(), q.turn, q.mis])
		elif q.lost:
			s += Lang.t("  -  out after 3 mistakes")
		var rr := row()
		rr.add_child(portrait(q.pet, q.cls, 64))
		if place == 1 and q.done and tex("icons/trophy.svg") != null:
			rr.add_child(img("icons/trophy.svg", 40))
		rr.add_child(lbl(s, 22))
		v.add_child(rr)
	var shared := 0
	for pl in game.places():
		if pl[1] == 1 and game.players[pl[0]].done:
			shared += 1
	if shared > 1:
		v.add_child(lbl("Shared victory! Equal score, mistakes and gold.", 18, C_WOOD))
	v.add_child(lbl("Ties: fewer mistakes win, then more gold left. Finishing first does not matter.", 15, C_STONE))
	var br := row_wrap()
	if not is_online():
		var rb := btn("Rematch (next player starts)", rematch)
		rb.name = "btn_rematch"
		br.add_child(rb)
	br.add_child(btn("New game", _leave_online))
	body.add_child(br)

# ---------- guided tutorial (on rails) ----------

## Each step allows exactly one kind of action ("next" steps wait for the Next button).
const TUTORIAL := [
	{"allow": "next", "text": "Welcome, adventurer! In Dicedoku you fill a sudoku board using dice. Let's play one short turn together."},
	{"allow": "roll", "target": "btn_roll", "text": "Tap Roll to throw your dice."},
	{"allow": "hold", "arg": 0, "target": "die_0", "text": "This first die shows a number your board needs. Tap it to hold it: held dice stay when you roll again."},
	{"allow": "roll", "target": "btn_roll", "text": "Roll again. Only the dice you did not hold will change."},
	{"allow": "lock", "target": "btn_lock", "text": "Happy with your dice? Tap Lock. Each roll you did not use pays 1 gold."},
	{"allow": "pick", "arg": 0, "target": "die_0", "text": "Now tap your held die to pick it up."},
	{"allow": "place", "target": "cell", "text": "Glowing tiles follow the sudoku rules. Tap the shining tile where this number belongs."},
	{"allow": "next", "text": "Correct! A right number stays on the board and pays gold. A wrong tile is a mistake, and 3 mistakes knock you out."},
	{"allow": "shop", "target": "tab_shop", "text": "Gold is spent at Rook's shop. Tap the shop tab."},
	{"allow": "next", "close": true, "text": "Whetstones make a die bigger (d4 > d6 > d8 > d10): on 9x9 you need d10s for the 7s, 8s and 9s. Curses slow your rivals down. Tap Next to close the shop."},
	{"allow": "end", "target": "btn_end", "text": "Tap End turn to pass the dice to the next player."},
	{"allow": "finish", "text": "That's it! Be the first to fill your board, with as few turns and mistakes as you can. Good luck!"},
]
var tut := -1
var tut_cell := -1
var tut_vals := []

## Starts the scripted 4x4 tutorial with the first player's hero.
func start_tutorial() -> void:
	var nm: String = str(lobby["names"][0]).strip_edges()
	var seat := {"name": nm if nm != "" else Lang.t("Hero"), "pet": Rules.PETS[lobby["pets"][0]], "cls": Rules.CLASSES[lobby["classes"][0]], "bot": ""}
	tut = 0
	start_game(4, [seat], 2024, 7)
	var p := game.current()
	tut_cell = p.grid.find(0)
	var v: int = p.sol[tut_cell]
	var others := []
	for k in range(1, 5):
		if k != v:
			others.append(k)
	tut_vals = [[v, others[0], others[0], others[1], others[2]], [v, others[1], others[2], others[2], others[0]]]
	tut = 0
	show_game()

func tut_step() -> Dictionary:
	return TUTORIAL[tut] if tut >= 0 and tut < TUTORIAL.size() else {}

## False (with a gentle nudge) when the tutorial expects a different action.
func tut_allows(kind: String, arg: int = -1) -> bool:
	if tut < 0:
		return true
	var st := tut_step()
	var ok: bool = st.get("allow", "") == kind
	if ok and st.has("arg"):
		ok = int(st["arg"]) == arg
	if ok and kind == "place":
		ok = arg == tut_cell
	if not ok:
		toast("Follow the glowing hint first")
	return ok

## Called after an allowed action succeeded.
func tut_done(kind: String) -> void:
	if tut < 0 or tut_step().get("allow", "") != kind:
		return
	var p := game.current()
	if kind == "roll":
		var rolls_done := 0 if tut == 1 else 1
		var vals: Array = tut_vals[rolls_done]
		for i in p.dv.size():
			if not (rolls_done == 1 and i == 0):
				p.dv[i] = vals[i]
	tut += 1
	show_game()

func _on_tut_next() -> void:
	if tut_step().get("close", false):
		drawer_open = ""
	tut += 1
	show_game()

func _on_tut_finish() -> void:
	tut = -1
	Prefs.tutorial_done = true
	Prefs.tutorial_offered = true
	Prefs.save_all()
	game = null
	show_lobby()

func _tut_panel() -> void:
	if tut < 0:
		return
	var st := tut_step()
	var v := panel("")
	v.name = "tut_panel"
	var r := row()
	if tex("characters/merchant_raccoon.svg") != null:
		r.add_child(img("characters/merchant_raccoon.svg", 72))
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(lbl(Lang.f("Tutorial {0}/{1}", [tut + 1, TUTORIAL.size()]), 16, C_STONE))
	tv.add_child(lbl(st.get("text", ""), 20, C_WOOD))
	r.add_child(tv)
	v.add_child(r)
	var br := row()
	if st.get("allow", "") == "next":
		br.add_child(btn("Next", _on_tut_next))
	elif st.get("allow", "") == "finish":
		br.add_child(btn("Finish tutorial", _on_tut_finish))
	if st.get("allow", "") != "finish":
		br.add_child(btn("Skip tutorial", _on_tut_finish))
	v.add_child(br)
	_tut_highlight.call_deferred()

## Pulses the control the current step is about.
func _tut_highlight() -> void:
	if tut < 0 or screen != "game":
		return
	var tgt: String = tut_step().get("target", "")
	if tgt == "":
		return
	var c := _node("cell_%d" % tut_cell if tgt == "cell" else tgt)
	if c == null:
		return
	if tgt == "cell":
		var sb := StyleBoxFlat.new()
		sb.bg_color = C_TORCH
		sb.set_corner_radius_all(6)
		for stn in ["normal", "hover", "pressed"]:
			c.add_theme_stylebox_override(stn, sb)
	var tw := c.create_tween().set_loops(6)
	tw.tween_property(c, "modulate", Color(1.35, 1.25, 0.8), 0.35)
	tw.tween_property(c, "modulate", Color.WHITE, 0.35)

# ---------- slide-up tabs: Rook's shop and the party ----------

func _build_drawer() -> void:
	drawer = PanelContainer.new()
	drawer.name = "drawer"
	drawer.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	drawer.offset_top = -760
	drawer.offset_bottom = -84
	drawer.visible = false
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, 640)
	drawer_box = VBoxContainer.new()
	drawer_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drawer_box.add_theme_constant_override("separation", 10)
	sc.add_child(drawer_box)
	drawer.add_child(sc)
	add_child(drawer)
	tabbar = HBoxContainer.new()
	tabbar.name = "tabbar"
	tabbar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	tabbar.offset_top = -80
	tabbar.offset_bottom = -8
	tabbar.offset_left = 12
	tabbar.offset_right = -12
	tabbar.add_theme_constant_override("separation", 10)
	tabbar.visible = false
	add_child(tabbar)

func _fill_drawer() -> void:
	var p := game.current()
	for c in tabbar.get_children():
		tabbar.remove_child(c)
		c.queue_free()
	var bs := btn(Lang.f("Rook's shop  ·  {0} gold", [p.gold]), toggle_drawer.bind("shop"))
	bs.name = "tab_shop"
	bs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if tex("icons/gold_coin.svg") != null:
		bs.icon = tex("icons/gold_coin.svg")
		bs.expand_icon = false
		bs.add_theme_constant_override("icon_max_width", 34)
	var bp := btn(Lang.f("Party ({0})", [game.players.size()]), toggle_drawer.bind("party"))
	bp.name = "tab_party"
	bp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabbar.add_child(bs)
	tabbar.add_child(bp)
	tabbar.visible = true
	_fill_drawer_body()

func _fill_drawer_body() -> void:
	for c in drawer_box.get_children():
		drawer_box.remove_child(c)
		c.queue_free()
	panel_parent = drawer_box
	var head := row()
	head.add_child(lbl("", 8))
	var cb := btn("Close", toggle_drawer.bind(drawer_open))
	cb.size_flags_horizontal = Control.SIZE_SHRINK_END
	head.add_child(cb)
	drawer_box.add_child(head)
	if drawer_open == "shop":
		_shop(game.current())
	elif drawer_open == "party":
		_players()
	elif drawer_open == "howto":
		panel_parent = null
		_how_to(drawer_box)
	elif drawer_open == "settings":
		panel_parent = null
		settings_view.fill(drawer_box)
	panel_parent = null
	drawer.visible = drawer_open != ""

func toggle_drawer(which: String) -> void:
	if tut >= 0 and screen == "game" and drawer_open != which and which != "settings" and not tut_allows(which):
		return
	var opening := drawer_open != which
	drawer_open = which if opening else ""
	if screen == "lobby":
		_fill_drawer_body()
	elif game == null or screen != "game":
		return
	else:
		_fill_drawer()
	if opening:
		drawer.pivot_offset = Vector2(drawer.size.x / 2, drawer.size.y)
		drawer.position.y += 120
		drawer.modulate.a = 0.0
		var tw := drawer.create_tween()
		tw.set_parallel(true)
		tw.tween_property(drawer, "position:y", drawer.position.y - 120, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(drawer, "modulate:a", 1.0, 0.18)
		tut_done(which)

func open_drawer(which: String) -> void:
	drawer_open = ""
	toggle_drawer(which)

# ---------- effects (ui/fx.gd) ----------

var fx: Fx

func sfx(n: String) -> void:
	fx.sfx(n)

func play_fx(list: Array) -> void:
	fx.play_fx(list)

func announce_turn() -> void:
	fx.announce_turn()

func _on_ready() -> void:
	show_game()
	announce_turn()

func _node(nm: String) -> Control:
	return find_child(nm, true, false) as Control

# ---------- dice number tuner (ui/tuner_view.gd) ----------

var tuner: TunerView

func show_tuner() -> void:
	tuner.show()

# ---------- online ----------

func ensure_online() -> Online:
	if online == null:
		var backend = online_backend
		if backend == null:
			backend = Firebase.new(FIREBASE_URL, auth)
		online = Online.new(backend, auth.uid)
		if backend is Node:
			online.add_child(backend)
		add_child(online)
		online.changed.connect(_on_online_changed)
	return online

func _me() -> Array:
	var nm: String = str(lobby["names"][0]).strip_edges()
	return [nm if nm != "" else "Player", Rules.PETS[lobby["pets"][0]], Rules.CLASSES[lobby["classes"][0]]]

## With sign-in on, the device's id becomes its Firebase id before it creates or joins a room.
func _signed_in() -> bool:
	if not auth.enabled():
		return true
	if not await auth.sign_in():
		toast("Can't reach the server")
		return false
	ensure_online().uid = auth.uid
	return true

func _on_create_online() -> void:
	toast("Opening a room...")
	if not await _signed_in():
		return
	var me := _me()
	var err: String = await ensure_online().create(MODES[lobby["mode"]]["size"], me[0], me[1], me[2], MODES[lobby["mode"]]["givens"], MODES[lobby["mode"]]["q"], int(MODES[lobby["mode"]].get("boards", 1)))
	if err != "":
		toast(err)
		return
	show_online_lobby()

func _on_join_online() -> void:
	if join_code.strip_edges().length() != 5:
		toast("Room codes have 5 letters")
		return
	toast("Joining...")
	if not await _signed_in():
		return
	var me := _me()
	var err: String = await ensure_online().join(join_code, me[0], me[1], me[2])
	if err != "":
		toast(err)
		return
	_on_online_changed()

func _on_online_changed() -> void:
	if not is_online():
		return
	if online.game != null:
		if game != online.game:
			game = online.game
			shown_cur = -1
		if screen == "game" or screen == "online_lobby" or screen == "results" or screen == "lobby":
			refresh()
			play_fx(online.take_fx())
	elif screen == "online_lobby" or screen == "lobby":
		show_online_lobby()

func show_online_lobby() -> void:
	online_view.show()

func _on_replace_idle() -> void:
	after(online.replace_idle())

func _leave_online() -> void:
	tut = -1
	if online != null:
		online.leave()
	show_lobby()

# ---------- input ----------

func _on_roll() -> void:
	if not can_input() or not tut_allows("roll"):
		return
	sel = -1
	after(act({"a": "roll"}))
	tut_done("roll")

func _on_lock() -> void:
	if not can_input() or not tut_allows("lock"):
		return
	after(act({"a": "lock"}))
	tut_done("lock")

func _on_end() -> void:
	if not can_input() or not tut_allows("end"):
		return
	sel = -1
	after(act({"a": "end"}))
	tut_done("end")

func _on_hint() -> void:
	if not can_input() or not tut_allows("hint"):
		return
	var i := sel
	sel = -1
	after(act({"a": "hint", "i": i}))

func _on_die(i: int) -> void:
	if not can_input():
		return
	var p := game.current()
	if upgrade_mode:
		upgrade_mode = false
		after(act({"a": "upg", "i": i}))
		return
	if not p.lk:
		if not tut_allows("hold", i):
			return
		after(act({"a": "hold", "i": i}))
		tut_done("hold")
		return
	if not tut_allows("pick", i):
		return
	var chk := game.can_pick(i)
	if not chk["ok"]:
		toast(str(chk.get("msg", "")))
		return
	sel = -1 if sel == i else i
	show_game()
	tut_done("pick")

func _on_cell(i: int) -> void:
	if game == null or screen != "game" or not can_input():
		return
	if memo_mode:
		after(act({"a": "memo", "c": i}))
		if game.current().scribe < 1:
			memo_mode = false
			show_game()
		return
	if sel < 0:
		if game.current().lk:
			toast("Pick a die first")
		return
	if not tut_allows("place", i):
		return
	var d := sel
	sel = -1
	after(act({"a": "place", "i": d, "c": i}))
	tut_done("place")

func _on_scribe() -> void:
	if not can_input() or not tut_allows("scribe"):
		return
	memo_mode = not memo_mode
	upgrade_mode = false
	show_game()

func _on_buy(id: String) -> void:
	if not tut_allows("buy"):
		return
	if not can_input():
		return
	if id == "whet":
		if not upgrade_mode and game.current().gold < Rules.WHET:
			toast("Not enough gold")
			return
		upgrade_mode = not upgrade_mode
		show_game()
		return
	after(act({"a": "buy", "id": id, "t": target}))
