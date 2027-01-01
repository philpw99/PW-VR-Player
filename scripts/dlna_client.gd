extends Node
class_name DlnaClient

## Pure-GDScript UPnP-AV / DLNA MediaServer discovery (SSDP) and ContentDirectory:Browse client.
## Works on Windows directly via per-interface PacketPeerUDP and on Android/Quest 3 via either
## native SSDP discovery (with WifiManager.MulticastLock) or PacketPeerUDP.

signal discovery_started
signal servers_updated(servers: Array)
signal discovery_finished(servers: Array)
signal browse_completed(result: Dictionary)
signal search_completed(result: Dictionary)
signal status_message(msg: String)

const SSDP_ADDR := "239.255.255.250"
const SSDP_PORT := 1900
const SSDP_TARGETS := [
	"urn:schemas-upnp-org:device:MediaServer:1",
	"urn:schemas-upnp-org:service:ContentDirectory:1",
]
const DISCOVERY_DURATION_SEC := 3.0
const DISCOVERY_RESEND_SEC := 0.65
const BROWSE_PAGE_SIZE := 500
const BROWSE_MAX_ITEMS := 2000

const VIDEO_EXTS := ["mp4", "mkv", "webm", "mov", "m4v", "avi", "ts", "m2ts", "flv", "wmv", "mpg", "mpeg", "3gp", "ogv"]
const IMAGE_EXTS := ["jpg", "jpeg", "png", "heic", "heif"]
const SUB_EXTS := ["srt", "vtt", "ass", "ssa"]

var _discovering: bool = false
var _discover_elapsed: float = 0.0
var _discover_resent: bool = false
var _discover_wait_external: bool = false
var _udp_peers: Array[PacketPeerUDP] = []
var _seen_locations: Dictionary = {} # location_url -> true
var _pending_desc_count: int = 0
var _servers_by_key: Dictionary = {} # udn_or_control_url -> server Dictionary
var _servers: Array = []

var _browse_req_id: int = 0
var _browse_http: HTTPRequest = null
var _browse_state: Dictionary = {}

var _search_req_id: int = 0
var _search_http: HTTPRequest = null
var _search_state: Dictionary = {}

func _process(delta: float) -> void:
	if not _discovering:
		return
	for peer in _udp_peers:
		while peer.get_available_packet_count() > 0:
			var pkt := peer.get_packet()
			if pkt.is_empty():
				continue
			var txt := pkt.get_string_from_utf8()
			var loc := extract_ssdp_location(txt)
			if not loc.is_empty():
				_fetch_device_description(loc)

	if not _discover_wait_external:
		_discover_elapsed += delta
		if not _discover_resent and _discover_elapsed >= DISCOVERY_RESEND_SEC:
			_discover_resent = true
			_send_ssdp_probes()
		if _discover_elapsed >= DISCOVERY_DURATION_SEC:
			_close_udp_peers()
			if _pending_desc_count <= 0:
				_finish_discovery()

func _exit_tree() -> void:
	_close_udp_peers()

func get_servers() -> Array:
	return _servers.duplicate()

func is_discovering() -> bool:
	return _discovering

func start_discovery(use_external_ssdp: bool = false) -> void:
	_close_udp_peers()
	_seen_locations.clear()
	_servers_by_key.clear()
	_servers.clear()
	_pending_desc_count = 0
	_discovering = true
	_discover_elapsed = 0.0
	_discover_resent = false
	_discover_wait_external = use_external_ssdp
	discovery_started.emit()
	servers_updated.emit([])

	if use_external_ssdp:
		return

	_open_udp_peers()
	_send_ssdp_probes()

func feed_external_locations(locations: Array, external_done: bool = true) -> void:
	if not _discovering:
		return
	for entry in locations:
		var loc := str(entry).strip_edges()
		if not loc.is_empty():
			_fetch_device_description(loc)
	if external_done:
		_discover_wait_external = false
		_discover_elapsed = DISCOVERY_DURATION_SEC
		_close_udp_peers()
		if _pending_desc_count <= 0:
			_finish_discovery()

func _open_udp_peers() -> void:
	_close_udp_peers()
	var bind_ips: Array[String] = []
	for addr in IP.get_local_addresses():
		var s := str(addr).strip_edges()
		if not _is_lan_ipv4(s):
			continue
		if s not in bind_ips:
			bind_ips.append(s)

	# Bind one UDP socket per local IPv4 interface so multi-NIC Windows PCs
	# (WSL / Hyper-V / VirtualBox) always send SSDP out the real LAN adapter.
	for ip in bind_ips:
		var p := PacketPeerUDP.new()
		if p.bind(0, ip) == OK:
			_udp_peers.append(p)
		else:
			p.close()

	# Also bind a wildcard socket as fallback in case interface-specific bind misses replies.
	var any_peer := PacketPeerUDP.new()
	if any_peer.bind(0, "0.0.0.0") == OK:
		_udp_peers.append(any_peer)
	else:
		any_peer.close()

