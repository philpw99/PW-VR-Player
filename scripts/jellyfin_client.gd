extends Node
class_name JellyfinClient

## Native Jellyfin REST + WebSocket Cast client for PW VR Player.
## - Authenticates via /Users/AuthenticateByName
## - Connects to /socket?api_key=...&deviceId=... and advertises remote-control capabilities
## - Receives Cast commands (Play, Pause/Unpause/PlayPause, Seek, Rewind/FastForward, Stop, Next/Prev)
## - Reports playback start/progress/stop back to Jellyfin so Resume & Watched stay synced.

signal connection_state_changed(connected: bool, status_text: String)
signal play_requested(payload: Dictionary)
signal playstate_command(command: String, seek_ms: int)
signal display_message(header: String, text: String)
signal activity_logged(msg: String)

const SETTINGS_PATH := "user://jellyfin_settings.cfg"
const EMBY_SETTINGS_PATH := "user://emby_settings.cfg"
const CLIENT_NAME := "PW VR Player"
const CLIENT_VERSION := "1.4.0"

@export var server_kind: String = "jellyfin" # "jellyfin" or "emby"

static func _get_device_name() -> String:
	var model := OS.get_model_name().strip_edges()
	if not model.is_empty() and model != "GenericDevice":
		return model
	return "Windows PC" if OS.get_name() == "Windows" else "VR Headset"

func _is_emby() -> bool:
	return server_kind == "emby"

func _brand_name() -> String:
	return "Emby" if _is_emby() else "Jellyfin"

func _settings_path() -> String:
	return EMBY_SETTINGS_PATH if _is_emby() else SETTINGS_PATH

func _settings_section() -> String:
	return "emby" if _is_emby() else "jellyfin"

func _root_server_url() -> String:
	var u := server_url
	if _is_emby() and u.to_lower().ends_with("/emby"):
		u = u.left(u.length() - 5)
	return u

func _api_url(endpoint: String) -> String:
	if _is_emby():
		var base := _root_server_url()
		return base + "/emby" + endpoint
	return server_url + endpoint

var server_url: String = ""
var username: String = ""
var password: String = ""
var auto_connect: bool = true
var device_id: String = ""
var access_token: String = ""
var user_id: String = ""

var _ws: WebSocketPeer = null
var _is_connected: bool = false
var _manual_disconnect: bool = false
var _connecting_auth: bool = false
var _keepalive_interval: float = 25.0
var _keepalive_timer: float = 0.0
var _reconnect_timer: float = -1.0
var _reconnect_delay: float = 4.0
var _emby_ws_use_legacy_path: bool = false

var _play_queue: Array[String] = []
var _queue_index: int = -1
var _pending_play_opts: Dictionary = {}

func _ready() -> void:
	_load_settings()
	if auto_connect and not server_url.is_empty() and (not access_token.is_empty() or not username.is_empty()):
		call_deferred("connect_to_server", server_url, username, password, auto_connect)

func _exit_tree() -> void:
	if _ws != null:
		_ws.close(1000, "App closing")
		_ws = null

func is_ws_connected() -> bool:
	return _is_connected

func _generate_uuid() -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var hex := ""
	for _i in range(32):
		hex += "%x" % rng.randi_range(0, 15)
	return hex

func _load_settings() -> void:
	var cfg := ConfigFile.new()
	var sec := _settings_section()
	if cfg.load(_settings_path()) == OK:
		server_url = str(cfg.get_value(sec, "server_url", "")).strip_edges()
		username = str(cfg.get_value(sec, "username", "")).strip_edges()
		password = str(cfg.get_value(sec, "password", ""))
		auto_connect = bool(cfg.get_value(sec, "auto_connect", true))
		device_id = str(cfg.get_value(sec, "device_id", "")).strip_edges()
		access_token = str(cfg.get_value(sec, "access_token", "")).strip_edges()
		user_id = str(cfg.get_value(sec, "user_id", "")).strip_edges()
	if device_id.is_empty():
		var prefix := "pwvr-emby-" if _is_emby() else "pwvr-"
		device_id = prefix + _generate_uuid().left(16)
		_save_settings()

