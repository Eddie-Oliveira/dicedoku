class_name TunerView
extends RefCounted
## Developer screen (editor builds only): Eddie moves each die's number to the middle of its gem and copies
## a code for Claudio. Values live in Kit (DIE_TUNE_DEFAULT + user://dice_tune.cfg).

var ui: Control
var previews := {}
var code_edit: LineEdit

func _init(owner_ui: Control) -> void:
	ui = owner_ui

func show() -> void:
	ui.screen = "tuner"
	ui.clear()
	previews = {}
	var body: VBoxContainer = ui.body
	body.add_child(Kit.lbl("Dice number tuner", 40, Kit.C_WOOD))
	body.add_child(Kit.lbl("Move each number until it sits in the middle of its gem. Your settings are saved on this device. Then tap Copy and send the code to Claudio so everyone gets them.", 18))
	for f in [4, 6, 8, 10]:
		var v: VBoxContainer = ui.panel("d%d" % f)
		var r := Kit.row()
		var list := []
		for val in [Rules.face_label(f, f), "8" if f >= 8 else "3", "5" if f >= 6 else "2"]:
			var b := Button.new()
			var big := list.size() == 2
			b.custom_minimum_size = Vector2(184, 184) if big else Vector2(92, 92)
			b.text = str(val)
			Kit.paint_die(b, f, false, 2.0 if big else 1.0)
			r.add_child(b)
			list.append(b)
		previews[f] = list
		v.add_child(r)
		var t := Kit.tune_for(f)
		var names := ["Left / right", "Up / down", "Size"]
		var ranges := [[-20, 20], [-24, 24], [20, 60]]
		for k in 3:
			var sr := Kit.row()
			sr.add_child(Kit.lbl(names[k], 18))
			var sl := HSlider.new()
			sl.min_value = ranges[k][0]
			sl.max_value = ranges[k][1]
			sl.step = 1
			sl.value = t[k]
			sl.custom_minimum_size = Vector2(320, 40)
			sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var val_l := Kit.lbl(str(t[k]), 18)
			val_l.autowrap_mode = TextServer.AUTOWRAP_OFF
			val_l.custom_minimum_size = Vector2(48, 0)
			val_l.size_flags_horizontal = Control.SIZE_SHRINK_END
			sl.value_changed.connect(on_tune.bind(f, k, val_l))
			sr.add_child(sl)
			sr.add_child(val_l)
			v.add_child(sr)
	var cv: VBoxContainer = ui.panel("Code to send")
	code_edit = LineEdit.new()
	code_edit.text = Kit.tune_code()
	cv.add_child(code_edit)
	var br := Kit.row_wrap()
	br.add_child(Kit.btn("Copy code", on_copy))
	br.add_child(Kit.btn("Reset", on_reset))
	br.add_child(Kit.btn("Back", ui.show_lobby))
	cv.add_child(br)

func on_tune(value: float, f: int, k: int, val_l: Label) -> void:
	var t: Array = Kit.tune_for(f).duplicate()
	t[k] = int(value)
	Kit.set_tune(f, t)
	val_l.text = str(int(value))
	for b in previews.get(f, []):
		Kit.paint_die(b, f, false, 2.0 if b.custom_minimum_size.x > 100 else 1.0)
	if code_edit != null:
		code_edit.text = Kit.tune_code()

func on_copy() -> void:
	DisplayServer.clipboard_set(Kit.tune_code())
	code_edit.select_all()
	ui.toast("Code copied: paste it in the chat with Claudio")

func on_reset() -> void:
	Kit.reset_tune()
	show()