func _close_udp_peers() -> void:
	for p in _udp_peers:
		p.close()
	_udp_peers.clear()

func _send_ssdp_probes() -> void:
	for target in SSDP_TARGETS:
		var msg := (
			"M-SEARCH * HTTP/1.1\r\n"
			+ "HOST: %s:%d\r\n" % [SSDP_ADDR, SSDP_PORT]
			+ "MAN: \"ssdp:discover\"\r\n"
			+ "MX: 2\r\n"
			+ "ST: %s\r\n" % target
			+ "USER-AGENT: PWVRPlayer/1.3 UPnP/1.0 DLNADOC/1.50\r\n"
			+ "\r\n"
		)
		var bytes := msg.to_utf8_buffer()
		for p in _udp_peers:
			if p.set_dest_address(SSDP_ADDR, SSDP_PORT) == OK:
				p.put_packet(bytes)

static func _is_lan_ipv4(ip: String) -> bool:
	var parts := ip.split(".")
	if parts.size() != 4:
		return false
	for part in parts:
		if not part.is_valid_int():
			return false
		var n := int(part)
		if n < 0 or n > 255:
			return false
	if ip.begins_with("127.") or ip.begins_with("0.") or ip.begins_with("169.254."):
		return false
	return true

static func extract_ssdp_location(response_text: String) -> String:
	var lines := response_text.replace("\r\n", "\n").split("\n")
	for line in lines:
		var colon := line.find(":")
		if colon <= 0:
			continue
		var header := line.left(colon).strip_edges().to_lower()
		if header == "location":
			var val := line.substr(colon + 1).strip_edges()
			if val.begins_with("http://") or val.begins_with("https://"):
				return val
	return ""

func _fetch_device_description(location_url: String) -> void:
	if _seen_locations.has(location_url):
		return
	_seen_locations[location_url] = true
	_pending_desc_count += 1

	var http := HTTPRequest.new()
	http.timeout = 4.0
	add_child(http)
	http.request_completed.connect(func(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray):
		http.queue_free()
		_pending_desc_count = maxi(0, _pending_desc_count - 1)
		if result == HTTPRequest.RESULT_SUCCESS and response_code >= 200 and response_code < 300 and not body.is_empty():
			var xml_str := body.get_string_from_utf8()
			var info := parse_device_description(xml_str, location_url)
			if not info.is_empty():
				var key := str(info.get("udn", "")).strip_edges()
				if key.is_empty():
					key = str(info.get("control_url", location_url))
				if not _servers_by_key.has(key):
					_servers_by_key[key] = info
					_rebuild_server_list()
					servers_updated.emit(_servers.duplicate())
		if _discovering and not _discover_wait_external and _discover_elapsed >= DISCOVERY_DURATION_SEC and _pending_desc_count <= 0:
			_finish_discovery()
	)
	var err := http.request(location_url)
	if err != OK:
		http.queue_free()
		_pending_desc_count = maxi(0, _pending_desc_count - 1)
		if _discovering and not _discover_wait_external and _discover_elapsed >= DISCOVERY_DURATION_SEC and _pending_desc_count <= 0:
			_finish_discovery()

func _rebuild_server_list() -> void:
	_servers.clear()
	for k in _servers_by_key.keys():
		_servers.append(_servers_by_key[k])
	_servers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("name", "")).to_lower() < str(b.get("name", "")).to_lower()
	)

func _finish_discovery() -> void:
	if not _discovering:
		return
	_discovering = false
	_discover_wait_external = false
	_close_udp_peers()
	_rebuild_server_list()
	discovery_finished.emit(_servers.duplicate())

# --- CONTENT DIRECTORY BROWSE (SOAP) ---