func _save_settings() -> void:
	var cfg := ConfigFile.new()
	var sec := _settings_section()
	cfg.set_value(sec, "server_url", server_url)
	cfg.set_value(sec, "username", username)
	cfg.set_value(sec, "password", password)
	cfg.set_value(sec, "auto_connect", auto_connect)
	cfg.set_value(sec, "device_id", device_id)
	cfg.set_value(sec, "access_token", access_token)
	cfg.set_value(sec, "user_id", user_id)
	cfg.save(_settings_path())

func _normalize_base_url(raw: String) -> String:
	var u := raw.strip_edges()
	if u.is_empty():
		return ""
	if not u.begins_with("http://") and not u.begins_with("https://"):
		u = "http://" + u
	while u.ends_with("/"):
		u = u.left(u.length() - 1)
	return u

func _to_ws_url(base_http_url: String) -> String:
	var ws_base := base_http_url
	if _is_emby() and ws_base.to_lower().ends_with("/emby"):
		ws_base = ws_base.left(ws_base.length() - 5)
	if ws_base.begins_with("https://"):
		ws_base = "wss://" + ws_base.substr(8)
	elif ws_base.begins_with("http://"):
		ws_base = "ws://" + ws_base.substr(7)
	var ws_path := "/embywebsocket" if (_is_emby() and not _emby_ws_use_legacy_path) else "/socket"
	return "%s%s?api_key=%s&deviceId=%s" % [
		ws_base,
		ws_path,
		access_token.uri_encode(),
		device_id.uri_encode()
	]

func _build_headers(include_token: bool = true) -> PackedStringArray:
	var auth := 'MediaBrowser Client="%s", Device="%s", DeviceId="%s", Version="%s"' % [
		CLIENT_NAME, _get_device_name(), device_id, CLIENT_VERSION
	]
	if include_token and not access_token.is_empty():
		auth += ', Token="%s"' % access_token
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"Accept: application/json",
		"Authorization: " + auth,
		"X-Emby-Authorization: " + auth
	])
	if include_token and not access_token.is_empty():
		headers.append("X-Emby-Token: " + access_token)
	return headers

func set_auto_connect(enabled: bool) -> void:
	auto_connect = enabled
	_save_settings()

func connect_to_server(url_in: String, user_in: String, pass_in: String, enable_auto: bool = true) -> void:
	var norm := _normalize_base_url(url_in)
	if norm.is_empty():
		connection_state_changed.emit(false, "Please enter a %s server URL (e.g. http://192.168.1.100:8096)" % _brand_name())
		return
	var creds_changed := (norm != server_url) or (user_in.strip_edges() != username) or (pass_in != password)
	server_url = norm
	username = user_in.strip_edges()
	password = pass_in
	auto_connect = enable_auto
	_emby_ws_use_legacy_path = false
	if creds_changed:
		access_token = ""
		user_id = ""
	_save_settings()

	_manual_disconnect = false
	_reconnect_timer = -1.0
	_reconnect_delay = 4.0
	_close_ws_only()

	if not access_token.is_empty() and not user_id.is_empty():
		connection_state_changed.emit(false, "Connecting WebSocket to %s…" % server_url)
		_open_websocket()
	else:
		if username.is_empty():
			connection_state_changed.emit(false, "Please enter your %s username" % _brand_name())
			return
		_authenticate()

func disconnect_from_server() -> void:
	_manual_disconnect = true
	_reconnect_timer = -1.0
	_connecting_auth = false
	_close_ws_only()
	connection_state_changed.emit(false, "Disconnected")
	activity_logged.emit("Disconnected from %s server" % _brand_name())

func _close_ws_only() -> void:
	var was_conn := _is_connected
	_is_connected = false
	if _ws != null:
		var st := _ws.get_ready_state()
		if st == WebSocketPeer.STATE_OPEN or st == WebSocketPeer.STATE_CONNECTING:
			_ws.close(1000, "Client disconnect")
		_ws = null
	if was_conn:
		connection_state_changed.emit(false, "Disconnected")

