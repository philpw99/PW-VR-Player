extends Node3D
class_name HandPalmMenu

## Quest 3 hand-tracking compact quick playback menu.
## Pinch and hold with your left hand to reveal:
## - Top row: Time readout & tactile seeking bar
## - Middle row: Previous, Backward (-10s), Play/Pause, Forward (+30s), Next
## - Bottom row: Passthrough toggle, Center UI, Show UI
## Poke or scrub controls directly with your right index finger.

signal play_pause_pressed
signal seek_requested(delta_ms: int)
signal seek_to_ms_requested(pos_ms: int)
signal previous_video_pressed
signal next_video_pressed
signal passthrough_toggled
signal center_ui_pressed
signal show_ui_pressed
signal screen_size_changed(val: float)
signal screen_pos_y_changed(deg: float)
signal subtitle_pos_y_changed(deg: float)

@export var xr_origin: XROrigin3D
@export var xr_camera: XRCamera3D

const SEEK_BACKWARD_MS := -10000
const SEEK_FORWARD_MS := 30000

const PINCH_ON_DIST := 0.026
const PINCH_OFF_DIST := 0.042

# Compact 6-row dock (~22.8 x 18.4 cm): seek bar + 5 playback + 3 utility + 3 sliders
const DOCK_SIZE := Vector3(0.228, 0.184, 0.009)
const SEEK_BAR_WIDTH := 0.200
const SEEK_BAR_HEIGHT := 0.009
const SEEK_BAR_Y := 0.067
const SEEK_BAR_Z := 0.008
const SEEK_THUMB_SIZE := Vector3(0.010, 0.018, 0.010)
const BTN_ROW_Y := 0.034
const BTN_SIZE := Vector3(0.038, 0.038, 0.010)
const BTN_SPACING := 0.043
const UTIL_ROW_Y := -0.003
const UTIL_BTN_SIZE := Vector3(0.066, 0.025, 0.009)
const UTIL_BTN_SPACING := 0.071
const BTN_REST_Z := 0.010
const BTN_PRESS_Z := 0.004

# Tactile adjustment sliders below utility buttons
const SLIDER_DIVIDER_Y := -0.021
const SLIDER_ROW_Y := [-0.033, -0.055, -0.077]
const SLIDER_TRACK_LEFT := -0.044
const SLIDER_TRACK_RIGHT := 0.072
const SLIDER_TRACK_WIDTH := 0.116
const SLIDER_TRACK_CENTER_X := 0.014
const SLIDER_TRACK_HEIGHT := 0.008
const SLIDER_Z := 0.008
const SLIDER_THUMB_SIZE := Vector3(0.009, 0.016, 0.010)

const OPEN_HOLD_SEC := 0.14
const CLOSE_GRACE_SEC := 0.25
const CLICK_COOLDOWN_SEC := 0.30

var _menu_root: Node3D
var _finger_dot: MeshInstance3D
var _finger_dot_mat: StandardMaterial3D
var _buttons: Array[Dictionary] = []
var _play_icon_label: Label3D
var _play_sub_label: Label3D
var _pt_btn_idx: int = -1

# Top time seeking bar visuals
var _time_label: Label3D
var _seek_fill_mesh: MeshInstance3D
var _seek_fill_mat: StandardMaterial3D
var _seek_thumb_mesh: MeshInstance3D
var _seek_thumb_mat: StandardMaterial3D

# Bottom 3 tactile sliders: Screen Size, Screen Y, Subtitle Y
var _sliders: Array[Dictionary] = []
var _active_slider: int = -1
var _hover_slider: int = -1

var _is_playing: bool = false
var _passthrough_on: bool = true
var _pos_ms: int = 0
var _dur_ms: int = 0
var _seeking_bar: bool = false
var _seek_bar_hover: bool = false
var _seek_preview_ratio: float = 0.0

var _menu_visible: bool = false
var _left_pinching: bool = false
var _wait_unpinch_to_reopen: bool = false
var _has_pose: bool = false
var _open_timer: float = 0.0
var _close_timer: float = 0.0
var _hover_btn: int = -1
var _latched_btn: int = -1
var _click_cooldown: float = 0.0
var _right_near_menu: bool = false
var _is_windows: bool = false
var enabled: bool = false
var suppress_open: bool = false

const COL_BTN_NORMAL := Color(0.13, 0.19, 0.29, 0.96)
const COL_BTN_CENTER := Color(0.16, 0.26, 0.42, 0.98)
const COL_BTN_TOGGLE_ON := Color(0.16, 0.48, 0.78, 0.98)
const COL_BTN_HOVER := Color(0.22, 0.56, 0.88, 0.98)
const COL_BTN_PRESSED := Color(0.26, 0.88, 0.62, 1.0)
const COL_SEEK_FILL := Color(0.26, 0.78, 1.0, 0.98)
const COL_SEEK_FILL_ACTIVE := Color(0.32, 0.94, 0.68, 1.0)
const COL_SEEK_THUMB := Color(0.95, 0.98, 1.0, 1.0)
const COL_SEEK_THUMB_HOVER := Color(0.45, 0.92, 1.0, 1.0)
const COL_SEEK_THUMB_DRAG := Color(0.30, 0.96, 0.65, 1.0)
const COL_SLIDER_TRACK := Color(0.14, 0.20, 0.30, 0.96)
const COL_SLIDER_TRACK_DISABLED := Color(0.10, 0.13, 0.18, 0.60)
const COL_SLIDER_FILL_DISABLED := Color(0.28, 0.33, 0.42, 0.50)
const COL_SLIDER_THUMB_DISABLED := Color(0.42, 0.46, 0.54, 0.55)
const COL_LABEL_ENABLED := Color(0.84, 0.93, 1.0, 1.0)
const COL_LABEL_DISABLED := Color(0.44, 0.49, 0.58, 0.55)

