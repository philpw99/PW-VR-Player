extends Node3D
class_name XRPointer

## Dual-mode VR ray pointer supporting both Quest Controllers and Hand Tracking.
## Dispatches MouseMotion and MouseButton events into a target SubViewport UI panel.

signal primary_pressed
signal secondary_pressed
signal clicked_outside_ui
signal drag_updated(pointer: Node, dragging: bool, origin: Vector3, forward: Vector3)
signal ui_title_drag_updated(pointer: Node, dragging: bool, origin: Vector3, forward: Vector3)
signal scroll_updated(hover_pos: Vector2, hovering_ui: bool, scroll_delta_px: float)
signal webview_scroll_updated(hover_pos: Vector2, hovering_wv: bool, scroll_delta_px: float)
signal seek_requested(delta_ms: int)
signal webview_resize_updated(pointer: Node, resizing: bool, edge: Vector2i, origin: Vector3, forward: Vector3)
signal user_button_or_pinch_pressed

@export var is_left: bool = false
@export var max_distance: float = 8.0
@export var ui_panel_node: Node3D
@export var ui_viewport: SubViewport
@export var ui_panel_size: Vector2 = Vector2(1.92, 1.14)
@export var ui_curve_radius: float = 0.0
@export var aux_panel_node: Node3D
@export var aux_viewport: SubViewport
@export var aux_panel_size: Vector2 = Vector2(0.96, 0.60)
@export var pin_panel_node: Node3D
@export var pin_viewport: SubViewport
@export var pin_panel_size: Vector2 = Vector2(0.62, 0.76)
@export var webview_panel_node: Node3D
@export var webview_viewport: SubViewport
@export var webview_panel_size: Vector2 = Vector2(1.92, 1.14)
@export var webview_curve_radius: float = 0.0
@export var controller_mesh: Node3D
@export var controller_model_node: Node3D
@export var hand_tracker_node: Node3D
@export var hand_mesh_node: Node3D

var _ray_mesh: MeshInstance3D
var _dot_mesh: MeshInstance3D
var _ray_material: StandardMaterial3D
var _dot_material: StandardMaterial3D

var _controller: XRController3D
var _hand_tracker: XRHandTracker
var _hand_joints_root: Node3D
var _joint_meshes: Array[MeshInstance3D] = []
var _fb_hand_mesh_ready: bool = false
var _controller_model_styled: bool = false
var _controller_unshaded_shader: Shader = null
var _fallback_ctrl_root: Node3D = null
var _is_windows: bool = false
var _is_meta_headset: bool = false
var _diag_timer: float = 0.0
var _diag_last_summary: String = ""

var _was_pressed: bool = false
var _was_any_pressed: bool = false
var _was_gripping: bool = false
var _last_uv: Vector2 = Vector2(-1, -1)
var _hover_vp: SubViewport = null
var _press_vp: SubViewport = null
var _press_panel_node: Node3D = null
var _press_panel_size: Vector2 = Vector2.ZERO
var _hovering_ui: bool = false
var _smoothed_origin: Vector3 = Vector3.ZERO
var _smoothed_forward: Vector3 = Vector3.FORWARD
var _has_smooth_pose: bool = false
var _pinch_active: bool = false
var _using_hand: bool = false
var _hand_pinching: bool = false
var _suppress_click_until_release: bool = false
var _pending_show_ui_on_release: bool = false
var _dragging_ui_title: bool = false
var title_bar_hit_test: Callable = Callable()
var webview_control_hit_test: Callable = Callable()
var _stick_seek_dir: int = 0
var _stick_seek_repeat_timer: float = 0.0
var webview_resize_enabled: bool = false
var external_interaction_active: bool = false
var hand_tracking_enabled: bool = false
var hide_controller_visuals: bool = false
var desktop_mouse_priority: bool = false
var _resizing_border: bool = false
var _resize_edge: Vector2i = Vector2i.ZERO
var _idle_ref_valid: bool = false
var _idle_ref_pos: Vector3 = Vector3.ZERO
var _idle_ref_quat: Quaternion = Quaternion.IDENTITY
var _ctrl_activity_flag: bool = false

const CTRL_IDLE_MOVE_POS_THRESH := 0.015
const CTRL_IDLE_MOVE_ANGLE_THRESH := 0.045
const CTRL_IDLE_ANALOG_THRESH := 0.25

const PINCH_ON_DIST := 0.026
const PINCH_OFF_DIST := 0.040
const HAND_JOINT_COUNT := 26
const STICK_SCROLL_DEADZONE := 0.18
const STICK_SCROLL_SPEED := 720.0
const STICK_SEEK_THRESHOLD := 0.60
const STICK_SEEK_RELEASE := 0.35
const STICK_SEEK_INITIAL_REPEAT := 0.45
const STICK_SEEK_REPEAT_INTERVAL := 0.35
const SEEK_BACKWARD_MS := -10000
const SEEK_FORWARD_MS := 30000
const RESIZE_INNER_MARGIN := 0.055
const RESIZE_OUTER_MARGIN := 0.040

func _ready() -> void:
	_controller = get_parent() as XRController3D
	if _controller:
		_controller.button_pressed.connect(_on_controller_button_pressed)
		if controller_mesh == null:
			controller_mesh = _controller.get_node_or_null("Mesh") as Node3D

	if controller_model_node and controller_model_node.has_signal("openxr_fb_render_model_loaded"):
		controller_model_node.connect("openxr_fb_render_model_loaded", _on_controller_model_loaded)

	if hand_mesh_node:
		if hand_mesh_node.has_signal("openxr_fb_hand_tracking_mesh_ready"):
			hand_mesh_node.connect("openxr_fb_hand_tracking_mesh_ready", _on_fb_hand_mesh_ready)
		if hand_mesh_node.has_signal("openxr_fb_hand_tracking_mesh_unavailable"):
			hand_mesh_node.connect("openxr_fb_hand_tracking_mesh_unavailable", _on_fb_hand_mesh_unavailable)

	_is_windows = (OS.get_name() == "Windows")
	var model_low := OS.get_model_name().to_lower()
	_is_meta_headset = (not _is_windows) and ("quest" in model_low or "oculus" in model_low or "meta" in model_low)
	_create_pointer_visuals()
	_create_hand_visuals()
	_create_fallback_controller_mesh()

