class_name Bot
extends RefCounted
## Computer players. Each call returns the next action dictionary for Game.apply().
## easy: simple sudoku logic, sometimes risks a guess; normal: only proven placements, guesses after 3 stuck turns;
## hard: knows the solution. Bots never touch Game.rng (online replay needs identical dice on every device).

static var rng := RandomNumberGenerator.new()

static func units(g: Game) -> Array:
	var n := g.size
	var out := []
	for k in n:
		var r := []
		var c := []
		for j in n:
			r.append(k * n + j)
			c.append(j * n + k)
		out.append(r)
		out.append(c)
	for by in n / g.br:
		for bx in n / g.bc:
			var b := []
			for a in g.br:
				for d in g.bc:
					b.append((by * g.br + a) * n + bx * g.bc + d)
			out.append(b)
	return out

static func cands(g: Game, p: PlayerState, cell: int) -> Array:
	var out := []
	if p.grid[cell] != 0:
		return out
	for v in range(1, g.size + 1):
		if g.legal(p, cell, v):
			out.append(v)
	return out

## Cells where v is proven: the cell's only candidate (naked single) or v's only spot in a row, column or box (hidden single).
static func forced_cells(g: Game, p: PlayerState, v: int) -> Array:
	var n := g.size
	var out := []
	if v < 1 or v > n or g.count_value(p, v) == n:
		return out
	for c in n * n:
		if p.grid[c] == 0:
			var cs := cands(g, p, c)
			if cs.size() == 1 and cs[0] == v:
				out.append(c)
	for u in units(g):
		var has := false
		var spots := []
		for c in u:
			if p.grid[c] == v:
				has = true
				break
			if p.grid[c] == 0 and g.legal(p, c, v):
				spots.append(c)
		if not has and spots.size() == 1 and not out.has(spots[0]):
			out.append(spots[0])
	return out

static func die_values(g: Game, p: PlayerState, i: int) -> Array:
	return g.die_values(p, i)

## Best cell for die i at this level, or -1.
static func target(g: Game, p: PlayerState, i: int, level: String) -> int:
	if g.is_wild(p, i):
		var best := -1
		var most := -1
		for c in p.grid.size():
			if p.grid[c] == 0:
				var k := cands(g, p, c).size()
				if k > most:
					most = k
					best = c
		return best
	if level == "hard":
		for c in p.grid.size():
			if p.grid[c] == 0 and g.fits(p, i, c):
				return c
		return -1
	for v in die_values(g, p, i):
		var f := forced_cells(g, p, v)
		if not f.is_empty():
			return f[0]
	return -1

## Cells whose only candidate is v (the simplest sudoku deduction; what the easy bot sees).
static func naked_cells(g: Game, p: PlayerState, v: int) -> Array:
	var out := []
	if v < 1 or v > g.size:
		return out
	for c in g.size * g.size:
		if p.grid[c] == 0:
			var cs := cands(g, p, c)
			if cs.size() == 1 and cs[0] == v:
				out.append(c)
	return out

## A rule-legal cell with the fewest candidates for die i (may be wrong), or -1.
static func guess(g: Game, p: PlayerState, i: int) -> int:
	var best := -1
	var fewest := 99
	for v in die_values(g, p, i):
		for c in p.grid.size():
			if g.legal(p, c, v):
				var k := cands(g, p, c).size()
				if k < fewest:
					fewest = k
					best = c
	return best

static func useful(g: Game, p: PlayerState, i: int, level: String) -> bool:
	if p.dv[i] == 0 or g.is_dead(p, i) or g.is_useless(p, i):
		return false
	if g.is_wild(p, i):
		return true
	if level == "easy":
		# easy keeps any die that fits somewhere by the sudoku rules, even when it cannot prove where
		for v in die_values(g, p, i):
			for c in p.grid.size():
				if g.legal(p, c, v):
					return true
		return false
	return target(g, p, i, level) >= 0

## How each level plays the dice and the shop (sudoku logic: easy/normal use proven moves, hard knows the solution).
## Tuned 2026-12-22 (solo 9x9 Adventurer, 24 games): hard ~9.8 turns, normal ~11.0, easy ~14.9 with a few mistakes.
static var STYLE := {
	"easy": {"hold": 4, "rolls": 3, "max_dice": 7, "curse": false, "guess": 0.25},
	"normal": {"hold": 4, "rolls": 3, "max_dice": 5, "curse": true, "guess": 0.0},
	"hard": {"hold": 5, "rolls": 3, "max_dice": 9, "curse": true, "guess": 0.0},
}