func _authenticate() -> void:
	if _connecting_auth:
		return
	_connecting_auth = true
	connection_state_changed.emit(false, "Signing in to %s…" % server_url)
	var body := JSON.stringify({
		"Username": username,
		"Pw": password
	})
	_http_json_request(
		_api_url("/Users/AuthenticateByName"),
		HTTPClient.METHOD_POST,
		body,
		false,
		func(ok: bool, code: int, data: Variant, err_msg: String):
			_connecting_auth = false
			if _manual_disconnect:
				return
			if not ok or code < 200 or code >= 300 or not (data is Dictionary):
				var reason := err_msg if not err_msg.is_empty() else ("HTTP %d" % code)
				if code == 401:
					reason = "Invalid username or password (HTTP 401)"
				connection_state_changed.emit(false, "Login failed: " + reason)
				activity_logged.emit("Login failed: " + reason)
				return
			var d: Dictionary = data
			access_token = str(d.get("AccessToken", "")).strip_edges()
			var user_obj: Variant = d.get("User", {})
			user_id = str(user_obj.get("Id", "")).strip_edges() if user_obj is Dictionary else ""
			if access_token.is_empty() or user_id.is_empty():
				connection_state_changed.emit(false, "Login succeeded but missing token/user ID")
				return
			_save_settings()
			activity_logged.emit("Signed in as %s" % username)
			_open_websocket()
	)

func _open_websocket() -> void:
	_close_ws_only()
	if server_url.is_empty() or access_token.is_empty():
		return
	var ws_url := _to_ws_url(server_url)
	var peer := WebSocketPeer.new()
	peer.inbound_buffer_size = 512 * 1024
	peer.outbound_buffer_size = 64 * 1024
	peer.handshake_headers = _build_headers(true)
	var err := peer.connect_to_url(ws_url)
	if err != OK:
		connection_state_changed.emit(false, "WebSocket connect error (%d)" % err)
		_schedule_reconnect()
		return
	_ws = peer
	_keepalive_timer = 0.0

func _schedule_reconnect() -> void:
	if _manual_disconnect or not auto_connect or server_url.is_empty():
		return
	_reconnect_timer = _reconnect_delay
	_reconnect_delay = minf(_reconnect_delay * 1.6, 20.0)

func _process(delta: float) -> void:
	if _reconnect_timer > 0.0:
		_reconnect_timer -= delta
		if _reconnect_timer <= 0.0:
			_reconnect_timer = -1.0
			if not _manual_disconnect and not _is_connected and not _connecting_auth:
				if not access_token.is_empty() and not user_id.is_empty():
					_open_websocket()
				elif not username.is_empty():
					_authenticate()

	if _ws == null:
		return
	_ws.poll()
	var state := _ws.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN:
		if not _is_connected:
			_is_connected = true
			_reconnect_delay = 4.0
			_keepalive_timer = 0.0
			_report_capabilities()
			connection_state_changed.emit(true, "Connected (WebSocket) • Ready for %s Cast" % _brand_name())
			activity_logged.emit("WebSocket connected — visible in %s Cast as \"%s\"" % [_brand_name(), CLIENT_NAME])

		while _ws != null and _ws.get_available_packet_count() > 0:
			var pkt := _ws.get_packet()
			var txt := pkt.get_string_from_utf8()
			_handle_ws_message(txt)

		_keepalive_timer += delta
		if _keepalive_timer >= _keepalive_interval:
			_keepalive_timer = 0.0
			_send_ws_json({"MessageType": "KeepAlive"})
	elif state == WebSocketPeer.STATE_CLOSED:
		var close_code := _ws.get_close_code()
		var was_conn := _is_connected
		_is_connected = false
		_ws = null
		if not _manual_disconnect:
			if not was_conn and _is_emby() and not _emby_ws_use_legacy_path:
				_emby_ws_use_legacy_path = true
				_open_websocket()
			elif not was_conn and not username.is_empty() and not password.is_empty():
				# Cached token may have expired; clear it and re-authenticate once.
				access_token = ""
				_save_settings()
				_authenticate()
			else:
				var msg := "Disconnected (code %d) — retrying…" % close_code
				connection_state_changed.emit(false, msg)
				_schedule_reconnect()