func _create_fallback_controller_mesh() -> void:
	# Minimalist unshaded PCVR controller wand shown on Windows OpenXR headsets
	# (Pimax / SteamVR / Index / Vive / WMR) where Meta's OpenXRFbRenderModel isn't present.
	# top_level = true so we can track grip_node when valid and fall back to aim_pose seamlessly.
	_fallback_ctrl_root = Node3D.new()
	_fallback_ctrl_root.name = "PCVRControllerFallback"
	_fallback_ctrl_root.top_level = true
	_fallback_ctrl_root.visible = false
	var body_mat := StandardMaterial3D.new()
	body_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	body_mat.albedo_color = Color(0.24, 0.29, 0.37, 1.0)
	body_mat.render_priority = 15
	var accent_mat := StandardMaterial3D.new()
	accent_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	accent_mat.albedo_color = Color(0.35, 0.85, 1.0, 1.0)
	accent_mat.render_priority = 15

	var handle := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.017
	cyl.bottom_radius = 0.014
	cyl.height = 0.125
	cyl.radial_segments = 16
	handle.mesh = cyl
	handle.material_override = body_mat
	handle.position = Vector3(0.0, -0.025, 0.03)
	handle.rotation_degrees = Vector3(68.0, 0.0, 0.0)
	handle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fallback_ctrl_root.add_child(handle)

	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.024
	torus.outer_radius = 0.032
	torus.rings = 20
	torus.ring_segments = 10
	ring.mesh = torus
	ring.material_override = accent_mat
	ring.position = Vector3(0.0, 0.012, -0.035)
	ring.rotation_degrees = Vector3(25.0, 0.0, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fallback_ctrl_root.add_child(ring)

	var tip := MeshInstance3D.new()
	var tip_sphere := SphereMesh.new()
	tip_sphere.radius = 0.008
	tip_sphere.height = 0.016
	tip_sphere.radial_segments = 10
	tip_sphere.rings = 6
	tip.mesh = tip_sphere
	tip.material_override = accent_mat
	tip.position = Vector3(0.0, 0.012, -0.066)
	tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fallback_ctrl_root.add_child(tip)

	add_child(_fallback_ctrl_root)

func _on_controller_model_loaded() -> void:
	_style_controller_render_model()

func _get_controller_unshaded_shader() -> Shader:
	if _controller_unshaded_shader == null:
		_controller_unshaded_shader = Shader.new()
		_controller_unshaded_shader.code = """shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;
uniform vec4 albedo_color : source_color = vec4(0.85, 0.87, 0.90, 1.0);
uniform bool has_albedo_tex = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	vec3 key_dir = normalize(vec3(0.35, 0.75, 0.56));
	float ndl = clamp(dot(n, key_dir) * 0.5 + 0.5, 0.0, 1.0);
	float fresnel = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 3.0);
	vec3 base = albedo_color.rgb;
	if (has_albedo_tex) {
		base *= texture(albedo_tex, UV).rgb;
	}
	ALBEDO = base * (0.48 + 0.52 * ndl) + vec3(0.10, 0.12, 0.16) * fresnel;
}
"""
	return _controller_unshaded_shader

func _style_controller_render_model() -> void:
	if _controller_model_styled or controller_model_node == null:
		return
	if not controller_model_node.has_method("get_render_model_node"):
		return
	var root_model: Node = controller_model_node.call("get_render_model_node")
	if root_model == null:
		return
	_apply_unshaded_recursive(root_model)
	_controller_model_styled = true
	if _fallback_ctrl_root:
		_fallback_ctrl_root.visible = false

func _apply_unshaded_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var src_mat: Material = mi.get_active_material(s)
				var sm := ShaderMaterial.new()
				sm.shader = _get_controller_unshaded_shader()
				if src_mat is BaseMaterial3D:
					var bm := src_mat as BaseMaterial3D
					sm.set_shader_parameter("albedo_color", bm.albedo_color)
					if bm.albedo_texture != null:
						sm.set_shader_parameter("has_albedo_tex", true)
						sm.set_shader_parameter("albedo_tex", bm.albedo_texture)
				mi.set_surface_override_material(s, sm)
	for child in node.get_children():
		_apply_unshaded_recursive(child)

func _on_fb_hand_mesh_ready() -> void:
	_fb_hand_mesh_ready = true
	if _hand_joints_root:
		_hand_joints_root.visible = false

func _on_fb_hand_mesh_unavailable() -> void:
	_fb_hand_mesh_ready = false

func _create_pointer_visuals() -> void:
	_ray_material = StandardMaterial3D.new()
	_ray_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ray_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ray_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_ray_material.render_priority = 20
	_ray_material.albedo_color = Color(0.42, 0.86, 1.0, 0.90)

	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.0028
	cyl.bottom_radius = 0.0028
	cyl.height = 1.0
	cyl.radial_segments = 8

	_ray_mesh = MeshInstance3D.new()
	_ray_mesh.mesh = cyl
	_ray_mesh.material_override = _ray_material
	_ray_mesh.top_level = true
	_ray_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ray_mesh.visible = false
	add_child(_ray_mesh)

	_dot_material = StandardMaterial3D.new()
	_dot_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_dot_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_dot_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_dot_material.render_priority = 25
	_dot_material.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	_dot_material.no_depth_test = true

	var sphere := SphereMesh.new()
	sphere.radius = 0.015
	sphere.height = 0.030
	sphere.radial_segments = 12
	sphere.rings = 6

	_dot_mesh = MeshInstance3D.new()
	_dot_mesh.mesh = sphere
	_dot_mesh.material_override = _dot_material
	_dot_mesh.top_level = true
	_dot_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dot_mesh.visible = false
	add_child(_dot_mesh)

func _create_hand_visuals() -> void:
	_hand_joints_root = Node3D.new()
	_hand_joints_root.top_level = true
	_hand_joints_root.visible = false
	add_child(_hand_joints_root)

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.55, 0.85, 1.0, 0.72)

	var tip_mat := StandardMaterial3D.new()
	tip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tip_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.95)

	var joint_sphere := SphereMesh.new()
	joint_sphere.radius = 0.008
	joint_sphere.height = 0.016
	joint_sphere.radial_segments = 8
	joint_sphere.rings = 4

	for i in range(HAND_JOINT_COUNT):
		var m := MeshInstance3D.new()
		m.mesh = joint_sphere
		var is_tip := (i == XRHandTracker.HAND_JOINT_THUMB_TIP or i == XRHandTracker.HAND_JOINT_INDEX_FINGER_TIP)
		m.material_override = tip_mat if is_tip else mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if is_tip:
			m.scale = Vector3.ONE * 1.25
		_hand_joints_root.add_child(m)
		_joint_meshes.append(m)