func browse(server: Dictionary, object_id: String = "0") -> void:
	var control_url := str(server.get("control_url", "")).strip_edges()
	var service_type := str(server.get("service_type", "urn:schemas-upnp-org:service:ContentDirectory:1")).strip_edges()
	if control_url.is_empty():
		browse_completed.emit({
			"ok": false,
			"error": "Missing DLNA ContentDirectory control URL.",
			"object_id": object_id,
			"items": [],
		})
		return

	_browse_req_id += 1
	var req_id := _browse_req_id
	if _browse_http != null and is_instance_valid(_browse_http):
		_browse_http.cancel_request()
		_browse_http.queue_free()
		_browse_http = null

	_browse_state = {
		"req_id": req_id,
		"server": server.duplicate(),
		"control_url": control_url,
		"service_type": service_type,
		"object_id": object_id,
		"start_index": 0,
		"items": [],
	}
	_send_browse_page(req_id)

func _send_browse_page(req_id: int) -> void:
	if req_id != _browse_req_id:
		return
	var control_url: String = str(_browse_state.get("control_url", ""))
	var service_type: String = str(_browse_state.get("service_type", "urn:schemas-upnp-org:service:ContentDirectory:1"))
	var object_id: String = str(_browse_state.get("object_id", "0"))
	var start_idx: int = int(_browse_state.get("start_index", 0))

	var soap_body := build_browse_soap_body(service_type, object_id, start_idx, BROWSE_PAGE_SIZE)
	var headers := PackedStringArray([
		"Content-Type: text/xml; charset=\"utf-8\"",
		"SOAPACTION: \"%s#Browse\"" % service_type,
		"Connection: close",
	])

	var http := HTTPRequest.new()
	http.timeout = 10.0
	add_child(http)
	_browse_http = http
	http.request_completed.connect(func(result: int, response_code: int, _resp_headers: PackedStringArray, body: PackedByteArray):
		if _browse_http == http:
			_browse_http = null
		http.queue_free()
		if req_id != _browse_req_id:
			return
		if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
			browse_completed.emit({
				"ok": false,
				"error": "DLNA browse HTTP error (%d / result %d)" % [response_code, result],
				"object_id": object_id,
				"items": [],
			})
			return
		var resp_xml := body.get_string_from_utf8()
		var page := parse_browse_response(resp_xml)
		if not bool(page.get("ok", false)):
			browse_completed.emit({
				"ok": false,
				"error": str(page.get("error", "Failed to parse DLNA browse response.")),
				"object_id": object_id,
				"items": [],
			})
			return

		var acc: Array = _browse_state.get("items", [])
		var page_items: Array = page.get("items", [])
		for it in page_items:
			acc.append(it)
		var returned: int = int(page.get("number_returned", page_items.size()))
		var total_matches: int = int(page.get("total_matches", acc.size()))
		var next_start := start_idx + returned

		if returned > 0 and next_start < total_matches and acc.size() < BROWSE_MAX_ITEMS:
			_browse_state["start_index"] = next_start
			_browse_state["items"] = acc
			_send_browse_page(req_id)
			return

		# Keep folders first (preserving server order within folders and within media files).
		var dirs: Array = []
		var media: Array = []
		for entry in acc:
			if entry is Dictionary and bool(entry.get("is_dir", false)):
				dirs.append(entry)
			else:
				media.append(entry)
		var combined: Array = []
		combined.append_array(dirs)
		combined.append_array(media)

		browse_completed.emit({
			"ok": true,
			"object_id": object_id,
			"server": _browse_state.get("server", {}),
			"total_matches": total_matches,
			"items": combined,
		})
	)

	var err := http.request(control_url, headers, HTTPClient.METHOD_POST, soap_body)
	if err != OK:
		if _browse_http == http:
			_browse_http = null
		http.queue_free()
		browse_completed.emit({
			"ok": false,
			"error": "Failed to send DLNA SOAP request (err=%d)" % err,
			"object_id": object_id,
			"items": [],
		})

func search(server: Dictionary, start_object_id: String, start_nav_stack: Array, query: String, include_images: bool = true) -> void:
	var q_lower := query.strip_edges().to_lower()
	var control_url := str(server.get("control_url", "")).strip_edges()
	var service_type := str(server.get("service_type", "urn:schemas-upnp-org:service:ContentDirectory:1")).strip_edges()
	if control_url.is_empty():
		search_completed.emit({"ok": false, "source": "dlna", "query": query, "error": "Select a DLNA server first.", "items": []})
		return
	if q_lower.is_empty():
		search_completed.emit({"ok": true, "source": "dlna", "query": query, "items": [], "truncated": false})
		return

	_search_req_id += 1
	var req_id := _search_req_id
	if _search_http != null and is_instance_valid(_search_http):
		_search_http.cancel_request()
		_search_http.queue_free()
		_search_http = null

	var base_stack: Array = []
	for step in start_nav_stack:
		if step is Dictionary:
			base_stack.append(step.duplicate())
	if base_stack.is_empty():
		base_stack.append({"object_id": start_object_id, "id": start_object_id, "name": str(server.get("name", "DLNA")), "scroll": 0})

	_search_state = {
		"req_id": req_id,
		"server": server.duplicate(),
		"control_url": control_url,
		"service_type": service_type,
		"query": query,
		"q_lower": q_lower,
		"include_images": include_images,
		"queue": [{"id": start_object_id, "rel": "", "stack": base_stack, "depth": 0}],
		"visited": {},
		"matches": [],
		"folders_scanned": 0,
		"truncated": false,
	}
	_search_next_folder(req_id)

