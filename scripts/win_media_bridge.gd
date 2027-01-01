extends RefCounted
class_name WinMediaBridge

## Native Windows filesystem & UNC SMB helper so Local Files, SMB browsing,
## and matching external subtitles work seamlessly on Windows OpenXR without Android APIs.

const HeicSpatialParserScript := preload("res://scripts/heic_spatial_parser.gd")

const VIDEO_EXTS := [
	"mp4", "m4v", "mkv", "mov", "webm", "avi",
	"ts", "m2ts", "mts", "flv", "wmv", "3gp", "mpg", "mpeg", "ogv"
]
const IMAGE_EXTS := ["jpg", "jpeg", "png", "heic", "heif"]
const SUB_EXTS := ["srt", "ass", "ssa", "vtt"]

static func _is_video_file(name: String) -> bool:
	return name.get_extension().to_lower() in VIDEO_EXTS

static func is_image_file(name: String) -> bool:
	var clean := name.split("?")[0].split("#")[0]
	return clean.get_extension().to_lower() in IMAGE_EXTS

static func _is_media_file(name: String) -> bool:
	return _is_video_file(name) or is_image_file(name)

static func _is_sub_file(name: String) -> bool:
	return name.get_extension().to_lower() in SUB_EXTS

static func _unpack_wic_rgba(packed: PackedByteArray) -> Image:
	if packed.size() < 8:
		return null
	var w := int(packed[0]) | (int(packed[1]) << 8) | (int(packed[2]) << 16) | (int(packed[3]) << 24)
	var h := int(packed[4]) | (int(packed[5]) << 8) | (int(packed[6]) << 16) | (int(packed[7]) << 24)
	if w <= 0 or h <= 0 or packed.size() != 8 + w * h * 4:
		return null
	return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, packed.slice(8))

static func _decode_heic_via_wic(bytes: PackedByteArray, max_dim: int, win_player: Object) -> Dictionary:
	if win_player == null or not win_player.has_method("decode_wic_image"):
		return {"ok": false, "error": "HEIC decoding requires Windows WIC or Android."}
	var info := HeicSpatialParserScript.parse_spatial_info(bytes)
	if bool(info.get("is_spatial", false)):
		var per_eye_max := maxi(1024, int(max_dim / 2)) if max_dim > 0 else 4096
		var pitm_off := int(info.get("pitm_offset", -1))
		var pitm_sz := int(info.get("pitm_size", 0))
		var left_bytes := HeicSpatialParserScript.patch_pitm(bytes, pitm_off, pitm_sz, int(info.get("left_id", -1)))
		var right_bytes := HeicSpatialParserScript.patch_pitm(bytes, pitm_off, pitm_sz, int(info.get("right_id", -1)))
		var img_l := _unpack_wic_rgba(win_player.call("decode_wic_image", left_bytes, per_eye_max))
		var img_r := _unpack_wic_rgba(win_player.call("decode_wic_image", right_bytes, per_eye_max))
		if img_l != null and img_r != null:
			var w_l := img_l.get_width()
			var h_l := img_l.get_height()
			var w_r := img_r.get_width()
			var h_r := img_r.get_height()
			var out_w := w_l + w_r
			var out_h := maxi(h_l, h_r)
			var sbs := Image.create(out_w, out_h, false, Image.FORMAT_RGBA8)
			sbs.fill(Color(0, 0, 0, 1))
			sbs.blit_rect(img_l, Rect2i(0, 0, w_l, h_l), Vector2i(0, int((out_h - h_l) / 2)))
			sbs.blit_rect(img_r, Rect2i(0, 0, w_r, h_r), Vector2i(w_l, int((out_h - h_r) / 2)))
			return {"ok": true, "image": sbs, "width": out_w, "height": out_h, "format": "HEIC Spatial", "is_spatial": true}

	# Regular 2D HEIC or fallback to primary view
	var raw_2d: PackedByteArray = win_player.call("decode_wic_image", bytes, max_dim)
	var img_2d := _unpack_wic_rgba(raw_2d)
	if img_2d == null:
		var err_str := str(win_player.call("get_wic_last_error")) if win_player.has_method("get_wic_last_error") else ""
		return {"ok": false, "error": err_str if not err_str.is_empty() else "Failed to decode HEIC image via Windows WIC."}
	return {"ok": true, "image": img_2d, "width": img_2d.get_width(), "height": img_2d.get_height(), "format": "HEIC", "is_spatial": false}