func _send_ws_json(obj: Dictionary) -> void:
	if _ws == null or _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	_ws.send_text(JSON.stringify(obj))

func _report_capabilities() -> void:
	var caps := {
		"PlayableMediaTypes": ["Video", "Photo"],
		"SupportedCommands": [
			"MoveUp", "MoveDown", "MoveLeft", "MoveRight",
			"Play", "PlayState", "PlayNext",
			"SetAudioStreamIndex", "SetSubtitleStreamIndex",
			"DisplayMessage", "VolumeUp", "VolumeDown", "Mute", "Unmute"
		],
		"SupportsMediaControl": true,
		"SupportsPersistentIdentifier": true,
		"SupportsSync": false
	}
	_http_json_request(
		_api_url("/Sessions/Capabilities/Full"),
		HTTPClient.METHOD_POST,
		JSON.stringify(caps),
		true,
		func(ok: bool, code: int, _data: Variant, err_msg: String):
			if not ok or code < 200 or code >= 300:
				if code == 401 and not username.is_empty():
					# Token expired — refresh auth
					access_token = ""
					_save_settings()
					_close_ws_only()
					_authenticate()
				else:
					activity_logged.emit("Capabilities warning: %s (HTTP %d)" % [err_msg, code])
	)

func _handle_ws_message(raw_text: String) -> void:
	if raw_text.is_empty():
		return
	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		return
	var msg: Dictionary = parsed
	var msg_type := str(msg.get("MessageType", ""))
	var data: Variant = msg.get("Data", null)

	match msg_type:
		"ForceKeepAlive":
			var secs := float(data) if (data is int or data is float) else 60.0
			_keepalive_interval = clampf(secs * 0.5, 10.0, 45.0)
			_send_ws_json({"MessageType": "KeepAlive"})
		"KeepAlive":
			_send_ws_json({"MessageType": "KeepAlive"})
		"Play":
			if data is Dictionary:
				_handle_play_message(data as Dictionary)
		"Playstate":
			if data is Dictionary:
				_handle_playstate_message(data as Dictionary)
		"GeneralCommand":
			if data is Dictionary:
				_handle_general_command(data as Dictionary)

func _handle_play_message(data: Dictionary) -> void:
	var raw_ids: Variant = data.get("ItemIds", [])
	if not (raw_ids is Array) or (raw_ids as Array).is_empty():
		return
	var play_cmd := str(data.get("PlayCommand", "PlayNow"))
	var ids: Array[String] = []
	for item_v in (raw_ids as Array):
		var s := str(item_v).strip_edges()
		if not s.is_empty():
			ids.append(s)
	if ids.is_empty():
		return

	if play_cmd == "PlayLast":
		_play_queue.append_array(ids)
		activity_logged.emit("Queued %d item(s) at end of playlist" % ids.size())
		if _queue_index >= 0:
			return
	elif play_cmd == "PlayNext" and _queue_index >= 0:
		var insert_at := _queue_index + 1
		for k in range(ids.size()):
			_play_queue.insert(insert_at + k, ids[k])
		activity_logged.emit("Queued %d item(s) up next" % ids.size())
		return
	else:
		_play_queue = ids
		var start_idx := int(data.get("StartIndex", 0))
		_queue_index = clampi(start_idx, 0, _play_queue.size() - 1)

	var start_ticks: int = int(data.get("StartPositionTicks", 0))
	var opts := {
		"start_position_ms": int(start_ticks / 10000) if start_ticks > 0 else 0,
		"media_source_id": str(data.get("MediaSourceId", "")).strip_edges(),
		"audio_stream_index": int(data.get("AudioStreamIndex", -1)),
		"subtitle_stream_index": int(data.get("SubtitleStreamIndex", -1))
	}
	_start_queue_item(_queue_index, opts)

