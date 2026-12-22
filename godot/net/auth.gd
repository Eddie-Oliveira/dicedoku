class_name Auth
extends Node
## Who this device is online. Without a Firebase Web API key it is a random device token kept in
## user://device.cfg (rejoining a room is by this token, never by name). With a key (and the Anonymous
## sign-in provider enabled in the Firebase console) it signs in anonymously: the uid is Firebase's, every
## request carries an ID token, and the database rules can check that you only write as yourself.

## Paste the Firebase Web API key here (Project settings > General > Web API key). Empty = auth off.
const API_KEY := ""
const PATH := "user://device.cfg"
const SIGNUP := "https://identitytoolkit.googleapis.com/v1/accounts:signUp?key="
const REFRESH := "https://securetoken.googleapis.com/v1/token?key="

var uid := ""
var id_token := ""
var refresh_token := ""
var expires_ms := 0
var key := API_KEY
var last_error := ""

func _init(api_key: String = API_KEY) -> void:
	key = api_key
	var cf := ConfigFile.new()
	if cf.load(PATH) == OK:
		uid = str(cf.get_value("device", "uid", ""))
		refresh_token = str(cf.get_value("device", "refresh", ""))
	if uid == "":
		uid = "d%d%08d" % [int(Time.get_unix_time_from_system()), randi() % 100000000]
		_save()

func enabled() -> bool:
	return key != ""

func _save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("device", "uid", uid)
	cf.set_value("device", "refresh", refresh_token)
	cf.save(PATH)

## Query string to add to database requests ("" when auth is off). Signs in or refreshes when needed.
func query() -> String:
	if not enabled():
		return ""
	if id_token == "" or Time.get_ticks_msec() > expires_ms:
		await sign_in()
	return "auth=" + id_token if id_token != "" else ""

func sign_in() -> bool:
	if not enabled():
		return true
	var r: Dictionary
	if refresh_token != "":
		r = await _post(REFRESH + key, "grant_type=refresh_token&refresh_token=" + refresh_token.uri_encode(), "application/x-www-form-urlencoded")
		if r.get("ok", false):
			var d: Dictionary = r["data"]
			_take(str(d.get("user_id", uid)), str(d.get("id_token", "")), str(d.get("refresh_token", refresh_token)), int(d.get("expires_in", "3600")))
			return true
	r = await _post(SIGNUP + key, JSON.stringify({"returnSecureToken": true}), "application/json")
	if not r.get("ok", false):
		last_error = "sign-in failed (%d)" % int(r.get("code", 0))
		return false
	var s: Dictionary = r["data"]
	_take(str(s.get("localId", "")), str(s.get("idToken", "")), str(s.get("refreshToken", "")), int(s.get("expiresIn", "3600")))
	return true

func _take(u: String, tok: String, ref: String, secs: int) -> void:
	uid = u
	id_token = tok
	refresh_token = ref
	expires_ms = Time.get_ticks_msec() + maxi(60, secs - 120) * 1000
	_save()

func _post(url: String, body: String, ctype: String) -> Dictionary:
	var h := HTTPRequest.new()
	h.timeout = 12.0
	add_child(h)
	if h.request(url, PackedStringArray(["Content-Type: " + ctype]), HTTPClient.METHOD_POST, body) != OK:
		h.queue_free()
		return {"ok": false, "code": 0}
	var res: Array = await h.request_completed
	h.queue_free()
	var txt: String = (res[3] as PackedByteArray).get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(txt) if txt != "" else null
	return {"ok": res[0] == HTTPRequest.RESULT_SUCCESS and int(res[1]) == 200 and parsed is Dictionary, "code": int(res[1]), "data": parsed}