func _ready() -> void:
	_is_windows = (OS.get_name() == "Windows")
	_build_visuals()
	_refresh_seek_bar_visuals()
	_refresh_passthrough_visual()
	_refresh_all_sliders()

func set_slider_states(flat_video_active: bool, screen_scale: float, screen_pos_y_deg: float, subtitle_active: bool, subtitle_pos_deg: float) -> void:
	if _sliders.size() < 3:
		return
	var s0 := _sliders[0]
	s0["enabled"] = flat_video_active
	if _active_slider != 0:
		s0["value"] = clampf(screen_scale, float(s0["min"]), float(s0["max"]))
	var s1 := _sliders[1]
	s1["enabled"] = true
	if _active_slider != 1:
		s1["value"] = clampf(screen_pos_y_deg, float(s1["min"]), float(s1["max"]))
	var s2 := _sliders[2]
	s2["enabled"] = subtitle_active
	if _active_slider != 2:
		s2["value"] = clampf(subtitle_pos_deg, float(s2["min"]), float(s2["max"]))
	if _active_slider >= 0 and not bool(_sliders[_active_slider]["enabled"]):
		_active_slider = -1
	_refresh_all_sliders()

func _format_slider_value(id: String, val: float) -> String:
	if id == "screen_size":
		return "%d%%" % int(round(val * 100.0))
	var deg_i := int(round(val))
	return "+%d°" % deg_i if deg_i > 0 else "%d°" % deg_i

func _refresh_all_sliders() -> void:
	for i in range(_sliders.size()):
		_refresh_slider_visual(i)

func _refresh_slider_visual(idx: int) -> void:
	if idx < 0 or idx >= _sliders.size():
		return
	var s := _sliders[idx]
	var is_on: bool = bool(s["enabled"])
	var is_drag: bool = (idx == _active_slider) and is_on
	var is_hov: bool = (idx == _hover_slider) and is_on
	var min_v: float = float(s["min"])
	var max_v: float = float(s["max"])
	var val: float = clampf(float(s["value"]), min_v, max_v)
	var ratio := clampf((val - min_v) / maxf(0.0001, max_v - min_v), 0.0, 1.0)
	var y: float = float(s["y"])

	var title_lbl: Label3D = s["title_lbl"]
	var val_lbl: Label3D = s["val_lbl"]
	var track_mat: StandardMaterial3D = s["track_mat"]
	var fill_mesh: MeshInstance3D = s["fill_mesh"]
	var fill_mat: StandardMaterial3D = s["fill_mat"]
	var thumb_mesh: MeshInstance3D = s["thumb_mesh"]
	var thumb_mat: StandardMaterial3D = s["thumb_mat"]

	title_lbl.modulate = COL_LABEL_ENABLED if is_on else COL_LABEL_DISABLED
	val_lbl.text = _format_slider_value(str(s["id"]), val)
	val_lbl.modulate = COL_LABEL_ENABLED if is_on else COL_LABEL_DISABLED
	track_mat.albedo_color = COL_SLIDER_TRACK if is_on else COL_SLIDER_TRACK_DISABLED

	var fill_w := maxf(0.002, SLIDER_TRACK_WIDTH * ratio)
	fill_mesh.visible = (ratio > 0.001)
	fill_mesh.scale = Vector3(fill_w / SLIDER_TRACK_WIDTH, 1.0, 1.0)
	fill_mesh.position = Vector3(SLIDER_TRACK_LEFT + fill_w * 0.5, y, SLIDER_Z + 0.0012)
	if not is_on:
		fill_mat.albedo_color = COL_SLIDER_FILL_DISABLED
	elif is_drag:
		fill_mat.albedo_color = COL_SEEK_FILL_ACTIVE
	else:
		fill_mat.albedo_color = COL_SEEK_FILL

	var thumb_x := SLIDER_TRACK_LEFT + SLIDER_TRACK_WIDTH * ratio
	thumb_mesh.position = Vector3(thumb_x, y, SLIDER_Z + 0.0032)
	var sc := 1.25 if is_drag else (1.12 if is_hov else 1.0)
	thumb_mesh.scale = Vector3(sc, sc, 1.0)
	if not is_on:
		thumb_mat.albedo_color = COL_SLIDER_THUMB_DISABLED
	elif is_drag:
		thumb_mat.albedo_color = COL_SEEK_THUMB_DRAG
	elif is_hov:
		thumb_mat.albedo_color = COL_SEEK_THUMB_HOVER
	else:
		thumb_mat.albedo_color = COL_SEEK_THUMB