func _start_queue_item(idx: int, opts: Dictionary = {}) -> void:
	if idx < 0 or idx >= _play_queue.size():
		return
	_queue_index = idx
	var item_id := _play_queue[idx]
	_pending_play_opts = opts
	activity_logged.emit("Cast Play received — fetching item %s…" % item_id)
	var item_url := _api_url("/Users/%s/Items/%s" % [user_id.uri_encode(), item_id.uri_encode()])
	_http_json_request(
		item_url,
		HTTPClient.METHOD_GET,
		"",
		true,
		func(ok: bool, code: int, data: Variant, err_msg: String):
			if not ok or code < 200 or code >= 300 or not (data is Dictionary):
				activity_logged.emit("Failed to fetch %s item metadata: %s (HTTP %d)" % [_brand_name(), err_msg, code])
				# Fallback: still play directly by item ID
				_emit_play_for_item(item_id, {}, _pending_play_opts)
				return
			_emit_play_for_item(item_id, data as Dictionary, _pending_play_opts)
	)

static func _pick_clean_container(raw_container: String) -> String:
	var parts := raw_container.to_lower().split(",")
	for preferred in ["mp4", "mkv", "webm", "mov", "m4v", "ts", "avi"]:
		for p in parts:
			if p.strip_edges() == preferred:
				return preferred
	for p in parts:
		var clean := p.strip_edges()
		if not clean.is_empty() and clean.is_valid_identifier():
			return clean
	return ""

