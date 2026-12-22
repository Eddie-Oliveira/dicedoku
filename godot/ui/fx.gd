class_name Fx
extends Control
## Animations, sound effects and music. One full-screen layer over the interface that never takes clicks.
## Respects the settings: sound and music volume, and "reduce motion" (no flying, shaking or flashing:
## events still play their sound and show a short still message).

const SFX := ["roll", "hold", "lock", "hit", "miss", "coin", "curse", "ward", "buy", "win", "turn", "memo"]
const MUSIC := "res://assets/music/tavern_loop.ogg"
var ui
var sfx_players := {}
var music: AudioStreamPlayer

func _init(owner_ui: Control) -> void:
	ui = owner_ui
	name = "fx_layer"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for n in SFX:
		var path := Kit.A + "sfx/%s.wav" % n
		if ResourceLoader.exists(path):
			var pl := AudioStreamPlayer.new()
			pl.stream = load(path)
			add_child(pl)
			sfx_players[n] = pl
	if ResourceLoader.exists(MUSIC):
		music = AudioStreamPlayer.new()
		var st: AudioStream = load(MUSIC)
		if st is AudioStreamOggVorbis:
			(st as AudioStreamOggVorbis).loop = true
		music.stream = st
		add_child(music)
	apply_volumes()

## 0..1 volume to decibels; 0 = silent.
static func vol_db(v: float) -> float:
	return -80.0 if v <= 0.001 else linear_to_db(v) - 6.0

func apply_volumes() -> void:
	for n in sfx_players:
		sfx_players[n].volume_db = vol_db(Prefs.sfx_volume)
	if music != null:
		music.volume_db = vol_db(Prefs.music_volume) - 6.0
		if Prefs.music_volume > 0.001 and not music.playing and is_inside_tree():
			music.play()
		elif Prefs.music_volume <= 0.001 and music.playing:
			music.stop()

func _ready() -> void:
	apply_volumes()

func sfx(n: String) -> void:
	if Prefs.sfx_volume > 0.001 and sfx_players.has(n):
		sfx_players[n].play()

func still() -> bool:
	return Prefs.reduce_motion

func _center(c: Control) -> Vector2:
	if c == null or not is_instance_valid(c):
		return size / 2
	return c.get_global_rect().get_center() - get_global_rect().position

