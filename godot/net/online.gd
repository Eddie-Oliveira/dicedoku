class_name Online
extends Node
## Online room on Firebase. The room keeps the seats and an ordered action log (acts/a000000, a000001, ...).
## Every device builds the same Game from the room settings and applies the same actions, so all screens agree.
## Only the seat whose turn it is may add actions; bots act from the host's device (or, if the host is
## gone, from the first human still here). Each action carries "by" (the sender's uid) and every device
## ignores actions not sent by the seat whose turn it is, so all screens agree even if someone cheats.
## Actions are written create-only, so two devices can never overwrite the same slot (the loser resyncs).
## Polling adapts: fast while a rival plays, slow on your own turn, in the lobby and in the background,
## and stops when the game is over. The host deletes the room shortly after the end, and its old rooms.

signal changed

const GET := HTTPClient.METHOD_GET
const PUT := HTTPClient.METHOD_PUT
const PATCH := HTTPClient.METHOD_PATCH
const MAX_SEATS := 4
const IDLE_MS := 90000
const VERSION := 2
## Seconds between polls in each situation.
const POLL_RIVAL := 1.2
const POLL_RIVAL_QUIET := 3.0
const POLL_OWN := 6.0
const POLL_LOBBY := 2.5
const POLL_BACKGROUND := 15.0
const SEEN_EVERY := 15.0
const HOST_GONE_MS := 45000
const DELETE_AFTER := 20.0
const ROOMS_PATH := "user://my_rooms.cfg"

var db               # Firebase or a test double with the same req()
var uid := ""
var code := ""
var host := false
var room: Dictionary = {}
var game: Game
var my_seat := -1
var applied := 0
var last_change := 0
var poll_every := POLL_LOBBY
var background := false
var seen: Dictionary = {}
var seat_uids: Array = []
var resyncs := 0
var ignored := 0
var _seen_t := 0.0
var _end_t := -1.0
var _t := 0.0
var _polling := false
var _send_q: Array = []
var _sending := false
var error := ""
## Animation events from actions received from other devices (the UI plays and clears them).
var pending_fx: Array = []

func take_fx() -> Array:
	var out := pending_fx
	pending_fx = []
	return out

func _init(backend = null, user_id: String = "") -> void:
	db = backend
	uid = user_id

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		background = true
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED:
		background = false
		_t = 0.0

## How long to wait before the next poll right now (0 = stop polling).
func interval() -> float:
	if code == "":
		return 0.0
	if game != null and game.over:
		return 0.0
	if background:
		return POLL_BACKGROUND
	if game == null:
		return POLL_LOBBY
	if my_turn() and _send_q.is_empty():
		return POLL_OWN
	if Time.get_ticks_msec() - last_change > 30000:
		return POLL_RIVAL_QUIET
	return POLL_RIVAL

func _process(delta: float) -> void:
	tick(delta)

## Timers (separate from _process so tests can drive time).
func tick(delta: float) -> void:
	if code == "":
		return
	if game != null and game.over:
		if _end_t >= 0.0 and bot_runner():
			_end_t -= delta
			if _end_t < 0.0:
				delete_room()
		return
	if game != null:
		_seen_t -= delta
		if _seen_t <= 0.0:
			_seen_t = SEEN_EVERY
			heartbeat()
	if _polling:
		return
	_t -= delta
	if _t <= 0.0:
		poll_every = interval()
		_t = poll_every
		if poll_every > 0.0:
			poll()

static func new_code() -> String:
	var letters := "ABCDEFGHJKLMNPQRSTUVWXYZ"
	var s := ""
	for i in 5:
		s += letters[randi() % letters.length()]
	return s

static func act_key(i: int) -> String:
	return "a%06d" % i

static func seat_key() -> String:
	return "j%013d%03d" % [int(Time.get_unix_time_from_system() * 1000.0), randi() % 1000]

## A seat key that sorts after every seat already in the room (join order = seat order).
func next_seat_key() -> String:
	var k := seat_key()
	var seats: Dictionary = room.get("seats", {})
	var keys := seats.keys()
	keys.sort()
	if not keys.is_empty() and k <= str(keys[-1]):
		var last := str(keys[-1])
		k = "j%016d" % (int(last.substr(1)) + 1)
	return k

func seats_sorted() -> Array:
	var seats: Dictionary = room.get("seats", {})
	var keys := seats.keys()
	keys.sort()
	var out := []
	for k in keys:
		out.append(seats[k])
	return out

func seat_keys_sorted() -> Array:
	var keys: Array = room.get("seats", {}).keys()
	keys.sort()
	return keys