func _emit_play_for_item(item_id: String, item: Dictionary, opts: Dictionary) -> void:
	var title := str(item.get("Name", "")).strip_edges()
	var series_name := str(item.get("SeriesName", "")).strip_edges()
	if not series_name.is_empty():
		var season_num := int(item.get("ParentIndexNumber", -1))
		var ep_num := int(item.get("IndexNumber", -1))
		if season_num >= 0 and ep_num >= 0:
			title = "%s - S%02dE%02d - %s" % [series_name, season_num, ep_num, title]
		else:
			title = "%s - %s" % [series_name, title]
	if title.is_empty():
		title = "%s Item %s" % [_brand_name(), item_id]

	var is_photo := (str(item.get("MediaType", "")).to_lower() == "photo" or str(item.get("Type", "")).to_lower() == "photo")

	var req_ms_id := str(opts.get("media_source_id", "")).strip_edges()
	var chosen_ms: Dictionary = {}
	var media_sources: Variant = item.get("MediaSources", [])
	if media_sources is Array and not (media_sources as Array).is_empty():
		for ms_v in (media_sources as Array):
			if ms_v is Dictionary:
				if chosen_ms.is_empty():
					chosen_ms = ms_v as Dictionary
				if not req_ms_id.is_empty() and str((ms_v as Dictionary).get("Id", "")) == req_ms_id:
					chosen_ms = ms_v as Dictionary
					break

	var media_source_id := str(chosen_ms.get("Id", "")).strip_edges()
	if media_source_id.is_empty():
		media_source_id = req_ms_id if not req_ms_id.is_empty() else item_id

	# Check for external text subtitle if requested or marked default
	var sub_idx_req := int(opts.get("subtitle_stream_index", -1))
	var subtitle_url := ""
	var subtitle_name := ""
	var streams: Variant = chosen_ms.get("MediaStreams", [])
	if not is_photo and streams is Array:
		var chosen_sub: Dictionary = {}
		for st_v in (streams as Array):
			if not (st_v is Dictionary):
				continue
			var st: Dictionary = st_v
			if str(st.get("Type", "")) != "Subtitle":
				continue
			if not bool(st.get("IsExternal", false)):
				continue
			var idx := int(st.get("Index", -1))
			var codec := str(st.get("Codec", "")).to_lower()
			var is_text := codec in ["subrip", "srt", "ass", "ssa", "vtt", "webvtt"]
			if not is_text:
				continue
			if sub_idx_req >= 0 and idx == sub_idx_req:
				chosen_sub = st
				break
			if sub_idx_req < 0 and bool(st.get("IsDefault", false)) and chosen_sub.is_empty():
				chosen_sub = st
		if not chosen_sub.is_empty():
			var sidx := int(chosen_sub.get("Index", -1))
			var codec := str(chosen_sub.get("Codec", "srt")).to_lower()
			var ext := "srt"
			if codec == "ass" or codec == "ssa":
				ext = codec
			elif codec == "vtt" or codec == "webvtt":
				ext = "vtt"
			var deliv := str(chosen_sub.get("DeliveryUrl", "")).strip_edges()
			if not deliv.is_empty():
				if deliv.begins_with("http://") or deliv.begins_with("https://"):
					subtitle_url = deliv
				elif _is_emby() and not deliv.to_lower().begins_with("/emby/"):
					subtitle_url = _api_url(deliv if deliv.begins_with("/") else "/" + deliv)
				else:
					subtitle_url = _root_server_url() + (deliv if deliv.begins_with("/") else "/" + deliv)
				if not ("api_key=" in subtitle_url):
					subtitle_url += ("&" if "?" in subtitle_url else "?") + "api_key=" + access_token.uri_encode()
			elif sidx >= 0:
				subtitle_url = _api_url("/Videos/%s/%s/Subtitles/%d/Stream.%s?api_key=%s" % [
					item_id.uri_encode(),
					media_source_id.uri_encode(),
					sidx,
					ext,
					access_token.uri_encode()
				])
			var lang := str(chosen_sub.get("DisplayTitle", chosen_sub.get("Language", "Subtitle"))).strip_edges()
			subtitle_name = "%s.%s" % [lang if not lang.is_empty() else _brand_name(), ext]

	var stream_url := ""
	var ext_hint := ""
	if is_photo:
		stream_url = _api_url("/Items/%s/Download?api_key=%s" % [item_id.uri_encode(), access_token.uri_encode()])
		ext_hint = str(chosen_ms.get("Container", item.get("Container", "jpg"))).strip_edges().to_lower()
		if ext_hint.is_empty():
			ext_hint = "jpg"
	elif _is_emby():
		var container := _pick_clean_container(str(chosen_ms.get("Container", item.get("Container", ""))))
		var stream_seg := ("stream." + container) if not container.is_empty() else "stream"
		stream_url = _api_url("/Videos/%s/%s?Static=true&MediaSourceId=%s&api_key=%s" % [
			item_id.uri_encode(),
			stream_seg,
			media_source_id.uri_encode(),
			access_token.uri_encode()
		])
	else:
		stream_url = _api_url("/Videos/%s/stream?static=true&mediaSourceId=%s&api_key=%s" % [
			item_id.uri_encode(),
			media_source_id.uri_encode(),
			access_token.uri_encode()
		])

	var play_session_id := _generate_uuid()
	var start_ms := int(opts.get("start_position_ms", 0))
	activity_logged.emit("Playing: %s" % title)
	play_requested.emit({
		"url": stream_url,
		"title": title,
		"is_image": is_photo,
		"ext": ext_hint,
		"item_id": item_id,
		"media_source_id": media_source_id,
		"play_session_id": play_session_id,
		"start_position_ms": start_ms,
		"subtitle_url": subtitle_url,
		"subtitle_name": subtitle_name
	})

func _handle_playstate_message(data: Dictionary) -> void:
	var cmd := str(data.get("Command", "")).strip_edges()
	if cmd.is_empty():
		return
	var seek_ticks := int(data.get("SeekPositionTicks", 0))
	var seek_ms := int(seek_ticks / 10000) if seek_ticks > 0 else 0
	if cmd == "NextTrack":
		if _queue_index >= 0 and _queue_index + 1 < _play_queue.size():
			_start_queue_item(_queue_index + 1, {})
		return
	elif cmd == "PreviousTrack":
		if _queue_index > 0:
			_start_queue_item(_queue_index - 1, {})
		return
	activity_logged.emit("Remote command: %s" % cmd)
	playstate_command.emit(cmd, seek_ms)