static func style(level: String) -> Dictionary:
	return STYLE.get(level, STYLE["normal"])

static func next_action(g: Game) -> Dictionary:
	var p := g.current()
	var level := p.bot if p.bot != "" else "normal"
	var st := style(level)
	if p.dv.is_empty():
		return {"a": "roll"}
	if not p.lk:
		var cap := mini(p.shk if p.shk > 0 else Rules.MAXH, int(st["hold"]))
		var rolled := Rules.ROLLS - p.rolls
		if p.rolls > 0 and rolled < int(st["rolls"]):
			for i in _hold_order(g, p, level):
				if not p.dh[i] and p.held_count() < cap and useful(g, p, i, level):
					return {"a": "hold", "i": i}
			for i in p.df.size():
				if not p.dh[i] and not useful(g, p, i, level):
					return {"a": "roll"}
		return {"a": "lock"}
	for i in p.df.size():
		if not g.can_pick(i)["ok"]:
			continue
		var c := target(g, p, i, level)
		if c >= 0:
			return {"a": "place", "i": i, "c": c}
	if p.hints > 0:
		for i in p.df.size():
			if g.can_pick(i)["ok"]:
				for c in p.grid.size():
					if p.grid[c] == 0 and g.fits(p, i, c):
						return {"a": "hint", "i": i}
	var risky := (rng.randf() < float(st["guess"])) or (level == "normal" and p.stall >= 3 and not p.used_any())
	if risky and p.mis < Rules.MAXMIS - 1:
		for i in p.df.size():
			if g.can_pick(i)["ok"]:
				var c := guess(g, p, i)
				if c >= 0:
					return {"a": "place", "i": i, "c": c}
	return shop_action(g, p, level)

## Hard holds the dice for the scarcest still-needed numbers first; the others go left to right.
static func _hold_order(g: Game, p: PlayerState, level: String) -> Array:
	var idx := DRng.seq(p.df.size())
	if level != "hard":
		return idx
	var need := {}
	for c in p.grid.size():
		if p.grid[c] == 0:
			need[p.sol[c]] = need.get(p.sol[c], 0) + 1
	var scored := []
	for i in idx:
		var v: int = p.dv[i] if i < p.dv.size() else 0
		scored.append([need.get(v, 99) if v > 0 else 99, i])
	scored.sort()
	return scored.map(func(x): return x[1])

## The highest number any of this seat's dice can still place (a d10 covers 9 and the wild zero).
static func _max_face(p: PlayerState, n: int) -> int:
	var m := 0
	for f in p.df:
		m = maxi(m, mini(f, n))
	return m

static func _needed_max(p: PlayerState) -> int:
	var m := 0
	for c in p.grid.size():
		if p.grid[c] == 0:
			m = maxi(m, p.sol[c])
	return m

static func shop_action(g: Game, p: PlayerState, level: String) -> Dictionary:
	var n := g.size
	var st := style(level)
	var offers := g.offers()
	if level == "hard":
		# curse the leading rival, prefer Hex / Shackle
		var lead := _leader(g)
		for id in ["hex", "shackle", "blight"]:
			for o in offers:
				if o["id"] == id and p.gold >= o["c"] + 2 and not p.bt.has(id) and lead >= 0:
					return {"a": "buy", "id": id, "t": lead}
	for o in offers:
		var id: String = o["id"]
		if p.gold < o["c"] or (id != "whet" and p.bt.has(id)):
			continue
		if id == "whet":
			if n == 9:
				if level == "easy" and _max_face(p, n) >= _needed_max(p):
					continue
				var lo := -1
				for k in p.df.size():
					if p.df[k] < 10 and (lo < 0 or p.df[k] < p.df[lo]):
						lo = k
				if lo >= 0:
					return {"a": "upg", "i": lo}
		elif o.has("x"):
			if st["curse"] and level != "hard" and not g.rivals().is_empty() and p.gold >= o["c"] + 2:
				return {"a": "buy", "id": id, "t": -1}
		elif o.has("f"):
			var f: int = o["f"]
			if p.df.size() < int(st["max_dice"]) and (f <= n or (f == 10 and n == 9)):
				return {"a": "buy", "id": id, "t": -1}
	return {"a": "end"}

## The active rival with the most filled cells (most boards in Blitz).
static func _leader(g: Game) -> int:
	var best := -1
	var bv := -1
	for j in g.rivals():
		var q: PlayerState = g.players[j]
		var v := q.board_ix * 1000 + Puzzle.filled(q.grid)
		if v > bv:
			bv = v
			best = j
	return best