func _on_controller_button_pressed(action_name: String) -> void:
	if _using_hand:
		return
	_ctrl_activity_flag = true
	user_button_or_pinch_pressed.emit()
	if action_name == "ax_button" or action_name == "primary_click":
		primary_pressed.emit()
	elif action_name == "by_button" or action_name == "secondary_click":
		secondary_pressed.emit()

func consume_controller_activity() -> bool:
	var had := _ctrl_activity_flag
	_ctrl_activity_flag = false
	return had

func _get_hand_tracker() -> XRHandTracker:
	var tracker_name := "/user/hand_tracker/left" if is_left else "/user/hand_tracker/right"
	return XRServer.get_tracker(tracker_name) as XRHandTracker

func is_hand_pinching() -> bool:
	return _hand_pinching

func is_dragging_ui_title() -> bool:
	return _dragging_ui_title

func suppress_until_release() -> void:
	_suppress_click_until_release = true

func _is_optical_hand_active(tracker: XRHandTracker) -> bool:
	if tracker == null or not tracker.has_tracking_data:
		return false
	var src := tracker.hand_tracking_source
	if src == XRHandTracker.HAND_TRACKING_SOURCE_CONTROLLER or src == XRHandTracker.HAND_TRACKING_SOURCE_NOT_TRACKED:
		return false
	if _is_windows:
		# PCVR OpenXR runtimes (SteamVR / Pimax) may expose controller-synthesized hand skeletons
		# with HAND_TRACKING_SOURCE_UNKNOWN; require explicit unobstructed optical source + valid palm/index joints.
		if src != XRHandTracker.HAND_TRACKING_SOURCE_UNOBSTRUCTED:
			return false
		var palm_valid := (tracker.get_hand_joint_flags(XRHandTracker.HAND_JOINT_PALM) & XRHandTracker.HAND_JOINT_FLAG_POSITION_VALID) != 0
		var idx_valid := (tracker.get_hand_joint_flags(XRHandTracker.HAND_JOINT_INDEX_FINGER_TIP) & XRHandTracker.HAND_JOINT_FLAG_POSITION_VALID) != 0
		if not (palm_valid or idx_valid):
			return false
	return true

func _get_tracker_best_pose_world(tracker: XRPositionalTracker, pose_order: Array[StringName]) -> Dictionary:
	if tracker == null:
		return { "valid": false, "xform": Transform3D.IDENTITY }
	var origin_node := get_tree().get_first_node_in_group("xr_origin") as Node3D
	var origin_xf := origin_node.global_transform if origin_node else Transform3D.IDENTITY
	for pname: StringName in pose_order:
		var p := tracker.get_pose(pname)
		if p != null and p.has_tracking_data:
			return { "valid": true, "xform": origin_xf * p.get_adjusted_transform() }
	return { "valid": false, "xform": Transform3D.IDENTITY }

func _is_physical_controller_active() -> bool:
	if _controller == null:
		return false
	var ctrl_tracker := XRServer.get_tracker(_controller.tracker) as XRPositionalTracker
	if ctrl_tracker != null:
		var prof := ctrl_tracker.profile.to_lower()
		if "hand" in prof:
			return false
	var grip_node := controller_mesh as XRNode3D

	if _is_windows or not _is_meta_headset:
		# On Windows PCVR (Pimax / SteamVR / WMR / Quest Link) and non-Meta Android headsets (Pico 4 / Ultra),
		# accept the controller if aim, grip, or default pose has tracking data.
		if not _is_windows and hand_tracking_enabled:
			var other_hand_name := "/user/hand_tracker/right" if is_left else "/user/hand_tracker/left"
			var other_ht := XRServer.get_tracker(other_hand_name) as XRHandTracker
			if _is_optical_hand_active(other_ht):
				return false
		if _controller.get_is_active() and _controller.get_has_tracking_data():
			return true
		if grip_node != null and grip_node.get_is_active() and grip_node.get_has_tracking_data():
			return true
		if ctrl_tracker != null:
			var best := _get_tracker_best_pose_world(ctrl_tracker, [&"aim", &"grip", &"default"])
			if bool(best["valid"]):
				return true
		return false

	# Quest 3 / Android strict physical-controller check: Meta's hand_tracking_aim / hand_interaction_ext
	# keeps XRController3D active even after a bare hand moves out of camera view.
	if not _controller.get_is_active() or not _controller.get_has_tracking_data():
		return false
	if grip_node != null:
		if not grip_node.get_is_active() or not grip_node.get_has_tracking_data():
			return false
		var grip_pose := grip_node.get_pose()
		if grip_pose == null or not grip_pose.has_tracking_data or grip_pose.tracking_confidence == XRPose.XR_TRACKING_CONFIDENCE_NONE:
			return false
		if grip_node.position.length_squared() < 0.0001:
			return false
	# If auto hand tracking is enabled and the opposite hand is optically tracked, Quest is in hand-tracking mode.
	if hand_tracking_enabled:
		var other_name := "/user/hand_tracker/right" if is_left else "/user/hand_tracker/left"
		var other_tracker := XRServer.get_tracker(other_name) as XRHandTracker
		if _is_optical_hand_active(other_tracker):
			return false
		if _hand_tracker != null and _hand_tracker.hand_tracking_source == XRHandTracker.HAND_TRACKING_SOURCE_UNOBSTRUCTED:
			return false
	return true

func _maybe_log_windows_xr_diag(delta: float, hand_active: bool, controller_active: bool) -> void:
	if not _is_windows or is_left:
		return
	_diag_timer += delta
	if _diag_timer < 1.5:
		return
	_diag_timer = 0.0
	var parts: PackedStringArray = []
	for tname in XRServer.get_trackers(XRServer.TRACKER_ANY):
		var tr := XRServer.get_tracker(tname)
		if tr is XRPositionalTracker:
			var pt := tr as XRPositionalTracker
			var p_aim := pt.get_pose(&"aim")
			var p_grip := pt.get_pose(&"grip")
			var p_def := pt.get_pose(&"default")
			parts.append("%s[prof=%s aim=%s grip=%s def=%s]" % [
				str(tname), pt.profile,
				str(p_aim != null and p_aim.has_tracking_data),
				str(p_grip != null and p_grip.has_tracking_data),
				str(p_def != null and p_def.has_tracking_data),
			])
		elif tr is XRHandTracker:
			var ht := tr as XRHandTracker
			parts.append("%s[hand=%s src=%d]" % [str(tname), str(ht.has_tracking_data), int(ht.hand_tracking_source)])
	var summary := "XRDiag hand=%s ctrl=%s | %s" % [str(hand_active), str(controller_active), ", ".join(parts)]
	if summary != _diag_last_summary:
		_diag_last_summary = summary
		print(summary)