func _search_next_folder(req_id: int) -> void:
	if req_id != _search_req_id:
		return
	var queue: Array = _search_state.get("queue", [])
	var matches: Array = _search_state.get("matches", [])
	var scanned: int = int(_search_state.get("folders_scanned", 0))
	if queue.is_empty() or matches.size() >= 200 or scanned >= 60:
		if not queue.is_empty() and (matches.size() >= 200 or scanned >= 60):
			_search_state["truncated"] = true
		matches.sort_custom(func(a, b): return str(a.get("name", "")).to_lower() < str(b.get("name", "")).to_lower())
		search_completed.emit({
			"ok": true,
			"source": "dlna",
			"query": str(_search_state.get("query", "")),
			"items": matches,
			"truncated": bool(_search_state.get("truncated", false)),
		})
		return

	var cur: Dictionary = queue.pop_front()
	var obj_id := str(cur.get("id", "0"))
	var visited: Dictionary = _search_state.get("visited", {})
	if visited.has(obj_id):
		_search_next_folder(req_id)
		return
	visited[obj_id] = true
	_search_state["folders_scanned"] = scanned + 1

	var control_url := str(_search_state.get("control_url", ""))
	var service_type := str(_search_state.get("service_type", "urn:schemas-upnp-org:service:ContentDirectory:1"))
	var soap_body := build_browse_soap_body(service_type, obj_id, 0, BROWSE_PAGE_SIZE)
	var headers := PackedStringArray([
		"Content-Type: text/xml; charset=\"utf-8\"",
		"SOAPACTION: \"%s#Browse\"" % service_type,
		"Connection: close",
	])
	var http := HTTPRequest.new()
	http.timeout = 8.0
	add_child(http)
	_search_http = http
	http.request_completed.connect(func(result: int, response_code: int, _rh: PackedStringArray, body: PackedByteArray):
		if _search_http == http:
			_search_http = null
		http.queue_free()
		if req_id != _search_req_id:
			return
		if result == HTTPRequest.RESULT_SUCCESS and response_code >= 200 and response_code < 300:
			var page := parse_browse_response(body.get_string_from_utf8())
			if bool(page.get("ok", false)):
				var q_lower: String = str(_search_state.get("q_lower", ""))
				var inc_img: bool = bool(_search_state.get("include_images", true))
				var cur_rel: String = str(cur.get("rel", ""))
				var cur_stack: Array = cur.get("stack", [])
				var cur_depth: int = int(cur.get("depth", 0))
				for entry in page.get("items", []):
					if not (entry is Dictionary):
						continue
					var d: Dictionary = entry
					var nm := str(d.get("name", ""))
					if bool(d.get("is_dir", false)):
						if cur_depth < 6:
							var child_id := str(d.get("object_id", ""))
							var next_rel := nm if cur_rel.is_empty() else (cur_rel + "/" + nm)
							var next_stack := cur_stack.duplicate()
							next_stack.append({"object_id": child_id, "id": child_id, "name": nm, "scroll": 0})
							queue.append({"id": child_id, "rel": next_rel, "stack": next_stack, "depth": cur_depth + 1})
					else:
						var is_img := bool(d.get("is_image", false))
						if (not is_img or inc_img) and nm.to_lower().find(q_lower) >= 0:
							matches.append({
								"name": nm,
								"url": str(d.get("url", "")),
								"object_id": str(d.get("object_id", "")),
								"parent_object_id": obj_id,
								"nav_stack": cur_stack.duplicate(),
								"rel_folder": cur_rel,
								"is_image": is_img,
								"size": int(d.get("size", 0)),
							})
							if matches.size() >= 200:
								_search_state["truncated"] = true
								break
		_search_next_folder(req_id)
	)
	var err := http.request(control_url, headers, HTTPClient.METHOD_POST, soap_body)
	if err != OK:
		if _search_http == http:
			_search_http = null
		http.queue_free()
		_search_next_folder(req_id)