static func decode_image_bytes(bytes: PackedByteArray, ext_hint: String = "", max_dim: int = 8192, win_player: Object = null) -> Dictionary:
	if bytes.is_empty():
		return {"ok": false, "error": "Empty image data"}
	var ext := ext_hint.strip_edges().to_lower()
	if HeicSpatialParserScript.is_heic_bytes(bytes, ext):
		return _decode_heic_via_wic(bytes, max_dim, win_player)
	var img := Image.new()
	var err := ERR_FILE_UNRECOGNIZED
	var fmt := "IMG"
	var is_png_magic := bytes.size() >= 8 and bytes[0] == 0x89 and bytes[1] == 0x50 and bytes[2] == 0x4E and bytes[3] == 0x47
	var is_jpg_magic := bytes.size() >= 3 and bytes[0] == 0xFF and bytes[1] == 0xD8 and bytes[2] == 0xFF
	if is_png_magic or ext == "png":
		err = img.load_png_from_buffer(bytes)
		fmt = "PNG"
	if err != OK and (is_jpg_magic or ext == "jpg" or ext == "jpeg"):
		err = img.load_jpg_from_buffer(bytes)
		fmt = "JPG"
	if err != OK:
		err = img.load_png_from_buffer(bytes)
		if err == OK:
			fmt = "PNG"
		else:
			err = img.load_jpg_from_buffer(bytes)
			if err == OK:
				fmt = "JPG"
	if err != OK or img.is_empty():
		return {"ok": false, "error": "Unsupported or corrupted image file"}
	var w := img.get_width()
	var h := img.get_height()
	if max_dim > 0 and maxi(w, h) > max_dim:
		var sc := float(max_dim) / float(maxi(w, h))
		var tw := maxi(2, int(round(w * sc)))
		var th := maxi(2, int(round(h * sc)))
		img.resize(tw, th, Image.INTERPOLATE_LANCZOS)
		w = tw
		h = th
	if img.get_format() != Image.FORMAT_RGBA8 and img.get_format() != Image.FORMAT_RGB8:
		img.convert(Image.FORMAT_RGBA8)
	return {"ok": true, "image": img, "width": w, "height": h, "format": fmt}

static func load_image_from_path(path: String, max_dim: int = 8192, cancel_flag: Array = [], win_player: Object = null) -> Dictionary:
	if path.is_empty():
		return {"ok": false, "error": "Empty image path"}
	if path.begins_with("\\\\"):
		var unc_host := _extract_unc_host(path)
		if not unc_host.is_empty() and not _check_smb_reachable(unc_host, 2500, cancel_flag):
			return {"ok": false, "error": "Cannot reach SMB server %s (timed out)." % unc_host}
	if not cancel_flag.is_empty() and bool(cancel_flag[0]):
		return {"ok": false, "error": "Canceled"}
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		return {"ok": false, "error": "Failed to read image file: " + path}
	return decode_image_bytes(bytes, path.get_extension(), max_dim, win_player)