## Host only, before the start: remove a bot seat.
func remove_seat(key: String) -> String:
	if not host or started():
		return ""
	var seat: Dictionary = room.get("seats", {}).get(key, {})
	if seat.get("bot", "") == "":
		return Lang.t("Only bots can be removed")
	var w: Dictionary = await db.req(HTTPClient.METHOD_DELETE, "rooms/%s/seats/%s" % [code, key])
	if not w["ok"]:
		return Lang.t("Could not remove the bot")
	room["seats"].erase(key)
	changed.emit()
	return ""

## Host only, before the start: change a bot seat's level.
func set_bot_level(key: String, level: String) -> String:
	if not host or started():
		return ""
	var seat: Dictionary = room.get("seats", {}).get(key, {})
	if seat.get("bot", "") == "":
		return ""
	var w: Dictionary = await db.req(PATCH, "rooms/%s/seats/%s" % [code, key], {"bot": level})
	if not w["ok"]:
		return Lang.t("Could not change the bot")
	room["seats"][key]["bot"] = level
	changed.emit()
	return ""

func started() -> bool:
	return bool(room.get("started", false))

## Creates a room and seats the host. Returns "" or an error message.
func create(size: int, pname: String, pet: String, cls: String = "", givens: int = -1, qmode: String = "", boards: int = 1) -> String:
	for attempt in 4:
		var c := new_code()
		var r: Dictionary = await db.req(GET, "rooms/" + c + "/cfg")
		if not r["ok"]:
			return Lang.t("Can't reach the server")
		if r["data"] == null:
			code = c
			break
	if code == "":
		return Lang.t("Could not find a free room code")
	var cfg := {"size": size, "givens": givens, "mode": qmode, "boards": boards, "seed": randi() % 2147483647, "dice_seed": randi() % 2147483647, "host": uid,
		"created": int(Time.get_unix_time_from_system()), "v": VERSION}
	room = {"cfg": cfg, "started": false, "seats": {seat_key(): {"name": pname, "pet": pet, "cls": cls, "uid": uid, "bot": ""}}}
	var w: Dictionary = await db.req(PUT, "rooms/" + code, room)
	if not w["ok"]:
		code = ""
		return Lang.t("Could not create the room")
	host = true
	_remember_room(code)
	cleanup_old_rooms()
	changed.emit()
	return ""

## Rooms this device created, so it can delete the ones left behind (closed tab, lost connection).
func _remember_room(c: String) -> void:
	var cf := ConfigFile.new()
	cf.load(ROOMS_PATH)
	cf.set_value("rooms", c, int(Time.get_unix_time_from_system()))
	cf.save(ROOMS_PATH)

## Deletes rooms this device created more than 6 hours ago (games never last that long).
func cleanup_old_rooms(max_age: int = 6 * 3600) -> int:
	var cf := ConfigFile.new()
	if cf.load(ROOMS_PATH) != OK or not cf.has_section("rooms"):
		return 0
	var now := int(Time.get_unix_time_from_system())
	var n := 0
	for c in cf.get_section_keys("rooms"):
		if c != code and now - int(cf.get_value("rooms", c, now)) > max_age:
			await db.req(HTTPClient.METHOD_DELETE, "rooms/" + c)
			cf.erase_section_key("rooms", c)
			n += 1
	cf.save(ROOMS_PATH)
	return n

func _forget_room(c: String) -> void:
	var cf := ConfigFile.new()
	if cf.load(ROOMS_PATH) == OK and cf.has_section_key("rooms", c):
		cf.erase_section_key("rooms", c)
		cf.save(ROOMS_PATH)

## Removes the finished room from the server (host, or whoever runs the bots).
func delete_room() -> void:
	if code == "":
		return
	var c := code
	await db.req(HTTPClient.METHOD_DELETE, "rooms/" + c)
	_forget_room(c)

## Joins (or rejoins) a room. Returns "" or an error message.
func join(c: String, pname: String, pet: String, cls: String = "") -> String:
	c = c.strip_edges().to_upper()
	var r: Dictionary = await db.req(GET, "rooms/" + c)
	if not r["ok"]:
		return Lang.t("Can't reach the server")
	if r["data"] == null or not (r["data"] is Dictionary) or not r["data"].has("cfg"):
		return Lang.f("Room {0} not found", [c])
	room = r["data"]
	code = c
	host = room["cfg"]["host"] == uid
	for s in seats_sorted():
		if s.get("uid", "") == uid:
			_maybe_start()
			changed.emit()
			return ""
	if started():
		# rejoining works only from the device that joined (its saved device id), never by name
		code = ""
		return Lang.t("That game has already started")
	var seats := seats_sorted()
	if seats.size() >= MAX_SEATS:
		code = ""
		return Lang.t("Room is full")
	var k := next_seat_key()
	var seat := {"name": pname, "pet": pet, "cls": cls, "uid": uid, "bot": ""}
	var w: Dictionary = await db.req(PUT, "rooms/%s/seats/%s" % [code, k], seat)
	if not w["ok"]:
		code = ""
		return Lang.t("Could not join the room")
	room["seats"][k] = seat
	changed.emit()
	return ""

