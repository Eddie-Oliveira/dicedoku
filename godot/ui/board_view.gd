class_name BoardView
extends RefCounted
## The sudoku board. Built once per seat and board; after that, each action only restyles the tiles
## (text, colour, allowed marker) instead of creating ~110 new nodes. Allowed tiles get a glow AND a dot,
## so they never depend on colour alone.

const THIN := 3
const THICK := 7
var ui: Control
var root: CenterContainer
var cells: Array = []
var dots: Array = []
var key := []
var _styles := {}
## Counts full builds (tests check that redraws reuse the board).
var builds := 0

func _init(owner_ui: Control) -> void:
	ui = owner_ui

## Returns the board node for this seat, reusing the existing one when the seat, board and size match.
func view(game: Game, p: PlayerState, svs: Array) -> CenterContainer:
	var n := game.size
	var px := int(min(74.0, (660.0 - THICK * (n / game.bc + 1) - THIN * n) / n))
	var k := [game.players.find(p), p.board_ix, n, px, game.game_seed]
	if root == null or not is_instance_valid(root) or k != key:
		_build(game, p, px)
		key = k
	for i in cells.size():
		_style(game, p, i, px, svs)
	return root

## Detaches the board from the page so a screen redraw does not free it.
func detach() -> void:
	if root != null and is_instance_valid(root) and root.get_parent() != null:
		root.get_parent().remove_child(root)

func drop() -> void:
	if root != null and is_instance_valid(root):
		detach()
		root.queue_free()
	root = null
	key = []

func _build(game: Game, p: PlayerState, px: int) -> void:
	drop()
	builds += 1
	var n := game.size
	cells = []
	dots = []
	cells.resize(n * n)
	dots.resize(n * n)
	var frame := PanelContainer.new()
	var fsb := StyleBoxFlat.new()
	fsb.bg_color = Kit.C_INK
	fsb.set_corner_radius_all(6)
	fsb.set_content_margin_all(THICK)
	frame.add_theme_stylebox_override("panel", fsb)
	var boxes := GridContainer.new()
	boxes.columns = n / game.bc
	boxes.add_theme_constant_override("h_separation", THICK)
	boxes.add_theme_constant_override("v_separation", THICK)
	for by in n / game.br:
		for bx in n / game.bc:
			var box := GridContainer.new()
			box.columns = game.bc
			box.add_theme_constant_override("h_separation", THIN)
			box.add_theme_constant_override("v_separation", THIN)
			for a in game.br:
				for c in game.bc:
					var i: int = (by * game.br + a) * n + bx * game.bc + c
					box.add_child(_make_cell(i, px))
			boxes.add_child(box)
	frame.add_child(boxes)
	root = CenterContainer.new()
	root.name = "board"
	root.add_child(frame)

func _make_cell(i: int, px: int) -> Button:
	var b := Button.new()
	b.name = "cell_%d" % i
	b.custom_minimum_size = Vector2(px, px)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(ui._on_cell.bind(i))
	var d := TextureRect.new()
	d.name = "dot"
	d.texture = Kit.tex("board/legal_dot.svg")
	d.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	d.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var ds := maxf(10.0, px * 0.28)
	d.size = Vector2(ds, ds)
	d.position = Vector2(px - ds - 3, px - ds - 3)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.visible = false
	b.add_child(d)
	cells[i] = b
	dots[i] = d
	return b

func _tile(path: String, lit: bool, given: bool) -> StyleBox:
	var k := "%s|%s|%s" % [path, lit, given]
	if not _styles.has(k):
		var sb: StyleBox = null
		var t := Kit.tbox(path, 0, 0)
		if t != null:
			t.content_margin_top = 0
			t.content_margin_bottom = 0
			t.modulate_color = Kit.C_TORCH.lightened(0.35) if lit else Color.WHITE
			sb = t
		else:
			var f := StyleBoxFlat.new()
			f.bg_color = Kit.C_TORCH.lightened(0.25) if lit else (Kit.C_STONE.darkened(0.15) if given else Kit.C_STONE.lightened(0.55))
			sb = f
		_styles[k] = sb
	return _styles[k]

func _style(game: Game, p: PlayerState, i: int, px: int, svs: Array) -> void:
	var b: Button = cells[i]
	var v: int = p.grid[i]
	var given: bool = p.puz[i] != 0
	var memo_txt := ""
	if v == 0 and p.memo.has(i):
		var cs := []
		for w in game.candidates(p, i):
			cs.append(str(w))
		memo_txt = " ".join(PackedStringArray(cs))
	b.text = memo_txt if memo_txt != "" else (str(v) if v != 0 else "")
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if memo_txt != "" else TextServer.AUTOWRAP_OFF
	var lit := false
	if v == 0:
		for w in svs:
			if game.legal(p, i, w):
				lit = true
				break
	var sb := _tile(ui.tile_path(p, i, given), lit, given)
	for st in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, sb)
	dots[i].visible = lit and dots[i].texture != null
	var fc := Kit.C_INK if memo_txt != "" else (Kit.C_PARCH if given else Kit.C_TORCH)
	for st in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(st, fc)
	b.add_theme_color_override("font_outline_color", Kit.C_INK)
	b.add_theme_constant_override("outline_size", 5 if not given and memo_txt == "" else 0)
	b.add_theme_font_size_override("font_size", int(px * 0.55) if memo_txt == "" else maxi(11, int(px * 0.2)))
	b.modulate = Color.WHITE
	b.scale = Vector2.ONE
