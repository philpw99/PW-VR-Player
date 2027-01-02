extends Node

## Plex player authorization is separate from browser sign-in. No account or
## server access token is sent to JavaScript or persisted in the player settings.
signal changed
signal hook_changed(script: String)
signal handoff_result(id: String, accepted: bool)
signal stream_resolved(item: Dictionary)

const Hook := preload("res://scripts/plex_web_hook.gd")
const PINS := "https://plex.tv/api/v2/pins"
const RESOURCES := "https://plex.tv/api/v2/resources?includeHttps=1&includeRelay=1"
const HOSTED := "https://app.plex.tv"
const DEVICE_PATH := "user://plex_device.cfg"
const HANDOFF_MS := 20000

var linked := false
var enabled := false
var pin_code := ""
var status_key := "plex_unlinked"
var _device := ""
var _generation := 0
var _servers := {}
var _pending := ""
var _deadline := 0
var _session := {}
var _next_report := 0

func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(DEVICE_PATH) == OK:
		_device = str(cfg.get_value("client", "id", ""))
	if not _matches(_device, "^pwvr-[0-9a-f]{32}$"):
		_device = "pwvr-" + Crypto.new().generate_random_bytes(16).hex_encode()
		cfg.set_value("client", "id", _device)
		cfg.save(DEVICE_PATH)

static func _matches(value: String, pattern: String) -> bool:
	var re := RegEx.new()
	return re.compile(pattern) == OK and re.search(value) != null

func _status(key: String) -> void:
	status_key = key
	changed.emit()

func _request(url: String, token: String = "", post: bool = false, timeout: float = 8.0) -> Dictionary:
	var headers := PackedStringArray([
		"Accept: application/json", "X-Plex-Product: PW VR Player",
		"X-Plex-Client-Identifier: " + _device, "X-Plex-Platform: " + OS.get_name(),
		"X-Plex-Version: " + str(ProjectSettings.get_setting("application/config/version", "1.0"))
	])
	if not token.is_empty():
		if "\r" in token or "\n" in token:
			return {}
		headers.append("X-Plex-Token: " + token)
	if post:
		headers.append("Content-Type: application/x-www-form-urlencoded")
	var req := HTTPRequest.new()
	req.timeout = timeout
	req.max_redirects = 0 # Never forward a Plex credential to a redirect target.
	req.body_size_limit = 4 * 1024 * 1024
	add_child(req)
	var err := req.request(url, headers, HTTPClient.METHOD_POST if post else HTTPClient.METHOD_GET, "strong=false" if post else "")
	if err != OK:
		req.queue_free()
		return {}
	var response: Array = await req.request_completed
	req.queue_free()
	if response[0] != HTTPRequest.RESULT_SUCCESS or response[1] < 200 or response[1] >= 300:
		return {}
	var json := JSON.new()
	if json.parse(response[3].get_string_from_utf8()) != OK:
		return {}
	return {"data": json.data}

func link() -> void:
	if linked or status_key in ["plex_requesting", "plex_pairing"]:
		return
	_generation += 1
	var gen := _generation
	_status("plex_requesting")
	var reply := await _request(PINS, "", true)
	if gen != _generation:
		return
	var pin: Variant = reply.get("data")
	if not pin is Dictionary or not _matches(str(pin.get("code", "")), "^[A-Za-z0-9]{4,8}$") or int(pin.get("id", 0)) <= 0:
		_status("plex_link_error")
		return
	pin_code = str(pin.code)
	_status("plex_pairing")
	var poll_url := PINS + "/" + str(int(pin.id)) + "?code=" + pin_code.uri_encode()
	var expires := Time.get_ticks_msec() + clampi(int(pin.get("expiresIn", 300)), 1, 900) * 1000
	while Time.get_ticks_msec() < expires:
		await get_tree().create_timer(2.0).timeout
		if gen != _generation:
			return
		reply = await _request(poll_url)
		if gen != _generation:
			return
		var claim: Variant = reply.get("data")
		if not claim is Dictionary or not claim.get("authToken") is String or claim.authToken.is_empty():
			continue
		pin_code = ""
		_status("plex_requesting")
		var resources := await _request(RESOURCES, claim.authToken)
		if gen != _generation:
			return
		if not resources.get("data") is Array:
			_status("plex_link_error")
			return
		_servers = _parse_resources(resources.data)
		if _servers.is_empty():
			_status("plex_no_servers")
			return
		linked = true
		set_enabled(true)
		return
	pin_code = ""
	_status("plex_expired")