func _add_tactile_slider(id: String, title_txt: String, pos_y: float, min_v: float, max_v: float, step_v: float, init_v: float) -> void:
	var title_lbl := Label3D.new()
	title_lbl.text = title_txt
	title_lbl.font_size = 28
	title_lbl.pixel_size = 0.00023
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title_lbl.position = Vector3(-0.105, pos_y, SLIDER_Z + 0.002)
	title_lbl.shaded = false
	title_lbl.modulate = COL_LABEL_ENABLED
	title_lbl.outline_size = 3
	title_lbl.outline_modulate = Color(0.02, 0.04, 0.08, 0.85)
	title_lbl.render_priority = 22
	title_lbl.outline_render_priority = 21
	title_lbl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_menu_root.add_child(title_lbl)

	var track_mat := StandardMaterial3D.new()
	track_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	track_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	track_mat.albedo_color = COL_SLIDER_TRACK
	track_mat.render_priority = 20

	var track_box := BoxMesh.new()
	track_box.size = Vector3(SLIDER_TRACK_WIDTH, SLIDER_TRACK_HEIGHT, 0.005)
	var track_inst := MeshInstance3D.new()
	track_inst.mesh = track_box
	track_inst.material_override = track_mat
	track_inst.position = Vector3(SLIDER_TRACK_CENTER_X, pos_y, SLIDER_Z)
	track_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_menu_root.add_child(track_inst)

	var fill_mat := StandardMaterial3D.new()
	fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fill_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fill_mat.albedo_color = COL_SEEK_FILL
	fill_mat.render_priority = 21

	var fill_box := BoxMesh.new()
	fill_box.size = Vector3(SLIDER_TRACK_WIDTH, SLIDER_TRACK_HEIGHT, 0.0055)
	var fill_mesh := MeshInstance3D.new()
	fill_mesh.mesh = fill_box
	fill_mesh.material_override = fill_mat
	fill_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_menu_root.add_child(fill_mesh)

	var thumb_mat := StandardMaterial3D.new()
	thumb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	thumb_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	thumb_mat.albedo_color = COL_SEEK_THUMB
	thumb_mat.render_priority = 23

	var thumb_box := BoxMesh.new()
	thumb_box.size = SLIDER_THUMB_SIZE
	var thumb_mesh := MeshInstance3D.new()
	thumb_mesh.mesh = thumb_box
	thumb_mesh.material_override = thumb_mat
	thumb_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_menu_root.add_child(thumb_mesh)

	var val_lbl := Label3D.new()
	val_lbl.text = _format_slider_value(id, init_v)
	val_lbl.font_size = 26
	val_lbl.pixel_size = 0.00023
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.position = Vector3(0.106, pos_y, SLIDER_Z + 0.002)
	val_lbl.shaded = false
	val_lbl.modulate = COL_LABEL_ENABLED
	val_lbl.outline_size = 3
	val_lbl.outline_modulate = Color(0.02, 0.04, 0.08, 0.85)
	val_lbl.render_priority = 22
	val_lbl.outline_render_priority = 21
	val_lbl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_menu_root.add_child(val_lbl)

	_sliders.append({
		"id": id,
		"y": pos_y,
		"min": min_v,
		"max": max_v,
		"step": step_v,
		"value": init_v,
		"enabled": (id == "screen_y"),
		"title_lbl": title_lbl,
		"val_lbl": val_lbl,
		"track_mat": track_mat,
		"fill_mesh": fill_mesh,
		"fill_mat": fill_mat,
		"thumb_mesh": thumb_mesh,
		"thumb_mat": thumb_mat,
	})

func set_playing_state(playing: bool) -> void:
	_is_playing = playing
	if _play_icon_label:
		_play_icon_label.text = "⏸" if playing else "▶"
	if _play_sub_label:
		_play_sub_label.text = "Pause" if playing else "Play"

func set_passthrough_state(enabled: bool) -> void:
	_passthrough_on = enabled
	_refresh_passthrough_visual()

func _refresh_passthrough_visual() -> void:
	if _pt_btn_idx < 0 or _pt_btn_idx >= _buttons.size():
		return
	var b := _buttons[_pt_btn_idx]
	b["base_col"] = COL_BTN_TOGGLE_ON if _passthrough_on else COL_BTN_NORMAL
	if float(b["flash"]) <= 0.0 and _hover_btn != _pt_btn_idx and _latched_btn != _pt_btn_idx:
		var mat: StandardMaterial3D = b["mat"]
		mat.albedo_color = b["base_col"]

func update_timeline(pos_ms: int, dur_ms: int, playing: bool) -> void:
	_pos_ms = maxi(0, pos_ms)
	_dur_ms = maxi(0, dur_ms)
	if playing != _is_playing:
		set_playing_state(playing)
	if not _seeking_bar:
		_refresh_seek_bar_visuals()

func is_menu_visible() -> bool:
	return _menu_visible

func is_interacting() -> bool:
	return _menu_visible and _right_near_menu

static func _format_ms(ms: int) -> String:
	var total_sec := int(maxi(ms, 0) / 1000)
	var hrs := total_sec / 3600
	var mins := (total_sec % 3600) / 60
	var secs := total_sec % 60
	if hrs > 0:
		return "%d:%02d:%02d" % [hrs, mins, secs]
	return "%02d:%02d" % [mins, secs]