# --- STATIC XML & URL HELPERS (unit-testable headless) ---

static func build_browse_soap_body(service_type: String, object_id: String, start_index: int, requested_count: int) -> String:
	return (
		"<?xml version=\"1.0\" encoding=\"utf-8\"?>"
		+ "<s:Envelope xmlns:s=\"http://schemas.xmlsoap.org/soap/envelope/\" "
		+ "s:encodingStyle=\"http://schemas.xmlsoap.org/soap/encoding/\">"
		+ "<s:Body>"
		+ "<u:Browse xmlns:u=\"%s\">" % _xml_escape(service_type)
		+ "<ObjectID>%s</ObjectID>" % _xml_escape(object_id)
		+ "<BrowseFlag>BrowseDirectChildren</BrowseFlag>"
		+ "<Filter>*</Filter>"
		+ "<StartingIndex>%d</StartingIndex>" % start_index
		+ "<RequestedCount>%d</RequestedCount>" % requested_count
		+ "<SortCriteria></SortCriteria>"
		+ "</u:Browse>"
		+ "</s:Body>"
		+ "</s:Envelope>"
	)

static func _xml_escape(s: String) -> String:
	return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace("\"", "&quot;").replace("'", "&apos;")

static func _local_tag(raw_name: String) -> String:
	var idx := raw_name.rfind(":")
	return (raw_name.substr(idx + 1) if idx >= 0 else raw_name).to_lower()

static func _extract_url_origin(url: String) -> String:
	var scheme_end := url.find("://")
	if scheme_end < 0:
		return ""
	var slash := url.find("/", scheme_end + 3)
	if slash < 0:
		return url
	return url.left(slash)

static func _extract_url_host(url: String) -> String:
	var origin := _extract_url_origin(url)
	var scheme_end := origin.find("://")
	if scheme_end < 0:
		return ""
	var host_port := origin.substr(scheme_end + 3)
	var colon := host_port.rfind(":")
	return host_port.left(colon) if colon > 0 else host_port

static func resolve_relative_url(base_url: String, target_url: String) -> String:
	var t := target_url.strip_edges()
	if t.is_empty():
		return ""
	if t.begins_with("http://") or t.begins_with("https://"):
		return t
	var origin := _extract_url_origin(base_url)
	if origin.is_empty():
		return t
	if t.begins_with("/"):
		return origin + t
	var base_no_q := base_url.split("?")[0].split("#")[0]
	var last_slash := base_no_q.rfind("/")
	var scheme_end := base_no_q.find("://")
	if last_slash > scheme_end + 2:
		return base_no_q.left(last_slash + 1) + t
	return origin + "/" + t

static func parse_device_description(xml_str: String, location_url: String) -> Dictionary:
	var parser := XMLParser.new()
	if parser.open_buffer(xml_str.to_utf8_buffer()) != OK:
		return {}

	var url_base := ""
	var friendly_name := ""
	var manufacturer := ""
	var model_name := ""
	var udn := ""
	var cd_service_type := ""
	var cd_control_url := ""

	var in_service := false
	var cur_srv_type := ""
	var cur_ctrl_url := ""
	var cur_tag := ""
	var in_root_device := false
	var device_depth := 0

	while parser.read() == OK:
		var ntype := parser.get_node_type()
		if ntype == XMLParser.NODE_ELEMENT:
			var tag := _local_tag(parser.get_node_name())
			cur_tag = tag
			if tag == "device":
				device_depth += 1
				if device_depth == 1:
					in_root_device = true
			elif tag == "service":
				in_service = true
				cur_srv_type = ""
				cur_ctrl_url = ""
		elif ntype == XMLParser.NODE_ELEMENT_END:
			var tag := _local_tag(parser.get_node_name())
			if tag == "service":
				if "contentdirectory" in cur_srv_type.to_lower() and not cur_ctrl_url.is_empty():
					if cd_control_url.is_empty():
						cd_service_type = cur_srv_type
						cd_control_url = cur_ctrl_url
				in_service = false
			elif tag == "device":
				device_depth = maxi(0, device_depth - 1)
				if device_depth == 0:
					in_root_device = false
			cur_tag = ""
		elif ntype == XMLParser.NODE_TEXT:
			var txt := parser.get_node_data().strip_edges()
			if txt.is_empty():
				continue
			if in_service:
				if cur_tag == "servicetype":
					cur_srv_type = txt
				elif cur_tag == "controlurl":
					cur_ctrl_url = txt
			else:
				if cur_tag == "urlbase" and url_base.is_empty():
					url_base = txt
				elif in_root_device and device_depth == 1:
					if cur_tag == "friendlyname" and friendly_name.is_empty():
						friendly_name = txt
					elif cur_tag == "manufacturer" and manufacturer.is_empty():
						manufacturer = txt
					elif cur_tag == "modelname" and model_name.is_empty():
						model_name = txt
					elif cur_tag == "udn" and udn.is_empty():
						udn = txt

	if cd_control_url.is_empty():
		return {}

	var effective_base := url_base if not url_base.is_empty() else location_url
	var resolved_ctrl := resolve_relative_url(effective_base, cd_control_url)
	var host := _extract_url_host(location_url)
	if friendly_name.is_empty():
		friendly_name = model_name if not model_name.is_empty() else ("DLNA Server (%s)" % host)

	return {
		"name": friendly_name,
		"host": host,
		"manufacturer": manufacturer,
		"model": model_name,
		"udn": udn,
		"location": location_url,
		"service_type": cd_service_type if not cd_service_type.is_empty() else "urn:schemas-upnp-org:service:ContentDirectory:1",
		"control_url": resolved_ctrl,
	}

