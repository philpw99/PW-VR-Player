extends RefCounted
class_name SubtitleParser

## Lightweight parser for .srt, .vtt, and .ass/.ssa subtitle files.
## Returns sorted Array of { "start_ms": int, "end_ms": int, "text": String }.

static func parse(filename: String, raw_text: String) -> Array[Dictionary]:
	var clean := raw_text.replace("\r\n", "\n").replace("\r", "\n")
	if clean.begins_with("\ufeff"):
		clean = clean.substr(1)
	var ext := filename.get_extension().to_lower()
	var cues: Array[Dictionary] = []
	if ext == "ass" or ext == "ssa":
		cues = _parse_ass(clean)
	else:
		cues = _parse_srt_or_vtt(clean)
	cues.sort_custom(func(a, b): return int(a["start_ms"]) < int(b["start_ms"]))
	return cues

static func find_cue_text(cues: Array[Dictionary], pos_ms: int) -> String:
	if cues.is_empty():
		return ""
	# Fast linear scan backwards from end isn't needed; binary search start_ms <= pos_ms.
	var lo := 0
	var hi := cues.size() - 1
	var candidate := -1
	while lo <= hi:
		var mid := (lo + hi) >> 1
		if int(cues[mid]["start_ms"]) <= pos_ms:
			candidate = mid
			lo = mid + 1
		else:
			hi = mid - 1
	# Check candidate and a few neighbors in case of overlapping cues.
	var lines: Array[String] = []
	var start_idx := maxi(0, candidate - 2)
	var end_idx := mini(cues.size() - 1, candidate + 1)
	for i in range(start_idx, end_idx + 1):
		var c: Dictionary = cues[i]
		if pos_ms >= int(c["start_ms"]) and pos_ms <= int(c["end_ms"]):
			lines.append(str(c["text"]))
	return "\n".join(lines)

static func _parse_srt_or_vtt(text: String) -> Array[Dictionary]:
	var cues: Array[Dictionary] = []
	var tag_re := RegEx.new()
	tag_re.compile("<[^>]+>|\\{[^}]+\\}")
	var blocks := text.split("\n\n")
	for block in blocks:
		var lines := block.split("\n", false)
		if lines.is_empty():
			continue
		var arrow_idx := -1
		for i in range(lines.size()):
			if "-->" in lines[i]:
				arrow_idx = i
				break
		if arrow_idx < 0:
			continue
		var times := lines[arrow_idx].split("-->")
		if times.size() < 2:
			continue
		var start_ms := _parse_timestamp(times[0].strip_edges())
		var end_part := times[1].strip_edges().split(" ", false)[0]
		var end_ms := _parse_timestamp(end_part)
		if start_ms < 0 or end_ms <= start_ms:
			continue
		var body_lines: Array[String] = []
		for j in range(arrow_idx + 1, lines.size()):
			var cleaned := tag_re.sub(lines[j], "", true).strip_edges()
			if not cleaned.is_empty():
				body_lines.append(cleaned)
		if not body_lines.is_empty():
			cues.append({
				"start_ms": start_ms,
				"end_ms": end_ms,
				"text": "\n".join(body_lines)
			})
	return cues

static func _parse_ass(text: String) -> Array[Dictionary]:
	var cues: Array[Dictionary] = []
	var tag_re := RegEx.new()
	tag_re.compile("\\{[^}]*\\}")
	for raw_line in text.split("\n"):
		var line := raw_line.strip_edges()
		if not line.begins_with("Dialogue:"):
			continue
		# ASS Dialogue has 9 comma-separated fields before Text (which may contain commas).
		var payload := line.substr(9).strip_edges()
		var fields := payload.split(",", true, 9)
		if fields.size() < 10:
			continue
		var start_ms := _parse_timestamp(fields[1].strip_edges())
		var end_ms := _parse_timestamp(fields[2].strip_edges())
		if start_ms < 0 or end_ms <= start_ms:
			continue
		var txt := fields[9].replace("\\N", "\n").replace("\\n", "\n").replace("\\h", " ")
		txt = tag_re.sub(txt, "", true).strip_edges()
		if not txt.is_empty():
			cues.append({
				"start_ms": start_ms,
				"end_ms": end_ms,
				"text": txt
			})
	return cues

static func _parse_timestamp(ts: String) -> int:
	# Supports HH:MM:SS,mmm | HH:MM:SS.mmm | MM:SS.mmm | H:MM:SS.cc (ASS centiseconds)
	var s := ts.strip_edges().replace(",", ".")
	var dot_parts := s.split(".")
	var ms := 0
	if dot_parts.size() >= 2:
		var frac := dot_parts[1]
		if frac.length() == 1:
			ms = int(frac) * 100
		elif frac.length() == 2:
			ms = int(frac) * 10
		else:
			ms = int(frac.left(3))
	var hms := dot_parts[0].split(":")
	if hms.size() == 3:
		return (int(hms[0]) * 3600 + int(hms[1]) * 60 + int(hms[2])) * 1000 + ms
	elif hms.size() == 2:
		return (int(hms[0]) * 60 + int(hms[1])) * 1000 + ms
	return -1
