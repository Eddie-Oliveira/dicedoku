class_name Firebase
extends Node
## Minimal Firebase Realtime Database REST client (works on web and desktop). req() must be awaited.
## Returns {"ok": bool, "code": int, "data": Variant}. Retries network errors and 5xx up to 3 times.
## create_only = true writes only if nothing is there yet (ETag "if-match: null_etag"; 412 = taken), so two
## devices can never overwrite each other's action. If a browser refuses the header, it falls back once to a
## plain write and remembers that (the database rules then guard instead).

var base := ""
var last_error := ""
var auth: Auth = null
var etag_ok := true

func _init(url: String = "", auth_: Auth = null) -> void:
	base = url.rstrip("/")
	auth = auth_

func req(method: int, path: String, body: Variant = null, query: String = "", create_only: bool = false) -> Dictionary:
	var url := "%s/%s.json" % [base, path]
	var q := query
	if auth != null and auth.enabled():
		var aq: String = await auth.query()
		if aq != "":
			q = aq if q == "" else q + "&" + aq
	if q != "":
		url += "?" + q
	var data := "" if body == null else JSON.stringify(body)
	var headers := PackedStringArray(["Content-Type: application/json"])
	if create_only and etag_ok:
		headers.append("if-match: null_etag")
	for attempt in 3:
		var h := HTTPRequest.new()
		h.timeout = 12.0
		add_child(h)
		var err := h.request(url, headers, method, data)
		if err != OK:
			last_error = "request() error %d (in tree: %s)" % [err, h.is_inside_tree()]
			h.queue_free()
			continue
		var res: Array = await h.request_completed
		h.queue_free()
		var code: int = res[1]
		if res[0] != HTTPRequest.RESULT_SUCCESS or code >= 500:
			last_error = "result %d, http %d" % [res[0], code]
			continue
		var txt: String = (res[3] as PackedByteArray).get_string_from_utf8()
		var parsed: Variant = null
		if txt != "" and txt != "null":
			parsed = JSON.parse_string(txt)
		return {"ok": code >= 200 and code < 300, "code": code, "data": parsed}
	if create_only and etag_ok:
		# Network down, or a browser blocking the extra header (CORS)? A plain read tells them apart:
		# only if it works do we switch to plain writes (the database rules still refuse overwrites).
		var probe: Dictionary = await req(HTTPClient.METHOD_GET, path, null, "shallow=true")
		if probe["ok"]:
			etag_ok = false
			return await req(method, path, body, query, true)
	return {"ok": false, "code": 0, "data": null}
