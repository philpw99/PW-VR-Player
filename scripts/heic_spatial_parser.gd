extends RefCounted
class_name HeicSpatialParser

## Pure-GDScript ISO/IEC 23008-12 (HEIF / Apple Spatial Photo) box parser & `pitm` patcher.
## Parses `meta` -> `pitm`, `grpl` -> `ster`, and `iprp` -> `ipco` (`stri`) + `ipma`
## so both eyes of an Apple Spatial Photo (.heic / .heif) can be decoded independently
## using native OS decoders (Win32 WIC on Windows; Android ImageDecoder on Quest/Pico/AndroidXR).

const HEIC_BRANDS := ["heic", "heix", "hevc", "hevx", "mif1", "msf1", "heim", "heis"]

static func is_heic_ext(ext: String) -> bool:
	var e := ext.strip_edges().to_lower()
	return e == "heic" or e == "heif"

static func is_heic_bytes(bytes: PackedByteArray, ext_hint: String = "") -> bool:
	if bytes.size() >= 12 and _read_fourcc(bytes, 4) == "ftyp":
		var major := _read_fourcc(bytes, 8).to_lower()
		if major in HEIC_BRANDS:
			return true
		var ftyp_end := mini(bytes.size(), maxi(12, _read_u32(bytes, 0)))
		var off := 16
		while off + 4 <= ftyp_end:
			if _read_fourcc(bytes, off).to_lower() in HEIC_BRANDS:
				return true
			off += 4
	return is_heic_ext(ext_hint)

static func parse_spatial_info(bytes: PackedByteArray) -> Dictionary:
	var pitm_offset := -1
	var pitm_size := 0
	var primary_id := -1
	var ster_ids: Array[int] = []
	var stri_prop_flags: Dictionary = {} # 1-indexed prop_idx -> eye bitmask
	var item_props: Dictionary = {}      # item_id -> Array[int] of 1-indexed prop_idx

	var n := bytes.size()
	var pos := 0
	while pos + 8 <= n:
		var box := _read_box_header(bytes, pos, n)
		if box.is_empty():
			break
		var btype: String = box["type"]
		var bstart: int = box["body_start"]
		var bend: int = box["end"]
		if btype == "meta" and bstart + 4 <= bend:
			# `meta` is a FullBox: 4-byte version+flags precede child boxes.
			var mpos := bstart + 4
			while mpos + 8 <= bend:
				var child := _read_box_header(bytes, mpos, bend)
				if child.is_empty():
					break
				var ctype: String = child["type"]
				var cstart: int = child["body_start"]
				var cend: int = child["end"]
				if ctype == "pitm":
					if cstart + 6 <= cend:
						var ver := int(bytes[cstart])
						if ver == 0:
							pitm_offset = cstart + 4
							pitm_size = 2
							primary_id = _read_u16(bytes, pitm_offset)
						elif cstart + 8 <= cend:
							pitm_offset = cstart + 4
							pitm_size = 4
							primary_id = _read_u32(bytes, pitm_offset)
				elif ctype == "grpl":
					var gpos := cstart
					while gpos + 8 <= cend:
						var gbox := _read_box_header(bytes, gpos, cend)
						if gbox.is_empty():
							break
						var gtype: String = gbox["type"]
						var gstart: int = gbox["body_start"]
						var gend: int = gbox["end"]
						if gtype == "ster" and gstart + 12 <= gend:
							var num_ent := _read_u32(bytes, gstart + 8)
							if num_ent >= 2 and gstart + 12 + num_ent * 4 <= gend and ster_ids.is_empty():
								for i in range(num_ent):
									ster_ids.append(_read_u32(bytes, gstart + 12 + i * 4))
						gpos = gend
				elif ctype == "iprp":
					var ipos := cstart
					while ipos + 8 <= cend:
						var ibox := _read_box_header(bytes, ipos, cend)
						if ibox.is_empty():
							break
						var itype: String = ibox["type"]
						var istart: int = ibox["body_start"]
						var iend: int = ibox["end"]
						if itype == "ipco":
							var ppos := istart
							var prop_idx := 1
							while ppos + 8 <= iend:
								var pbox := _read_box_header(bytes, ppos, iend)
								if pbox.is_empty():
									break
								var ptype: String = pbox["type"]
								var pstart: int = pbox["body_start"]
								var pend: int = pbox["end"]
								if ptype == "stri" and pstart + 5 <= pend:
									stri_prop_flags[prop_idx] = int(bytes[pstart + 4])
								prop_idx += 1
								ppos = pend
						elif itype == "ipma" and istart + 8 <= iend:
							_parse_ipma(bytes, istart, iend, item_props)
						ipos = iend
				mpos = cend
			break
		pos = bend

	var left_id := -1
	var right_id := -1
	if pitm_offset >= 0 and ster_ids.size() >= 2:
		left_id = ster_ids[0]
		right_id = ster_ids[1]
		if not stri_prop_flags.is_empty() and not item_props.is_empty():
			var det_l := -1
			var det_r := -1
			for eid in ster_ids:
				var props: Array = item_props.get(eid, [])
				for pidx in props:
					if not stri_prop_flags.has(pidx):
						continue
					var bits := int(stri_prop_flags[pidx])
					var has_l := (bits & 0x01) != 0
					var has_r := (bits & 0x02) != 0
					if has_l and not has_r and det_l < 0:
						det_l = eid
					if has_r and not has_l and det_r < 0:
						det_r = eid
			if det_l > 0 and det_r > 0 and det_l != det_r:
				left_id = det_l
				right_id = det_r

	var is_spatial := (pitm_offset >= 0 and left_id > 0 and right_id > 0 and left_id != right_id)
	return {
		"is_spatial": is_spatial,
		"pitm_offset": pitm_offset,
		"pitm_size": pitm_size,
		"primary_id": primary_id,
		"left_id": left_id,
		"right_id": right_id,
	}