func _handle_general_command(data: Dictionary) -> void:
	var cmd_name := str(data.get("Name", "")).strip_edges()
	var args_v: Variant = data.get("Arguments", {})
	var args: Dictionary = args_v if args_v is Dictionary else {}
	if cmd_name == "DisplayMessage":
		var hdr := str(args.get("Header", _brand_name()))
		var txt := str(args.get("Text", ""))
		if not txt.is_empty():
			activity_logged.emit("Message: %s — %s" % [hdr, txt])
			display_message.emit(hdr, txt)

func report_playback_start(item_id: String, media_source_id: String, play_session_id: String, pos_ms: int, is_paused: bool) -> void:
	if server_url.is_empty() or access_token.is_empty() or item_id.is_empty():
		return
	var payload := {
		"ItemId": item_id,
		"MediaSourceId": media_source_id,
		"PlaySessionId": play_session_id,
		"PositionTicks": maxi(0, pos_ms) * 10000,
		"IsPaused": is_paused,
		"IsMuted": false,
		"CanSeek": true,
		"PlayMethod": "DirectPlay"
	}
	_http_json_request(_api_url("/Sessions/Playing"), HTTPClient.METHOD_POST, JSON.stringify(payload), true)

func report_playback_progress(item_id: String, media_source_id: String, play_session_id: String, pos_ms: int, is_paused: bool, event_name: String = "TimeUpdate") -> void:
	if server_url.is_empty() or access_token.is_empty() or item_id.is_empty():
		return
	var payload := {
		"ItemId": item_id,
		"MediaSourceId": media_source_id,
		"PlaySessionId": play_session_id,
		"PositionTicks": maxi(0, pos_ms) * 10000,
		"IsPaused": is_paused,
		"IsMuted": false,
		"CanSeek": true,
		"PlayMethod": "DirectPlay",
		"EventName": event_name
	}
	_http_json_request(_api_url("/Sessions/Playing/Progress"), HTTPClient.METHOD_POST, JSON.stringify(payload), true)

func report_playback_stopped(item_id: String, media_source_id: String, play_session_id: String, pos_ms: int) -> void:
	if server_url.is_empty() or access_token.is_empty() or item_id.is_empty():
		return
	var payload := {
		"ItemId": item_id,
		"MediaSourceId": media_source_id,
		"PlaySessionId": play_session_id,
		"PositionTicks": maxi(0, pos_ms) * 10000,
		"PlayMethod": "DirectPlay"
	}
	_http_json_request(_api_url("/Sessions/Playing/Stopped"), HTTPClient.METHOD_POST, JSON.stringify(payload), true)

func fetch_text_url(url: String, callback: Callable) -> void:
	var req := HTTPRequest.new()
	add_child(req)
	req.timeout = 15.0
	req.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray):
		req.queue_free()
		if result == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300:
			callback.call(true, body.get_string_from_utf8())
		else:
			callback.call(false, "")
	)
	var err := req.request(url, _build_headers(true), HTTPClient.METHOD_GET)
	if err != OK:
		req.queue_free()
		callback.call(false, "")

func _http_json_request(url: String, method: HTTPClient.Method, body_str: String, include_token: bool, callback: Callable = Callable()) -> void:
	var req := HTTPRequest.new()
	add_child(req)
	req.timeout = 12.0
	req.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray):
		req.queue_free()
		if not callback.is_valid():
			return
		if result != HTTPRequest.RESULT_SUCCESS:
			callback.call(false, code, null, "Network error (%d)" % result)
			return
		var text := body.get_string_from_utf8().strip_edges()
		var parsed: Variant = JSON.parse_string(text) if not text.is_empty() else {}
		callback.call(true, code, parsed, "")
	)
	var err := req.request(url, _build_headers(include_token), method, body_str)
	if err != OK:
		req.queue_free()
		if callback.is_valid():
			callback.call(false, 0, null, "Request start failed (%d)" % err)