static func parse_browse_response(soap_xml: String) -> Dictionary:
	var parser := XMLParser.new()
	if parser.open_buffer(soap_xml.to_utf8_buffer()) != OK:
		return { "ok": false, "error": "Invalid SOAP XML", "items": [] }

	var didl_xml := ""
	var number_returned := 0
	var total_matches := 0
	var fault_string := ""
	var cur_tag := ""

	while parser.read() == OK:
		var ntype := parser.get_node_type()
		if ntype == XMLParser.NODE_ELEMENT:
			cur_tag = _local_tag(parser.get_node_name())
		elif ntype == XMLParser.NODE_ELEMENT_END:
			cur_tag = ""
		elif ntype == XMLParser.NODE_TEXT or ntype == XMLParser.NODE_CDATA:
			var txt := parser.get_node_data()
			if cur_tag == "result":
				didl_xml += txt
			elif cur_tag == "numberreturned":
				var s := txt.strip_edges()
				if s.is_valid_int():
					number_returned = int(s)
			elif cur_tag == "totalmatches":
				var s := txt.strip_edges()
				if s.is_valid_int():
					total_matches = int(s)
			elif cur_tag == "faultstring" or cur_tag == "errordescription":
				var s := txt.strip_edges()
				if not s.is_empty():
					fault_string = s

	if not fault_string.is_empty() and didl_xml.strip_edges().is_empty():
		return { "ok": false, "error": "DLNA Fault: " + fault_string, "items": [] }

	var items := parse_didl_lite(didl_xml)
	return {
		"ok": true,
		"items": items,
		"number_returned": number_returned,
		"total_matches": total_matches,
	}