func float_text(text: String, at: Vector2, color: Color, fsize: int = 28) -> void:
	var l := Label.new()
	l.text = Lang.t(text)
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Kit.C_INK)
	l.add_theme_constant_override("outline_size", 8)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(420, fsize * 1.6)
	l.position = at - l.size / 2
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	var tw := l.create_tween()
	tw.set_parallel(true)
	if not still():
		tw.tween_property(l, "position:y", l.position.y - 80, 1.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(l, "modulate:a", 0.0, 0.6).set_delay(0.6 if not still() else 0.9)
	tw.chain().tween_callback(l.queue_free)

func burst(rel: String, at: Vector2, px: int, color: Color = Color.WHITE, dur: float = 0.6) -> void:
	if still():
		return
	var t := Kit.tex(rel)
	if t == null:
		return
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.size = Vector2(px, px)
	r.position = at - r.size / 2
	r.pivot_offset = r.size / 2
	r.modulate = color
	r.scale = Vector2(0.3, 0.3)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	var tw := r.create_tween()
	tw.set_parallel(true)
	tw.tween_property(r, "scale", Vector2(1.15, 1.15), dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(r, "rotation", randf_range(-0.4, 0.4), dur)
	tw.tween_property(r, "modulate:a", 0.0, dur * 0.6).set_delay(dur * 0.5)
	tw.chain().tween_callback(r.queue_free)

func sparkles(at: Vector2, count: int, spread: float) -> void:
	if still():
		return
	for k in count:
		burst("effects/sparkle.svg", at + Vector2(randf_range(-spread, spread), randf_range(-spread, spread)), randi_range(26, 54), Color.WHITE, randf_range(0.45, 0.9))

func pop(c: Control, s: float = 1.25, dur: float = 0.3) -> void:
	if still():
		return
	if c == null or not is_instance_valid(c):
		return
	c.pivot_offset = c.size / 2
	c.scale = Vector2(s, s)
	c.create_tween().tween_property(c, "scale", Vector2.ONE, dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func flash(c: Control, color: Color, dur: float = 0.6) -> void:
	if c == null or not is_instance_valid(c):
		return
	c.modulate = color
	c.create_tween().tween_property(c, "modulate", Color.WHITE, dur)

func shake(c: Control) -> void:
	if still():
		return
	if c == null or not is_instance_valid(c):
		return
	var x0 := c.position.x
	var tw := c.create_tween()
	for k in 6:
		tw.tween_property(c, "position:x", x0 + (12.0 if k % 2 == 0 else -12.0) * (1.0 - k / 6.0), 0.045)
	tw.tween_property(c, "position:x", x0, 0.045)

func screen_flash(color: Color, dur: float = 0.7) -> void:
	if still():
		return
	var cr := ColorRect.new()
	cr.color = color
	cr.set_anchors_preset(Control.PRESET_FULL_RECT)
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cr)
	var tw := cr.create_tween()
	tw.tween_property(cr, "color:a", 0.0, dur)
	tw.tween_callback(cr.queue_free)

func roll_dice_anim(idx: Array) -> void:
	if still():
		return
	for i in idx:
		var d: Button = ui._node("die_%d" % int(i)) as Button
		if d == null:
			continue
		var final := d.text
		d.pivot_offset = d.size / 2
		d.rotation = randf_range(-0.9, 0.9)
		d.scale = Vector2(0.55, 0.55)
		var tw := d.create_tween()
		tw.set_parallel(true)
		tw.tween_property(d, "rotation", 0.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(d, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var flick := d.create_tween()
		for k in 4:
			var faces: int = ui.game.current().df[int(i)] if ui.game != null and int(i) < ui.game.current().df.size() else 6
			flick.tween_callback(_set_text.bind(d, Rules.face_label(randi_range(1, faces), faces)))
			flick.tween_interval(0.07)
		flick.tween_callback(_set_text.bind(d, final))

func _set_text(b: Button, txt: String) -> void:
	if is_instance_valid(b):
		b.text = txt

## Ribbon announcing whose turn it is.
func announce_turn() -> void:
	if ui.game == null or ui.game.over:
		return
	var p: PlayerState = ui.game.current()
	sfx("turn")
	var text := Lang.f("{0}'s turn", [p.name])
	if ui.is_online() and ui.online.my_turn() and p.bot == "":
		text = Lang.f("Your turn, {0}!", [p.name])
	var box := Control.new()
	box.size = Vector2(560, 104)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rt := Kit.tex("effects/banner_ribbon.svg")
	if rt != null:
		var r := Kit.layer(rt, 104)
		r.stretch_mode = TextureRect.STRETCH_SCALE
		r.size = box.size
		box.add_child(r)
	else:
		var pc := Panel.new()
		pc.size = box.size
		pc.add_theme_stylebox_override("panel", Kit.box(Kit.C_RED, 12, Kit.C_GOLD, 3))
		box.add_child(pc)
	var l := Label.new()
	l.text = text
	l.size = box.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 34)
	l.add_theme_color_override("font_color", Kit.C_PARCH)
	l.add_theme_color_override("font_outline_color", Kit.C_INK)
	l.add_theme_constant_override("outline_size", 8)
	box.add_child(l)
	add_child(box)
	var mid := Vector2((size.x - box.size.x) / 2, size.y * 0.32)
	var tw := box.create_tween()
	if still():
		box.position = mid
		tw.tween_interval(1.1)
		tw.tween_property(box, "modulate:a", 0.0, 0.25)
		tw.tween_callback(box.queue_free)
		return
	box.position = Vector2(-box.size.x, mid.y)
	tw.tween_property(box, "position", mid, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.8)
	tw.tween_property(box, "position:x", size.x + 20, 0.3).set_ease(Tween.EASE_IN)
	tw.tween_callback(box.queue_free)

## Plays the events of the last action(s) on the freshly rebuilt screen.
func play_fx(list: Array) -> void:
	if list.is_empty() or not is_inside_tree():
		return
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var mid := size / 2
	for e in list:
		var t := str(e.get("t", ""))
		match t:
			"roll":
				sfx("roll")
				roll_dice_anim(e.get("dice", []))
			"hold":
				sfx("hold")
				pop(ui._node("die_%d" % int(e["i"])), 1.18)
			"lock":
				sfx("lock")
				pop(ui._node("dice_row"), 1.05)
				burst("effects/lock.svg", _center(ui._node("dice_row")), 90)
			"gold":
				sfx("coin")
				var at := _center(ui._node("gold_info"))
				float_text(Lang.f("+{0} gold ({1})", [int(e["n"]), Lang.t(str(e.get("why", "")))]), at, Kit.C_GOLD, 26)
				burst("effects/coin_pop.svg", at + Vector2(-140, 0), 56)
			"hit":
				sfx("hit")
				var c: Control = ui._node("cell_%d" % int(e["c"]))
				pop(c, 1.4)
				var at2 := _center(c)
				burst("effects/hit_glow.svg", at2, 150, Color(1, 1, 1, 0.9))
				sparkles(at2, 4, 34)
				float_text(Lang.f("+{0} gold", [int(e.get("gold", 1))]), at2 - Vector2(0, 30), Kit.C_GOLD, 28)
			"miss":
				sfx("miss")
				var c2: Control = ui._node("cell_%d" % int(e["c"]))
				flash(c2, Color(1, 0.3, 0.3))
				burst("effects/miss_crack.svg", _center(c2), 120)
				shake(ui._node("board"))
				float_text("Mistake!", _center(c2) - Vector2(0, 30), Kit.C_RED, 30)
			"safe":
				sfx("ward")
				var c3: Control = ui._node("cell_%d" % int(e["c"]))
				flash(c3, Color(0.6, 0.8, 1.0))
				float_text("Safe!", _center(c3) - Vector2(0, 30), Color("#4A7FB5"), 30)
			"curse", "blight":
				sfx("curse")
				screen_flash(Color(Kit.C_CURSE, 0.45))
				burst("effects/curse_burst.svg", mid, 380, Color.WHITE, 1.0)
				var nm := "Blight" if t == "blight" else str(Rules.CURSES.get(e.get("k", ""), "Curse"))
				float_text(Lang.t(nm) + "!", mid, Kit.C_CURSE, 56)
				for i in e.get("dice", []):
					flash(ui._node("die_%d" % int(i)), Color(0.75, 0.4, 1.0), 1.0)
			"ward":
				sfx("ward")
				burst("icons/ward.svg", mid, 300, Color.WHITE, 0.9)
				float_text(Lang.f("Ward blocked {0}!", [Lang.t(Rules.CURSES.get(e.get("k", ""), "a curse"))]), mid, Color("#4A7FB5"), 40)
			"cast":
				sfx("curse")
				burst("effects/curse_burst.svg", mid, 220, Color.WHITE, 0.7)
				float_text(Lang.f("{0} sent to {1}!", [Lang.t(Rules.CURSES.get(e.get("k", ""), "Curse")), ui.game.players[int(e["to"])].name]), mid, Kit.C_CURSE, 36)
			"buy", "upgrade":
				sfx("buy")
				if t == "upgrade":
					pop(ui._node("die_%d" % int(e["i"])), 1.3)
					sparkles(_center(ui._node("die_%d" % int(e["i"]))), 3, 30)
			"memo":
				sfx("memo")
				pop(ui._node("cell_%d" % int(e["c"])), 1.2)
			"combo":
				sfx("win")
				sparkles(mid, 10, 160)
				float_text(Lang.f("Combo! +{0} hints", [int(e["n"])]) if int(e["n"]) > 1 else Lang.t("Combo! +1 hint"), mid, Kit.C_GOLD, 44)
			"board":
				sfx("win")
				sparkles(mid, 12, 200)
				float_text(Lang.f("Board {0}/{1}!", [int(e.get("n", 2)), int(e.get("of", 3))]), mid, Kit.C_GOLD, 52)
			"win":
				sfx("win")
				sparkles(mid, 26, 260)
				float_text("Dungeon cleared!", mid, Kit.C_GOLD, 56)
			"out":
				sfx("miss")
				screen_flash(Color(Kit.C_RED, 0.35))