func _refresh_seek_bar_visuals() -> void:
	var ratio := 0.0
	var disp_pos := _pos_ms
	if _seeking_bar:
		ratio = clampf(_seek_preview_ratio, 0.0, 1.0)
		disp_pos = int(round(ratio * float(_dur_ms)))
	elif _dur_ms > 0:
		ratio = clampf(float(_pos_ms) / float(_dur_ms), 0.0, 1.0)

	if _time_label:
		_time_label.text = "%s / %s" % [_format_ms(disp_pos), _format_ms(_dur_ms)]

	var left_x := -SEEK_BAR_WIDTH * 0.5
	if _seek_fill_mesh:
		var fill_w := maxf(0.002, SEEK_BAR_WIDTH * ratio)
		_seek_fill_mesh.visible = (ratio > 0.001)
		_seek_fill_mesh.scale = Vector3(fill_w / SEEK_BAR_WIDTH, 1.0, 1.0)
		_seek_fill_mesh.position = Vector3(left_x + fill_w * 0.5, SEEK_BAR_Y, SEEK_BAR_Z + 0.0012)
	if _seek_fill_mat:
		_seek_fill_mat.albedo_color = COL_SEEK_FILL_ACTIVE if _seeking_bar else COL_SEEK_FILL

	if _seek_thumb_mesh:
		var thumb_x := left_x + SEEK_BAR_WIDTH * ratio
		_seek_thumb_mesh.position = Vector3(thumb_x, SEEK_BAR_Y, SEEK_BAR_Z + 0.0035)
		var sc := 1.25 if _seeking_bar else (1.12 if _seek_bar_hover else 1.0)
		_seek_thumb_mesh.scale = Vector3(sc, sc, 1.0)
	if _seek_thumb_mat:
		if _seeking_bar:
			_seek_thumb_mat.albedo_color = COL_SEEK_THUMB_DRAG
		elif _seek_bar_hover:
			_seek_thumb_mat.albedo_color = COL_SEEK_THUMB_HOVER
		else:
			_seek_thumb_mat.albedo_color = COL_SEEK_THUMB

func _add_tactile_button(id: String, pos_x: float, pos_y: float, sz: Vector3, base_col: Color, main_txt: String, main_font_sz: int, main_px: float, sub_txt: String = "") -> Dictionary:
	var holder := Node3D.new()
	holder.position = Vector3(pos_x, pos_y, BTN_REST_Z)
	_menu_root.add_child(holder)

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = base_col
	mat.render_priority = 20

	var cap_mesh := BoxMesh.new()
	cap_mesh.size = sz
	var cap_inst := MeshInstance3D.new()
	cap_inst.mesh = cap_mesh
	cap_inst.material_override = mat
	cap_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(cap_inst)

	var main_lbl := Label3D.new()
	main_lbl.text = main_txt
	main_lbl.font_size = main_font_sz
	main_lbl.pixel_size = main_px
	main_lbl.position = Vector3(0.0, 0.0045 if not sub_txt.is_empty() else 0.0, sz.z * 0.5 + 0.0012)
	main_lbl.shaded = false
	main_lbl.modulate = Color(0.96, 0.99, 1.0, 1.0)
	main_lbl.outline_size = 4
	main_lbl.outline_modulate = Color(0.02, 0.04, 0.08, 0.9)
	main_lbl.render_priority = 22
	main_lbl.outline_render_priority = 21
	main_lbl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(main_lbl)

	var sub_lbl: Label3D = null
	if not sub_txt.is_empty():
		sub_lbl = Label3D.new()
		sub_lbl.text = sub_txt
		sub_lbl.font_size = 28
		sub_lbl.pixel_size = 0.00023
		sub_lbl.position = Vector3(0.0, -0.0105, sz.z * 0.5 + 0.0012)
		sub_lbl.shaded = false
		sub_lbl.modulate = Color(0.74, 0.86, 0.98, 1.0)
		sub_lbl.outline_size = 3
		sub_lbl.outline_modulate = Color(0.02, 0.04, 0.08, 0.85)
		sub_lbl.render_priority = 22
		sub_lbl.outline_render_priority = 21
		sub_lbl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(sub_lbl)

	var entry := {
		"id": id,
		"x": pos_x,
		"y": pos_y,
		"w": sz.x,
		"h": sz.y,
		"holder": holder,
		"mat": mat,
		"base_col": base_col,
		"main_lbl": main_lbl,
		"sub_lbl": sub_lbl,
		"flash": 0.0,
	}
	_buttons.append(entry)
	return entry