func disconnect_account() -> void:
	_generation += 1
	pin_code = ""
	linked = false
	set_enabled(false)
	_servers.clear()

func set_enabled(on: bool) -> void:
	enabled = linked and on
	if not enabled:
		cancel_handoff()
	hook_changed.emit(Hook.SCRIPT if enabled else "")
	_status(("plex_linked" if enabled else "plex_disabled") if linked else "plex_unlinked")

static func _local_ip(ip: String) -> bool:
	if not ip.is_valid_ip_address():
		return false
	return ip.begins_with("10.") or ip.begins_with("192.168.") or ip == "127.0.0.1" or (
		ip.begins_with("172.") and int(ip.get_slice(".", 1)) in range(16, 32))

# Build a native allow-list from Plex, never from a URL supplied by the page.
# Keep the account token at plex.tv; each PMS gets only its own resource token.
static func _parse_resources(rows: Array) -> Dictionary:
	var servers := {}
	for row in rows:
		if not row is Dictionary or not "server" in str(row.get("provides", "")).split(","):
			continue
		var machine := str(row.get("clientIdentifier", ""))
		if not _matches(machine, "^[a-zA-Z0-9_-]{1,128}$") or not row.get("accessToken") is String or row.accessToken.is_empty():
			continue
		if not row.get("connections") is Array:
			continue
		var local: Array[String] = []
		var remote: Array[String] = []
		var lan: Array[String] = []
		for conn in row.connections:
			if not conn is Dictionary:
				continue
			var uri := str(conn.get("uri", "")).trim_suffix("/").to_lower()
			if _matches(uri, "^https://[a-z0-9.-]+(:[0-9]{1,5})?$"):
				var group := local if conn.get("local", false) else remote
				if uri not in group:
					group.append(uri)
			var address := str(conn.get("address", ""))
			var port := int(conn.get("port", 32400))
			if conn.get("local", false) and _local_ip(address) and port > 0 and port <= 65535:
				var alias := "http://%s:%d" % [address, port]
				if alias not in lan:
					lan.append(alias)
		if not (local + remote + lan).is_empty():
			servers[machine] = {"secure": local + remote, "lan": lan, "token": row.accessToken,
				"require_tls": bool(row.get("httpsRequired", false))}
	return servers

static func _candidates(source: String, server: Dictionary) -> Array:
	var url := source.split("#", true, 1)[0].split("?", true, 1)[0].to_lower()
	var origin := url.substr(0, url.find("/", 8)) if url.find("/", 8) != -1 else url
	var path := url.substr(origin.length())
	var endpoints: Array = server.secure.duplicate()
	if origin == HOSTED:
		return endpoints if path in ["", "/", "/desktop"] or path.begins_with("/desktop/") else []
	if path != "/web" and not path.begins_with("/web/"):
		return []
	if origin in server.lan:
		# Only use cleartext when the user is already browsing that exact LAN origin.
		if not server.require_tls:
			endpoints.push_front(origin)
	elif origin in server.secure:
		endpoints.erase(origin)
		endpoints.push_front(origin)
	elif origin not in ["http://localhost:32400", "http://127.0.0.1:32400"]:
		return []
	return endpoints

