class_name OnlineView
extends RefCounted
## Online room screen (before the game starts): room code, seats, bots (host), start and leave.

var ui: Control

func _init(owner_ui: Control) -> void:
	ui = owner_ui

func show() -> void:
	ui.screen = "online_lobby"
	ui.clear()
	ui.body.add_child(Kit.lbl("Room code", 24, Kit.C_STONE))
	ui.body.add_child(Kit.lbl(ui.online.code, 72, Kit.C_WOOD))
	ui.body.add_child(Kit.lbl("Share this code. Friends open the same link, pick a name, race and class, and tap Join.", 18))
	var v: VBoxContainer = ui.panel("Players")
	var seats: Array = ui.online.seats_sorted()
	var keys: Array = ui.online.seat_keys_sorted()
	for k in keys.size():
		var s: Dictionary = seats[k]
		var r := Kit.row()
		r.add_child(Kit.portrait(s.get("pet", ""), s.get("cls", ""), 56))
		var tag := ""
		var is_bot: bool = s.get("bot", "") != ""
		if is_bot:
			tag = Lang.t("  (bot)") if ui.online.host else Lang.f("  (bot, {0})", [Lang.t(s["bot"])])
		elif s.get("uid", "") == ui.online.room.get("cfg", {}).get("host", ""):
			tag = "  (host)"
		r.add_child(Kit.lbl(str(s.get("name", "?")) + tag, 22))
		if is_bot and ui.online.host:
			var lv := OptionButton.new()
			for name_lv in ["easy", "normal", "hard"]:
				lv.add_item(Lang.t(name_lv))
			lv.select(["easy", "normal", "hard"].find(s["bot"]))
			lv.item_selected.connect(on_bot_level.bind(keys[k]))
			r.add_child(lv)
			r.add_child(Kit.btn("Remove", on_remove_bot.bind(keys[k])))
		v.add_child(r)
	if ui.online.host:
		if seats.size() < Online.MAX_SEATS:
			var br := Kit.row_wrap()
			for lv in ["easy", "normal", "hard"]:
				br.add_child(Kit.btn(Lang.f("+ Bot ({0})", [Lang.t(lv)]), on_add_bot.bind(lv)))
			v.add_child(br)
		v.add_child(Kit.btn("Start the game", on_start_online, seats.size() < 2))
	else:
		v.add_child(Kit.lbl("Waiting for the host to start...", 20, Kit.C_STONE))
	ui.body.add_child(Kit.btn("Leave room", ui._leave_online))

func on_add_bot(level: String) -> void:
	var err: String = await ui.online.add_bot(level)
	ui.toast(err)
	if ui.screen == "online_lobby":
		show()

func on_bot_level(ix: int, key: String) -> void:
	var err: String = await ui.online.set_bot_level(key, ["easy", "normal", "hard"][ix])
	ui.toast(err)
	if ui.screen == "online_lobby":
		show()

func on_remove_bot(key: String) -> void:
	var err: String = await ui.online.remove_seat(key)
	ui.toast(err)
	if ui.screen == "online_lobby":
		show()

func on_start_online() -> void:
	var err: String = await ui.online.start()
	if err != "":
		ui.toast(err)
		return
	ui._on_online_changed()