func _build_visuals() -> void:
	_menu_root = Node3D.new()
	_menu_root.name = "PalmPlaybackMenuRoot"
	_menu_root.visible = false
	add_child(_menu_root)

	# Outer glowing rim behind dock (unshaded — zero lights in scene)
	var rim_mat := StandardMaterial3D.new()
	rim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rim_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rim_mat.albedo_color = Color(0.32, 0.72, 1.0, 0.55)
	rim_mat.render_priority = 18

	var rim_mesh := BoxMesh.new()
	rim_mesh.size = Vector3(DOCK_SIZE.x + 0.006, DOCK_SIZE.y + 0.006, 0.005)
	var rim_inst := MeshInstance3D.new()
	rim_inst.mesh = rim_mesh
	rim_inst.material_override = rim_mat
	rim_inst.position = Vector3(0.0, 0.0, -0.003)
	rim_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_menu_root.add_child(rim_inst)

	# Translucent dark dock backing
	var dock_mat := StandardMaterial3D.new()
	dock_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dock_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dock_mat.albedo_color = Color(0.05, 0.08, 0.13, 0.90)
	dock_mat.render_priority = 19

	var dock_mesh := BoxMesh.new()
	dock_mesh.size = DOCK_SIZE
	var dock_inst := MeshInstance3D.new()
	dock_inst.mesh = dock_mesh
	dock_inst.material_override = dock_mat
	dock_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_menu_root.add_child(dock_inst)

	# --- Row 1 (Top): Time Readout + Tactile Seeking Bar ---
	_time_label = Label3D.new()
	_time_label.text = "00:00 / 00:00"
	_time_label.font_size = 34
	_time_label.pixel_size = 0.00023
	_time_label.position = Vector3(0.0, SEEK_BAR_Y + 0.0145, SEEK_BAR_Z + 0.002)
	_time_label.shaded = false
	_time_label.modulate = Color(0.84, 0.93, 1.0, 1.0)
	_time_label.outline_size = 4
	_time_label.outline_modulate = Color(0.02, 0.04, 0.08, 0.88)
	_time_label.render_priority = 22
	_time_label.outline_render_priority = 21
	_time_label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_menu_root.add_child(_time_label)

	var track_mat := StandardMaterial3D.new()
	track_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	track_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	track_mat.albedo_color = Color(0.14, 0.20, 0.30, 0.96)
	track_mat.render_priority = 20

	var track_mesh := BoxMesh.new()
	track_mesh.size = Vector3(SEEK_BAR_WIDTH, SEEK_BAR_HEIGHT, 0.005)
	var track_inst := MeshInstance3D.new()
	track_inst.mesh = track_mesh
	track_inst.material_override = track_mat
	track_inst.position = Vector3(0.0, SEEK_BAR_Y, SEEK_BAR_Z)
	track_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_menu_root.add_child(track_inst)

	_seek_fill_mat = StandardMaterial3D.new()
	_seek_fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_seek_fill_mat.albedo_color = COL_SEEK_FILL
	_seek_fill_mat.render_priority = 21

	var fill_box := BoxMesh.new()
	fill_box.size = Vector3(SEEK_BAR_WIDTH, SEEK_BAR_HEIGHT, 0.0055)
	_seek_fill_mesh = MeshInstance3D.new()
	_seek_fill_mesh.mesh = fill_box
	_seek_fill_mesh.material_override = _seek_fill_mat
	_seek_fill_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_menu_root.add_child(_seek_fill_mesh)

	_seek_thumb_mat = StandardMaterial3D.new()
	_seek_thumb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_seek_thumb_mat.albedo_color = COL_SEEK_THUMB
	_seek_thumb_mat.render_priority = 23

	var thumb_box := BoxMesh.new()
	thumb_box.size = SEEK_THUMB_SIZE
	_seek_thumb_mesh = MeshInstance3D.new()
	_seek_thumb_mesh.mesh = thumb_box
	_seek_thumb_mesh.material_override = _seek_thumb_mat
	_seek_thumb_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_menu_root.add_child(_seek_thumb_mesh)

	# --- Row 2 (Middle): Compact 5 Playback Controls ---
	_add_tactile_button("prev", -BTN_SPACING * 2.0, BTN_ROW_Y, BTN_SIZE, COL_BTN_NORMAL, "⏮", 46, 0.00024, "Prev")
	_add_tactile_button("back", -BTN_SPACING, BTN_ROW_Y, BTN_SIZE, COL_BTN_NORMAL, "⏪", 46, 0.00024, "-10s")
	var play_b := _add_tactile_button("play", 0.0, BTN_ROW_Y, BTN_SIZE, COL_BTN_CENTER, "▶", 46, 0.00024, "Play")
	_play_icon_label = play_b["main_lbl"]
	_play_sub_label = play_b["sub_lbl"]
	_add_tactile_button("fwd", BTN_SPACING, BTN_ROW_Y, BTN_SIZE, COL_BTN_NORMAL, "⏩", 46, 0.00024, "+30s")
	_add_tactile_button("next", BTN_SPACING * 2.0, BTN_ROW_Y, BTN_SIZE, COL_BTN_NORMAL, "⏭", 46, 0.00024, "Next")

	# --- Row 3 (Utility): Passthrough Toggle + Center + Show UI ---
	_pt_btn_idx = _buttons.size()
	_add_tactile_button("passthrough", -UTIL_BTN_SPACING, UTIL_ROW_Y, UTIL_BTN_SIZE, COL_BTN_TOGGLE_ON if _passthrough_on else COL_BTN_NORMAL, "Passthrough", 30, 0.00025)
	_add_tactile_button("center_ui", 0.0, UTIL_ROW_Y, UTIL_BTN_SIZE, COL_BTN_NORMAL, "Center", 30, 0.00026)
	_add_tactile_button("show_ui", UTIL_BTN_SPACING, UTIL_ROW_Y, UTIL_BTN_SIZE, COL_BTN_NORMAL, "Show UI", 30, 0.00026)

	# Subtle divider between buttons and adjustment sliders
	var div_mat := StandardMaterial3D.new()
	div_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	div_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	div_mat.albedo_color = Color(0.32, 0.62, 0.88, 0.40)
	div_mat.render_priority = 20
	var div_box := BoxMesh.new()
	div_box.size = Vector3(0.204, 0.0014, 0.002)
	var div_inst := MeshInstance3D.new()
	div_inst.mesh = div_box
	div_inst.material_override = div_mat
	div_inst.position = Vector3(0.0, SLIDER_DIVIDER_Y, SLIDER_Z)
	div_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_menu_root.add_child(div_inst)

	# --- Rows 4-6: Screen Size, Screen Y (Flat video only), Subtitle Y (when subtitle active) ---
	_add_tactile_slider("screen_size", "Screen Size", SLIDER_ROW_Y[0], 0.6, 2.0, 0.05, 1.0)
	_add_tactile_slider("screen_y", "Screen Y", SLIDER_ROW_Y[1], -60.0, 60.0, 1.0, 0.0)
	_add_tactile_slider("subtitle_y", "Subtitle Y", SLIDER_ROW_Y[2], -80.0, 80.0, 1.0, -12.0)

	# Right index fingertip tactile cursor dot (shown only when near the quick menu)
	_finger_dot_mat = StandardMaterial3D.new()
	_finger_dot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_finger_dot_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_finger_dot_mat.albedo_color = Color(0.35, 0.92, 1.0, 0.92)
	_finger_dot_mat.no_depth_test = true
	_finger_dot_mat.render_priority = 26

	var dot_mesh := SphereMesh.new()
	dot_mesh.radius = 0.0055
	dot_mesh.height = 0.011
	dot_mesh.radial_segments = 12
	dot_mesh.rings = 6

	_finger_dot = MeshInstance3D.new()
	_finger_dot.name = "RightFingerPokeDot"
	_finger_dot.mesh = dot_mesh
	_finger_dot.material_override = _finger_dot_mat
	_finger_dot.top_level = true
	_finger_dot.visible = false
	_finger_dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_finger_dot)