static func _file_size_bytes(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return 0
	var sz := f.get_length()
	f.close()
	return sz

static func _modified_time_sec(path: String) -> int:
	return int(FileAccess.get_modified_time(path))

static func normalize_local_dir(dir_path: String) -> String:
	var p := dir_path.strip_edges().replace("\\", "/")
	while p.length() > 3 and p.ends_with("/"):
		p = p.left(p.length() - 1)
	if p.length() == 2 and p[1] == ":":
		p += "/"
	return p

static func parent_local_dir(dir_path: String) -> String:
	var p := normalize_local_dir(dir_path)
	if p.is_empty():
		return ""
	# Already at Windows drive root (e.g. "C:/")
	if p.length() <= 3 and p.ends_with(":/"):
		return ""
	var slash := p.rfind("/")
	if slash < 0:
		return ""
	var par := p.left(slash)
	if par.length() == 2 and par[1] == ":":
		par += "/"
	return par

static func list_drives() -> Array:
	var drives: Array = []
	var seen: Dictionary = {}
	var cnt := DirAccess.get_drive_count()
	for i in range(cnt):
		var raw := DirAccess.get_drive_name(i).strip_edges()
		if raw.is_empty():
			continue
		var norm := normalize_local_dir(raw)
		var key := norm.to_lower()
		if seen.has(key):
			continue
		if not DirAccess.dir_exists_absolute(norm):
			continue
		seen[key] = true
		var label := norm.replace("/", "\\")
		drives.append({
			"name": label,
			"path": norm
		})
	drives.sort_custom(func(a, b): return str(a["name"]).to_lower() < str(b["name"]).to_lower())
	return drives

static func list_local_directory(dir_path: String) -> Dictionary:
	var clean := normalize_local_dir(dir_path)
	if clean.is_empty() or not DirAccess.dir_exists_absolute(clean):
		return {"ok": false, "dir": clean, "error": "Folder not accessible: " + clean.replace("/", "\\")}
	var da := DirAccess.open(clean)
	if da == null:
		return {"ok": false, "dir": clean, "error": "Cannot open folder: " + clean.replace("/", "\\")}
	da.include_hidden = false
	da.include_navigational = false
	var dirs: Array = []
	var vids: Array = []
	var sub_stems: Dictionary = {}
	da.list_dir_begin()
	var fname := da.get_next()
	while not fname.is_empty():
		var fl := fname.to_lower()
		if not fname.begins_with(".") and not fname.begins_with("$") and fl != "system volume information":
			var full := clean + fname if clean.ends_with("/") else (clean + "/" + fname)
			if da.current_is_dir():
				dirs.append({
					"name": fname,
					"path": full,
					"is_dir": true,
					"size": 0,
					"mtime": _modified_time_sec(full)
				})
			elif _is_sub_file(fname):
				sub_stems[fname.get_basename().to_lower()] = true
			elif _is_media_file(fname):
				vids.append({
					"name": fname,
					"path": full,
					"is_dir": false,
					"is_image": is_image_file(fname),
					"size": _file_size_bytes(full),
					"mtime": _modified_time_sec(full)
				})
		fname = da.get_next()
	da.list_dir_end()
	for v in vids:
		v["has_sub"] = (not bool(v["is_image"])) and sub_stems.has(str(v["name"]).get_basename().to_lower())
	dirs.sort_custom(func(a, b): return str(a["name"]).to_lower() < str(b["name"]).to_lower())
	vids.sort_custom(func(a, b): return str(a["name"]).to_lower() < str(b["name"]).to_lower())
	var all_items: Array = []
	all_items.append_array(dirs)
	all_items.append_array(vids)
	return {
		"ok": true,
		"dir": clean,
		"display_dir": clean.replace("/", "\\"),
		"parent": parent_local_dir(clean),
		"items": all_items
	}

static func scan_local_videos() -> Array:
	var results: Array = []
	var seen: Dictionary = {}
	var roots: Array[Dictionary] = []
	var user_prof := OS.get_environment("USERPROFILE")
	if not user_prof.is_empty():
		roots.append({"label": "Videos", "dir": user_prof.path_join("Videos")})
		roots.append({"label": "Pictures", "dir": user_prof.path_join("Pictures")})
		roots.append({"label": "Downloads", "dir": user_prof.path_join("Downloads")})
		roots.append({"label": "Desktop", "dir": user_prof.path_join("Desktop")})
	var sys_vids := OS.get_system_dir(OS.SYSTEM_DIR_MOVIES)
	if not sys_vids.is_empty():
		roots.append({"label": "Videos", "dir": sys_vids})

	for r in roots:
		var dir_path := str(r["dir"])
		if DirAccess.dir_exists_absolute(dir_path):
			_scan_dir_recursive(dir_path, str(r["label"]), 0, 2, seen, results)
	return results

static func _scan_dir_recursive(dir_path: String, folder_label: String, depth: int, max_depth: int, seen: Dictionary, out: Array) -> void:
	var da := DirAccess.open(dir_path)
	if da == null:
		return
	da.list_dir_begin()
	var fname := da.get_next()
	while not fname.is_empty():
		if not fname.begins_with("."):
			var full := dir_path.path_join(fname)
			if da.current_is_dir():
				if depth < max_depth:
					_scan_dir_recursive(full, folder_label + "/" + fname, depth + 1, max_depth, seen, out)
			elif _is_media_file(fname):
				var key := full.to_lower()
				if not seen.has(key):
					seen[key] = true
					out.append({
						"name": fname,
						"path": full,
						"file_path": full,
						"folder": folder_label,
						"is_image": is_image_file(fname),
						"size": _file_size_bytes(full),
						"duration_ms": 0
					})
		fname = da.get_next()
	da.list_dir_end()

static func list_folder_subtitles(folder_path: String, source_tag: String, share_name: String = "", cancel_flag: Array = []) -> Dictionary:
	if folder_path.is_empty():
		return {"ok": false, "source": source_tag, "error": "Folder not accessible: " + folder_path}
	if folder_path.begins_with("\\\\"):
		var unc_host := _extract_unc_host(folder_path)
		if not unc_host.is_empty() and not _check_smb_reachable(unc_host, 2500, cancel_flag):
			return {"ok": false, "source": source_tag, "error": "Cannot reach SMB server %s (timed out)." % unc_host}
	if not DirAccess.dir_exists_absolute(folder_path):
		return {"ok": false, "source": source_tag, "error": "Folder not accessible: " + folder_path}
	var da := DirAccess.open(folder_path)
	if da == null:
		return {"ok": false, "source": source_tag, "error": "Cannot open folder: " + folder_path}
	var items: Array = []
	da.list_dir_begin()
	var fname := da.get_next()
	while not fname.is_empty():
		if not fname.begins_with(".") and not da.current_is_dir() and _is_sub_file(fname):
			items.append({
				"name": fname,
				"path": folder_path.path_join(fname),
				"share": share_name,
				"source": source_tag
			})
		fname = da.get_next()
	da.list_dir_end()
	items.sort_custom(func(a, b): return str(a.get("name", "")).to_lower() < str(b.get("name", "")).to_lower())
	return {"ok": true, "source": source_tag, "dir": folder_path, "items": items}

static func find_matching_subtitle(video_path: String, cancel_flag: Array = []) -> Dictionary:
	if video_path.is_empty():
		return {}
	var dir_path := video_path.get_base_dir()
	var stem := video_path.get_file().get_basename().to_lower()
	if dir_path.is_empty() or stem.is_empty():
		return {}
	if dir_path.begins_with("\\\\"):
		var unc_host := _extract_unc_host(dir_path)
		if not unc_host.is_empty() and not _check_smb_reachable(unc_host, 1500, cancel_flag):
			return {}
	var da := DirAccess.open(dir_path)
	if da == null:
		return {}
	da.list_dir_begin()
	var fname := da.get_next()
	var best_path := ""
	var best_name := ""
	while not fname.is_empty():
		if not da.current_is_dir() and _is_sub_file(fname):
			if fname.get_basename().to_lower() == stem:
				best_path = dir_path.path_join(fname)
				best_name = fname
				break
		fname = da.get_next()
	da.list_dir_end()
	if best_path.is_empty():
		return {}
	return {"path": best_path, "name": best_name}

static func read_text_file(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"ok": false, "error": "Failed to read file: " + path}
	var text := f.get_as_text()
	f.close()
	return {"ok": true, "content": text}

static func _parse_smb_target(server_input: String, share_in: String, rel_in: String) -> Dictionary:
	var cleaned := server_input.strip_edges().replace("\\", "/")
	if cleaned.begins_with("smb://"):
		cleaned = cleaned.substr(6)
	while cleaned.begins_with("/"):
		cleaned = cleaned.substr(1)
	var parts := cleaned.split("/", false)
	var host := parts[0] if parts.size() > 0 else ""
	var share := share_in.strip_edges()
	var rel := rel_in.strip_edges().replace("\\", "/")
	if share.is_empty() and parts.size() > 1:
		share = parts[1]
		if parts.size() > 2:
			var extra := "/".join(parts.slice(2))
			rel = extra if rel.is_empty() else (extra + "/" + rel)
	while rel.begins_with("/"):
		rel = rel.substr(1)
	while rel.ends_with("/"):
		rel = rel.left(rel.length() - 1)
	return {"host": host, "share": share, "path": rel}

static func build_unc_path(host: String, share: String, rel_path: String) -> String:
	var p := "\\\\" + host + "\\" + share
	var clean_rel := rel_path.replace("/", "\\").strip_edges()
	while clean_rel.begins_with("\\"):
		clean_rel = clean_rel.substr(1)
	if not clean_rel.is_empty():
		p += "\\" + clean_rel
	return p

static func _extract_unc_host(unc_path: String) -> String:
	var s := unc_path.replace("/", "\\").strip_edges()
	while s.begins_with("\\"):
		s = s.substr(1)
	var slash := s.find("\\")
	return s if slash < 0 else s.left(slash)

static func _check_smb_reachable(host: String, timeout_ms: int = 2500, cancel_flag: Array = []) -> bool:
	var h := host.strip_edges()
	if h.is_empty():
		return false
	var peer := StreamPeerTCP.new()
	var err := peer.connect_to_host(h, 445)
	if err != OK:
		return false
	var deadline := Time.get_ticks_msec() + timeout_ms
	while Time.get_ticks_msec() < deadline:
		if not cancel_flag.is_empty() and bool(cancel_flag[0]):
			peer.disconnect_from_host()
			return false
		peer.poll()
		var st := peer.get_status()
		if st == StreamPeerTCP.STATUS_CONNECTED:
			peer.disconnect_from_host()
			return true
		if st == StreamPeerTCP.STATUS_ERROR or st == StreamPeerTCP.STATUS_NONE:
			return false
		OS.delay_msec(25)
	peer.disconnect_from_host()
	return false

static func _authenticate_unc(host: String, share: String, username: String, password: String) -> void:
	if username.strip_edges().is_empty():
		return
	var target := "\\\\%s\\%s" % [host, share if not share.is_empty() else "IPC$"]
	var args := PackedStringArray(["use", target])
	if not password.is_empty():
		args.append(password)
	else:
		args.append("")
	args.append("/user:" + username.strip_edges())
	args.append("/persistent:no")
	var out: Array = []
	OS.execute("net", args, out, true, false)

static func smb_list(server_input: String, username: String, password: String, share_in: String = "", rel_in: String = "", cancel_flag: Array = []) -> Dictionary:
	var parsed := _parse_smb_target(server_input, share_in, rel_in)
	var host: String = parsed["host"]
	var share: String = parsed["share"]
	var rel: String = parsed["path"]
	if host.is_empty():
		return {"ok": false, "error": "Please enter a valid SMB server IP or hostname."}

	if not _check_smb_reachable(host, 2500, cancel_flag):
		return {"ok": false, "error": "Cannot reach SMB server %s (port 445 timed out)." % host}

	_authenticate_unc(host, share, username, password)

	if share.is_empty():
		# List available shares on host using `net view \\host`
		var out: Array = []
		var rc := OS.execute("net", PackedStringArray(["view", "\\\\" + host]), out, true, false)
		var combined := "\n".join(out)
		var items: Array = []
		for raw_ln in combined.split("\n"):
			var ln := raw_ln.strip_edges()
			if ln.is_empty() or ln.begins_with("-") or ln.begins_with("Share name") or ln.begins_with("Shared resources"):
				continue
			if " Disk" in ln or "\tDisk" in ln:
				var idx := ln.find(" Disk")
				if idx < 0:
					idx = ln.find("\tDisk")
				var sh_name := ln.left(idx).strip_edges()
				if not sh_name.is_empty() and not sh_name.ends_with("$"):
					items.append({
						"name": sh_name,
						"share": sh_name,
						"path": "",
						"is_dir": true,
						"size": 0
					})
		if items.is_empty() and rc != 0:
			return {"ok": false, "error": "Could not enumerate shares on \\\\%s. Try entering %s/ShareName directly." % [host, host]}
		return {"ok": true, "host": host, "share": "", "path": "", "items": items}

	var unc_dir := build_unc_path(host, share, rel)
	var da := DirAccess.open(unc_dir)
	if da == null:
		return {"ok": false, "error": "Cannot open SMB path: " + unc_dir}

	var dirs: Array = []
	var vids: Array = []
	var sub_stems: Dictionary = {}
	da.list_dir_begin()
	var fname := da.get_next()
	while not fname.is_empty():
		if not fname.begins_with("."):
			var child_rel := fname if rel.is_empty() else (rel + "/" + fname)
			if da.current_is_dir():
				var full_unc_d := build_unc_path(host, share, child_rel)
				dirs.append({"name": fname, "share": share, "path": child_rel, "is_dir": true, "size": 0, "mtime": _modified_time_sec(full_unc_d)})
			elif _is_sub_file(fname):
				sub_stems[fname.get_basename().to_lower()] = true
			elif _is_media_file(fname):
				var full_unc := build_unc_path(host, share, child_rel)
				vids.append({"name": fname, "share": share, "path": child_rel, "is_dir": false, "is_image": is_image_file(fname), "size": _file_size_bytes(full_unc), "mtime": _modified_time_sec(full_unc)})
		fname = da.get_next()
	da.list_dir_end()
	for v in vids:
		v["has_sub"] = (not bool(v["is_image"])) and sub_stems.has(str(v["name"]).get_basename().to_lower())
	dirs.sort_custom(func(a, b): return str(a["name"]).to_lower() < str(b["name"]).to_lower())
	vids.sort_custom(func(a, b): return str(a["name"]).to_lower() < str(b["name"]).to_lower())
	var all_items: Array = []
	all_items.append_array(dirs)
	all_items.append_array(vids)
	return {"ok": true, "host": host, "share": share, "path": rel, "items": all_items}

# --- RECURSIVE SEARCH (LOCAL & SMB) ---

static func search_local_directory(
	base_dir: String,
	query: String,
	include_images: bool = true,
	cancel_flag: Array = [],
	max_results: int = 200,
	max_depth: int = 8
) -> Dictionary:
	var q := query.strip_edges().to_lower()
	var clean := normalize_local_dir(base_dir)
	if clean.is_empty() or not DirAccess.dir_exists_absolute(clean):
		return {"ok": false, "source": "local", "query": query, "error": "Folder not accessible: " + clean.replace("/", "\\"), "items": []}
	if q.is_empty():
		return {"ok": true, "source": "local", "query": query, "items": [], "truncated": false}
	var out: Array = []
	var state := {"truncated": false}
	_search_local_rec(clean, clean, "", q, include_images, 0, max_depth, max_results, cancel_flag, out, state)
	out.sort_custom(func(a, b): return str(a.get("name", "")).to_lower() < str(b.get("name", "")).to_lower())
	return {
		"ok": true,
		"source": "local",
		"query": query,
		"base_dir": clean,
		"items": out,
		"truncated": bool(state["truncated"])
	}

static func _search_local_rec(
	root_dir: String,
	cur_dir: String,
	rel_folder: String,
	q_lower: String,
	include_images: bool,
	depth: int,
	max_depth: int,
	max_results: int,
	cancel_flag: Array,
	out: Array,
	state: Dictionary
) -> void:
	if out.size() >= max_results:
		state["truncated"] = true
		return
	if not cancel_flag.is_empty() and bool(cancel_flag[0]):
		return
	var da := DirAccess.open(cur_dir)
	if da == null:
		return
	da.include_hidden = false
	da.include_navigational = false
	var subdirs: Array[Dictionary] = []
	da.list_dir_begin()
	var fname := da.get_next()
	while not fname.is_empty():
		if not cancel_flag.is_empty() and bool(cancel_flag[0]):
			break
		var fl := fname.to_lower()
		if not fname.begins_with(".") and not fname.begins_with("$") and fl != "system volume information":
			var full := cur_dir + fname if cur_dir.ends_with("/") else (cur_dir + "/" + fname)
			if da.current_is_dir():
				if depth < max_depth:
					var sub_rel := fname if rel_folder.is_empty() else (rel_folder + "/" + fname)
					subdirs.append({"dir": full, "rel": sub_rel})
			else:
				var is_img := is_image_file(fname)
				var is_vid := _is_video_file(fname)
				if (is_vid or (include_images and is_img)) and fl.find(q_lower) >= 0:
					out.append({
						"name": fname,
						"path": full,
						"uri": full,
						"file_path": full,
						"dir": cur_dir,
						"display_dir": cur_dir.replace("/", "\\"),
						"rel_folder": rel_folder,
						"is_image": is_img,
						"size": _file_size_bytes(full),
					})
					if out.size() >= max_results:
						state["truncated"] = true
						break
		fname = da.get_next()
	da.list_dir_end()
	for sd in subdirs:
		if out.size() >= max_results or (not cancel_flag.is_empty() and bool(cancel_flag[0])):
			break
		_search_local_rec(root_dir, str(sd["dir"]), str(sd["rel"]), q_lower, include_images, depth + 1, max_depth, max_results, cancel_flag, out, state)

static func smb_search(
	server_input: String,
	username: String,
	password: String,
	share_in: String,
	rel_in: String,
	query: String,
	include_images: bool = true,
	cancel_flag: Array = [],
	max_results: int = 200,
	max_depth: int = 8
) -> Dictionary:
	var q := query.strip_edges().to_lower()
	var parsed := _parse_smb_target(server_input, share_in, rel_in)
	var host: String = parsed["host"]
	var share: String = parsed["share"]
	var rel: String = parsed["path"]
	if host.is_empty() or share.is_empty():
		return {"ok": false, "source": "smb", "query": query, "error": "Open an SMB share first before searching.", "items": []}
	if q.is_empty():
		return {"ok": true, "source": "smb", "query": query, "items": [], "truncated": false}
	if not _check_smb_reachable(host, 2500, cancel_flag):
		return {"ok": false, "source": "smb", "query": query, "error": "Cannot reach SMB server %s (timed out)." % host, "items": []}
	_authenticate_unc(host, share, username, password)
	var out: Array = []
	var state := {"truncated": false}
	_search_smb_rec(host, share, rel, "", q, include_images, 0, max_depth, max_results, cancel_flag, out, state)
	out.sort_custom(func(a, b): return str(a.get("name", "")).to_lower() < str(b.get("name", "")).to_lower())
	return {
		"ok": true,
		"source": "smb",
		"host": host,
		"share": share,
		"query": query,
		"items": out,
		"truncated": bool(state["truncated"])
	}

static func _search_smb_rec(
	host: String,
	share: String,
	cur_rel: String,
	rel_from_start: String,
	q_lower: String,
	include_images: bool,
	depth: int,
	max_depth: int,
	max_results: int,
	cancel_flag: Array,
	out: Array,
	state: Dictionary
) -> void:
	if out.size() >= max_results or (not cancel_flag.is_empty() and bool(cancel_flag[0])):
		if out.size() >= max_results:
			state["truncated"] = true
		return
	var unc_dir := build_unc_path(host, share, cur_rel)
	var da := DirAccess.open(unc_dir)
	if da == null:
		return
	da.include_hidden = false
	da.include_navigational = false
	var subdirs: Array[Dictionary] = []
	da.list_dir_begin()
	var fname := da.get_next()
	while not fname.is_empty():
		if not cancel_flag.is_empty() and bool(cancel_flag[0]):
			break
		if not fname.begins_with("."):
			var child_rel := fname if cur_rel.is_empty() else (cur_rel + "/" + fname)
			if da.current_is_dir():
				if depth < max_depth:
					var sub_disp := fname if rel_from_start.is_empty() else (rel_from_start + "/" + fname)
					subdirs.append({"rel": child_rel, "disp": sub_disp})
			else:
				var is_img := is_image_file(fname)
				var is_vid := _is_video_file(fname)
				if (is_vid or (include_images and is_img)) and fname.to_lower().find(q_lower) >= 0:
					var full_unc := build_unc_path(host, share, child_rel)
					out.append({
						"name": fname,
						"host": host,
						"share": share,
						"path": child_rel,
						"parent_rel": cur_rel,
						"rel_folder": rel_from_start,
						"is_image": is_img,
						"size": _file_size_bytes(full_unc),
					})
					if out.size() >= max_results:
						state["truncated"] = true
						break
		fname = da.get_next()
	da.list_dir_end()
	for sd in subdirs:
		if out.size() >= max_results or (not cancel_flag.is_empty() and bool(cancel_flag[0])):
			break
		_search_smb_rec(host, share, str(sd["rel"]), str(sd["disp"]), q_lower, include_images, depth + 1, max_depth, max_results, cancel_flag, out, state)

# --- FILE OPERATIONS: DELETE / COPY / MOVE (LOCAL & SMB UNC) ---

static func _norm_cmp_path(p: String) -> String:
	var s := p.replace("\\", "/").strip_edges()
	while s.length() > 3 and s.ends_with("/"):
		s = s.left(s.length() - 1)
	return s.to_lower()

static func _join_fs_path(dir_path: String, child_name: String) -> String:
	if dir_path.begins_with("\\\\"):
		var clean := dir_path
		while clean.ends_with("\\"):
			clean = clean.left(clean.length() - 1)
		return clean + "\\" + child_name
	return dir_path + child_name if dir_path.ends_with("/") else (dir_path + "/" + child_name)

static func _unique_dest_path(dest_dir: String, base_name: String, is_dir: bool) -> String:
	var cand := _join_fs_path(dest_dir, base_name)
	if not FileAccess.file_exists(cand) and not DirAccess.dir_exists_absolute(cand):
		return cand
	var stem := base_name if is_dir else base_name.get_basename()
	var ext := "" if is_dir else base_name.get_extension()
	for idx in range(1, 1000):
		var alt_name := ("%s (%d)" % [stem, idx]) if ext.is_empty() else ("%s (%d).%s" % [stem, idx, ext])
		var alt := _join_fs_path(dest_dir, alt_name)
		if not FileAccess.file_exists(alt) and not DirAccess.dir_exists_absolute(alt):
			return alt
	return cand

static func _delete_recursive(abs_path: String, cancel_flag: Array = []) -> bool:
	if not cancel_flag.is_empty() and bool(cancel_flag[0]):
		return false
	if DirAccess.dir_exists_absolute(abs_path):
		var da := DirAccess.open(abs_path)
		if da == null:
			return false
		da.include_hidden = true
		da.include_navigational = false
		var children: Array[String] = []
		da.list_dir_begin()
		var fname := da.get_next()
		while not fname.is_empty():
			children.append(_join_fs_path(abs_path, fname))
			fname = da.get_next()
		da.list_dir_end()
		for ch in children:
			if not _delete_recursive(ch, cancel_flag):
				return false
		return DirAccess.remove_absolute(abs_path) == OK
	if FileAccess.file_exists(abs_path):
		return DirAccess.remove_absolute(abs_path) == OK
	return false

static func _copy_file_chunked(src: String, dst: String, cancel_flag: Array = []) -> bool:
	var fin := FileAccess.open(src, FileAccess.READ)
	if fin == null:
		return false
	var fout := FileAccess.open(dst, FileAccess.WRITE)
	if fout == null:
		fin.close()
		return false
	const CHUNK := 1024 * 1024
	var ok := true
	while not fin.eof_reached():
		if not cancel_flag.is_empty() and bool(cancel_flag[0]):
			ok = false
			break
		var buf := fin.get_buffer(CHUNK)
		if not buf.is_empty():
			fout.store_buffer(buf)
			if fout.get_error() != OK:
				ok = false
				break
	fin.close()
	fout.close()
	if not ok:
		DirAccess.remove_absolute(dst)
	return ok

static func _copy_recursive(src: String, dst: String, cancel_flag: Array = []) -> bool:
	if not cancel_flag.is_empty() and bool(cancel_flag[0]):
		return false
	var s_cmp := _norm_cmp_path(src)
	var d_cmp := _norm_cmp_path(dst)
	if d_cmp == s_cmp or d_cmp.begins_with(s_cmp + "/"):
		return false
	if DirAccess.dir_exists_absolute(src):
		if DirAccess.make_dir_recursive_absolute(dst) != OK:
			return false
		var da := DirAccess.open(src)
		if da == null:
			return false
		da.include_hidden = true
		da.include_navigational = false
		var entries: Array[String] = []
		da.list_dir_begin()
		var fname := da.get_next()
		while not fname.is_empty():
			entries.append(fname)
			fname = da.get_next()
		da.list_dir_end()
		for fname_i in entries:
			if not _copy_recursive(_join_fs_path(src, fname_i), _join_fs_path(dst, fname_i), cancel_flag):
				return false
		return true
	if FileAccess.file_exists(src):
		return _copy_file_chunked(src, dst, cancel_flag)
	return false

static func _move_entry(src: String, dst: String, cancel_flag: Array = []) -> bool:
	var s_cmp := _norm_cmp_path(src)
	var d_cmp := _norm_cmp_path(dst)
	if d_cmp == s_cmp or d_cmp.begins_with(s_cmp + "/"):
		return false
	if DirAccess.rename_absolute(src, dst) == OK:
		return true
	if _copy_recursive(src, dst, cancel_flag):
		return _delete_recursive(src, cancel_flag)
	return false

static func run_fs_file_op(op: String, source_tag: String, items: Array, dest_dir: String = "", cancel_flag: Array = []) -> Dictionary:
	var action := op.strip_edges().to_lower()
	var succeeded := 0
	var failed: Array[String] = []
	for entry in items:
		if not cancel_flag.is_empty() and bool(cancel_flag[0]):
			return {"ok": false, "op": action, "source": source_tag, "count": succeeded, "error": "Canceled"}
		if not (entry is Dictionary):
			continue
		var d: Dictionary = entry
		var src := str(d.get("path", "")).strip_edges()
		var nm := str(d.get("name", src.get_file())).strip_edges()
		var is_dir := bool(d.get("is_dir", false)) or DirAccess.dir_exists_absolute(src)
		if src.is_empty():
			continue
		var ok := false
		if action == "delete":
			ok = _delete_recursive(src, cancel_flag)
		elif action == "copy":
			if dest_dir.is_empty():
				failed.append(nm)
				continue
			var dst := _unique_dest_path(dest_dir, nm, is_dir)
			ok = _copy_recursive(src, dst, cancel_flag)
		elif action == "move":
			if dest_dir.is_empty():
				failed.append(nm)
				continue
			var dst_cmp := _norm_cmp_path(_join_fs_path(dest_dir, nm))
			if dst_cmp == _norm_cmp_path(src):
				succeeded += 1
				continue
			var dst_m := _unique_dest_path(dest_dir, nm, is_dir)
			ok = _move_entry(src, dst_m, cancel_flag)
		if ok:
			succeeded += 1
		else:
			failed.append(nm)
	if not failed.is_empty():
		var err_msg := "Failed on %d item(s): %s" % [failed.size(), ", ".join(failed.slice(0, 3))]
		return {"ok": succeeded > 0 and failed.is_empty(), "op": action, "source": source_tag, "count": succeeded, "failed": failed.size(), "error": err_msg}
	return {"ok": true, "op": action, "source": source_tag, "count": succeeded, "failed": 0, "error": ""}

static func smb_file_op(
	op: String,
	server_input: String,
	username: String,
	password: String,
	items: Array,
	dest_share: String = "",
	dest_rel: String = "",
	cancel_flag: Array = []
) -> Dictionary:
	var parsed := _parse_smb_target(server_input, dest_share, dest_rel)
	var host: String = parsed["host"]
	if host.is_empty():
		return {"ok": false, "op": op, "source": "smb", "count": 0, "error": "Invalid SMB host"}
	if not _check_smb_reachable(host, 2500, cancel_flag):
		return {"ok": false, "op": op, "source": "smb", "count": 0, "error": "Cannot reach SMB server %s" % host}
	_authenticate_unc(host, dest_share, username, password)
	var unc_items: Array = []
	for entry in items:
		if not (entry is Dictionary):
			continue
		var d: Dictionary = entry
		var sh := str(d.get("share", dest_share))
		var rp := str(d.get("path", ""))
		if sh.is_empty() or rp.is_empty():
			continue
		_authenticate_unc(host, sh, username, password)
		unc_items.append({
			"name": str(d.get("name", rp.get_file())),
			"path": build_unc_path(host, sh, rp),
			"is_dir": bool(d.get("is_dir", false)),
		})
	var dest_unc := build_unc_path(host, dest_share, dest_rel) if not dest_share.is_empty() else ""
	return run_fs_file_op(op, "smb", unc_items, dest_unc, cancel_flag)