func add_bot(level: String) -> String:
	if not host or started():
		return ""
	var r: Dictionary = await db.req(GET, "rooms/" + code)
	if r["ok"] and r["data"] is Dictionary:
		room = r["data"]
	var seats := seats_sorted()
	if seats.size() >= MAX_SEATS:
		return Lang.t("Room is full")
	var taken := []
	var names := []
	for s in seats:
		taken.append([s.get("pet", ""), s.get("cls", "")])
		names.append(s.get("name", ""))
	var hero := Rules.random_hero(taken)
	var bname := "Bot"
	for nm in DRng.shuf(Rules.BOT_NAMES, DRng.new(randi())):
		if not names.has(nm):
			bname = nm
			break
	var seat := {"name": bname, "pet": hero[0], "cls": hero[1], "uid": "bot", "bot": level}
	var k := next_seat_key()
	var w: Dictionary = await db.req(PUT, "rooms/%s/seats/%s" % [code, k], seat)
	if not w["ok"]:
		return Lang.t("Could not add a bot")
	room["seats"][k] = seat
	changed.emit()
	return ""

func start() -> String:
	if not host:
		return Lang.t("Only the host can start")
	var r: Dictionary = await db.req(GET, "rooms/" + code)
	if r["ok"] and r["data"] is Dictionary:
		room = r["data"]
	if seats_sorted().size() < 2:
		return Lang.t("Need at least 2 players")
	var w: Dictionary = await db.req(PATCH, "rooms/" + code, {"started": true})
	if not w["ok"]:
		return Lang.t("Could not start")
	room["started"] = true
	_maybe_start()
	changed.emit()
	return ""

func _maybe_start() -> void:
	if game != null or not started():
		return
	var cfg: Dictionary = room["cfg"]
	var seats := []
	my_seat = -1
	var ss := seats_sorted()
	seat_uids = []
	for i in ss.size():
		seats.append({"name": ss[i]["name"], "pet": ss[i]["pet"], "cls": ss[i].get("cls", ""), "bot": ss[i].get("bot", "")})
		seat_uids.append(str(ss[i].get("uid", "")) if ss[i].get("bot", "") == "" else "")
		if ss[i].get("uid", "") == uid:
			my_seat = i
	game = Game.new(int(cfg["size"]), int(cfg["seed"]), seats, int(cfg["dice_seed"]), int(cfg.get("givens", -1)), str(cfg.get("mode", "")), int(cfg.get("boards", 1)))
	applied = 0
	_end_t = -1.0
	last_change = Time.get_ticks_msec()

func members() -> Array:
	var out := []
	for u in seat_uids:
		if u != "":
			out.append(u)
	return out

## Who runs the bots: the host while it is here, otherwise the first human seat still sending heartbeats.
func bot_runner() -> bool:
	if host and not _host_gone():
		return true
	if not _host_gone():
		return false
	var now := _latest_seen()
	for u in seat_uids:
		if u != "" and u != room.get("cfg", {}).get("host", "") and now - int(seen.get(u, 0)) < HOST_GONE_MS:
			return u == uid
	return false

func _latest_seen() -> int:
	var m := 0
	for u in seen:
		m = maxi(m, int(seen[u]))
	return m

func _host_gone() -> bool:
	var h: String = room.get("cfg", {}).get("host", "")
	if seen.is_empty() or not seen.has(h):
		return false
	return _latest_seen() - int(seen[h]) > HOST_GONE_MS

## True when this device may act now: my seat's turn, or a bot's turn on the bot runner.
func my_turn() -> bool:
	if game == null or game.over:
		return false
	var p := game.current()
	return (p.bot == "" and game.cur == my_seat) or (p.bot != "" and bot_runner())

## Every device runs the same check, so an action from the wrong device is skipped everywhere.
func valid_sender(a: Dictionary) -> bool:
	if int(room.get("cfg", {}).get("v", 1)) < VERSION:
		return true
	var by := str(a.get("by", ""))
	if by == "":
		return false
	if str(a.get("a", "")) == "botify" or game.current().bot != "":
		return members().has(by)
	return game.cur < seat_uids.size() and seat_uids[game.cur] == by