func _is_optical_hand_active(tracker: XRHandTracker) -> bool:
	if tracker == null or not tracker.has_tracking_data:
		return false
	var src := tracker.hand_tracking_source
	if src == XRHandTracker.HAND_TRACKING_SOURCE_CONTROLLER or src == XRHandTracker.HAND_TRACKING_SOURCE_NOT_TRACKED:
		return false
	if _is_windows and src != XRHandTracker.HAND_TRACKING_SOURCE_UNOBSTRUCTED:
		return false
	return true

func _is_hand_pinching_now(tracker: XRHandTracker, was_pinching: bool) -> Dictionary:
	if not _is_optical_hand_active(tracker):
		return { "pinching": false, "pos": Vector3.ZERO }
	var t_flags := tracker.get_hand_joint_flags(XRHandTracker.HAND_JOINT_THUMB_TIP)
	var i_flags := tracker.get_hand_joint_flags(XRHandTracker.HAND_JOINT_INDEX_FINGER_TIP)
	if (t_flags & XRHandTracker.HAND_JOINT_FLAG_POSITION_VALID) == 0 or (i_flags & XRHandTracker.HAND_JOINT_FLAG_POSITION_VALID) == 0:
		return { "pinching": false, "pos": Vector3.ZERO }
	var origin_xf := xr_origin.global_transform if xr_origin else Transform3D.IDENTITY
	var thumb_pos := (origin_xf * tracker.get_hand_joint_transform(XRHandTracker.HAND_JOINT_THUMB_TIP)).origin
	var index_pos := (origin_xf * tracker.get_hand_joint_transform(XRHandTracker.HAND_JOINT_INDEX_FINGER_TIP)).origin
	var dist := thumb_pos.distance_to(index_pos)
	var pinching := (dist <= PINCH_OFF_DIST) if was_pinching else (dist <= PINCH_ON_DIST)
	return { "pinching": pinching, "pos": (thumb_pos + index_pos) * 0.5 }

func _process(delta: float) -> void:
	if not enabled:
		if _menu_visible:
			_hide_menu()
		_open_timer = 0.0
		_left_pinching = false
		_right_near_menu = false
		if _finger_dot:
			_finger_dot.visible = false
		return

	if _click_cooldown > 0.0:
		_click_cooldown = maxf(0.0, _click_cooldown - delta)

	for b in _buttons:
		var fl: float = float(b["flash"])
		if fl > 0.0:
			b["flash"] = maxf(0.0, fl - delta)

	if xr_camera == null:
		return

	var left_tracker := XRServer.get_tracker(&"/user/hand_tracker/left") as XRHandTracker
	var right_tracker := XRServer.get_tracker(&"/user/hand_tracker/right") as XRHandTracker
	var origin_xf := xr_origin.global_transform if xr_origin else Transform3D.IDENTITY
	var cam_pos := xr_camera.global_position

	var left_res := _is_hand_pinching_now(left_tracker, _left_pinching)
	_left_pinching = bool(left_res["pinching"])
	if not _left_pinching:
		_wait_unpinch_to_reopen = false
	var right_pinching := bool(_is_hand_pinching_now(right_tracker, false)["pinching"])

	var pose_ok := false
	var target_pos := Vector3.ZERO

	# Open on left-hand pinch (unless dismissed via Show UI until unpinched, clicking main UI, or both-hands pinch).
	if _left_pinching and not _wait_unpinch_to_reopen and not suppress_open and (not right_pinching or _menu_visible):
		pose_ok = true
		var pinch_pos: Vector3 = left_res["pos"]
		var to_cam := (cam_pos - pinch_pos)
		if to_cam.length_squared() > 0.0004:
			to_cam = to_cam.normalized()
		else:
			to_cam = Vector3.BACK
		var right_dir := Vector3.UP.cross(to_cam)
		if right_dir.length_squared() > 0.0004:
			right_dir = right_dir.normalized()
		else:
			right_dir = Vector3.RIGHT
		target_pos = pinch_pos + Vector3.UP * 0.072 + right_dir * 0.042 + to_cam * 0.028

	if pose_ok:
		_close_timer = 0.0
		if not _menu_visible:
			_open_timer += delta
			if _open_timer >= OPEN_HOLD_SEC:
				_menu_visible = true
				_menu_root.visible = true
				_has_pose = false
		if _menu_visible:
			var target_xf := Transform3D(Basis.IDENTITY, target_pos)
			if target_pos.distance_squared_to(cam_pos) > 0.0004:
				target_xf = target_xf.looking_at(cam_pos, Vector3.UP, true)
			if not _has_pose:
				_menu_root.global_transform = target_xf
				_has_pose = true
			else:
				# Stabilize the floating menu while the right finger is actively approaching/poking or scrubbing.
				var rate := 2.2 if _right_near_menu else 10.0
				var t := clampf(delta * rate, 0.0, 1.0)
				_menu_root.global_position = _menu_root.global_position.lerp(target_xf.origin, t)
				_menu_root.global_basis = _menu_root.global_basis.orthonormalized().slerp(target_xf.basis.orthonormalized(), t)
	else:
		_open_timer = 0.0
		if _menu_visible:
			_close_timer += delta
			if _close_timer >= CLOSE_GRACE_SEC:
				_hide_menu()

	if _menu_visible:
		_process_right_finger_poke(origin_xf)
	else:
		_right_near_menu = false
		_finger_dot.visible = false