static func patch_pitm(bytes: PackedByteArray, offset: int, size: int, new_id: int) -> PackedByteArray:
	var out := bytes.duplicate()
	if size == 2 and offset >= 0 and offset + 2 <= out.size():
		out[offset] = (new_id >> 8) & 0xFF
		out[offset + 1] = new_id & 0xFF
	elif size == 4 and offset >= 0 and offset + 4 <= out.size():
		out[offset] = (new_id >> 24) & 0xFF
		out[offset + 1] = (new_id >> 16) & 0xFF
		out[offset + 2] = (new_id >> 8) & 0xFF
		out[offset + 3] = new_id & 0xFF
	return out

static func _read_box_header(bytes: PackedByteArray, pos: int, limit: int) -> Dictionary:
	if pos + 8 > limit:
		return {}
	var size32 := _read_u32(bytes, pos)
	var btype := _read_fourcc(bytes, pos + 4)
	var hdr := 8
	var bend := 0
	if size32 == 1:
		if pos + 16 > limit:
			return {}
		hdr = 16
		var size64 := _read_u64(bytes, pos + 8)
		if size64 < 16 or pos + size64 > limit:
			return {}
		bend = pos + size64
	elif size32 == 0:
		bend = limit
	else:
		if size32 < 8 or pos + size32 > limit:
			return {}
		bend = pos + size32
	return {"type": btype, "body_start": pos + hdr, "end": bend}

static func _parse_ipma(bytes: PackedByteArray, bstart: int, bend: int, out: Dictionary) -> void:
	var ver := int(bytes[bstart])
	var flags := (int(bytes[bstart + 1]) << 16) | (int(bytes[bstart + 2]) << 8) | int(bytes[bstart + 3])
	var wide_idx := (flags & 0x01) != 0
	var entry_count := _read_u32(bytes, bstart + 4)
	var p := bstart + 8
	for _i in range(entry_count):
		var item_id := 0
		if ver < 1:
			if p + 2 > bend:
				return
			item_id = _read_u16(bytes, p)
			p += 2
		else:
			if p + 4 > bend:
				return
			item_id = _read_u32(bytes, p)
			p += 4
		if p + 1 > bend:
			return
		var assoc_count := int(bytes[p])
		p += 1
		if not out.has(item_id):
			out[item_id] = []
		var arr: Array = out[item_id]
		for _j in range(assoc_count):
			if wide_idx:
				if p + 2 > bend:
					return
				arr.append(_read_u16(bytes, p) & 0x7FFF)
				p += 2
			else:
				if p + 1 > bend:
					return
				arr.append(int(bytes[p]) & 0x7F)
				p += 1

static func _read_fourcc(bytes: PackedByteArray, off: int) -> String:
	return "%c%c%c%c" % [bytes[off], bytes[off + 1], bytes[off + 2], bytes[off + 3]]

static func _read_u16(bytes: PackedByteArray, off: int) -> int:
	return (int(bytes[off]) << 8) | int(bytes[off + 1])

static func _read_u32(bytes: PackedByteArray, off: int) -> int:
	return (int(bytes[off]) << 24) | (int(bytes[off + 1]) << 16) | (int(bytes[off + 2]) << 8) | int(bytes[off + 3])

static func _read_u64(bytes: PackedByteArray, off: int) -> int:
	return (_read_u32(bytes, off) << 32) | _read_u32(bytes, off + 4)