## Applies one action from the room log (or skips it if the sender may not act now).
func _apply_logged(a: Dictionary) -> Dictionary:
	applied += 1
	if not valid_sender(a):
		ignored += 1
		return {}
	return game.apply(a)

## Apply locally, then send. Refused actions are not sent.
func act(a: Dictionary) -> Dictionary:
	if not my_turn():
		return {"ok": false, "msg": "Wait for your turn"}
	var res := game.apply(a)
	if res["ok"]:
		var sent := a.duplicate()
		sent["by"] = uid
		_send_q.append([applied, sent])
		applied += 1
		last_change = Time.get_ticks_msec()
		_check_end()
		_flush()
	return res

func _check_end() -> void:
	if game != null and game.over and _end_t < 0.0:
		_end_t = DELETE_AFTER

func _flush() -> void:
	if _sending:
		return
	_sending = true
	while not _send_q.is_empty():
		var item: Array = _send_q[0]
		var w: Dictionary = await db.req(PUT, "rooms/%s/acts/%s" % [code, act_key(item[0])], item[1], "", true)
		if not w["ok"]:
			if int(w.get("code", 0)) in [401, 403, 409, 412]:
				# someone else wrote this slot first (or the rules refused): rebuild from the room log
				_send_q.clear()
				_sending = false
				await resync()
				return
			error = Lang.t("Connection problem: retrying")
			if is_inside_tree():
				await get_tree().create_timer(1.5).timeout
			continue
		error = ""
		_send_q.pop_front()
	_sending = false

## Rebuilds the game from the room settings and replays the whole log (after a conflict).
func resync() -> void:
	if code == "":
		return
	resyncs += 1
	var r: Dictionary = await db.req(GET, "rooms/" + code)
	if not r["ok"] or not (r["data"] is Dictionary):
		return
	room = r["data"]
	game = null
	_maybe_start()
	if game == null:
		return
	var acts: Dictionary = room.get("acts", {})
	var keys := acts.keys()
	keys.sort()
	for k in keys:
		if k == act_key(applied):
			_apply_logged(acts[k])
	last_change = Time.get_ticks_msec()
	_check_end()
	changed.emit()

## Presence: write my "last seen" time and read everyone's (decides who runs the bots if the host leaves).
func heartbeat() -> void:
	if code == "" or game == null:
		return
	await db.req(PUT, "rooms/%s/seen/%s" % [code, uid], {".sv": "timestamp"})
	var r: Dictionary = await db.req(GET, "rooms/%s/seen" % code)
	if r["ok"] and r["data"] is Dictionary:
		seen = r["data"]

## Lobby: refresh the room. Game: fetch actions after the ones already applied and apply them in order.
func poll() -> void:
	if code == "" or _polling:
		return
	_polling = true
	if game == null:
		var r: Dictionary = await db.req(GET, "rooms/" + code)
		if r["ok"] and r["data"] is Dictionary:
			room = r["data"]
			_maybe_start()
			changed.emit()
	elif _send_q.is_empty():
		var q := "orderBy=%%22%%24key%%22&startAt=%%22%s%%22" % act_key(applied)
		var r: Dictionary = await db.req(GET, "rooms/%s/acts" % code, null, q)
		if r["ok"] and r["data"] is Dictionary:
			var keys: Array = r["data"].keys()
			keys.sort()
			var any := false
			for k in keys:
				if k != act_key(applied):
					continue
				var res: Dictionary = _apply_logged(r["data"][k])
				pending_fx.append_array(res.get("fx", []))
				any = true
			if any:
				last_change = Time.get_ticks_msec()
				_check_end()
				changed.emit()
	_polling = false

## Someone else's human seat has been idle a long time: the host may hand it to a bot.
func can_replace_idle() -> bool:
	return bot_runner() and game != null and not game.over and game.current().bot == "" and game.cur != my_seat \
		and Time.get_ticks_msec() - last_change > IDLE_MS

func replace_idle() -> Dictionary:
	if not can_replace_idle():
		return {"ok": false}
	var seat := game.cur
	var res := game.apply({"a": "botify", "s": seat})
	if res["ok"]:
		_send_q.append([applied, {"a": "botify", "s": seat, "by": uid}])
		applied += 1
		_flush()
	return res

func leave() -> void:
	if game != null and game.over and bot_runner():
		delete_room()
	code = ""
	game = null
	room = {}
	host = false
	my_seat = -1
	_send_q.clear()