func _commit_seek_bar_if_active() -> void:
	if not _seeking_bar:
		return
	_seeking_bar = false
	if _dur_ms > 0:
		var target_ms := int(round(clampf(_seek_preview_ratio, 0.0, 1.0) * float(_dur_ms)))
		_pos_ms = target_ms
		seek_to_ms_requested.emit(target_ms)
	_refresh_seek_bar_visuals()

func _hide_menu() -> void:
	_commit_seek_bar_if_active()
	_menu_visible = false
	_has_pose = false
	_open_timer = 0.0
	_close_timer = 0.0
	_hover_btn = -1
	_latched_btn = -1
	_seek_bar_hover = false
	_active_slider = -1
	_hover_slider = -1
	_right_near_menu = false
	if _menu_root:
		_menu_root.visible = false
	if _finger_dot:
		_finger_dot.visible = false
	for b in _buttons:
		var holder: Node3D = b["holder"]
		holder.position.z = BTN_REST_Z
		var mat: StandardMaterial3D = b["mat"]
		mat.albedo_color = b["base_col"]
	_refresh_all_sliders()

func _process_right_finger_poke(origin_xf: Transform3D) -> void:
	var right_tracker := XRServer.get_tracker(&"/user/hand_tracker/right") as XRHandTracker
	if not _is_optical_hand_active(right_tracker):
		_commit_seek_bar_if_active()
		_reset_poke_visuals()
		return
	var tip_flags := right_tracker.get_hand_joint_flags(XRHandTracker.HAND_JOINT_INDEX_FINGER_TIP)
	if (tip_flags & XRHandTracker.HAND_JOINT_FLAG_POSITION_VALID) == 0:
		_commit_seek_bar_if_active()
		_reset_poke_visuals()
		return

	var tip_world := (origin_xf * right_tracker.get_hand_joint_transform(XRHandTracker.HAND_JOINT_INDEX_FINGER_TIP)).origin
	var local_tip := _menu_root.global_transform.affine_inverse() * tip_world
	var dist_to_menu := local_tip.length()
	_right_near_menu = dist_to_menu < 0.22

	_finger_dot.visible = _right_near_menu
	if _right_near_menu:
		_finger_dot.global_position = tip_world

	# --- 1. Top Time Seeking Bar Poke & Scrub ---
	var in_seek_xy := absf(local_tip.x) <= (SEEK_BAR_WIDTH * 0.5 + 0.012) and absf(local_tip.y - SEEK_BAR_Y) <= 0.016
	var in_seek_hover := in_seek_xy and local_tip.z >= -0.036 and local_tip.z <= 0.048
	_seek_bar_hover = in_seek_hover and _active_slider == -1

	if _seeking_bar:
		var still_touching := local_tip.z >= -0.045 and local_tip.z <= 0.026 and absf(local_tip.y - SEEK_BAR_Y) <= 0.030 and absf(local_tip.x) <= (SEEK_BAR_WIDTH * 0.5 + 0.026)
		if still_touching:
			_seek_preview_ratio = clampf((local_tip.x + SEEK_BAR_WIDTH * 0.5) / SEEK_BAR_WIDTH, 0.0, 1.0)
			_refresh_seek_bar_visuals()
		else:
			_commit_seek_bar_if_active()
	elif _seek_bar_hover and _latched_btn == -1 and _active_slider == -1 and local_tip.z <= 0.016 and _dur_ms > 0:
		_seeking_bar = true
		_seek_preview_ratio = clampf((local_tip.x + SEEK_BAR_WIDTH * 0.5) / SEEK_BAR_WIDTH, 0.0, 1.0)
		_refresh_seek_bar_visuals()
	else:
		_refresh_seek_bar_visuals()

	# --- 1b. Bottom 3 Adjustment Sliders (Screen Size, Screen Y, Subtitle Y) ---
	var found_slider_hover := -1
	if not _seeking_bar and local_tip.z >= -0.036 and local_tip.z <= 0.048:
		for i in range(_sliders.size()):
			var s := _sliders[i]
			if not bool(s["enabled"]):
				continue
			var sy: float = float(s["y"])
			if local_tip.x >= (SLIDER_TRACK_LEFT - 0.010) and local_tip.x <= (SLIDER_TRACK_RIGHT + 0.010) and absf(local_tip.y - sy) <= 0.0105:
				found_slider_hover = i
				break
	_hover_slider = found_slider_hover

	if _active_slider != -1:
		var s := _sliders[_active_slider]
		var sy: float = float(s["y"])
		var still_on := bool(s["enabled"]) and local_tip.z >= -0.045 and local_tip.z <= 0.026 and absf(local_tip.y - sy) <= 0.022 and local_tip.x >= (SLIDER_TRACK_LEFT - 0.022) and local_tip.x <= (SLIDER_TRACK_RIGHT + 0.022)
		if still_on:
			_apply_slider_poke(_active_slider, local_tip.x)
		else:
			_active_slider = -1
	elif found_slider_hover != -1 and _latched_btn == -1 and not _seeking_bar and local_tip.z <= 0.016:
		_active_slider = found_slider_hover
		_apply_slider_poke(_active_slider, local_tip.x)
	_refresh_all_sliders()

	# --- 2. Playback & Utility Tactile Buttons ---
	var found_hover := -1
	if not _seeking_bar and _active_slider == -1 and local_tip.z >= -0.035 and local_tip.z <= 0.048:
		for i in range(_buttons.size()):
			var b := _buttons[i]
			var bx: float = float(b["x"])
			var by: float = float(b["y"])
			var half_w: float = float(b["w"]) * 0.5 + 0.002
			var half_h: float = float(b["h"]) * 0.5 + 0.004
			if absf(local_tip.x - bx) <= half_w and absf(local_tip.y - by) <= half_h:
				found_hover = i
				break

	_hover_btn = found_hover

	if _latched_btn != -1:
		if found_hover != _latched_btn or local_tip.z > 0.026:
			_latched_btn = -1

	if found_hover != -1 and _latched_btn == -1 and _click_cooldown <= 0.0 and local_tip.z <= 0.014:
		_latched_btn = found_hover
		_click_cooldown = CLICK_COOLDOWN_SEC
		_buttons[found_hover]["flash"] = 0.22
		_fire_button_action(str(_buttons[found_hover]["id"]))
		if not _menu_visible:
			return

	for i in range(_buttons.size()):
		var b := _buttons[i]
		var holder: Node3D = b["holder"]
		var mat: StandardMaterial3D = b["mat"]
		var flash: float = float(b["flash"])
		var target_z := BTN_REST_Z
		if i == found_hover and local_tip.z < 0.022:
			var push_t := clampf((0.022 - local_tip.z) / 0.016, 0.0, 1.0)
			target_z = lerpf(BTN_REST_Z, BTN_PRESS_Z, push_t)
		holder.position.z = target_z
		if flash > 0.0 or i == _latched_btn:
			mat.albedo_color = COL_BTN_PRESSED
		elif i == found_hover:
			mat.albedo_color = COL_BTN_HOVER
		else:
			mat.albedo_color = b["base_col"]

	if _right_near_menu:
		if _latched_btn != -1 or _seeking_bar or _active_slider != -1:
			_finger_dot_mat.albedo_color = Color(0.28, 1.0, 0.62, 1.0)
		elif found_hover != -1 or _seek_bar_hover or _hover_slider != -1:
			_finger_dot_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.98)
		else:
			_finger_dot_mat.albedo_color = Color(0.35, 0.92, 1.0, 0.80)