static func _parse_item(data: Variant, key: String, restart: bool) -> Dictionary:
	if not data is Dictionary or not data.get("MediaContainer") is Dictionary:
		return {}
	var rows: Variant = data.MediaContainer.get("Metadata")
	if not rows is Array or rows.size() != 1 or not rows[0] is Dictionary:
		return {}
	var meta: Dictionary = rows[0]
	var rating: Variant = meta.get("ratingKey", "")
	var rating_key := str(int(rating)) if rating is float else str(rating)
	if rating_key != key or meta.get("type") not in ["movie", "episode"] or not meta.get("Media") is Array:
		return {}
	for media in meta.Media:
		# Leave multi-part titles to Plex rather than playing only the first part.
		if not media is Dictionary or not media.get("Part") is Array or media.Part.size() != 1 or not media.Part[0] is Dictionary:
			continue
		var part: Dictionary = media.Part[0]
		var path := str(part.get("key", ""))
		if not _matches(path, "^/library/parts/[0-9]+/([0-9]+/)?file[.][A-Za-z0-9]+$") or not part.get("accessible", true) or not part.get("exists", true):
			continue
		var title := str(meta.get("title", "Plex"))
		if meta.type == "episode" and meta.has("grandparentTitle"):
			title = str(meta.grandparentTitle) + " — " + title
		var duration := maxi(0, int(meta.get("duration", 0)))
		var offset := maxi(0, int(meta.get("viewOffset", 0)))
		if restart or (duration > 0 and offset >= duration - 3000):
			offset = 0
		return {"path": path, "title": title, "filename": str(part.get("file", "")).replace("\\", "/").get_file(),
			"key": key, "offset": offset, "duration": duration}
	return {}

func handle_click(source: String, raw: String) -> void:
	if not enabled or raw.length() > 4096:
		return
	var json := JSON.new()
	if json.parse(raw) != OK or not json.data is Dictionary:
		return
	var msg: Dictionary = json.data
	var id := str(msg.get("id", ""))
	if not _matches(id, "^[a-zA-Z0-9]{1,64}$"):
		return
	if not _pending.is_empty():
		if id != _pending:
			handoff_result.emit(id, false)
		return
	var machine := str(msg.get("server", ""))
	var key := str(msg.get("key", ""))
	if not _servers.has(machine) or not _matches(key, "^[0-9]{1,16}$"):
		handoff_result.emit(id, false)
		return
	var server: Dictionary = _servers[machine]
	var endpoints := _candidates(source, server)
	if endpoints.is_empty():
		handoff_result.emit(id, false)
		return
	_pending = id
	_deadline = Time.get_ticks_msec() + HANDOFF_MS
	_status("plex_resolving")
	for base in endpoints.slice(0, 3):
		var reply := await _request(base + "/library/metadata/" + key, server.token, false, 3.0)
		if _pending != id:
			return
		if Time.get_ticks_msec() >= _deadline:
			break
		if not reply.has("data"):
			continue
		var item := _parse_item(reply.data, key, msg.get("restart") is bool and msg.restart)
		if item.is_empty():
			break
		item.media_key = "plex:" + machine + ":" + key
		item.base = base
		item.token = server.token
		item.url = base + item.path + "?X-Plex-Token=" + server.token.uri_encode() + "&X-Plex-Client-Identifier=" + _device
		stream_resolved.emit(item)
		return
	finish_handoff(false)

func pending() -> bool:
	return not _pending.is_empty()

func timed_out() -> bool:
	return pending() and Time.get_ticks_msec() >= _deadline

func finish_handoff(success: bool, player_error := false) -> void:
	if _pending.is_empty():
		return
	var id := _pending
	_pending = ""
	handoff_result.emit(id, success)
	_status("plex_linked" if success else ("plex_player_error" if player_error else "plex_fallback"))

func cancel_handoff() -> void:
	if pending():
		# Consume rather than replay a click when the user leaves the browser.
		finish_handoff(true)

func begin_session(item: Dictionary) -> void:
	_session = {"base": item.base, "token": item.token, "key": item.key, "duration": item.duration}
	_next_report = 0

func active() -> bool:
	return not _session.is_empty()

func report(state: String, position: int, duration: int, force := false) -> void:
	if not active() or (not force and Time.get_ticks_msec() < _next_report):
		return
	_next_report = Time.get_ticks_msec() + 10000
	var key: String = _session.key
	var url: String = _session.base + "/:/timeline?ratingKey=" + key + "&key=%2Flibrary%2Fmetadata%2F" + key
	url += "&state=%s&time=%d&duration=%d" % [state, maxi(0, position), duration if duration > 0 else _session.duration]
	var token: String = _session.token
	if state == "stopped":
		_session = {}
	_request(url, token, false, 5.0)