func _process(delta: float) -> void:
	var origin := Vector3.ZERO
	var forward := Vector3.FORWARD
	var pressed := false
	var gripping := false
	var active := false

	# Check optical hand tracking FIRST: on Quest 3, Meta's hand_tracking_aim also keeps
	# XRController3D active as a virtual aim tracker, so distinguish aim availability from
	# a genuine physical Touch controller.
	var aim_active := _controller != null and _controller.get_is_active() and _controller.get_has_tracking_data()
	_hand_tracker = _get_hand_tracker()
	var hand_active := hand_tracking_enabled and _is_optical_hand_active(_hand_tracker)
	var controller_active := (not hand_active) and _is_physical_controller_active()
	_maybe_log_windows_xr_diag(delta, hand_active, controller_active)

	if hand_active:
		_using_hand = true
		active = true
		if controller_mesh:
			controller_mesh.visible = false
		if _fallback_ctrl_root:
			_fallback_ctrl_root.visible = false
		if hand_tracker_node:
			hand_tracker_node.visible = true
		if not _fb_hand_mesh_ready and hand_mesh_node and hand_mesh_node.has_method("get_mesh_instance"):
			if hand_mesh_node.call("get_mesh_instance") != null:
				_fb_hand_mesh_ready = true
		if _fb_hand_mesh_ready:
			_hand_joints_root.visible = false
		else:
			_update_hand_visuals(_hand_tracker)

		var origin_node := get_tree().get_first_node_in_group("xr_origin") as Node3D
		var origin_xf := origin_node.global_transform if origin_node else Transform3D.IDENTITY

		var thumb_xf := origin_xf * _hand_tracker.get_hand_joint_transform(XRHandTracker.HAND_JOINT_THUMB_TIP)
		var index_xf := origin_xf * _hand_tracker.get_hand_joint_transform(XRHandTracker.HAND_JOINT_INDEX_FINGER_TIP)
		var wrist_xf := origin_xf * _hand_tracker.get_hand_joint_transform(XRHandTracker.HAND_JOINT_WRIST)
		var palm_xf := origin_xf * _hand_tracker.get_hand_joint_transform(XRHandTracker.HAND_JOINT_PALM)

		var dist := thumb_xf.origin.distance_to(index_xf.origin)
		if _pinch_active:
			if dist > PINCH_OFF_DIST:
				_pinch_active = false
		else:
			if dist < PINCH_ON_DIST:
				_pinch_active = true

		# Prefer Meta's stable hand_tracking_aim pose when exposed on XRController3D;
		# fall back to smoothed wrist-to-palm ray if unavailable.
		var raw_origin: Vector3
		var raw_forward: Vector3
		var aim_pinch := false
		if aim_active:
			raw_origin = _controller.global_position
			raw_forward = -_controller.global_transform.basis.z.normalized()
			aim_pinch = _controller.get_float("trigger") > 0.65 or _controller.is_button_pressed("trigger_click") or _controller.is_button_pressed("select_button")
		else:
			raw_origin = (thumb_xf.origin + index_xf.origin) * 0.5
			raw_forward = (palm_xf.origin - wrist_xf.origin).normalized()
			if raw_forward.length_squared() < 0.01:
				raw_forward = -palm_xf.basis.z.normalized()

		pressed = _pinch_active or aim_pinch
		# Grab-to-drag video is disabled in hand tracking mode.
		gripping = false

		if not _has_smooth_pose:
			_smoothed_origin = raw_origin
			_smoothed_forward = raw_forward
			_has_smooth_pose = true
		else:
			var t := clampf(delta * 18.0, 0.0, 1.0)
			_smoothed_origin = _smoothed_origin.lerp(raw_origin, t)
			_smoothed_forward = _smoothed_forward.slerp(raw_forward, t).normalized()

		origin = _smoothed_origin
		forward = _smoothed_forward
	elif controller_active:
		_using_hand = false
		_has_smooth_pose = false
		if not _controller_model_styled and controller_model_node and controller_model_node.has_method("has_render_model_node"):
			if controller_model_node.call("has_render_model_node"):
				_style_controller_render_model()
		if hand_tracker_node:
			hand_tracker_node.visible = false
		_hand_joints_root.visible = false
		active = true
		var aim_xf := _controller.global_transform
		var grip_node := controller_mesh as XRNode3D
		if _is_windows or not _is_meta_headset:
			if not (_controller.get_is_active() and _controller.get_has_tracking_data()):
				if grip_node != null and grip_node.get_is_active() and grip_node.get_has_tracking_data():
					aim_xf = grip_node.global_transform
				else:
					var pt := XRServer.get_tracker(_controller.tracker) as XRPositionalTracker
					var best_aim := _get_tracker_best_pose_world(pt, [&"aim", &"default", &"grip"])
					if bool(best_aim["valid"]):
						aim_xf = best_aim["xform"]
			if _is_windows:
				# Track controller motion & analog input so Windows can auto-hide idle controllers during playback.
				var cur_pos := aim_xf.origin
				var cur_quat := aim_xf.basis.get_rotation_quaternion().normalized()
				if not _idle_ref_valid:
					_idle_ref_valid = true
					_idle_ref_pos = cur_pos
					_idle_ref_quat = cur_quat
				elif cur_pos.distance_to(_idle_ref_pos) > CTRL_IDLE_MOVE_POS_THRESH or cur_quat.angle_to(_idle_ref_quat) > CTRL_IDLE_MOVE_ANGLE_THRESH:
					_idle_ref_pos = cur_pos
					_idle_ref_quat = cur_quat
					_ctrl_activity_flag = true
				if _controller.get_float("trigger") > CTRL_IDLE_ANALOG_THRESH or _controller.get_float("grip") > CTRL_IDLE_ANALOG_THRESH or _controller.get_vector2("primary").length() > CTRL_IDLE_ANALOG_THRESH:
					_ctrl_activity_flag = true
			if _fallback_ctrl_root:
				_fallback_ctrl_root.visible = (not _controller_model_styled) and (not (_is_windows and hide_controller_visuals))
				if grip_node != null and grip_node.get_is_active() and grip_node.get_has_tracking_data() and grip_node.position.length_squared() >= 0.0001:
					_fallback_ctrl_root.global_transform = grip_node.global_transform
				else:
					_fallback_ctrl_root.global_transform = aim_xf
		if controller_mesh:
			controller_mesh.visible = not (_is_windows and hide_controller_visuals)
		origin = aim_xf.origin
		forward = -aim_xf.basis.z.normalized()
		pressed = _controller.get_float("trigger") > 0.65 or _controller.is_button_pressed("trigger_click") or _controller.is_button_pressed("select_button")
		gripping = _controller.get_float("grip") > 0.65 or _controller.is_button_pressed("grip_click") or _controller.is_button_pressed("squeeze")
		if pressed or gripping:
			_ctrl_activity_flag = true
	else:
		_idle_ref_valid = false
		_using_hand = false
		_hand_pinching = false
		_suppress_click_until_release = false
		_pending_show_ui_on_release = false
		_stick_seek_dir = 0
		_has_smooth_pose = false
		if controller_mesh:
			controller_mesh.visible = false
		if _fallback_ctrl_root:
			_fallback_ctrl_root.visible = false
		if hand_tracker_node:
			hand_tracker_node.visible = false
		_hand_joints_root.visible = false
		_ray_mesh.visible = false
		_dot_mesh.visible = false
		if _was_pressed:
			_send_mouse_button(_last_uv, false, _press_vp)
			_was_pressed = false
			_press_vp = null
			_press_panel_node = null
		if _was_gripping:
			drag_updated.emit(self, false, Vector3.ZERO, Vector3.FORWARD)
			_was_gripping = false
		if _dragging_ui_title:
			ui_title_drag_updated.emit(self, false, Vector3.ZERO, Vector3.FORWARD)
			_dragging_ui_title = false
		if _resizing_border:
			webview_resize_updated.emit(self, false, Vector2i.ZERO, Vector3.ZERO, Vector3.FORWARD)
			_resizing_border = false
		_was_any_pressed = false
		return

	if not active:
		_hand_pinching = false
		return

	if external_interaction_active:
		_hand_pinching = false
		_pending_show_ui_on_release = false
		_ray_mesh.visible = false
		_dot_mesh.visible = false
		if _was_pressed:
			_send_mouse_button(_last_uv, false, _press_vp)
			_was_pressed = false
			_press_vp = null
			_press_panel_node = null
		if _dragging_ui_title:
			ui_title_drag_updated.emit(self, false, Vector3.ZERO, Vector3.FORWARD)
			_dragging_ui_title = false
		_was_any_pressed = pressed
		return

	_hand_pinching = _using_hand and pressed
	if (pressed and not _was_any_pressed) or (gripping and not _was_gripping):
		user_button_or_pinch_pressed.emit()
	var fully_released := not pressed
	if (not _using_hand) and controller_active and _controller:
		fully_released = _controller.get_float("trigger") < 0.20 and (not _controller.is_button_pressed("trigger_click")) and (not _controller.is_button_pressed("select_button"))
	if _suppress_click_until_release and fully_released:
		_suppress_click_until_release = false
	var effective_pressed := pressed and not _suppress_click_until_release

	# Handle grip-button video surface dragging.
	if gripping or _was_gripping:
		_pending_show_ui_on_release = false
		drag_updated.emit(self, gripping, origin, forward)
		_was_gripping = gripping

	var hit_dist := max_distance
	var hit_point := origin + forward * hit_dist
	var hit_normal := ui_panel_node.global_transform.basis.z.normalized() if ui_panel_node else Vector3.BACK
	var hit_uv := Vector2(-1, -1)
	var hit_local := Vector2.ZERO
	var hit_vp: SubViewport = null
	var hit_panel_node: Node3D = null
	var hit_panel_size := Vector2.ZERO
	var hitting := false
	var hover_resize_edge := Vector2i.ZERO

	if ui_panel_node and ui_panel_node.visible and ui_viewport:
		var res := _intersect_flat_panel(ui_panel_node, ui_panel_size, origin, forward, false)
		if res.hit and res.inside:
			hit_dist = res.distance
			hit_point = res.point
			hit_normal = res.normal
			hit_local = res.local
			hitting = true
			hit_uv = res.uv
			hit_vp = ui_viewport
			hit_panel_node = ui_panel_node
			hit_panel_size = ui_panel_size

	if webview_panel_node and webview_panel_node.visible and webview_viewport:
		var wv_res := _intersect_panel_maybe_curved(webview_panel_node, webview_panel_size, webview_curve_radius, origin, forward, webview_resize_enabled)
		if wv_res.hit and wv_res.distance < hit_dist:
			var edge_chk := _detect_resize_edge(wv_res.local, webview_panel_size) if (webview_resize_enabled and not gripping) else Vector2i.ZERO
			if edge_chk != Vector2i.ZERO and wv_res.inside and webview_control_hit_test.is_valid():
				if webview_control_hit_test.call(_uv_to_viewport(wv_res.uv, webview_viewport)):
					edge_chk = Vector2i.ZERO
			if wv_res.inside or edge_chk != Vector2i.ZERO:
				hit_dist = wv_res.distance
				hit_point = wv_res.point
				hit_normal = wv_res.normal
				hit_local = wv_res.local
				if wv_res.inside:
					hitting = true
					hit_uv = wv_res.uv
					hit_vp = webview_viewport
					hit_panel_node = webview_panel_node
					hit_panel_size = webview_panel_size
				else:
					hitting = false
					hit_vp = null
				hover_resize_edge = edge_chk

	if aux_panel_node and aux_panel_node.visible and aux_viewport:
		var aux_res := _intersect_flat_panel(aux_panel_node, aux_panel_size, origin, forward, false)
		if aux_res.hit and aux_res.inside and aux_res.distance < hit_dist:
			hit_dist = aux_res.distance
			hit_point = aux_res.point
			hit_normal = aux_res.normal
			hit_local = aux_res.local
			hit_uv = aux_res.uv
			hit_vp = aux_viewport
			hit_panel_node = aux_panel_node
			hit_panel_size = aux_panel_size
			hitting = true
			hover_resize_edge = Vector2i.ZERO

	if pin_panel_node and pin_panel_node.visible and pin_viewport:
		var pin_res := _intersect_flat_panel(pin_panel_node, pin_panel_size, origin, forward, false)
		if pin_res.hit and pin_res.inside and pin_res.distance < hit_dist:
			hit_dist = pin_res.distance
			hit_point = pin_res.point
			hit_normal = pin_res.normal
			hit_local = pin_res.local
			hit_uv = pin_res.uv
			hit_vp = pin_viewport
			hit_panel_node = pin_panel_node
			hit_panel_size = pin_panel_size
			hitting = true
			hover_resize_edge = Vector2i.ZERO

	if not webview_resize_enabled and _resizing_border:
		webview_resize_updated.emit(self, false, Vector2i.ZERO, origin, forward)
		_resizing_border = false

	# Handle WebView border dragging (takes priority over normal clicks while dragging a border).
	if _resizing_border:
		if effective_pressed and not gripping:
			webview_resize_updated.emit(self, true, _resize_edge, origin, forward)
		else:
			webview_resize_updated.emit(self, false, Vector2i.ZERO, origin, forward)
			_resizing_border = false
	elif webview_resize_enabled and hover_resize_edge != Vector2i.ZERO and not gripping and effective_pressed and not _was_any_pressed and not _was_pressed:
		_resizing_border = true
		_resize_edge = hover_resize_edge
		webview_resize_updated.emit(self, true, _resize_edge, origin, forward)

	var on_resize_border := _resizing_border or (hover_resize_edge != Vector2i.ZERO)
	var hovering_title_bar := hitting and (hit_vp == ui_viewport) and (not gripping) and (not on_resize_border) and title_bar_hit_test.is_valid() and bool(title_bar_hit_test.call(_uv_to_viewport(hit_uv, ui_viewport)))

	# Handle title bar trigger/pinch-and-drag (vertical UI positioning) for both controllers and hand tracking.
	if _dragging_ui_title:
		if effective_pressed and (not gripping) and ui_panel_node != null and ui_panel_node.visible:
			ui_title_drag_updated.emit(self, true, origin, forward)
		else:
			ui_title_drag_updated.emit(self, false, origin, forward)
			_dragging_ui_title = false
	elif hovering_title_bar and effective_pressed and (not _was_any_pressed) and (not _was_pressed):
		_dragging_ui_title = true
		ui_title_drag_updated.emit(self, true, origin, forward)

	_hovering_ui = hitting or on_resize_border or _dragging_ui_title

	# Show laser beam & cursor when pointing at any UI window, resizing border, dragging surface/title, or holding controller.
	var any_panel_visible := (ui_panel_node != null and ui_panel_node.visible) or (webview_panel_node != null and webview_panel_node.visible) or (aux_panel_node != null and aux_panel_node.visible) or (pin_panel_node != null and pin_panel_node.visible)
	var suppress_ctrl_ray := _is_windows and (not _using_hand) and hide_controller_visuals
	var show_ray := (not suppress_ctrl_ray) and (gripping or _dragging_ui_title or hitting or on_resize_border or (not _using_hand and any_panel_visible))
	_ray_mesh.visible = show_ray
	_dot_mesh.visible = (not suppress_ctrl_ray) and (hitting or on_resize_border or _dragging_ui_title) and not gripping

	if show_ray:
		var mid := origin + forward * (hit_dist * 0.5)
		_ray_mesh.global_position = mid
		var up_axis := Vector3.UP if absf(forward.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
		var xform := Transform3D().looking_at(forward, up_axis)
		# CylinderMesh runs along local Y, so rotate X by 90 deg to align with -Z.
		_ray_mesh.global_basis = xform.basis * Basis(Vector3.RIGHT, PI * 0.5)
		_ray_mesh.scale = Vector3(1.0, maxf(0.05, hit_dist), 1.0)
		if gripping or _dragging_ui_title:
			_ray_material.albedo_color = Color(1.0, 0.72, 0.25, 0.92)
		elif on_resize_border:
			_ray_material.albedo_color = Color(0.25, 0.95, 1.0, 0.95) if _resizing_border else Color(0.40, 0.92, 1.0, 0.85)
		else:
			_ray_material.albedo_color = Color(1.0, 1.0, 1.0, 0.96) if pressed else (Color(0.42, 0.88, 1.0, 0.92) if hitting else Color(0.40, 0.78, 1.0, 0.50))

	# Handle controller thumbstick inputs:
	# - Left/Right: seek backward (-10s) / forward (+30s), works whether UI is open or hidden.
	# - Up/Down: scroll UI lists when UI is visible.
	if not _using_hand and controller_active:
		var stick := _controller.get_vector2("primary")
		if absf(stick.y) > STICK_SCROLL_DEADZONE:
			var mag := (absf(stick.y) - STICK_SCROLL_DEADZONE) / (1.0 - STICK_SCROLL_DEADZONE)
			# Stick up (+Y) scrolls up (decreases scroll_vertical); stick down (-Y) scrolls down.
			var delta_px := -signf(stick.y) * mag * STICK_SCROLL_SPEED * delta
			var scroll_wv := (webview_panel_node != null and webview_panel_node.visible and webview_viewport != null) and ((hitting and hit_vp == webview_viewport) or (ui_panel_node == null or not ui_panel_node.visible))
			if scroll_wv:
				var wv_pos := _uv_to_viewport(hit_uv, webview_viewport) if (hitting and hit_vp == webview_viewport) else Vector2(-1.0, -1.0)
				webview_scroll_updated.emit(wv_pos, hitting and hit_vp == webview_viewport, delta_px)
			elif ui_panel_node and ui_panel_node.visible:
				var vp_pos := _uv_to_viewport(hit_uv, ui_viewport) if (hitting and hit_vp == ui_viewport and ui_viewport) else Vector2(-1.0, -1.0)
				scroll_updated.emit(vp_pos, hitting and hit_vp == ui_viewport, delta_px)

		var horiz_dominant := absf(stick.x) > absf(stick.y)
		if _stick_seek_dir == 0:
			if horiz_dominant and absf(stick.x) >= STICK_SEEK_THRESHOLD:
				_stick_seek_dir = 1 if stick.x > 0.0 else -1
				_stick_seek_repeat_timer = STICK_SEEK_INITIAL_REPEAT
				seek_requested.emit(SEEK_FORWARD_MS if _stick_seek_dir > 0 else SEEK_BACKWARD_MS)
		else:
			var still_held := (stick.x * float(_stick_seek_dir)) >= STICK_SEEK_RELEASE and horiz_dominant
			if not still_held:
				_stick_seek_dir = 0
			else:
				_stick_seek_repeat_timer -= delta
				if _stick_seek_repeat_timer <= 0.0:
					_stick_seek_repeat_timer = STICK_SEEK_REPEAT_INTERVAL
					seek_requested.emit(SEEK_FORWARD_MS if _stick_seek_dir > 0 else SEEK_BACKWARD_MS)
	else:
		_stick_seek_dir = 0

	if _dragging_ui_title:
		_pending_show_ui_on_release = false
		_dot_mesh.global_position = hit_point + hit_normal * 0.008
		_dot_material.albedo_color = Color(1.0, 0.78, 0.25, 1.0)
		_dot_mesh.scale = Vector3.ONE * 1.4
		if _was_pressed:
			_send_mouse_button(_last_uv, false, _press_vp)
			_was_pressed = false
			_press_vp = null
			_press_panel_node = null
	elif on_resize_border and not gripping:
		_dot_mesh.global_position = hit_point + hit_normal * 0.008
		_dot_material.albedo_color = Color(1.0, 0.82, 0.25, 1.0) if _resizing_border else Color(0.25, 0.95, 1.0, 1.0)
		_dot_mesh.scale = Vector3.ONE * (1.55 if _resizing_border else 1.35)
		if _was_pressed:
			_send_mouse_button(_last_uv, false, _press_vp)
			_was_pressed = false
			_press_vp = null
			_press_panel_node = null
	elif hitting and not gripping:
		_pending_show_ui_on_release = false
		_dot_mesh.global_position = hit_point + hit_normal * 0.008
		if effective_pressed:
			_dot_material.albedo_color = Color(0.35, 0.95, 0.65, 1.0)
		elif hovering_title_bar:
			_dot_material.albedo_color = Color(1.0, 0.86, 0.40, 1.0)
		else:
			_dot_material.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
		_dot_mesh.scale = Vector3.ONE * (1.25 if effective_pressed else 1.0)

		var target_vp := _press_vp if (_was_pressed and _press_vp != null) else hit_vp
		var target_uv := hit_uv
		if _was_pressed and _press_vp != null and hit_vp != _press_vp and _press_panel_node != null:
			var drag_res := _intersect_flat_panel(_press_panel_node, _press_panel_size, origin, forward, true)
			if drag_res.hit:
				target_uv = drag_res.uv
			else:
				target_uv = _last_uv
		if _hover_vp != target_vp:
			_last_uv = Vector2(-1, -1)
			_hover_vp = target_vp

		var allow_hover_motion := (not desktop_mouse_priority) and (not suppress_ctrl_ray)
		var uv_moved := _last_uv.x < 0.0 or target_uv.distance_to(_last_uv) > 0.0008
		if effective_pressed != _was_pressed:
			if effective_pressed and _was_any_pressed:
				# Trigger/pinch was already held before UI became visible or ray entered UI;
				# ignore until user lets go of the trigger.
				_suppress_click_until_release = true
			else:
				if effective_pressed:
					_press_vp = hit_vp
					_press_panel_node = hit_panel_node
					_press_panel_size = hit_panel_size
					target_vp = hit_vp
					target_uv = hit_uv
				_send_mouse_motion(target_uv, target_vp)
				_send_mouse_button(target_uv, effective_pressed, target_vp)
				_was_pressed = effective_pressed
				_last_uv = target_uv
				if not effective_pressed:
					_press_vp = null
					_press_panel_node = null
		elif effective_pressed or (allow_hover_motion and uv_moved):
			_send_mouse_motion(target_uv, target_vp)
			_last_uv = target_uv
	else:
		# Fresh trigger/pinch outside all UI windows toggles the main UI:
		# - When UI is visible: hide on press (and suppress clicks until released).
		# - When UI is hidden: wait until trigger is pressed AND released before showing UI,
		#   so nothing on the UI can be pressed while holding the trigger.
		# - In hand tracking mode when UI is hidden, require BOTH hands pinching (handled in main.gd).
		var ui_visible := ui_panel_node != null and ui_panel_node.visible
		var pin_visible := pin_panel_node != null and pin_panel_node.visible
		if ui_visible or pin_visible:
			_pending_show_ui_on_release = false
			if not gripping and effective_pressed and not _was_any_pressed and not _was_pressed:
				_suppress_click_until_release = true
				clicked_outside_ui.emit()
		else:
			if (not _using_hand) and not gripping:
				if effective_pressed and not _was_any_pressed and not _was_pressed:
					_pending_show_ui_on_release = true
				elif _pending_show_ui_on_release and fully_released:
					_pending_show_ui_on_release = false
					_suppress_click_until_release = true
					clicked_outside_ui.emit()
			else:
				_pending_show_ui_on_release = false
		if _was_pressed:
			if effective_pressed and _press_vp != null and _press_panel_node != null:
				# Keep dragging sliders smoothly even if ray drifts slightly past the panel edge.
				var drag_res := _intersect_flat_panel(_press_panel_node, _press_panel_size, origin, forward, true)
				if drag_res.hit:
					_send_mouse_motion(drag_res.uv, _press_vp)
					_last_uv = drag_res.uv
			elif not effective_pressed:
				_send_mouse_button(_last_uv, false, _press_vp)
				_was_pressed = false
				_press_vp = null
				_press_panel_node = null

	_was_any_pressed = pressed

func _update_hand_visuals(tracker: XRHandTracker) -> void:
	_hand_joints_root.visible = true
	var origin_node := get_tree().get_first_node_in_group("xr_origin") as Node3D
	var origin_xf := origin_node.global_transform if origin_node else Transform3D.IDENTITY
	for i in range(HAND_JOINT_COUNT):
		var flags := tracker.get_hand_joint_flags(i)
		var valid := (flags & XRHandTracker.HAND_JOINT_FLAG_POSITION_VALID) != 0
		_joint_meshes[i].visible = valid
		if valid:
			var jxf := origin_xf * tracker.get_hand_joint_transform(i)
			_joint_meshes[i].global_position = jxf.origin

func _detect_resize_edge(hit_local: Vector2, panel_size: Vector2 = Vector2.ZERO) -> Vector2i:
	var psz := panel_size if panel_size.x > 0.01 else webview_panel_size
	var half_w := psz.x * 0.5
	var half_h := psz.y * 0.5
	# Must be within outer grab margin of the window rectangle.
	if absf(hit_local.x) > half_w + RESIZE_OUTER_MARGIN or absf(hit_local.y) > half_h + RESIZE_OUTER_MARGIN:
		return Vector2i.ZERO
	var ex := 0
	var ey := 0
	# Avoid stealing clicks from the top toolbar buttons (especially Resize & red X on upper-right) inside the top 76 px.
	var in_top_toolbar := hit_local.y > (half_h - 0.12) and hit_local.y <= half_h
	if not in_top_toolbar:
		if hit_local.x >= half_w - RESIZE_INNER_MARGIN:
			ex = 1
		elif hit_local.x <= -half_w + RESIZE_INNER_MARGIN:
			ex = -1
		if hit_local.y <= -half_h + RESIZE_INNER_MARGIN:
			ey = -1
	# Outer rim of top edge (above the toolbar) also allows resizing top height cleanly.
	if hit_local.y >= half_h - 0.015 and hit_local.y <= half_h + RESIZE_OUTER_MARGIN and hit_local.x < half_w - 0.24:
		ey = 1
	return Vector2i(ex, ey)

func _intersect_panel_maybe_curved(panel_node: Node3D, panel_size: Vector2, curve_r: float, origin: Vector3, direction: Vector3, allow_outer_margin: bool = false) -> Dictionary:
	if panel_node == null:
		return { "hit": false }
	var panel_xf := panel_node.global_transform
	var half_w := panel_size.x * 0.5
	var half_h := panel_size.y * 0.5
	var margin := RESIZE_OUTER_MARGIN if allow_outer_margin else 0.0

	if curve_r > 0.01:
		var inv_xf := panel_xf.affine_inverse()
		var ro := inv_xf * origin
		var rd := ((inv_xf * (origin + direction)) - ro).normalized()
		var r := curve_r
		var oz := ro.z - r
		var a := rd.x * rd.x + rd.z * rd.z
		if a < 0.000001:
			return { "hit": false }
		var b := 2.0 * (ro.x * rd.x + oz * rd.z)
		var c := ro.x * ro.x + oz * oz - r * r
		var disc := b * b - 4.0 * a * c
		if disc < 0.0:
			return { "hit": false }
		var sq := sqrt(disc)
		var roots: Array[float] = [(-b - sq) / (2.0 * a), (-b + sq) / (2.0 * a)]
		var best_t := -1.0
		for rt: float in roots:
			if rt >= 0.05 and rt <= max_distance:
				var hz: float = ro.z + rd.z * rt
				if r - hz > 0.0:
					if best_t < 0.0 or rt < best_t:
						best_t = rt
		if best_t < 0.0:
			return { "hit": false }
		var hit_local_3d := ro + rd * best_t
		var theta := atan2(hit_local_3d.x, r - hit_local_3d.z)
		var arc_x := r * theta
		var local_y := hit_local_3d.y
		var inside_c := absf(arc_x) <= half_w and absf(local_y) <= half_h
		if not inside_c and (absf(arc_x) > half_w + margin or absf(local_y) > half_h + margin):
			return { "hit": false }
		var hit_world_c := panel_xf * hit_local_3d
		var dist_c := origin.distance_to(hit_world_c)
		if dist_c < 0.05 or dist_c > max_distance:
			return { "hit": false }
		var local_normal := Vector3(-sin(theta), 0.0, cos(theta))
		var world_normal := (panel_xf.basis * local_normal).normalized()
		var u_c := clampf((arc_x + half_w) / panel_size.x, 0.0, 1.0)
		var v_c := clampf(1.0 - ((local_y + half_h) / panel_size.y), 0.0, 1.0)
		return {
			"hit": true,
			"inside": inside_c,
			"distance": dist_c,
			"point": hit_world_c,
			"normal": world_normal,
			"local": Vector2(arc_x, local_y),
			"uv": Vector2(u_c, v_c)
		}

	return _intersect_flat_panel(panel_node, panel_size, origin, direction, allow_outer_margin)

func _intersect_flat_panel(panel_node: Node3D, panel_size: Vector2, origin: Vector3, direction: Vector3, allow_outer_margin: bool = false) -> Dictionary:
	if panel_node == null:
		return { "hit": false }
	var panel_xf := panel_node.global_transform
	var half_w := panel_size.x * 0.5
	var half_h := panel_size.y * 0.5
	var margin := RESIZE_OUTER_MARGIN if allow_outer_margin else 0.0
	var normal := panel_xf.basis.z.normalized()
	var denom := direction.dot(normal)
	if absf(denom) < 0.0001:
		return { "hit": false }
	var t := (panel_xf.origin - origin).dot(normal) / denom
	if t < 0.05 or t > max_distance:
		return { "hit": false }
	var hit_world := origin + direction * t
	var hit_local := panel_xf.affine_inverse() * hit_world
	var inside := absf(hit_local.x) <= half_w and absf(hit_local.y) <= half_h
	if not inside and (absf(hit_local.x) > half_w + margin or absf(hit_local.y) > half_h + margin):
		return { "hit": false }
	var u := clampf((hit_local.x + half_w) / panel_size.x, 0.0, 1.0)
	var v := clampf(1.0 - ((hit_local.y + half_h) / panel_size.y), 0.0, 1.0)
	return {
		"hit": true,
		"inside": inside,
		"distance": t,
		"point": hit_world,
		"normal": normal,
		"local": Vector2(hit_local.x, hit_local.y),
		"uv": Vector2(u, v)
	}

func _uv_to_viewport(uv: Vector2, vp: SubViewport = null) -> Vector2:
	var target := vp if vp != null else ui_viewport
	if target == null:
		return Vector2.ZERO
	return Vector2(uv.x * target.size.x, uv.y * target.size.y)

func _send_mouse_motion(uv: Vector2, vp: SubViewport = null) -> void:
	var target := vp if vp != null else ui_viewport
	if target == null:
		return
	var ev := InputEventMouseMotion.new()
	var pos := _uv_to_viewport(uv, target)
	ev.position = pos
	ev.global_position = pos
	if _last_uv.x >= 0.0:
		ev.relative = pos - _uv_to_viewport(_last_uv, target)
	target.push_input(ev)

func _send_mouse_button(uv: Vector2, pressed: bool, vp: SubViewport = null) -> void:
	var target := vp if vp != null else ui_viewport
	if target == null:
		return
	var ev := InputEventMouseButton.new()
	var pos := _uv_to_viewport(uv, target)
	ev.position = pos
	ev.global_position = pos
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	target.push_input(ev)