func _apply_slider_poke(idx: int, local_x: float) -> void:
	if idx < 0 or idx >= _sliders.size():
		return
	var s := _sliders[idx]
	if not bool(s["enabled"]):
		return
	var ratio := clampf((local_x - SLIDER_TRACK_LEFT) / SLIDER_TRACK_WIDTH, 0.0, 1.0)
	var min_v: float = float(s["min"])
	var max_v: float = float(s["max"])
	var step_v: float = float(s["step"])
	var raw_val := lerpf(min_v, max_v, ratio)
	var new_val := clampf(snappedf(raw_val, step_v), min_v, max_v)
	if absf(new_val) < step_v * 0.25:
		new_val = 0.0
	if absf(new_val - float(s["value"])) < step_v * 0.25:
		return
	s["value"] = new_val
	var sid := str(s["id"])
	if sid == "screen_size":
		screen_size_changed.emit(new_val)
	elif sid == "screen_y":
		screen_pos_y_changed.emit(new_val)
	elif sid == "subtitle_y":
		subtitle_pos_y_changed.emit(new_val)

func _reset_poke_visuals() -> void:
	_right_near_menu = false
	_hover_btn = -1
	_latched_btn = -1
	_seek_bar_hover = false
	_active_slider = -1
	_hover_slider = -1
	if _finger_dot:
		_finger_dot.visible = false
	for b in _buttons:
		var holder: Node3D = b["holder"]
		holder.position.z = BTN_REST_Z
		var mat: StandardMaterial3D = b["mat"]
		var flash: float = float(b["flash"])
		mat.albedo_color = COL_BTN_PRESSED if flash > 0.0 else b["base_col"]
	_refresh_seek_bar_visuals()
	_refresh_all_sliders()

func _fire_button_action(btn_id: String) -> void:
	match btn_id:
		"prev":
			previous_video_pressed.emit()
		"back":
			seek_requested.emit(SEEK_BACKWARD_MS)
		"play":
			play_pause_pressed.emit()
		"fwd":
			seek_requested.emit(SEEK_FORWARD_MS)
		"next":
			next_video_pressed.emit()
		"passthrough":
			passthrough_toggled.emit()
		"center_ui":
			center_ui_pressed.emit()
		"show_ui":
			_wait_unpinch_to_reopen = true
			_hide_menu()
			show_ui_pressed.emit()