static func parse_didl_lite(didl_xml: String) -> Array:
	var trimmed := didl_xml.strip_edges()
	if trimmed.is_empty():
		return []

	var parser := XMLParser.new()
	if parser.open_buffer(trimmed.to_utf8_buffer()) != OK:
		return []

	var results: Array = []
	var in_container := false
	var in_item := false
	var cur_tag := ""
	var cur_attrs: Dictionary = {}

	var entry_id := ""
	var entry_title := ""
	var entry_class := ""
	var entry_date := ""
	var entry_child_count := -1
	var entry_resources: Array = []
	var entry_sub_url := ""
	var entry_sub_name := ""

	while parser.read() == OK:
		var ntype := parser.get_node_type()
		if ntype == XMLParser.NODE_ELEMENT:
			var tag := _local_tag(parser.get_node_name())
			cur_tag = tag
			cur_attrs = _read_attrs(parser)
			var is_empty_elem := parser.is_empty()
			if tag == "container":
				in_container = true
				in_item = false
				entry_id = str(cur_attrs.get("id", ""))
				entry_title = ""
				entry_class = ""
				entry_date = ""
				var cc := str(cur_attrs.get("childcount", ""))
				entry_child_count = int(cc) if cc.is_valid_int() else -1
			elif tag == "item":
				in_item = true
				in_container = false
				entry_id = str(cur_attrs.get("id", ""))
				entry_title = ""
				entry_class = ""
				entry_date = ""
				entry_resources = []
				entry_sub_url = ""
				entry_sub_name = ""
			elif in_item and (tag == "captioninfoex" or tag == "captioninfo"):
				var sub_type := str(cur_attrs.get("type", "srt")).to_lower()
				if sub_type in SUB_EXTS:
					entry_sub_name = "subtitle." + sub_type
			if is_empty_elem:
				cur_tag = ""
				cur_attrs = {}
		elif ntype == XMLParser.NODE_TEXT or ntype == XMLParser.NODE_CDATA:
			var txt := parser.get_node_data().strip_edges()
			if txt.is_empty():
				continue
			if in_container:
				if cur_tag == "title":
					entry_title += txt
				elif cur_tag == "class":
					entry_class = txt
				elif cur_tag == "date" and entry_date.is_empty():
					entry_date = txt
			elif in_item:
				if cur_tag == "title":
					entry_title += txt
				elif cur_tag == "class":
					entry_class = txt
				elif cur_tag == "date" and entry_date.is_empty():
					entry_date = txt
				elif cur_tag == "res":
					if txt.begins_with("http://") or txt.begins_with("https://"):
						entry_resources.append({
							"url": txt,
							"protocol_info": str(cur_attrs.get("protocolinfo", "")),
							"size": _parse_int_attr(cur_attrs.get("size", "")),
							"duration": str(cur_attrs.get("duration", "")),
							"resolution": str(cur_attrs.get("resolution", "")),
						})
				elif cur_tag == "captioninfoex" or cur_tag == "captioninfo" or cur_tag == "subtitlefileuri":
					if (txt.begins_with("http://") or txt.begins_with("https://")) and entry_sub_url.is_empty():
						entry_sub_url = txt
						var sub_ext := _guess_ext_from_url(txt)
						if not sub_ext.is_empty():
							entry_sub_name = "subtitle." + sub_ext
						elif entry_sub_name.is_empty():
							entry_sub_name = "subtitle.srt"
		elif ntype == XMLParser.NODE_ELEMENT_END:
			var tag := _local_tag(parser.get_node_name())
			if tag == "container" and in_container:
				if not entry_id.is_empty():
					results.append({
						"is_dir": true,
						"object_id": entry_id,
						"name": entry_title if not entry_title.is_empty() else ("Folder " + entry_id),
						"child_count": entry_child_count,
						"mtime": _parse_iso_date_to_unix(entry_date),
					})
				in_container = false
			elif tag == "item" and in_item:
				var media_entry := _finalize_media_item(entry_id, entry_title, entry_class, entry_resources, entry_sub_url, entry_sub_name, _parse_iso_date_to_unix(entry_date))
				if not media_entry.is_empty():
					results.append(media_entry)
				in_item = false
			cur_tag = ""
			cur_attrs = {}

	return results

static func _read_attrs(parser: XMLParser) -> Dictionary:
	var out: Dictionary = {}
	var cnt := parser.get_attribute_count()
	for i in range(cnt):
		var k := _local_tag(parser.get_attribute_name(i))
		out[k] = parser.get_attribute_value(i)
	return out

static func _parse_int_attr(raw: Variant) -> int:
	var s := str(raw).strip_edges()
	return int(s) if s.is_valid_int() else 0

static func _guess_ext_from_url(url: String) -> String:
	var clean := url.split("?")[0].split("#")[0]
	return clean.get_extension().to_lower()

static func _extract_mime_from_protocol_info(proto: String) -> String:
	var parts := proto.split(":")
	if parts.size() >= 3:
		return parts[2].strip_edges().to_lower()
	return ""

static func _is_thumbnail_protocol(proto: String) -> bool:
	var up := proto.to_upper()
	return ("_TN" in up) or ("_SM" in up) or ("THUMB" in up)

