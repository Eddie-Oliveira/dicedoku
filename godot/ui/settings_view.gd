class_name SettingsView
extends RefCounted
## Settings panel shown in the slide-up drawer (lobby and game): language, text size, sound volume,
## music volume and reduce motion. Every change is saved at once in user://settings.cfg (Prefs).

var ui: Control

func _init(owner_ui: Control) -> void:
	ui = owner_ui

func fill(parent: Control) -> void:
	ui.panel_parent = parent
	var v: VBoxContainer = ui.panel("Settings")
	ui.panel_parent = null
	v.name = "settings_panel"
	var langs := []
	for c in Lang.LANGS:
		langs.append(Lang.NATIVE[c])
	v.add_child(Kit.lbl("Language", 18, Kit.C_MUTED))
	var ol := Kit.option(langs, Lang.LANGS.find(Lang.code), on_lang)
	ol.name = "set_lang"
	v.add_child(ol)
	v.add_child(Kit.lbl("Text size", 18, Kit.C_MUTED))
	var names := []
	for n in Prefs.TEXT_SIZE_NAMES:
		names.append(Lang.t(n))
	var ot := Kit.option(names, Prefs.text_size, on_text_size)
	ot.name = "set_text"
	v.add_child(ot)
	v.add_child(_slider("Sound effects", Prefs.sfx_volume, on_sfx, "set_sfx"))
	v.add_child(_slider("Music", Prefs.music_volume, on_music, "set_music"))
	var mr := Kit.row()
	mr.add_child(Kit.lbl("Reduce motion (no flying, shaking or flashing effects)", 18))
	var cb := CheckButton.new()
	cb.name = "set_motion"
	cb.button_pressed = Prefs.reduce_motion
	cb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cb.toggled.connect(on_motion)
	mr.add_child(cb)
	v.add_child(mr)
	v.add_child(Kit.lbl("Music: \"Tavern loop\", made for Dicedoku.", 15, Kit.C_MUTED))

func _slider(title: String, value: float, cb: Callable, nm: String) -> Control:
	var box := VBoxContainer.new()
	box.add_child(Kit.lbl(title, 18, Kit.C_MUTED))
	var r := Kit.row()
	var sl := HSlider.new()
	sl.name = nm
	sl.min_value = 0
	sl.max_value = 100
	sl.step = 5
	sl.value = round(value * 100)
	sl.custom_minimum_size = Vector2(300, 40)
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var val_l := Kit.lbl("%d%%" % int(sl.value), 18)
	val_l.autowrap_mode = TextServer.AUTOWRAP_OFF
	val_l.custom_minimum_size = Vector2(70, 0)
	val_l.size_flags_horizontal = Control.SIZE_SHRINK_END
	sl.value_changed.connect(cb.bind(val_l))
	r.add_child(sl)
	r.add_child(val_l)
	box.add_child(r)
	return box

func on_lang(ix: int) -> void:
	Lang.set_lang(Lang.LANGS[ix])
	Prefs.save_all()
	ui.redraw_all()

func on_text_size(ix: int) -> void:
	Prefs.text_size = ix
	Kit.text_scale = Prefs.TEXT_SIZES[ix]
	Prefs.save_all()
	ui.redraw_all()

func on_sfx(value: float, val_l: Label) -> void:
	Prefs.sfx_volume = value / 100.0
	val_l.text = "%d%%" % int(value)
	Prefs.save_all()
	ui.fx.apply_volumes()
	ui.fx.sfx("coin")

func on_music(value: float, val_l: Label) -> void:
	Prefs.music_volume = value / 100.0
	val_l.text = "%d%%" % int(value)
	Prefs.save_all()
	ui.fx.apply_volumes()

func on_motion(on: bool) -> void:
	Prefs.reduce_motion = on
	Prefs.save_all()
