extends RefCounted
class_name WinMediaBridge

## Native Windows filesystem & UNC SMB helper so Local Files, SMB browsing,
## and matching external subtitles work seamlessly on Windows OpenXR without Android APIs.

const VIDEO_EXTS := [
	"mp4", "m4v", "mkv", "mov", "webm", "avi",
	"ts", "m2ts", "mts", "flv", "wmv", "3gp", "mpg", "mpeg", "ogv"
]
const IMAGE_EXTS := ["jpg", "jpeg", "png"]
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

static func decode_image_bytes(bytes: PackedByteArray, ext_hint: String = "", max_dim: int = 8192) -> Dictionary:
	if bytes.is_empty():
		return {"ok": false, "error": "Empty image data"}
	var ext := ext_hint.strip_edges().to_lower()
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

static func load_image_from_path(path: String, max_dim: int = 8192, cancel_flag: Array = []) -> Dictionary:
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
	return decode_image_bytes(bytes, path.get_extension(), max_dim)

static func _file_size_bytes(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return 0
	var sz := f.get_length()
	f.close()
	return sz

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
					"size": 0
				})
			elif _is_sub_file(fname):
				sub_stems[fname.get_basename().to_lower()] = true
			elif _is_media_file(fname):
				vids.append({
					"name": fname,
					"path": full,
					"is_dir": false,
					"is_image": is_image_file(fname),
					"size": _file_size_bytes(full)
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
				dirs.append({"name": fname, "share": share, "path": child_rel, "is_dir": true, "size": 0})
			elif _is_sub_file(fname):
				sub_stems[fname.get_basename().to_lower()] = true
			elif _is_media_file(fname):
				var full_unc := build_unc_path(host, share, child_rel)
				vids.append({"name": fname, "share": share, "path": child_rel, "is_dir": false, "is_image": is_image_file(fname), "size": _file_size_bytes(full_unc)})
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