static func _finalize_media_item(
	obj_id: String,
	title: String,
	upnp_class: String,
	resources: Array,
	sub_url: String,
	sub_name: String,
	mtime_unix: int = 0
) -> Dictionary:
	if resources.is_empty():
		return {}

	var cls_low := upnp_class.to_lower()
	var is_video_class := "videoitem" in cls_low
	var is_image_class := "imageitem" in cls_low or "photo" in cls_low
	var is_audio_class := "audioitem" in cls_low

	# Ignore pure audio items so the VR video/image browser stays focused and clean.
	if is_audio_class and not is_video_class and not is_image_class:
		return {}

	# Check if any <res> is an attached subtitle track (e.g. text/srt or .srt URL).
	var found_sub_url := sub_url
	var found_sub_name := sub_name
	var best_video: Dictionary = {}
	var best_video_score := -1
	var best_image: Dictionary = {}
	var best_image_score := -1

	for r in resources:
		var url: String = str(r.get("url", ""))
		var proto: String = str(r.get("protocol_info", ""))
		var mime := _extract_mime_from_protocol_info(proto)
		var ext := _guess_ext_from_url(url)
		var sz: int = int(r.get("size", 0))
		var is_thumb := _is_thumbnail_protocol(proto)

		# Subtitle resource inside <item>
		if mime in ["text/srt", "application/x-subrip", "text/vtt", "text/x-ssa", "text/x-ass"] or ext in SUB_EXTS:
			if found_sub_url.is_empty():
				found_sub_url = url
				found_sub_name = "subtitle." + (ext if ext in SUB_EXTS else "srt")
			continue

		var looks_video := mime.begins_with("video/") or ext in VIDEO_EXTS
		var looks_image := mime in ["image/jpeg", "image/jpg", "image/png", "image/heic", "image/heif"] or ext in IMAGE_EXTS

		# Unknown mime with videoItem class: treat non-thumbnail <res> as video.
		if not looks_video and not looks_image and is_video_class and not is_thumb and not mime.begins_with("image/"):
			looks_video = true
		if not looks_video and not looks_image and is_image_class and not is_thumb and not mime.begins_with("video/"):
			looks_image = true

		if looks_video:
			var score := 100
			if not is_thumb:
				score += 50
			if "DLNA.ORG_CI=0" in proto.to_upper() or "DLNA.ORG_CI" not in proto.to_upper():
				score += 30 # Prefer original (non-transcoded) stream
			if sz > 0:
				score += 20
			if not str(r.get("resolution", "")).is_empty():
				score += 10
			if score > best_video_score or (score == best_video_score and sz > int(best_video.get("size", 0))):
				best_video_score = score
				best_video = r
		elif looks_image:
			var score := 100
			if not is_thumb:
				score += 80
			if "_LRG" in proto.to_upper():
				score += 30
			if sz > 0:
				score += 20
			var res_pixels := _parse_resolution_pixels(str(r.get("resolution", "")))
			var best_pixels := _parse_resolution_pixels(str(best_image.get("resolution", "")))
			if score > best_image_score or (score == best_image_score and (res_pixels > best_pixels or sz > int(best_image.get("size", 0)))):
				best_image_score = score
				best_image = r

	var chosen: Dictionary = {}
	var is_image := false
	if is_image_class and not best_image.is_empty() and best_video.is_empty():
		chosen = best_image
		is_image = true
	elif not best_video.is_empty():
		chosen = best_video
		is_image = false
	elif not best_image.is_empty():
		chosen = best_image
		is_image = true
	else:
		return {}

	var chosen_url: String = str(chosen.get("url", ""))
	var chosen_proto: String = str(chosen.get("protocol_info", ""))
	var chosen_mime := _extract_mime_from_protocol_info(chosen_proto)
	var chosen_ext := _guess_ext_from_url(chosen_url)
	if is_image and chosen_ext.is_empty():
		if "heic" in chosen_mime or "heif" in chosen_mime:
			chosen_ext = "heic"
		elif "png" in chosen_mime:
			chosen_ext = "png"
		else:
			chosen_ext = "jpg"

	var display_name := title.strip_edges()
	if display_name.is_empty():
		display_name = chosen_url.split("?")[0].get_file().uri_decode()
	if display_name.is_empty():
		display_name = "Media " + obj_id

	return {
		"is_dir": false,
		"is_image": is_image,
		"object_id": obj_id,
		"name": display_name,
		"url": chosen_url,
		"ext": chosen_ext,
		"size": int(chosen.get("size", 0)),
		"mtime": mtime_unix,
		"duration": str(chosen.get("duration", "")),
		"resolution": str(chosen.get("resolution", "")),
		"subtitle_url": found_sub_url,
		"subtitle_name": found_sub_name,
	}

static func _parse_resolution_pixels(res_str: String) -> int:
	var low := res_str.strip_edges().to_lower()
	var parts := low.split("x")
	if parts.size() == 2 and parts[0].is_valid_int() and parts[1].is_valid_int():
		return int(parts[0]) * int(parts[1])
	return 0

static func _parse_iso_date_to_unix(raw: String) -> int:
	var s := raw.strip_edges()
	if s.is_empty():
		return 0
	var z_idx := s.find("Z")
	if z_idx > 0:
		s = s.left(z_idx)
	var dot_idx := s.find(".")
	if dot_idx > 0:
		s = s.left(dot_idx)
	var ts := int(Time.get_unix_time_from_datetime_string(s))
	return maxi(0, ts)
