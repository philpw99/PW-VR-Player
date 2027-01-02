extends Node3D
class_name PlayerController

## Orchestrates OpenXR composition layers (Flat/Curve, VR180 EquiRect/Fisheye, VR360 EquiRect;
## Mono/SBS/TB), passthrough vs dark void environment switching, and PWExoPlayer.

enum ProjectionMode { FLAT = 0, VR180 = 1, VR360 = 2 }
enum FlatSubMode { FLAT = 0, CURVE = 1 }
enum VR180SubMode { EQUIRECT = 0, FISHEYE = 1 }
enum StereoMode { MONO = 0, SBS = 1, TB = 2, FS = 3 }
enum ColorProfile { STANDARD = 0, CINEMA = 1, VIVID = 2, WARM = 3, COOL = 4, SHADOW_BOOST = 5, BW = 6 }
enum ColorSpace { AUTO_SRGB = 0, REC709 = 1, DCIP3_TO_SRGB = 2, SRGB_TO_DCIP3 = 3, REC2020_HDR = 4 }
enum MediaSource { NONE = 0, LOCAL = 1, SMB = 2, STREAM = 3, DLNA = 4 }
enum PinPadMode { NONE = 0, SET_AND_ENTER_KIOSK = 1, UNLOCK_KIOSK = 2, SET_NEW_ONLY = 3, CHANGE_VERIFY_OLD = 4, CHANGE_ENTER_NEW = 5, CONFIRM_AND_ENTER_KIOSK = 6, CONFIRM_NEW_ONLY = 7 }

signal video_info_updated(title: String, width: int, height: int)
signal codec_info_updated(video_codec: String, audio_codec: String)
signal video_closed
signal state_updated(state: String, is_playing: bool)
signal timeline_updated(pos_ms: int, dur_ms: int, is_playing: bool)
signal seek_performed(target_ms: int, dur_ms: int, delta_ms: int)
signal status_message(msg: String)
signal media_list_received(items: Array)
signal local_dir_list_received(result: Dictionary)
signal usb_volumes_changed(volumes: Array)
signal smb_list_received(result: Dictionary)
signal smb_sub_list_received(result: Dictionary)
signal subtitle_status_changed(enabled: bool, loaded_name: String)
signal subtitle_color_changed(color_key: String)
signal subtitle_pos_y_changed(angle_deg: float)
signal embedded_sub_tracks_updated(tracks: Array, active_idx: int)
signal audio_tracks_updated(tracks: Array, active_idx: int)
signal webview_url_changed(url: String)
signal webview_video_link_clicked(url: String)
signal webview_state_changed(is_open: bool)
signal webview_curved_changed(is_curved: bool)
signal webview_texture_updated(tex: Texture2D)
signal webview_panel_size_changed(new_size: Vector2)
signal webview_panel_curve_changed(curve_radius: float)
signal webview_position_changed(dist: float, pitch_deg: float)
signal ui_panel_size_changed(new_size: Vector2)
signal ui_panel_curve_changed(curve_radius: float)
signal environment_changed(passthrough_enabled: bool)
signal boundary_changed(boundary_visible: bool, can_toggle: bool)
signal hand_tracking_changed(enabled: bool)
signal adjustment_state_changed(is_open: bool)
signal kiosk_mode_changed(active: bool)
signal pin_pad_state_changed(is_open: bool, mode: int)
signal last_played_changed(media_key: String)
signal settings_changed(projection: int, sub_mode: int, stereo: int, swap_eyes: bool)
signal player_controls_synced
signal language_changed(lang: String)
signal jellyfin_state_changed(connected: bool, status_text: String)
signal jellyfin_activity(msg: String)
signal jellyfin_cast_started
signal emby_state_changed(connected: bool, status_text: String)
signal emby_activity(msg: String)
signal emby_cast_started
signal dlna_servers_updated(servers: Array, scanning: bool)
signal dlna_browse_received(result: Dictionary)
signal file_search_results_received(result: Dictionary)
signal file_op_completed(result: Dictionary)

@export var xr_origin: XROrigin3D
@export var xr_camera: XRCamera3D
@export var dark_dome: MeshInstance3D
@export var ui_anchor: Node3D
@export var webview_anchor: Node3D
@export var adjustment_anchor: Node3D
@export var pin_pad_anchor: Node3D
@export var video_stage: Node3D
@export var vr_ui: Node

# Composition layer pairs (left eye / right eye) per projection geometry
@export var quad_left: OpenXRCompositionLayerQuad
@export var quad_right: OpenXRCompositionLayerQuad
@export var cyl_left: OpenXRCompositionLayerCylinder
@export var cyl_right: OpenXRCompositionLayerCylinder
@export var eq_left: OpenXRCompositionLayerEquirect
@export var eq_right: OpenXRCompositionLayerEquirect
@export var webview_quad: OpenXRCompositionLayerQuad
@export var webview_cylinder: OpenXRCompositionLayerCylinder

var _xr_interface: OpenXRInterface
var _xr_viewport: Viewport = null
var _exo_plugin: Object = null
var _exo_java_class: JavaClass = null
var _surfaces_bound: bool = false
var _last_left_surface = null
var _last_right_surface = null
var _webview_open: bool = false
var _webview_curved: bool = false
var _webview_surface_bound: bool = false
var _last_webview_surface = null
var _flat_ui_mesh: QuadMesh = null
var _flat_webview_mesh: QuadMesh = null
var _webview_size: Vector2 = Vector2(1.92, 1.14)
var _webview_last_url: String = ""
var _webview_initial_url_applied: bool = false
var _resize_owner: Node = null
var _resize_edge: Vector2i = Vector2i.ZERO
var _resize_start_size: Vector2 = Vector2(1.92, 1.14)
var _resize_start_xf: Transform3D = Transform3D.IDENTITY
var _resize_start_hit: Vector2 = Vector2.ZERO

const DEFAULT_UI_SIZE := Vector2(1.92, 1.14)
const DEFAULT_UI_VP_SIZE := Vector2i(1280, 760)
const WEBVIEW_BAR_PX := 76.0
const WEBVIEW_MIN_SIZE := Vector2(1.10, 0.72)
const WEBVIEW_MAX_SIZE := Vector2(3.40, 2.15)
const WEBVIEW_CURVE_RADIUS := 2.0
const WEBVIEW_CURVE_SEGMENTS := 40

var projection_mode: int = ProjectionMode.FLAT
var flat_sub_mode: int = FlatSubMode.FLAT
var flat_half_mode: bool = false
var vr180_sub_mode: int = VR180SubMode.EQUIRECT
var alpha_pack_enabled: bool = false
var stereo_mode: int = StereoMode.MONO
var swap_eyes: bool = false
var passthrough_enabled: bool = true
var _desired_passthrough: bool = true
var boundary_visible: bool = true
var screen_scale: float = 1.0
var screen_distance: float = 3.2
const SCREEN_POS_Y_MIN_DEG := -60.0
const SCREEN_POS_Y_MAX_DEG := 60.0
const SCREEN_POS_Y_DEFAULT_DEG := 0.0
var screen_pos_y_deg: float = SCREEN_POS_Y_DEFAULT_DEG
var alpha_pack_distance: float = 0.8
var video_adjustments_enabled: bool = true
var video_color_profile: int = ColorProfile.STANDARD
var video_color_space: int = ColorSpace.AUTO_SRGB
var video_brightness: float = 0.0
var video_contrast: float = 1.0
var video_gamma: float = 1.0
var video_hue: float = 0.0
var video_saturation: float = 1.0
var video_horiz_offset: float = 0.0
var video_zoom: float = 1.0
const AUDIO_DELAY_MIN_MS := -1000
const AUDIO_DELAY_MAX_MS := 1000
var audio_delay_ms: int = 0
var looping_enabled: bool = false
var playback_speed: float = 1.0
var current_title: String = "No video loaded"
var video_width: int = 1920
var video_height: int = 1080
var video_codec: String = ""
var audio_codec: String = ""
var is_playing: bool = false
var playback_state: String = "idle"
var _has_video_loaded: bool = false
var _last_xr_aa_mult: float = -1.0
var _poll_timer: float = 0.0

const OVERALL_AA_MULTIPLIER := 1.5
const PLAYER_SETTINGS_PATH := "user://player_settings.cfg"
const SUBTITLE_RADIUS := 2.5
const SUBTITLE_DEFAULT_DEG := -12.0
const SUBTITLE_MIN_DEG := -80.0
const SUBTITLE_MAX_DEG := 80.0
const SUBTITLE_BASE_PIXEL_SIZE := 0.0022
const SUBTITLE_COLORS := {
	"white": Color(1.0, 1.0, 1.0, 1.0),
	"yellow": Color(1.0, 0.92, 0.25, 1.0),
	"green": Color(0.32, 0.95, 0.42, 1.0),
	"orange": Color(1.0, 0.62, 0.16, 1.0),
	"cyan": Color(0.24, 0.94, 1.0, 1.0),
	"magenta": Color(1.0, 0.34, 0.92, 1.0),
	"blue": Color(0.35, 0.62, 1.0, 1.0),
}
const SUBTITLE_COLOR_ORDER := ["white", "yellow", "green", "orange", "cyan", "magenta", "blue"]
const SubtitleParserScript := preload("res://scripts/subtitle_parser.gd")
const I18nScript := preload("res://scripts/i18n.gd")
const JellyfinClientScript := preload("res://scripts/jellyfin_client.gd")
const DlnaClientScript := preload("res://scripts/dlna_client.gd")
const PlexClientScript := preload("res://scripts/plex_client.gd")
var plex := PlexClientScript.new()
var _plex_opening: Dictionary = {}
const WinVideoStageScript := preload("res://scripts/win_video_stage.gd")
const WinMediaBridgeScript := preload("res://scripts/win_media_bridge.gd")
const HeicSpatialParserScript := preload("res://scripts/heic_spatial_parser.gd")

var language: String = "en"
var show_images: bool = true
var file_sort_mode: String = "name_asc"
var hand_tracking_enabled: bool = false
var kiosk_mode_active: bool = false
var kiosk_pin: String = ""
var _pin_pad_mode: int = PinPadMode.NONE
var _pending_new_pin: String = ""

# Remember ONLY the last played video's position for resume on replay.
var _active_media_key: String = ""
var _last_video_key: String = ""
var _last_video_pos_ms: int = 0
var _last_video_dur_ms: int = 0
var _pending_resume_seek_ms: int = 0
var _resume_save_timer: float = 0.0

var _drag_owner: Node = null
var _drag_is_webview: bool = false
var _drag_start_dir: Vector3 = Vector3.FORWARD
var _drag_start_yaw: float = 0.0
var _drag_start_pitch: float = 0.0
var _wv_drag_dist: float = 1.65
var _wv_drag_horiz_dir: Vector3 = Vector3.FORWARD
var _wv_drag_start_pitch: float = 0.0
var ui_vertical_pitch: float = -0.18

# Active video source tracking (for loading subtitles from the matching local or SMB folder)
var active_source: int = MediaSource.NONE
var _last_smb_server: String = ""
var _last_smb_user: String = ""
var _last_smb_pass: String = ""
var _last_smb_share: String = ""
var _last_smb_dir: String = ""
var _last_local_uri: String = ""
var _last_local_file_path: String = ""
var _last_local_folder: String = ""
var _folder_playlist: Array[Dictionary] = []
var _folder_playlist_index: int = -1

# VR 3D Subtitle state (text Label3D + PGS/VobSub bitmap Sprite3D)
var _subtitle_label: Label3D = null
var _subtitle_sprite: Sprite3D = null
var _subtitle_cues: Array[Dictionary] = []
var _subtitle_enabled: bool = true
var _subtitle_name: String = ""
var subtitle_size: float = 1.0
var subtitle_pos_deg: float = SUBTITLE_DEFAULT_DEG
var subtitle_color_key: String = "white"
var _last_sub_text: String = ""
var _sub_poll_timer: float = 0.0
var embedded_sub_tracks: Array = []
var _using_embedded_sub: bool = false
var _active_embedded_idx: int = -1
var _embedded_cue_text: String = ""
var _embedded_cue_texture: ImageTexture = null
var _embedded_cue_bmp_size: Vector2i = Vector2i.ZERO
var audio_tracks: Array = []
var _active_audio_idx: int = -1

# Jellyfin & Emby WebSocket Cast + playback progress sync state
var _jellyfin: JellyfinClientScript = null
var _emby: JellyfinClientScript = null
var _active_cast_client: JellyfinClientScript = null
var _jf_item_id: String = ""
var _jf_media_source_id: String = ""
var _jf_play_session_id: String = ""
var _jf_pending_seek_ms: int = 0
var _jf_progress_timer: float = 0.0
var _jf_last_pos_ms: int = 0
var _loading_jellyfin_item: bool = false

# DLNA discovery & ContentDirectory browsing state
var _dlna: DlnaClientScript = null
var _dlna_sub_http: HTTPRequest = null
var _dlna_play_seq: int = 0

# Windows OpenXR native libmpv backend (used when running on Windows instead of Android ExoPlayer)
var _win_player: Object = null
var _win_stage: WinVideoStageScript = null
var _win_wv_tex: ImageTexture = null
var _win_wv_img: Image = null
var _win_wv_last_seq: int = 0
var _win_wv_surf_size: Vector2i = Vector2i(1280, 684)
var _win_wv_buttons: int = 0
var _win_wv_last_err: String = ""
var _image_stage: WinVideoStageScript = null
var _viewing_image: bool = false
var _image_req_id: int = 0
var _image_http: HTTPRequest = null
var _pending_image_is_spatial: bool = false
var _pending_image_fmt_override: String = ""
var _win_last_frame_seq: int = 0
var _win_last_state: String = "idle"
var _win_last_playing: bool = false
var _win_last_w: int = 0
var _win_last_h: int = 0
var _win_last_vcodec: String = ""
var _win_last_acodec: String = ""
var _win_last_atracks_json: String = "[]"
var _win_last_stracks_json: String = "[]"
var _win_last_sub_text: String = ""
var _win_smb_req_id: int = 0
var _win_sub_req_id: int = 0
var _file_search_req_id: int = 0
var _file_op_req_id: int = 0
var _win_local_dir_req_id: int = 0
var _win_local_scan_busy: bool = false
var _pending_android_local_dir: String = ""
var _has_pending_android_local_dir: bool = false
var _win_bg_tasks: Array[int] = []
var _win_cancel_flag: Array = [false]

const UI_AUTO_HIDE_DELAY_SEC := 5.0
const UI_AUTO_HIDE_ARM_GRACE_MSEC := 250
var _ui_auto_hide_armed: bool = false
var _ui_auto_hide_countdown_active: bool = false
var _ui_auto_hide_elapsed: float = 0.0
var _ui_auto_hide_arm_msec: int = 0

func _ready() -> void:
	_load_view_settings()
	var init_web_surf := _compute_webview_surface_size(_webview_size)
	if webview_quad:
		webview_quad.android_surface_size = init_web_surf
	if webview_cylinder:
		webview_cylinder.android_surface_size = init_web_surf
	if ui_anchor:
		var pm := ui_anchor.get_node_or_null("UIPanelMesh") as MeshInstance3D
		if pm and pm.mesh is QuadMesh:
			_flat_ui_mesh = pm.mesh as QuadMesh
	_init_openxr()
	_apply_overall_aa()
	_init_subtitle_label()
	plex.name = "PlexClient"
	add_child(plex)
	plex.hook_changed.connect(_set_plex_hook)
	plex.stream_resolved.connect(_open_plex_stream)
	plex.handoff_result.connect(_send_plex_result)
	_init_jellyfin()
	_init_emby()
	_init_dlna()
	_init_exo_plugin()
	_init_win_player()
	_apply_projection_visibility()
	_apply_screen_transform()
	_apply_environment(true)
	call_deferred("recenter_view")

func _init_subtitle_label() -> void:
	_subtitle_label = Label3D.new()
	_subtitle_label.name = "SubtitleLabel3D"
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_label.width = 920.0
	_subtitle_label.font_size = 48
	_subtitle_label.font = I18nScript.build_multilingual_font()
	_subtitle_label.pixel_size = SUBTITLE_BASE_PIXEL_SIZE * subtitle_size
	_subtitle_label.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_subtitle_label.outline_size = 14
	_subtitle_label.outline_modulate = Color(0.0, 0.0, 0.0, 0.95)
	_subtitle_label.render_priority = 12
	_subtitle_label.outline_render_priority = 11
	_subtitle_label.no_depth_test = true
	_subtitle_label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_subtitle_label.visible = false

	_subtitle_sprite = Sprite3D.new()
	_subtitle_sprite.name = "SubtitleBitmapSprite3D"
	_subtitle_sprite.centered = true
	_subtitle_sprite.shaded = false
	_subtitle_sprite.double_sided = false
	_subtitle_sprite.transparent = true
	_subtitle_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_subtitle_sprite.pixel_size = SUBTITLE_BASE_PIXEL_SIZE * subtitle_size
	_subtitle_sprite.render_priority = 12
	_subtitle_sprite.no_depth_test = true
	_subtitle_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_subtitle_sprite.visible = false

	_apply_subtitle_color()
	_apply_subtitle_sprite_scale()
	_apply_subtitle_transform()
	if video_stage:
		video_stage.add_child(_subtitle_label)
		video_stage.add_child(_subtitle_sprite)
	else:
		add_child(_subtitle_label)
		add_child(_subtitle_sprite)

func _apply_subtitle_sprite_scale() -> void:
	if _subtitle_sprite == null:
		return
	var base_ps := SUBTITLE_BASE_PIXEL_SIZE * subtitle_size
	var x_aspect := 2.0 if stereo_mode == StereoMode.SBS else 1.0
	if _embedded_cue_bmp_size.x > 0:
		var max_width_m := 2.2 * subtitle_size
		var eff_w := float(_embedded_cue_bmp_size.x) * x_aspect
		base_ps = minf(base_ps, max_width_m / eff_w)
	_subtitle_sprite.pixel_size = base_ps
	_subtitle_sprite.scale = Vector3(x_aspect, 1.0, 1.0)

func _apply_subtitle_transform() -> void:
	var rad := deg_to_rad(clampf(subtitle_pos_deg, SUBTITLE_MIN_DEG, SUBTITLE_MAX_DEG))
	# Place subtitle on a vertical spherical arc of radius SUBTITLE_RADIUS around the viewer
	# so it remains at constant distance and always faces the viewer from -80° to +80°.
	var pos := Vector3(0.0, SUBTITLE_RADIUS * sin(rad), -SUBTITLE_RADIUS * cos(rad))
	var rot := Vector3(rad, 0.0, 0.0)
	if _subtitle_label != null:
		_subtitle_label.position = pos
		_subtitle_label.rotation = rot
	if _subtitle_sprite != null:
		_subtitle_sprite.position = pos
		_subtitle_sprite.rotation = rot

func _load_view_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PLAYER_SETTINGS_PATH) != OK:
		return
	projection_mode = clampi(int(cfg.get_value("video", "projection_mode", projection_mode)), ProjectionMode.FLAT, ProjectionMode.VR360)
	flat_sub_mode = clampi(int(cfg.get_value("video", "flat_sub_mode", flat_sub_mode)), FlatSubMode.FLAT, FlatSubMode.CURVE)
	flat_half_mode = bool(cfg.get_value("video", "flat_half_mode", flat_half_mode))
	vr180_sub_mode = clampi(int(cfg.get_value("video", "vr180_sub_mode", vr180_sub_mode)), VR180SubMode.EQUIRECT, VR180SubMode.FISHEYE)
	screen_pos_y_deg = clampf(float(cfg.get_value("video", "screen_pos_y_deg", screen_pos_y_deg)), SCREEN_POS_Y_MIN_DEG, SCREEN_POS_Y_MAX_DEG)
	audio_delay_ms = clampi(int(cfg.get_value("adjustment", "audio_delay_ms", cfg.get_value("video", "audio_delay_ms", audio_delay_ms))), AUDIO_DELAY_MIN_MS, AUDIO_DELAY_MAX_MS)
	video_adjustments_enabled = bool(cfg.get_value("adjustment", "enabled", video_adjustments_enabled))
	video_color_profile = clampi(int(cfg.get_value("adjustment", "color_profile", video_color_profile)), ColorProfile.STANDARD, ColorProfile.BW)
	video_color_space = clampi(int(cfg.get_value("adjustment", "color_space", video_color_space)), ColorSpace.AUTO_SRGB, ColorSpace.REC2020_HDR)
	video_brightness = clampf(float(cfg.get_value("adjustment", "brightness", video_brightness)), -0.5, 0.5)
	video_contrast = clampf(float(cfg.get_value("adjustment", "contrast", video_contrast)), 0.5, 2.0)
	video_gamma = clampf(float(cfg.get_value("adjustment", "gamma", video_gamma)), 0.5, 2.0)
	video_hue = clampf(float(cfg.get_value("adjustment", "hue", video_hue)), -180.0, 180.0)
	video_saturation = clampf(float(cfg.get_value("adjustment", "saturation", video_saturation)), 0.0, 2.0)
	video_horiz_offset = clampf(float(cfg.get_value("adjustment", "horiz_offset", video_horiz_offset)), -0.10, 0.10)
	video_zoom = clampf(float(cfg.get_value("adjustment", "zoom", video_zoom)), 0.5, 2.0)
	alpha_pack_distance = clampf(float(cfg.get_value("video", "alpha_pack_distance", alpha_pack_distance)), 0.6, 1.5)
	stereo_mode = clampi(int(cfg.get_value("video", "stereo_mode", stereo_mode)), StereoMode.MONO, StereoMode.FS)
	subtitle_size = clampf(float(cfg.get_value("subtitle", "size", subtitle_size)), 0.5, 2.0)
	subtitle_pos_deg = clampf(float(cfg.get_value("subtitle", "pos_deg", subtitle_pos_deg)), SUBTITLE_MIN_DEG, SUBTITLE_MAX_DEG)
	var saved_sub_col := str(cfg.get_value("subtitle", "color", "white")).to_lower()
	subtitle_color_key = saved_sub_col if SUBTITLE_COLORS.has(saved_sub_col) else "white"
	var wv_w := clampf(float(cfg.get_value("webview", "width", DEFAULT_UI_SIZE.x)), WEBVIEW_MIN_SIZE.x, WEBVIEW_MAX_SIZE.x)
	var wv_h := clampf(float(cfg.get_value("webview", "height", DEFAULT_UI_SIZE.y)), WEBVIEW_MIN_SIZE.y, WEBVIEW_MAX_SIZE.y)
	_webview_size = Vector2(wv_w, wv_h)
	_wv_drag_dist = clampf(float(cfg.get_value("webview", "distance", _wv_drag_dist)), 0.85, 4.0)
	_webview_last_url = str(cfg.get_value("webview", "last_url", "")).strip_edges()
	if is_sensitive_web_url(_webview_last_url):
		_webview_last_url = ""
	_webview_curved = bool(cfg.get_value("webview", "curved", false))
	language = I18nScript.normalize_lang(str(cfg.get_value("ui", "language", "en")))
	show_images = bool(cfg.get_value("ui", "show_images", true))
	var saved_sort := str(cfg.get_value("ui", "file_sort_mode", "name_asc")).strip_edges()
	file_sort_mode = saved_sort if saved_sort in ["name_asc", "name_desc", "date_desc", "date_asc", "size_desc", "size_asc"] else "name_asc"
	hand_tracking_enabled = bool(cfg.get_value("ui", "hand_tracking_enabled", false))
	boundary_visible = bool(cfg.get_value("ui", "boundary_visible", true))
	ui_vertical_pitch = clampf(float(cfg.get_value("ui", "vertical_pitch", ui_vertical_pitch)), deg_to_rad(-75.0), deg_to_rad(75.0))
	var saved_pin := str(cfg.get_value("kiosk", "pin", "")).strip_edges()
	kiosk_pin = saved_pin if _is_valid_pin(saved_pin) else ""
	_last_video_key = str(cfg.get_value("resume", "media_key", "")).strip_edges()
	if _last_video_key.begins_with("url:") and is_sensitive_web_url(_last_video_key):
		_last_video_key = ""
	_last_video_pos_ms = maxi(0, int(cfg.get_value("resume", "position_ms", 0)))
	_last_video_dur_ms = maxi(0, int(cfg.get_value("resume", "duration_ms", 0)))

func _save_view_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("video", "projection_mode", projection_mode)
	cfg.set_value("video", "flat_sub_mode", flat_sub_mode)
	cfg.set_value("video", "flat_half_mode", flat_half_mode)
	cfg.set_value("video", "vr180_sub_mode", vr180_sub_mode)
	cfg.set_value("video", "screen_pos_y_deg", screen_pos_y_deg)
	cfg.set_value("video", "audio_delay_ms", audio_delay_ms)
	cfg.set_value("adjustment", "enabled", video_adjustments_enabled)
	cfg.set_value("adjustment", "color_profile", video_color_profile)
	cfg.set_value("adjustment", "color_space", video_color_space)
	cfg.set_value("adjustment", "brightness", video_brightness)
	cfg.set_value("adjustment", "contrast", video_contrast)
	cfg.set_value("adjustment", "gamma", video_gamma)
	cfg.set_value("adjustment", "hue", video_hue)
	cfg.set_value("adjustment", "saturation", video_saturation)
	cfg.set_value("adjustment", "horiz_offset", video_horiz_offset)
	cfg.set_value("adjustment", "zoom", video_zoom)
	cfg.set_value("adjustment", "audio_delay_ms", audio_delay_ms)
	cfg.set_value("video", "alpha_pack_distance", alpha_pack_distance)
	cfg.set_value("video", "stereo_mode", stereo_mode)
	cfg.set_value("subtitle", "size", subtitle_size)
	cfg.set_value("subtitle", "pos_deg", subtitle_pos_deg)
	cfg.set_value("subtitle", "color", subtitle_color_key)
	cfg.set_value("webview", "width", _webview_size.x)
	cfg.set_value("webview", "height", _webview_size.y)
	cfg.set_value("webview", "distance", _wv_drag_dist)
	cfg.set_value("webview", "last_url", _webview_last_url)
	cfg.set_value("webview", "curved", _webview_curved)
	cfg.set_value("ui", "language", language)
	cfg.set_value("ui", "show_images", show_images)
	cfg.set_value("ui", "file_sort_mode", file_sort_mode)
	cfg.set_value("ui", "hand_tracking_enabled", hand_tracking_enabled)
	cfg.set_value("ui", "boundary_visible", boundary_visible)
	cfg.set_value("ui", "vertical_pitch", ui_vertical_pitch)
	cfg.set_value("kiosk", "pin", kiosk_pin)
	cfg.set_value("resume", "media_key", _last_video_key)
	cfg.set_value("resume", "position_ms", _last_video_pos_ms)
	cfg.set_value("resume", "duration_ms", _last_video_dur_ms)
	cfg.save(PLAYER_SETTINGS_PATH)

func _is_valid_pin(code: String) -> bool:
	if code.length() != 4:
		return false
	for i in range(4):
		var ch := code.unicode_at(i)
		if ch < 48 or ch > 57:
			return false
	return true

func has_kiosk_pin() -> bool:
	return _is_valid_pin(kiosk_pin)

func is_pin_pad_open() -> bool:
	return pin_pad_anchor != null and pin_pad_anchor.visible

func get_pin_pad_mode() -> int:
	return _pin_pad_mode

func get_last_video_resume_info() -> Dictionary:
	return { "media_key": _last_video_key, "position_ms": _last_video_pos_ms, "duration_ms": _last_video_dur_ms }

func get_last_played_media_key() -> String:
	return _last_video_key

func get_last_played_progress() -> float:
	if _last_video_pos_ms <= 0 or _last_video_dur_ms <= 0:
		return 0.0
	return clampf(float(_last_video_pos_ms) / float(_last_video_dur_ms), 0.0, 1.0)

func _prepare_video_resume(media_key: String) -> void:
	var norm_key := media_key.strip_edges()
	_active_media_key = norm_key
	_resume_save_timer = 0.0
	if norm_key.is_empty():
		_pending_resume_seek_ms = 0
		return
	var prev_key := _last_video_key
	if norm_key == _last_video_key and _last_video_pos_ms >= 2000:
		_pending_resume_seek_ms = _last_video_pos_ms
	else:
		_pending_resume_seek_ms = 0
		_last_video_key = norm_key
		_last_video_pos_ms = 0
		_last_video_dur_ms = 0
		_save_view_settings()
	if _last_video_key != prev_key:
		last_played_changed.emit(_last_video_key)

func _record_current_video_position(persist: bool = true) -> void:
	if not _has_video_loaded or _viewing_image or _active_media_key.is_empty():
		return
	if _pending_resume_seek_ms > 0:
		return
	var pos_ms := _get_active_position_ms()
	var dur_ms := _get_active_duration_ms()
	if pos_ms <= 0:
		return
	var save_ms := pos_ms
	if dur_ms > 5000 and pos_ms >= dur_ms - 3000:
		save_ms = 0
	var save_dur := dur_ms if dur_ms > 0 else _last_video_dur_ms
	var changed := (_last_video_key != _active_media_key) or (absi(_last_video_pos_ms - save_ms) >= 500) or (save_dur != _last_video_dur_ms)
	_last_video_key = _active_media_key
	_last_video_pos_ms = save_ms
	_last_video_dur_ms = save_dur
	if changed:
		last_played_changed.emit(_last_video_key)
		if persist:
			_save_view_settings()

func _try_apply_pending_resume_seek() -> void:
	if _pending_resume_seek_ms <= 0 or not _has_video_loaded or _viewing_image:
		return
	var target_ms := _pending_resume_seek_ms
	_pending_resume_seek_ms = 0
	if not _jf_item_id.is_empty() and _jf_pending_seek_ms > 0:
		return
	var dur_ms := _get_active_duration_ms()
	if dur_ms > 5000 and target_ms >= dur_ms - 3000:
		return
	seek_to_ms(target_ms)

func set_show_images(enabled: bool) -> void:
	if show_images == enabled:
		return
	show_images = enabled
	_save_view_settings()

func set_file_sort_mode(mode: String) -> void:
	var norm := mode.strip_edges()
	if not (norm in ["name_asc", "name_desc", "date_desc", "date_asc", "size_desc", "size_asc"]):
		norm = "name_asc"
	if file_sort_mode == norm:
		return
	file_sort_mode = norm
	_save_view_settings()

func set_hand_tracking_enabled(enabled: bool) -> void:
	if OS.get_name() == "Windows":
		hand_tracking_enabled = false
		return
	if hand_tracking_enabled == enabled:
		hand_tracking_changed.emit(hand_tracking_enabled)
		return
	hand_tracking_enabled = enabled
	_save_view_settings()
	hand_tracking_changed.emit(hand_tracking_enabled)

func set_language(lang: String) -> void:
	var norm := I18nScript.normalize_lang(lang)
	if norm == language:
		language_changed.emit(language)
		return
	language = norm
	_save_view_settings()
	language_changed.emit(language)

func _tr(key: String, args: Array = []) -> String:
	return I18nScript.t(language, key, args)

func _get_xr_viewport() -> Viewport:
	return _xr_viewport if _xr_viewport != null else get_viewport()

func attach_windows_xr_viewport(vp: SubViewport) -> void:
	_xr_viewport = vp
	if _xr_viewport == null:
		return
	if _xr_interface and _xr_interface.is_initialized():
		var root_vp := get_viewport()
		if root_vp and root_vp != _xr_viewport:
			root_vp.use_xr = false
		_xr_viewport.use_xr = true
		_xr_viewport.transparent_bg = true
	_apply_overall_aa()
	_apply_environment(_desired_passthrough)

func _init_openxr() -> void:
	_xr_interface = XRServer.find_interface("OpenXR") as OpenXRInterface
	if _xr_interface and _xr_interface.is_initialized():
		print("OpenXR initialized successfully")
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		if OS.get_name() != "Windows":
			get_viewport().use_xr = true
			get_viewport().transparent_bg = true
		# Sync physics tick to headset refresh rate (90 Hz typical on Quest 3).
		var refresh := _xr_interface.get_display_refresh_rate()
		if refresh > 0.0:
			Engine.physics_ticks_per_second = int(round(refresh))
		else:
			Engine.physics_ticks_per_second = 90
		_xr_interface.session_begun.connect(_on_xr_session_begun)
	else:
		print("OpenXR not active (desktop preview mode)")

func _on_xr_session_begun() -> void:
	_surfaces_bound = false
	_webview_surface_bound = false
	_last_xr_aa_mult = -1.0
	_bind_active_surfaces(true)
	if _webview_open:
		_bind_webview_surface(true)
	_apply_environment(_desired_passthrough)
	_apply_overall_aa()

func _should_disable_android_aa() -> bool:
	if OS.get_name() != "Android":
		return false
	return _has_video_loaded and is_playing and (not _viewing_image)

func _apply_overall_aa() -> void:
	var is_android := (OS.get_name() == "Android")
	var disable_aa := _should_disable_android_aa()
	var vp := _get_xr_viewport()
	if vp:
		if disable_aa:
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.msaa_2d = Viewport.MSAA_DISABLED
		else:
			vp.msaa_3d = Viewport.MSAA_2X
			vp.msaa_2d = Viewport.MSAA_2X
		# Never enable FXAA in VR — it smears UI text and causes severe blur on Quest 3.
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		vp.anisotropic_filtering_level = Viewport.ANISOTROPY_4X
		vp.texture_mipmap_bias = -0.35

	# Keep OpenXR swapchain multiplier fixed at 1.5x and scaling_3d_scale strictly at 1.0
	# (changing render_target_size_multiplier mid-session blurs Quest 3 foveation/UI on pause,
	# and changing scaling_3d_scale != 1.0 on OpenXR zooms the stereo projection so UI jumps near face).
	var swapchain_mult := OVERALL_AA_MULTIPLIER if is_android else 1.0
	if _xr_interface and _xr_interface.is_initialized():
		if _last_xr_aa_mult < 0.0:
			_last_xr_aa_mult = swapchain_mult
			_xr_interface.render_target_size_multiplier = swapchain_mult
		if vp:
			vp.scaling_3d_scale = 1.0
	elif vp:
		vp.scaling_3d_scale = 1.0 if (OS.get_name() == "Windows" or disable_aa) else OVERALL_AA_MULTIPLIER

	if ui_anchor:
		var ui_vp := ui_anchor.get_node_or_null("UISubViewport") as SubViewport
		if ui_vp:
			ui_vp.msaa_2d = Viewport.MSAA_2X
			ui_vp.anisotropic_filtering_level = Viewport.ANISOTROPY_4X
	if adjustment_anchor:
		var adj_vp := adjustment_anchor.get_node_or_null("AdjustmentSubViewport") as SubViewport
		if adj_vp:
			adj_vp.msaa_2d = Viewport.MSAA_2X
			adj_vp.anisotropic_filtering_level = Viewport.ANISOTROPY_4X

	for layer in [quad_left, quad_right, cyl_left, cyl_right, eq_left, eq_right, webview_quad, webview_cylinder]:
		if layer:
			layer.swapchain_state_min_filter = OpenXRCompositionLayer.FILTER_LINEAR
			layer.swapchain_state_mag_filter = OpenXRCompositionLayer.FILTER_CUBIC
			layer.swapchain_state_max_anisotropy = 4.0

func _init_exo_plugin() -> void:
	if Engine.has_singleton("PWExoPlayer"):
		_exo_plugin = Engine.get_singleton("PWExoPlayer")
		_exo_java_class = JavaClassWrapper.wrap("com.pwplayer.exo.PWExoPlayerPlugin")
		_exo_plugin.connect("video_size_changed", _on_video_size_changed)
		_exo_plugin.connect("codec_info_changed", _on_codec_info_changed)
		_exo_plugin.connect("playback_state_changed", _on_playback_state_changed)
		_exo_plugin.connect("is_playing_changed", _on_is_playing_changed)
		_exo_plugin.connect("player_error", _on_player_error)
		_exo_plugin.connect("media_list_ready", _on_media_list_ready)
		_exo_plugin.connect("local_dir_list_ready", _on_android_local_dir_ready)
		_exo_plugin.connect("smb_list_ready", _on_smb_list_ready)
		_exo_plugin.connect("smb_sub_list_ready", _on_smb_sub_list_ready)
		_exo_plugin.connect("smb_sub_loaded", _on_smb_sub_loaded)
		_exo_plugin.connect("local_sub_list_ready", _on_local_sub_list_ready)
		_exo_plugin.connect("local_sub_loaded", _on_smb_sub_loaded)
		_exo_plugin.connect("embedded_sub_tracks_changed", _on_embedded_sub_tracks_changed)
		_exo_plugin.connect("embedded_cue_changed", _on_embedded_cue_changed)
		_exo_plugin.connect("embedded_cue_bitmap_changed", _on_embedded_cue_bitmap_changed)
		_exo_plugin.connect("audio_tracks_changed", _on_audio_tracks_changed)
		_exo_plugin.connect("webview_url_changed", _on_webview_url_changed)
		_exo_plugin.connect("webview_video_link_clicked", _on_webview_video_link_clicked)
		_exo_plugin.connect("webview_plex_request", _on_plex_request, CONNECT_DEFERRED)
		_exo_plugin.connect("image_ready", _on_android_image_ready)
		_exo_plugin.connect("dlna_locations_ready", _on_android_dlna_locations_ready)
		_exo_plugin.connect("file_search_results_ready", _on_android_file_search_ready)
		_exo_plugin.connect("file_op_finished", _on_android_file_op_finished)
		_exo_plugin.connect("usb_volumes_changed", _on_android_usb_volumes_changed)
		_exo_plugin.connect("permission_result", _on_permission_result)
		print("PWExoPlayer native Android plugin ready")
		_apply_video_adjustments()
		_apply_audio_delay()
		if _exo_plugin.hasStoragePermission():
			_exo_plugin.listLocalDirectory("")
	else:
		print("PWExoPlayer singleton not available (non-Android environment)")

func _init_win_player() -> void:
	if _exo_plugin != null or OS.get_name() != "Windows":
		return
	if ClassDB.class_exists(&"PWWinPlayer"):
		_win_player = ClassDB.instantiate(&"PWWinPlayer")
		if _win_player != null:
			_win_stage = WinVideoStageScript.new()
			_win_stage.name = "WindowsVideoStage"
			if video_stage:
				video_stage.add_child(_win_stage)
			else:
				add_child(_win_stage)
			_win_stage.configure_player_vulkan(_win_player)
			# Hide Android-only OpenXR composition layers on Windows so only WinVideoStage renders video.
			for layer in [quad_left, quad_right, cyl_left, cyl_right, eq_left, eq_right, webview_quad, webview_cylinder]:
				if layer:
					layer.visible = false
			print("PWWinPlayer native Windows libmpv backend ready")
			_apply_video_adjustments()
			_apply_audio_delay()

func _get_active_position_ms() -> int:
	if _exo_plugin != null:
		return int(_exo_plugin.getPositionMs())
	if _win_player != null:
		return int(_win_player.call("get_position_ms"))
	return _jf_last_pos_ms

func _get_active_duration_ms() -> int:
	if _exo_plugin != null:
		return int(_exo_plugin.getDurationMs())
	if _win_player != null:
		return int(_win_player.call("get_duration_ms"))
	return 0

func _get_active_is_playing() -> bool:
	if _exo_plugin != null:
		return bool(_exo_plugin.isPlaying())
	if _win_player != null:
		return bool(_win_player.call("is_playing"))
	return false

func _poll_win_player() -> void:
	if _win_player == null or _viewing_image:
		return
	var err_msg: String = _win_player.call("pop_error")
	if not err_msg.is_empty():
		_on_player_error(err_msg)

	if _win_stage != null:
		var seq: int = int(_win_player.call("get_frame_seq"))
		if seq != _win_last_frame_seq:
			_win_last_frame_seq = seq
			var fw: int = int(_win_player.call("get_frame_width"))
			var fh: int = int(_win_player.call("get_frame_height"))
			if fw > 0 and fh > 0:
				_win_stage.update_from_player(_win_player, fw, fh, seq)

	var vw: int = int(_win_player.call("get_video_width"))
	var vh: int = int(_win_player.call("get_video_height"))
	if vw != _win_last_w or vh != _win_last_h:
		_win_last_w = vw
		_win_last_h = vh
		_on_video_size_changed(vw, vh)

	var vc: String = _win_player.call("get_video_codec")
	var ac: String = _win_player.call("get_audio_codec")
	if vc != _win_last_vcodec or ac != _win_last_acodec:
		_win_last_vcodec = vc
		_win_last_acodec = ac
		_on_codec_info_changed(vc, ac)

	var st: String = _win_player.call("get_playback_state")
	if st != _win_last_state:
		_win_last_state = st
		_on_playback_state_changed(st)

	var playing_now: bool = bool(_win_player.call("is_playing"))
	if playing_now != _win_last_playing:
		_win_last_playing = playing_now
		_on_is_playing_changed(playing_now)

	var ajson: String = _win_player.call("get_audio_tracks_json")
	if ajson != _win_last_atracks_json:
		_win_last_atracks_json = ajson
		_on_audio_tracks_changed(ajson)

	var sjson: String = _win_player.call("get_sub_tracks_json")
	if sjson != _win_last_stracks_json:
		_win_last_stracks_json = sjson
		_on_embedded_sub_tracks_changed(sjson)

	var stxt: String = _win_player.call("get_sub_text")
	if stxt != _win_last_sub_text:
		_win_last_sub_text = stxt
		_on_embedded_cue_changed(stxt)

func _win_run_bg(task: Callable) -> void:
	for i in range(_win_bg_tasks.size() - 1, -1, -1):
		var tid := _win_bg_tasks[i]
		if WorkerThreadPool.is_task_completed(tid):
			WorkerThreadPool.wait_for_task_completion(tid)
			_win_bg_tasks.remove_at(i)
	var new_tid := WorkerThreadPool.add_task(task)
	_win_bg_tasks.append(new_tid)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		_record_current_video_position(true)

func _exit_tree() -> void:
	_record_current_video_position(true)
	_win_cancel_flag[0] = true
	for tid in _win_bg_tasks:
		WorkerThreadPool.wait_for_task_completion(tid)
	_win_bg_tasks.clear()
	if _win_stage != null:
		_win_stage.clear_frame()
	if _image_stage != null:
		_image_stage.clear_frame()
	if _win_player != null:
		_win_player.call("shutdown")
		_win_player = null

func _try_auto_load_win_subtitle(video_path: String) -> void:
	if video_path.begins_with("\\\\"):
		_win_sub_req_id += 1
		var req_id := _win_sub_req_id
		_win_run_bg(func():
			var match_sub := WinMediaBridgeScript.find_matching_subtitle(video_path, _win_cancel_flag)
			if match_sub.is_empty() or bool(_win_cancel_flag[0]):
				return
			var res := WinMediaBridgeScript.read_text_file(str(match_sub["path"]))
			if bool(res.get("ok", false)) and not bool(_win_cancel_flag[0]):
				call_deferred("_on_win_auto_sub_loaded", req_id, str(match_sub["name"]), str(res["content"]))
		)
		return
	var match_sub := WinMediaBridgeScript.find_matching_subtitle(video_path)
	if match_sub.is_empty():
		return
	var res := WinMediaBridgeScript.read_text_file(str(match_sub["path"]))
	if bool(res.get("ok", false)):
		_on_smb_sub_loaded(str(match_sub["name"]), str(res["content"]), "")

func _on_win_auto_sub_loaded(req_id: int, sub_name: String, content: String) -> void:
	if req_id != _win_sub_req_id or not _has_video_loaded:
		return
	_on_smb_sub_loaded(sub_name, content, "")

func _process(delta: float) -> void:
	if plex.timed_out():
		plex.finish_handoff(false, not _plex_opening.is_empty())
	if _exo_plugin != null and not _surfaces_bound:
		_bind_active_surfaces(false)
	if _exo_plugin != null and _webview_open:
		_bind_webview_surface(false)
	if _win_player != null:
		_poll_win_player()
		if _webview_open:
			if ui_anchor != null and ui_anchor.visible:
				ui_anchor.visible = false
			_poll_win_webview()

	if _ui_auto_hide_armed and _has_video_loaded and (is_playing or _viewing_image) and playback_state == "ready":
		_ui_auto_hide_armed = false
		if ui_anchor != null and ui_anchor.visible and not _webview_open:
			_ui_auto_hide_countdown_active = true
			_ui_auto_hide_elapsed = 0.0

	if _ui_auto_hide_countdown_active:
		if not _has_video_loaded or not (is_playing or _viewing_image) or _webview_open or ui_anchor == null or not ui_anchor.visible:
			_cancel_ui_auto_hide()
		else:
			_ui_auto_hide_elapsed += delta
			if _ui_auto_hide_elapsed >= UI_AUTO_HIDE_DELAY_SEC:
				_cancel_ui_auto_hide()
				hide_ui()

	if _exo_plugin != null or _win_player != null:
		_sub_poll_timer += delta
		if _sub_poll_timer >= 0.08:
			_sub_poll_timer = 0.0
			_update_subtitle_display()

		_poll_timer += delta
		if _poll_timer >= 0.25:
			_poll_timer = 0.0
			var pos_ms := _get_active_position_ms()
			var dur_ms := _get_active_duration_ms()
			var playing := _get_active_is_playing()
			if vr_ui and vr_ui.has_method("update_timeline"):
				vr_ui.update_timeline(pos_ms, dur_ms, playing)
			timeline_updated.emit(pos_ms, dur_ms, playing)
			if plex.active() and playback_state == "ready":
				plex.report("playing" if playing else "paused", pos_ms, dur_ms)
		if _has_video_loaded and is_playing and not _viewing_image and _pending_resume_seek_ms == 0:
			_resume_save_timer += delta
			if _resume_save_timer >= 3.0:
				_resume_save_timer = 0.0
				_record_current_video_position(true)

	if not _jf_item_id.is_empty() and _active_cast_client != null:
		_jf_last_pos_ms = _get_active_position_ms()
		_jf_progress_timer += delta
		if _jf_progress_timer >= 10.0:
			_jf_progress_timer = 0.0
			_active_cast_client.report_playback_progress(
				_jf_item_id, _jf_media_source_id, _jf_play_session_id,
				_jf_last_pos_ms, not is_playing, "TimeUpdate"
			)

func get_active_sub_mode() -> int:
	match projection_mode:
		ProjectionMode.FLAT:
			return flat_sub_mode
		ProjectionMode.VR180:
			return vr180_sub_mode
		_:
			return 0 # VR360 is always EquiRect

func is_fisheye_active() -> bool:
	return projection_mode == ProjectionMode.VR180 and vr180_sub_mode == VR180SubMode.FISHEYE

func is_alpha_pack_active() -> bool:
	return alpha_pack_enabled and is_fisheye_active() and (OS.get_name() == "Android")

func _get_active_layer_pair() -> Array:
	match projection_mode:
		ProjectionMode.FLAT:
			return [cyl_left, cyl_right] if flat_sub_mode == FlatSubMode.CURVE else [quad_left, quad_right]
		ProjectionMode.VR180, ProjectionMode.VR360:
			return [eq_left, eq_right]
	return [quad_left, quad_right]

func _apply_projection_visibility() -> void:
	var all_layers: Array = [quad_left, quad_right, cyl_left, cyl_right, eq_left, eq_right]
	for layer in all_layers:
		if layer:
			layer.visible = false

	if _win_stage != null or _viewing_image:
		_apply_screen_transform()
		return

	if _image_stage != null:
		_image_stage.hide_all()

	var pair := _get_active_layer_pair()
	var left_layer: OpenXRCompositionLayer = pair[0]
	var right_layer: OpenXRCompositionLayer = pair[1]

	if left_layer:
		left_layer.visible = _has_video_loaded
		left_layer.eye_visibility = (
			OpenXRCompositionLayer.EYE_VISIBILITY_BOTH
			if stereo_mode == StereoMode.MONO
			else OpenXRCompositionLayer.EYE_VISIBILITY_LEFT
		)
	if right_layer:
		right_layer.visible = _has_video_loaded and (stereo_mode != StereoMode.MONO)
		right_layer.eye_visibility = OpenXRCompositionLayer.EYE_VISIBILITY_RIGHT

	# Full vertical hemisphere (-90..+90 deg). Godot's OpenXRCompositionLayerEquirect
	# expects positive angles strictly <= Math::PI/2.0 in double precision; using float(PI*0.5)
	# slightly exceeds double PI/2 and gets rejected silently, so use 1.57079.
	const SPHERE_HALF_V := 1.57079
	if projection_mode == ProjectionMode.VR180 and eq_left and eq_right:
		eq_left.central_horizontal_angle = PI
		eq_right.central_horizontal_angle = PI
		eq_left.upper_vertical_angle = SPHERE_HALF_V
		eq_left.lower_vertical_angle = SPHERE_HALF_V
		eq_right.upper_vertical_angle = SPHERE_HALF_V
		eq_right.lower_vertical_angle = SPHERE_HALF_V
	elif projection_mode == ProjectionMode.VR360 and eq_left and eq_right:
		eq_left.central_horizontal_angle = TAU
		eq_right.central_horizontal_angle = TAU
		eq_left.upper_vertical_angle = SPHERE_HALF_V
		eq_left.lower_vertical_angle = SPHERE_HALF_V
		eq_right.upper_vertical_angle = SPHERE_HALF_V
		eq_right.lower_vertical_angle = SPHERE_HALF_V

	var alpha_on := is_alpha_pack_active()
	var eq_hole_punch := not (alpha_on and passthrough_enabled)
	if eq_left:
		eq_left.alpha_blend = alpha_on
		eq_left.enable_hole_punch = eq_hole_punch
	if eq_right:
		eq_right.alpha_blend = alpha_on
		eq_right.enable_hole_punch = eq_hole_punch

	if _exo_plugin:
		_exo_plugin.setFisheyeMode(is_fisheye_active())
		_exo_plugin.setAlphaPackMode(alpha_on)
	_sync_layer_surface_sizes()
	_apply_screen_transform()
	_surfaces_bound = false
	_bind_active_surfaces(true)

func _sync_layer_surface_sizes() -> void:
	if video_width <= 0 or video_height <= 0:
		return
	var eye_w := video_width
	var eye_h := video_height
	if stereo_mode == StereoMode.SBS:
		eye_w = maxi(1, int(eye_w / 2))
	elif stereo_mode == StereoMode.TB:
		eye_h = maxi(1, int(eye_h / 2))
	# Clamp to Meta Quest 3 OpenXR maximum swapchain dimension (4096x4096 per eye).
	var target_size := Vector2i(clampi(eye_w, 64, 4096), clampi(eye_h, 64, 4096))
	var changed := false
	for layer in _get_active_layer_pair():
		if layer and layer.android_surface_size != target_size:
			layer.android_surface_size = target_size
			changed = true
	if changed:
		_surfaces_bound = false

func _apply_screen_transform() -> void:
	var eff_w := float(maxi(video_width, 1))
	var eff_h := float(maxi(video_height, 1))
	if stereo_mode == StereoMode.SBS:
		eff_w *= 0.5
	elif stereo_mode == StereoMode.TB:
		eff_h *= 0.5
	# Flat Only Full (1:1 pixel ratio) vs Half (2:1 pixel ratio, e.g. Half-SBS / Half-TB).
	if projection_mode == ProjectionMode.FLAT and flat_half_mode:
		if stereo_mode == StereoMode.TB:
			eff_h *= 2.0
		else:
			eff_w *= 2.0
	var aspect := clampf(eff_w / eff_h, 0.35, 4.0)

	# Flat Quad screen sizing & vertical elevation arc around viewer
	var pos_y_rad := deg_to_rad(screen_pos_y_deg)
	var quad_w := 3.6 * screen_scale
	var quad_h := quad_w / aspect
	for q in [quad_left, quad_right]:
		if q:
			q.quad_size = Vector2(quad_w, quad_h)
			q.position = Vector3(0.0, screen_distance * sin(pos_y_rad), -screen_distance * cos(pos_y_rad))
			q.rotation = Vector3(pos_y_rad, 0.0, 0.0)

	# Curved Cylinder screen sizing & vertical elevation arc around viewer
	var cyl_radius := screen_distance * 1.05
	var cyl_angle := clampf(deg_to_rad(85.0 * screen_scale), deg_to_rad(30.0), deg_to_rad(150.0))
	for c in [cyl_left, cyl_right]:
		if c:
			c.radius = cyl_radius
			c.central_angle = cyl_angle
			c.aspect_ratio = aspect
			c.fallback_segments = 32
			c.position = Vector3.ZERO
			c.rotation = Vector3(pos_y_rad, 0.0, 0.0)

	# Spherical surface centered at viewer (local -Z faces forward)
	var eq_radius := alpha_pack_distance if is_alpha_pack_active() else 12.0
	for eq in [eq_left, eq_right]:
		if eq:
			eq.radius = eq_radius
			eq.fallback_segments = 48
			eq.position = Vector3.ZERO
			eq.rotation = Vector3(pos_y_rad, 0.0, 0.0)

	if _win_stage != null:
		_win_stage.configure(
			_has_video_loaded,
			projection_mode,
			flat_sub_mode,
			vr180_sub_mode,
			stereo_mode,
			swap_eyes,
			Vector2(quad_w, quad_h),
			screen_distance,
			cyl_radius,
			cyl_angle,
			aspect,
			screen_pos_y_deg
		)
	if _image_stage != null:
		_image_stage.configure(
			_has_video_loaded and _viewing_image,
			projection_mode,
			flat_sub_mode,
			vr180_sub_mode,
			StereoMode.MONO if stereo_mode == StereoMode.FS else stereo_mode,
			swap_eyes,
			Vector2(quad_w, quad_h),
			screen_distance,
			cyl_radius,
			cyl_angle,
			aspect,
			screen_pos_y_deg
		)
	_apply_video_adjustments()

func _bind_active_surfaces(force: bool) -> void:
	if _exo_plugin == null or _exo_java_class == null:
		return
	var pair := _get_active_layer_pair()
	var left_layer: OpenXRCompositionLayer = pair[0]
	var right_layer: OpenXRCompositionLayer = pair[1]
	if left_layer == null:
		return

	var left_surf = left_layer.get_android_surface()
	if left_surf == null:
		return
	var right_surf = right_layer.get_android_surface() if (right_layer and stereo_mode != StereoMode.MONO) else null

	if not force and left_surf == _last_left_surface and right_surf == _last_right_surface and _surfaces_bound:
		return

	_last_left_surface = left_surf
	_last_right_surface = right_surf
	_exo_java_class.call("setSurfacesStatic", left_surf, right_surf)
	# Keep retrying in _process if stereo mode is active and right_surf isn't ready yet.
	_surfaces_bound = (stereo_mode == StereoMode.MONO) or (right_surf != null)

static func is_image_path(path_or_name: String) -> bool:
	return WinMediaBridgeScript.is_image_file(path_or_name)

func _get_image_stage() -> WinVideoStageScript:
	if _win_stage != null:
		return _win_stage
	if _image_stage == null:
		_image_stage = WinVideoStageScript.new()
		_image_stage.name = "StaticImageStage"
		if video_stage:
			video_stage.add_child(_image_stage)
		else:
			add_child(_image_stage)
	return _image_stage

func _cancel_active_image_mode() -> void:
	_viewing_image = false
	_image_req_id += 1
	if _image_http != null:
		_image_http.cancel_request()
	if _image_stage != null:
		_image_stage.clear_frame()

func _begin_image_load_common() -> int:
	_viewing_image = true
	_image_req_id += 1
	_pending_image_is_spatial = false
	_pending_image_fmt_override = ""
	if _image_http != null:
		_image_http.cancel_request()
	if _win_player != null:
		_win_player.call("close_video")
	is_playing = false
	playback_state = "buffering"
	state_updated.emit("buffering", false)
	return _image_req_id

func _load_image_from_path_async(req_id: int, path: String) -> void:
	var max_dim := 8192 if OS.get_name() == "Windows" else 4096
	var wp: Object = _win_player
	_win_run_bg(func():
		var res := WinMediaBridgeScript.load_image_from_path(path, max_dim, _win_cancel_flag, wp)
		if not bool(_win_cancel_flag[0]):
			call_deferred("_on_static_image_loaded", req_id, res)
	)

func _fetch_remote_image_async(req_id: int, url: String, ext_hint: String = "") -> void:
	if _image_http == null:
		_image_http = HTTPRequest.new()
		_image_http.name = "ImageHTTPRequest"
		_image_http.timeout = 20.0
		add_child(_image_http)
		_image_http.request_completed.connect(_on_remote_image_http_completed)
	_image_http.set_meta("req_id", req_id)
	var url_ext := url.split("?")[0].get_extension()
	_image_http.set_meta("ext", ext_hint if not ext_hint.is_empty() else url_ext)
	_image_http.cancel_request()
	var err := _image_http.request(url)
	if err != OK:
		_on_static_image_loaded(req_id, {"ok": false, "error": "Failed to fetch image URL (err=%d)" % err})

func _on_remote_image_http_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var req_id := int(_image_http.get_meta("req_id", -1))
	var ext := str(_image_http.get_meta("ext", ""))
	if req_id != _image_req_id or not _viewing_image:
		return
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		_on_static_image_loaded(req_id, {"ok": false, "error": "Image HTTP error (%d)" % response_code})
		return
	if _exo_plugin != null and HeicSpatialParserScript.is_heic_bytes(body, ext):
		var tmp_path := "user://pw_dlna_heic_tmp.heic"
		var f := FileAccess.open(tmp_path, FileAccess.WRITE)
		if f != null:
			f.store_buffer(body)
			f.close()
			_exo_plugin.decodeHeicFile(ProjectSettings.globalize_path(tmp_path))
			return
	var max_dim := 8192 if OS.get_name() == "Windows" else 4096
	var wp: Object = _win_player
	_win_run_bg(func():
		var res := WinMediaBridgeScript.decode_image_bytes(body, ext, max_dim, wp)
		if not bool(_win_cancel_flag[0]):
			call_deferred("_on_static_image_loaded", req_id, res)
	)

func _on_android_image_ready(cache_path: String, ext: String, err_msg: String) -> void:
	if not _viewing_image or not _has_video_loaded:
		return
	var req_id := _image_req_id
	if not err_msg.is_empty() or cache_path.is_empty():
		_on_static_image_loaded(req_id, {"ok": false, "error": err_msg if not err_msg.is_empty() else "Image load failed"})
		return
	_pending_image_is_spatial = (ext == "heic_spatial")
	if ext == "heic_spatial":
		_pending_image_fmt_override = "HEIC Spatial"
	elif ext == "heic":
		_pending_image_fmt_override = "HEIC"
	else:
		_pending_image_fmt_override = ""
	_load_image_from_path_async(req_id, cache_path)

func _on_static_image_loaded(req_id: int, res: Dictionary) -> void:
	if req_id != _image_req_id or not _viewing_image or not _has_video_loaded:
		return
	if not bool(res.get("ok", false)):
		_on_player_error(str(res.get("error", "Failed to load image")))
		playback_state = "idle"
		state_updated.emit("idle", false)
		return
	var img: Image = res["image"]
	var stage := _get_image_stage()
	if stage == null or not stage.set_static_image(img):
		_on_player_error("Failed to create image texture")
		return
	var is_spatial := bool(res.get("is_spatial", false)) or _pending_image_is_spatial
	var fmt_override := _pending_image_fmt_override
	_pending_image_is_spatial = false
	_pending_image_fmt_override = ""
	if is_spatial:
		projection_mode = ProjectionMode.FLAT
		flat_sub_mode = FlatSubMode.FLAT
		stereo_mode = StereoMode.SBS
		alpha_pack_enabled = false
		settings_changed.emit(projection_mode, get_active_sub_mode(), stereo_mode, swap_eyes)
	video_width = int(res.get("width", img.get_width()))
	video_height = int(res.get("height", img.get_height()))
	video_codec = fmt_override if not fmt_override.is_empty() else str(res.get("format", "IMG"))
	audio_codec = ""
	is_playing = false
	playback_state = "ready"
	_apply_projection_visibility()
	video_info_updated.emit(current_title, video_width, video_height)
	codec_info_updated.emit(video_codec, audio_codec)
	state_updated.emit("ready", false)
	timeline_updated.emit(0, 0, false)
	if vr_ui and vr_ui.has_method("update_timeline"):
		vr_ui.update_timeline(0, 0, false)
	status_message.emit(_tr("status_ready", [current_title]))

func load_video(path_or_url: String, display_name: String = "", plex_item: Dictionary = {}) -> void:
	if not _loading_jellyfin_item:
		_stop_server_session()
	_folder_playlist.clear()
	_folder_playlist_index = -1
	_clear_active_smb_info()
	_clear_active_local_info()
	_clear_subtitle()
	_clear_audio_tracks()
	active_source = MediaSource.STREAM
	_has_video_loaded = true
	_arm_ui_auto_hide()
	current_title = display_name if not display_name.is_empty() else path_or_url.get_file()
	_auto_detect_format(current_title + " " + str(plex_item.get("filename", "")) if not plex_item.is_empty() else current_title)
	if plex_item.is_empty() and (is_image_path(current_title) or is_image_path(path_or_url)):
		var req_id := _begin_image_load_common()
		if _exo_plugin:
			_exo_plugin.closeVideo()
		_apply_projection_visibility()
		video_info_updated.emit(current_title, 0, 0)
		status_message.emit("Loading image: " + current_title)
		if path_or_url.begins_with("http://") or path_or_url.begins_with("https://"):
			_fetch_remote_image_async(req_id, path_or_url)
		else:
			_load_image_from_path_async(req_id, path_or_url)
		return
	_cancel_active_image_mode()
	# Never persist signed playback URLs. Commit the Plex media key only on ready.
	if not plex_item.is_empty() or is_sensitive_web_url(path_or_url):
		_prepare_video_resume("")
	else:
		_prepare_video_resume("url:" + path_or_url.strip_edges())
	_apply_projection_visibility()
	video_info_updated.emit(current_title, video_width, video_height)
	status_message.emit("Loading: " + current_title)
	if _exo_plugin:
		_exo_plugin.setStereoMode(stereo_mode)
		_exo_plugin.setFisheyeMode(is_fisheye_active())
		_exo_plugin.setAlphaPackMode(is_alpha_pack_active())
		_exo_plugin.setSwapEyes(swap_eyes)
		_bind_active_surfaces(true)
		_exo_plugin.loadUri(path_or_url)
	elif _win_player:
		_win_player.call("open_uri", path_or_url)
	else:
		status_message.emit("Desktop preview cannot run ExoPlayer. Deploy to Quest 3 to play: " + current_title)

func load_local_video(uri_or_path: String, display_name: String = "", file_path: String = "", rel_folder: String = "") -> void:
	_stop_server_session()
	_clear_active_smb_info()
	_clear_subtitle()
	_clear_audio_tracks()
	active_source = MediaSource.LOCAL
	_last_local_uri = uri_or_path
	_last_local_file_path = file_path
	_last_local_folder = rel_folder
	_has_video_loaded = true
	_arm_ui_auto_hide()
	current_title = display_name if not display_name.is_empty() else uri_or_path.get_file()
	_auto_detect_format(current_title)
	var target_path := file_path if not file_path.is_empty() else uri_or_path
	if is_image_path(current_title) or is_image_path(target_path):
		var req_id := _begin_image_load_common()
		_apply_projection_visibility()
		video_info_updated.emit(current_title, 0, 0)
		status_message.emit("Loading image: " + current_title)
		if _exo_plugin:
			_exo_plugin.loadLocalImage(uri_or_path, file_path)
		else:
			_load_image_from_path_async(req_id, target_path)
		return
	_cancel_active_image_mode()
	_prepare_video_resume("local:" + target_path)
	_apply_projection_visibility()
	video_info_updated.emit(current_title, video_width, video_height)
	status_message.emit("Loading local video: " + current_title)
	if _exo_plugin:
		_exo_plugin.setStereoMode(stereo_mode)
		_exo_plugin.setFisheyeMode(is_fisheye_active())
		_exo_plugin.setAlphaPackMode(is_alpha_pack_active())
		_exo_plugin.setSwapEyes(swap_eyes)
		_bind_active_surfaces(true)
		_exo_plugin.loadLocalVideo(uri_or_path, file_path, rel_folder, current_title)
	elif _win_player:
		_win_player.call("open_uri", target_path)
		_try_auto_load_win_subtitle(target_path)
	else:
		status_message.emit("Desktop preview cannot run ExoPlayer. Deploy to Quest 3 to play: " + current_title)

func _auto_detect_format(title: String) -> void:
	var lower := title.to_lower()
	var new_proj := projection_mode
	var new_flat_sub := flat_sub_mode
	var new_vr180_sub := vr180_sub_mode
	var new_stereo := stereo_mode
	var new_alpha_pack := false

	if OS.get_name() == "Android" and (
		"_alpha" in lower
		or "-alpha" in lower
		or "alphapack" in lower
		or "alpha-pack" in lower
		or "alpha_pack" in lower
	):
		new_alpha_pack = true
		new_proj = ProjectionMode.VR180
		new_vr180_sub = VR180SubMode.FISHEYE
		new_stereo = StereoMode.SBS
	elif "fisheye" in lower or "fish" in lower:
		new_proj = ProjectionMode.VR180
		new_vr180_sub = VR180SubMode.FISHEYE
	elif "180" in lower or "vr180" in lower:
		new_proj = ProjectionMode.VR180
		new_vr180_sub = VR180SubMode.EQUIRECT
	elif "360" in lower or "vr360" in lower or "equirect" in lower:
		new_proj = ProjectionMode.VR360
	elif "curve" in lower or "curved" in lower:
		new_proj = ProjectionMode.FLAT
		new_flat_sub = FlatSubMode.CURVE

	if not new_alpha_pack:
		if (
			"frameseq" in lower
			or "frame_seq" in lower
			or "frame-seq" in lower
			or "frame sequential" in lower
			or "frame-sequential" in lower
			or "frame_sequential" in lower
			or "3d.fs" in lower
			or "3d_fs" in lower
			or "3d-fs" in lower
			or "_fs." in lower
			or "-fs." in lower
			or ".fs." in lower
		):
			new_stereo = StereoMode.FS
		elif "sbs" in lower or "lr" in lower or "side-by-side" in lower or "side_by_side" in lower:
			new_stereo = StereoMode.SBS
		elif "tb" in lower or "ou" in lower or "top-bottom" in lower or "over_under" in lower or "over-under" in lower:
			new_stereo = StereoMode.TB
		elif "mono" in lower or "2d" in lower:
			new_stereo = StereoMode.MONO

	if (
		new_proj != projection_mode
		or new_flat_sub != flat_sub_mode
		or new_vr180_sub != vr180_sub_mode
		or new_stereo != stereo_mode
		or new_alpha_pack != alpha_pack_enabled
	):
		projection_mode = new_proj
		flat_sub_mode = new_flat_sub
		vr180_sub_mode = new_vr180_sub
		stereo_mode = new_stereo
		alpha_pack_enabled = new_alpha_pack
		if alpha_pack_enabled:
			if video_stage and xr_camera:
				video_stage.global_position = xr_camera.global_position
			_desired_passthrough = true
			_apply_environment(true)
		_apply_projection_visibility()
		_apply_subtitle_sprite_scale()
		settings_changed.emit(projection_mode, get_active_sub_mode(), stereo_mode, swap_eyes)

func set_projection_mode(mode: int) -> void:
	projection_mode = clampi(mode, ProjectionMode.FLAT, ProjectionMode.VR360)
	if not is_fisheye_active():
		alpha_pack_enabled = false
	_save_view_settings()
	_apply_projection_visibility()
	settings_changed.emit(projection_mode, get_active_sub_mode(), stereo_mode, swap_eyes)

func set_sub_mode(sub: int) -> void:
	match projection_mode:
		ProjectionMode.FLAT:
			flat_sub_mode = clampi(sub, FlatSubMode.FLAT, FlatSubMode.CURVE)
		ProjectionMode.VR180:
			vr180_sub_mode = clampi(sub, VR180SubMode.EQUIRECT, VR180SubMode.FISHEYE)
		ProjectionMode.VR360:
			pass # VR360 only supports EquiRect
	if not is_fisheye_active():
		alpha_pack_enabled = false
	_save_view_settings()
	_apply_projection_visibility()
	settings_changed.emit(projection_mode, get_active_sub_mode(), stereo_mode, swap_eyes)

func set_alpha_pack(enabled: bool) -> void:
	if OS.get_name() != "Android":
		alpha_pack_enabled = false
		return
	alpha_pack_enabled = enabled
	if alpha_pack_enabled:
		projection_mode = ProjectionMode.VR180
		vr180_sub_mode = VR180SubMode.FISHEYE
		stereo_mode = StereoMode.SBS
		if video_stage and xr_camera:
			video_stage.global_position = xr_camera.global_position
		if _exo_plugin:
			_exo_plugin.setStereoMode(stereo_mode)
		_desired_passthrough = true
		_apply_environment(true)
	_apply_projection_visibility()
	_apply_subtitle_sprite_scale()
	settings_changed.emit(projection_mode, get_active_sub_mode(), stereo_mode, swap_eyes)
	player_controls_synced.emit()

func set_flat_half_mode(half_enabled: bool) -> void:
	flat_half_mode = half_enabled
	_save_view_settings()
	_apply_screen_transform()
	settings_changed.emit(projection_mode, get_active_sub_mode(), stereo_mode, swap_eyes)

func set_stereo_mode(mode: int) -> void:
	stereo_mode = clampi(mode, StereoMode.MONO, StereoMode.FS)
	_save_view_settings()
	if _exo_plugin:
		_exo_plugin.setStereoMode(stereo_mode)
	if _win_stage != null and stereo_mode == StereoMode.FS:
		_win_stage.reset_frame_sequential()
	_apply_projection_visibility()
	_apply_subtitle_sprite_scale()
	settings_changed.emit(projection_mode, get_active_sub_mode(), stereo_mode, swap_eyes)

func set_swap_eyes(swap: bool) -> void:
	swap_eyes = swap
	if _exo_plugin:
		_exo_plugin.setSwapEyes(swap_eyes)
	_apply_screen_transform()
	settings_changed.emit(projection_mode, get_active_sub_mode(), stereo_mode, swap_eyes)

func close_video() -> void:
	_record_current_video_position(true)
	_active_media_key = ""
	_pending_resume_seek_ms = 0
	_cancel_ui_auto_hide()
	_cancel_active_image_mode()
	_stop_server_session()
	_clear_active_smb_info()
	_clear_active_local_info()
	_clear_subtitle()
	_clear_audio_tracks()
	active_source = MediaSource.NONE
	_has_video_loaded = false
	alpha_pack_enabled = false
	current_title = "No video loaded"
	video_width = 0
	video_height = 0
	video_codec = ""
	audio_codec = ""
	is_playing = false
	playback_state = "idle"
	if _exo_plugin:
		_exo_plugin.setAlphaPackMode(false)
		_exo_plugin.closeVideo()
	if _win_player:
		_win_player.call("close_video")
	if _win_stage:
		_win_stage.clear_frame()
	# Hide all composition layers so nothing blocks the passthrough cameras.
	for layer in [quad_left, quad_right, cyl_left, cyl_right, eq_left, eq_right]:
		if layer:
			layer.visible = false
	if eq_left:
		eq_left.alpha_blend = false
		eq_left.enable_hole_punch = true
	if eq_right:
		eq_right.alpha_blend = false
		eq_right.enable_hole_punch = true
	_surfaces_bound = false
	_desired_passthrough = true
	_apply_environment(true)
	_apply_overall_aa()
	if OS.get_name() == "Windows" and (not kiosk_mode_active) and (not _webview_open) and ui_anchor != null and not ui_anchor.visible:
		show_ui()
	video_closed.emit()
	status_message.emit(_tr("status_video_closed"))

func set_screen_scale(val: float) -> void:
	screen_scale = clampf(val, 0.5, 2.2)
	_apply_screen_transform()
	player_controls_synced.emit()

func set_screen_distance(val: float) -> void:
	screen_distance = clampf(val, 1.5, 8.0)
	_apply_screen_transform()
	player_controls_synced.emit()

func set_screen_pos_y(deg: float) -> void:
	screen_pos_y_deg = clampf(deg, SCREEN_POS_Y_MIN_DEG, SCREEN_POS_Y_MAX_DEG)
	_save_view_settings()
	_apply_screen_transform()
	player_controls_synced.emit()

func set_alpha_pack_distance(val: float) -> void:
	alpha_pack_distance = clampf(val, 0.6, 1.5)
	_save_view_settings()
	_apply_screen_transform()
	player_controls_synced.emit()

func _apply_video_adjustments() -> void:
	var prof := video_color_profile if video_adjustments_enabled else ColorProfile.STANDARD
	var cs := video_color_space if video_adjustments_enabled else ColorSpace.AUTO_SRGB
	var br := video_brightness if video_adjustments_enabled else 0.0
	var ct := video_contrast if video_adjustments_enabled else 1.0
	var gm := video_gamma if video_adjustments_enabled else 1.0
	var hu := video_hue if video_adjustments_enabled else 0.0
	var sa := video_saturation if video_adjustments_enabled else 1.0
	var ho := video_horiz_offset if video_adjustments_enabled else 0.0
	var zm := video_zoom if video_adjustments_enabled else 1.0
	if _exo_plugin:
		_exo_plugin.setVideoColorProfile(prof, cs)
		_exo_plugin.setVideoContrastGamma(ct, gm)
		_exo_plugin.setVideoAdjustments(br, hu, sa, ho, zm)
	if _win_stage != null:
		_win_stage.set_video_color_profile(prof, cs)
		_win_stage.set_video_contrast_gamma(ct, gm)
		_win_stage.set_video_adjustments(br, hu, sa, ho, zm)
	if _image_stage != null:
		_image_stage.set_video_color_profile(prof, cs)
		_image_stage.set_video_contrast_gamma(ct, gm)
		_image_stage.set_video_adjustments(br, hu, sa, ho, zm)

func set_video_adjustments_enabled(enabled: bool) -> void:
	video_adjustments_enabled = enabled
	_save_view_settings()
	_apply_video_adjustments()
	player_controls_synced.emit()

func set_video_color_profile(profile: int) -> void:
	video_color_profile = clampi(profile, ColorProfile.STANDARD, ColorProfile.BW)
	_save_view_settings()
	_apply_video_adjustments()
	player_controls_synced.emit()

func set_video_color_space(space: int) -> void:
	video_color_space = clampi(space, ColorSpace.AUTO_SRGB, ColorSpace.REC2020_HDR)
	_save_view_settings()
	_apply_video_adjustments()
	player_controls_synced.emit()

func set_video_brightness(val: float) -> void:
	video_brightness = clampf(val, -0.5, 0.5)
	_save_view_settings()
	_apply_video_adjustments()
	player_controls_synced.emit()

func set_video_contrast(val: float) -> void:
	video_contrast = clampf(val, 0.5, 2.0)
	_save_view_settings()
	_apply_video_adjustments()
	player_controls_synced.emit()

func set_video_gamma(val: float) -> void:
	video_gamma = clampf(val, 0.5, 2.0)
	_save_view_settings()
	_apply_video_adjustments()
	player_controls_synced.emit()

func set_video_hue(val: float) -> void:
	video_hue = clampf(val, -180.0, 180.0)
	_save_view_settings()
	_apply_video_adjustments()
	player_controls_synced.emit()

func set_video_saturation(val: float) -> void:
	video_saturation = clampf(val, 0.0, 2.0)
	_save_view_settings()
	_apply_video_adjustments()
	player_controls_synced.emit()

func set_video_horiz_offset(val: float) -> void:
	video_horiz_offset = clampf(val, -0.10, 0.10)
	_save_view_settings()
	_apply_video_adjustments()
	player_controls_synced.emit()

func set_video_zoom(val: float) -> void:
	video_zoom = clampf(val, 0.5, 2.0)
	_save_view_settings()
	_apply_video_adjustments()
	player_controls_synced.emit()

func _apply_audio_delay() -> void:
	if _exo_plugin:
		_exo_plugin.setAudioDelayMs(audio_delay_ms)
	if _win_player != null:
		_win_player.call("set_audio_delay_ms", audio_delay_ms)

func set_audio_delay_ms(delay_ms: int) -> void:
	audio_delay_ms = clampi(delay_ms, AUDIO_DELAY_MIN_MS, AUDIO_DELAY_MAX_MS)
	_save_view_settings()
	_apply_audio_delay()
	player_controls_synced.emit()

func reset_video_adjustments() -> void:
	video_color_profile = ColorProfile.STANDARD
	video_color_space = ColorSpace.AUTO_SRGB
	video_brightness = 0.0
	video_contrast = 1.0
	video_gamma = 1.0
	video_hue = 0.0
	video_saturation = 1.0
	video_horiz_offset = 0.0
	video_zoom = 1.0
	audio_delay_ms = 0
	_save_view_settings()
	_apply_video_adjustments()
	_apply_audio_delay()
	player_controls_synced.emit()

func toggle_play_pause() -> void:
	if _viewing_image:
		return
	if _exo_plugin:
		_exo_plugin.togglePlayPause()
	elif _win_player:
		_win_player.call("toggle_play_pause")

func seek_relative(delta_ms: int) -> void:
	if _viewing_image or not _has_video_loaded:
		return
	var dur := _get_active_duration_ms()
	var target := 0
	if _exo_plugin:
		target = maxi(0, _exo_plugin.getPositionMs() + delta_ms)
		if dur > 0:
			target = mini(target, dur)
		_exo_plugin.seekTo(target)
	elif _win_player:
		target = maxi(0, int(_win_player.call("get_position_ms")) + delta_ms)
		if dur > 0:
			target = mini(target, dur)
		_win_player.call("seek_to", target)
	if not _active_media_key.is_empty():
		_last_video_key = _active_media_key
		_last_video_pos_ms = target
		if dur > 0:
			_last_video_dur_ms = dur
		_save_view_settings()
		last_played_changed.emit(_last_video_key)
	seek_performed.emit(target, dur, delta_ms)

func seek_to_ms(pos_ms: int) -> void:
	if _viewing_image:
		return
	var dur := _get_active_duration_ms()
	var target := maxi(0, pos_ms)
	if dur > 0:
		target = mini(target, dur)
	if _exo_plugin:
		_exo_plugin.seekTo(target)
	elif _win_player:
		_win_player.call("seek_to", target)
		if _win_stage != null and stereo_mode == StereoMode.FS:
			_win_stage.reset_frame_sequential()
	if _has_video_loaded and _pending_resume_seek_ms == 0:
		if not _active_media_key.is_empty():
			_last_video_key = _active_media_key
			_last_video_pos_ms = target
			if dur > 0:
				_last_video_dur_ms = dur
			_save_view_settings()
			last_played_changed.emit(_last_video_key)
		seek_performed.emit(target, dur, 0)

func set_volume(vol: float) -> void:
	if _exo_plugin:
		_exo_plugin.setVolume(vol)
	elif _win_player:
		_win_player.call("set_volume", vol)

func set_speed(spd: float) -> void:
	playback_speed = clampf(spd, 0.25, 4.0)
	if _exo_plugin:
		_exo_plugin.setPlaybackSpeed(playback_speed)
	elif _win_player:
		_win_player.call("set_speed", playback_speed)
	player_controls_synced.emit()

func set_looping(loop: bool) -> void:
	looping_enabled = loop
	if _exo_plugin:
		_exo_plugin.setLooping(loop)
	elif _win_player:
		_win_player.call("set_looping", loop)
	player_controls_synced.emit()

func get_local_drives() -> Array:
	if OS.get_name() == "Windows":
		return WinMediaBridgeScript.list_drives()
	return []

func get_android_storage_volumes() -> Array:
	if _exo_plugin == null:
		return []
	var json_str := str(_exo_plugin.getStorageVolumesJson())
	var parsed = JSON.parse_string(json_str)
	if parsed is Array:
		return parsed
	return []

func refresh_usb_devices() -> void:
	if _exo_plugin != null:
		status_message.emit(_tr("usb_scanning"))
		_exo_plugin.refreshUsbDevices()

func request_usb_permission(device_id: int) -> void:
	if _exo_plugin != null:
		_exo_plugin.requestUsbPermission(device_id)

func eject_usb_volume(vol_id: String) -> void:
	if _exo_plugin != null:
		_exo_plugin.ejectUsbVolume(vol_id)
		status_message.emit(_tr("usb_ejected"))

func _on_android_usb_volumes_changed(json_str: String) -> void:
	var parsed = JSON.parse_string(json_str)
	if parsed is Array:
		usb_volumes_changed.emit(parsed)

func list_local_dir(dir_path: String) -> void:
	if _exo_plugin != null:
		if dir_path.begins_with("usb://"):
			_exo_plugin.listLocalDirectory(dir_path)
			return
		if not _exo_plugin.hasStoragePermission():
			_pending_android_local_dir = dir_path
			_has_pending_android_local_dir = true
			status_message.emit(_tr("status_req_perm"))
			_exo_plugin.requestStoragePermission()
		else:
			_exo_plugin.listLocalDirectory(dir_path)
		return
	if OS.get_name() != "Windows":
		return
	_win_local_dir_req_id += 1
	var req_id := _win_local_dir_req_id
	_win_run_bg(func():
		var res := WinMediaBridgeScript.list_local_directory(dir_path)
		if not bool(_win_cancel_flag[0]):
			call_deferred("_on_win_local_dir_done", req_id, res)
	)

func _on_android_local_dir_ready(json_str: String) -> void:
	var parsed = JSON.parse_string(json_str)
	if parsed is Dictionary:
		local_dir_list_received.emit(parsed)
		if bool(parsed.get("ok", false)):
			var items: Array = parsed.get("items", [])
			status_message.emit("%s: %d item(s)" % [str(parsed.get("display_dir", "")), items.size()])
		else:
			status_message.emit(str(parsed.get("error", "Cannot open folder")))
	else:
		local_dir_list_received.emit({"ok": false, "error": "Invalid directory listing response"})

func _on_win_local_dir_done(req_id: int, res: Dictionary) -> void:
	if req_id != _win_local_dir_req_id:
		return
	local_dir_list_received.emit(res)
	if bool(res.get("ok", false)):
		var items: Array = res.get("items", [])
		status_message.emit("%s: %d item(s)" % [str(res.get("display_dir", "")), items.size()])
	else:
		status_message.emit(str(res.get("error", "Cannot open folder")))

func scan_local_videos() -> void:
	if _exo_plugin == null:
		if OS.get_name() == "Windows":
			if _win_local_scan_busy:
				return
			_win_local_scan_busy = true
			status_message.emit(_tr("status_scanning_videos"))
			_win_run_bg(func():
				var items := WinMediaBridgeScript.scan_local_videos()
				if not bool(_win_cancel_flag[0]):
					call_deferred("_on_win_local_scan_done", items)
			)
			return
		status_message.emit("Local Quest storage scan is available on Android/Quest 3.")
		return
	if not _exo_plugin.hasStoragePermission():
		status_message.emit(_tr("status_req_perm"))
		_exo_plugin.requestStoragePermission()
	else:
		status_message.emit(_tr("status_scanning_videos"))
		_exo_plugin.scanLocalVideos()

func toggle_passthrough() -> void:
	_desired_passthrough = not passthrough_enabled
	_apply_environment(_desired_passthrough)

func toggle_boundary() -> void:
	if not passthrough_enabled:
		return
	set_boundary_visible(not boundary_visible)

func set_boundary_visible(vis: bool) -> void:
	boundary_visible = vis
	_save_view_settings()
	_apply_boundary_visibility()

func _apply_boundary_visibility() -> void:
	var effective_visible := true if not passthrough_enabled else boundary_visible
	if Engine.has_singleton("OpenXRMetaBoundaryVisibilityExtension"):
		var bv = Engine.get_singleton("OpenXRMetaBoundaryVisibilityExtension")
		if bv != null and bool(bv.call("is_boundary_visibility_supported")):
			bv.call("set_boundary_visible", effective_visible)
	boundary_changed.emit(effective_visible, passthrough_enabled)

func get_battery_percent() -> int:
	if _exo_plugin:
		return int(_exo_plugin.getBatteryPercent())
	return -1

func is_battery_charging() -> bool:
	if _exo_plugin:
		return bool(_exo_plugin.isBatteryCharging())
	return false

func _apply_environment(enable_passthrough: bool) -> void:
	passthrough_enabled = enable_passthrough
	var xr_vp := _get_xr_viewport()
	var w3d := xr_vp.find_world_3d() if xr_vp else null
	var env := w3d.environment if w3d else null

	if _xr_interface and _xr_interface.is_initialized():
		var supported := _xr_interface.get_supported_environment_blend_modes()
		if enable_passthrough and XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND in supported:
			_xr_interface.environment_blend_mode = XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND
			if env:
				env.background_mode = Environment.BG_COLOR
				env.background_color = Color(0.0, 0.0, 0.0, 0.0)
			if dark_dome:
				dark_dome.visible = false
			status_message.emit(_tr("status_passthrough_on"))
		else:
			if XRInterface.XR_ENV_BLEND_MODE_OPAQUE in supported:
				_xr_interface.environment_blend_mode = XRInterface.XR_ENV_BLEND_MODE_OPAQUE
			if env:
				env.background_mode = Environment.BG_COLOR
				env.background_color = Color(0.0, 0.0, 0.0, 0.0)
			if dark_dome:
				dark_dome.visible = true
			passthrough_enabled = false
			if enable_passthrough:
				status_message.emit(_tr("status_passthrough_unsupported"))
	else:
		if dark_dome:
			dark_dome.visible = not enable_passthrough

	var eq_hole_punch := not (is_alpha_pack_active() and passthrough_enabled)
	if eq_left:
		eq_left.enable_hole_punch = eq_hole_punch
	if eq_right:
		eq_right.enable_hole_punch = eq_hole_punch
	environment_changed.emit(passthrough_enabled)
	_apply_boundary_visibility()

func set_folder_playlist(entries: Array[Dictionary], current_index: int) -> void:
	_folder_playlist = entries.duplicate()
	_folder_playlist_index = current_index

func play_previous_in_folder() -> bool:
	return _play_folder_offset(-1)

func play_next_in_folder() -> bool:
	return _play_folder_offset(1)

func _play_folder_offset(delta: int) -> bool:
	if _folder_playlist.is_empty() or _folder_playlist_index < 0:
		status_message.emit("No other video in current folder.")
		return false
	var target_idx := _folder_playlist_index + delta
	if target_idx < 0:
		status_message.emit("Already at the first video in this folder.")
		return false
	if target_idx >= _folder_playlist.size():
		status_message.emit("Already at the last video in this folder.")
		return false
	_folder_playlist_index = target_idx
	var entry: Dictionary = _folder_playlist[target_idx]
	var src := str(entry.get("source", ""))
	if src == "smb":
		smb_play(
			str(entry.get("server", "")),
			str(entry.get("user", "")),
			str(entry.get("pass", "")),
			str(entry.get("share", "")),
			str(entry.get("path", "")),
			str(entry.get("name", ""))
		)
		return true
	elif src == "local":
		load_local_video(
			str(entry.get("uri", "")),
			str(entry.get("name", "")),
			str(entry.get("file_path", "")),
			str(entry.get("folder", ""))
		)
		return true
	elif src == "dlna":
		dlna_play(
			str(entry.get("url", "")),
			str(entry.get("name", "")),
			bool(entry.get("is_image", false)),
			str(entry.get("ext", "")),
			str(entry.get("subtitle_url", "")),
			str(entry.get("subtitle_name", ""))
		)
		return true
	return false

func center_ui() -> void:
	if xr_camera == null:
		return
	var look_dir := -xr_camera.global_transform.basis.z.normalized()
	if look_dir.length_squared() < 0.001:
		look_dir = Vector3.FORWARD
	var yaw := atan2(-look_dir.x, -look_dir.z)
	var pitch := clampf(asin(clampf(look_dir.y, -0.99, 0.99)), deg_to_rad(-75.0), deg_to_rad(75.0))
	ui_vertical_pitch = pitch
	_save_view_settings()
	if ui_anchor:
		_apply_ui_position_at_pitch(yaw)
	if webview_anchor and webview_anchor.visible:
		_apply_webview_position_at_pitch(yaw)
	if adjustment_anchor and adjustment_anchor.visible:
		_apply_adjustment_position_at_pitch(yaw)
	if pin_pad_anchor and pin_pad_anchor.visible:
		_apply_pin_pad_position_at_pitch(yaw)
	if video_stage and _has_video_loaded:
		recenter_video()
	else:
		status_message.emit(_tr("status_video_recentered"))

func _arm_ui_auto_hide(loading := true) -> void:
	if loading:
		playback_state = "buffering"
		_win_last_state = "buffering"
	_ui_auto_hide_armed = true
	_ui_auto_hide_countdown_active = false
	_ui_auto_hide_elapsed = 0.0
	_ui_auto_hide_arm_msec = Time.get_ticks_msec()

func _cancel_ui_auto_hide() -> void:
	_ui_auto_hide_armed = false
	_ui_auto_hide_countdown_active = false
	_ui_auto_hide_elapsed = 0.0

func notify_user_button_or_pinch() -> void:
	if not _ui_auto_hide_armed and not _ui_auto_hide_countdown_active:
		return
	if Time.get_ticks_msec() - _ui_auto_hide_arm_msec < UI_AUTO_HIDE_ARM_GRACE_MSEC:
		return
	_cancel_ui_auto_hide()

func hide_ui() -> void:
	_cancel_ui_auto_hide()
	if ui_anchor:
		ui_anchor.visible = false
	_apply_overall_aa()

func show_ui() -> void:
	_cancel_ui_auto_hide()
	if OS.get_name() == "Windows" and _webview_open:
		if ui_anchor:
			ui_anchor.visible = false
		return
	if kiosk_mode_active:
		open_pin_pad(PinPadMode.UNLOCK_KIOSK)
		return
	if ui_anchor:
		ui_anchor.visible = true
		_place_ui_in_front_of_head()
	_apply_overall_aa()

func toggle_ui() -> void:
	_cancel_ui_auto_hide()
	if OS.get_name() == "Windows" and _webview_open:
		if ui_anchor:
			ui_anchor.visible = false
		return
	if kiosk_mode_active:
		if is_pin_pad_open():
			close_pin_pad()
		else:
			open_pin_pad(PinPadMode.UNLOCK_KIOSK)
		return
	if ui_anchor:
		var will_show := not ui_anchor.visible
		ui_anchor.visible = will_show
		if will_show:
			_place_ui_in_front_of_head()
	_apply_overall_aa()

func _apply_ui_position_at_pitch(yaw: float) -> void:
	if xr_camera == null or ui_anchor == null:
		return
	var head_pos := xr_camera.global_position
	var flat_fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var dist := clampf(_wv_drag_dist, 0.75, 4.0)
	if _webview_open and webview_anchor != null and webview_anchor.visible:
		dist = maxf(0.75, dist - 0.14)
	var arc_dir := flat_fwd * cos(ui_vertical_pitch) + Vector3.UP * sin(ui_vertical_pitch)
	ui_anchor.global_position = head_pos + arc_dir * dist
	ui_anchor.look_at(head_pos, Vector3.UP, true)

func _apply_webview_position_at_pitch(yaw: float) -> void:
	if xr_camera == null or webview_anchor == null:
		return
	var head_pos := xr_camera.global_position
	var flat_fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var dist := clampf(_wv_drag_dist, 0.85, 4.0)
	var arc_dir := flat_fwd * cos(ui_vertical_pitch) + Vector3.UP * sin(ui_vertical_pitch)
	webview_anchor.global_position = head_pos + arc_dir * dist
	webview_anchor.look_at(head_pos, Vector3.UP, true)
	webview_position_changed.emit(dist, rad_to_deg(ui_vertical_pitch))

func _place_webview_in_front_of_head() -> void:
	if xr_camera == null or webview_anchor == null:
		return
	var cam_fwd := -xr_camera.global_transform.basis.z
	cam_fwd.y = 0.0
	if cam_fwd.length_squared() < 0.001:
		cam_fwd = Vector3.FORWARD
	var yaw := atan2(-cam_fwd.x, -cam_fwd.z)
	_apply_webview_position_at_pitch(yaw)

func nudge_horizontal_position(delta_deg: float) -> void:
	# delta_deg < 0 = move Left (+yaw), delta_deg > 0 = move Right (-yaw).
	if ui_anchor != null and ui_anchor.visible:
		if xr_camera == null:
			return
		var head_pos := xr_camera.global_position
		var rel := ui_anchor.global_position - head_pos
		var horiz := Vector3(rel.x, 0.0, rel.z)
		var cur_yaw := atan2(-horiz.x, -horiz.z) if horiz.length_squared() > 0.0001 else 0.0
		var new_yaw := cur_yaw - deg_to_rad(delta_deg)
		_apply_ui_position_at_pitch(new_yaw)
		if adjustment_anchor and adjustment_anchor.visible:
			_apply_adjustment_position_at_pitch(new_yaw)
		if pin_pad_anchor and pin_pad_anchor.visible:
			_apply_pin_pad_position_at_pitch(new_yaw)
	elif webview_anchor != null and webview_anchor.visible:
		if xr_camera == null:
			return
		var head_pos := xr_camera.global_position
		var rel := webview_anchor.global_position - head_pos
		var horiz := Vector3(rel.x, 0.0, rel.z)
		var cur_yaw := atan2(-horiz.x, -horiz.z) if horiz.length_squared() > 0.0001 else 0.0
		_apply_webview_position_at_pitch(cur_yaw - deg_to_rad(delta_deg))
	elif _has_video_loaded and video_stage != null:
		var rot := video_stage.global_rotation
		rot.y -= deg_to_rad(delta_deg)
		video_stage.global_rotation = rot

func nudge_vertical_position(delta_deg: float) -> void:
	# delta_deg > 0 = move Up (+pitch), delta_deg < 0 = move Down (-pitch).
	if ui_anchor != null and ui_anchor.visible:
		if xr_camera == null:
			return
		var head_pos := xr_camera.global_position
		var rel := ui_anchor.global_position - head_pos
		var horiz := Vector3(rel.x, 0.0, rel.z)
		var cur_yaw := atan2(-horiz.x, -horiz.z) if horiz.length_squared() > 0.0001 else 0.0
		ui_vertical_pitch = clampf(ui_vertical_pitch + deg_to_rad(delta_deg), deg_to_rad(-75.0), deg_to_rad(75.0))
		_save_view_settings()
		_apply_ui_position_at_pitch(cur_yaw)
		if adjustment_anchor and adjustment_anchor.visible:
			_apply_adjustment_position_at_pitch(cur_yaw)
		if pin_pad_anchor and pin_pad_anchor.visible:
			_apply_pin_pad_position_at_pitch(cur_yaw)
	elif webview_anchor != null and webview_anchor.visible:
		if xr_camera == null:
			return
		var head_pos := xr_camera.global_position
		var rel := webview_anchor.global_position - head_pos
		var horiz := Vector3(rel.x, 0.0, rel.z)
		var cur_yaw := atan2(-horiz.x, -horiz.z) if horiz.length_squared() > 0.0001 else 0.0
		ui_vertical_pitch = clampf(ui_vertical_pitch + deg_to_rad(delta_deg), deg_to_rad(-75.0), deg_to_rad(75.0))
		_save_view_settings()
		_apply_webview_position_at_pitch(cur_yaw)
	elif _has_video_loaded:
		set_screen_pos_y(screen_pos_y_deg + delta_deg)

func _place_ui_in_front_of_head() -> void:
	if xr_camera == null or ui_anchor == null:
		return
	var cam_fwd := -xr_camera.global_transform.basis.z
	cam_fwd.y = 0.0
	if cam_fwd.length_squared() < 0.001:
		cam_fwd = Vector3.FORWARD
	var yaw := atan2(-cam_fwd.x, -cam_fwd.z)
	_apply_ui_position_at_pitch(yaw)

func _apply_adjustment_position_at_pitch(base_yaw: float) -> void:
	if xr_camera == null or adjustment_anchor == null:
		return
	var head_pos := xr_camera.global_position
	# Position cleanly to the right of the main UI / current view (negative yaw = +X right).
	var right_yaw := base_yaw - deg_to_rad(50.5)
	var flat_dir := Vector3(-sin(right_yaw), 0.0, -cos(right_yaw))
	var dist := clampf(_wv_drag_dist, 0.95, 4.0) * 0.97
	var arc_dir := flat_dir * cos(ui_vertical_pitch) + Vector3.UP * sin(ui_vertical_pitch)
	adjustment_anchor.global_position = head_pos + arc_dir * dist
	adjustment_anchor.look_at(head_pos, Vector3.UP, true)

func _place_adjustment_on_right() -> void:
	if xr_camera == null or adjustment_anchor == null:
		return
	var head_pos := xr_camera.global_position
	var ref_dir := Vector3.ZERO
	if ui_anchor != null and ui_anchor.visible:
		ref_dir = ui_anchor.global_position - head_pos
		ref_dir.y = 0.0
	if ref_dir.length_squared() < 0.001:
		ref_dir = -xr_camera.global_transform.basis.z
		ref_dir.y = 0.0
	if ref_dir.length_squared() < 0.001:
		ref_dir = Vector3.FORWARD
	var base_yaw := atan2(-ref_dir.x, -ref_dir.z)
	_apply_adjustment_position_at_pitch(base_yaw)

func set_adjustment_open(open: bool) -> void:
	if adjustment_anchor == null:
		return
	var changed := adjustment_anchor.visible != open
	adjustment_anchor.visible = open
	if open:
		_place_adjustment_on_right()
	if changed:
		adjustment_state_changed.emit(open)

func is_adjustment_open() -> bool:
	return adjustment_anchor != null and adjustment_anchor.visible

func _apply_pin_pad_position_at_pitch(base_yaw: float) -> void:
	if xr_camera == null or pin_pad_anchor == null:
		return
	var head_pos := xr_camera.global_position
	var flat_fwd := Vector3(-sin(base_yaw), 0.0, -cos(base_yaw))
	var base_dist := clampf(_wv_drag_dist, 0.85, 4.0)
	# Sit slightly in front of UIAnchor when main UI is open so raycasts hit the PIN pad first.
	var dist := maxf(0.75, base_dist - 0.16)
	var arc_dir := flat_fwd * cos(ui_vertical_pitch) + Vector3.UP * sin(ui_vertical_pitch)
	pin_pad_anchor.global_position = head_pos + arc_dir * dist
	pin_pad_anchor.look_at(head_pos, Vector3.UP, true)

func _place_pin_pad_in_front() -> void:
	if xr_camera == null or pin_pad_anchor == null:
		return
	var head_pos := xr_camera.global_position
	var ref_dir := Vector3.ZERO
	if ui_anchor != null and ui_anchor.visible:
		ref_dir = ui_anchor.global_position - head_pos
		ref_dir.y = 0.0
	if ref_dir.length_squared() < 0.001:
		ref_dir = -xr_camera.global_transform.basis.z
		ref_dir.y = 0.0
	if ref_dir.length_squared() < 0.001:
		ref_dir = Vector3.FORWARD
	var yaw := atan2(-ref_dir.x, -ref_dir.z)
	_apply_pin_pad_position_at_pitch(yaw)

func open_pin_pad(mode: int) -> void:
	if pin_pad_anchor == null:
		return
	_pin_pad_mode = mode
	_pending_new_pin = ""
	pin_pad_anchor.visible = true
	_place_pin_pad_in_front()
	pin_pad_state_changed.emit(true, mode)

func close_pin_pad() -> void:
	_pin_pad_mode = PinPadMode.NONE
	_pending_new_pin = ""
	if pin_pad_anchor != null:
		pin_pad_anchor.visible = false
	pin_pad_state_changed.emit(false, PinPadMode.NONE)

func _enter_kiosk_mode() -> void:
	kiosk_mode_active = true
	if _webview_open:
		set_webview_open(false)
	set_adjustment_open(false)
	close_pin_pad()
	hide_ui()
	kiosk_mode_changed.emit(true)
	status_message.emit(_tr("status_kiosk_enabled"))

func request_enter_kiosk() -> void:
	if has_kiosk_pin():
		_enter_kiosk_mode()
	else:
		open_pin_pad(PinPadMode.SET_AND_ENTER_KIOSK)

func request_change_pin() -> void:
	if has_kiosk_pin():
		open_pin_pad(PinPadMode.CHANGE_VERIFY_OLD)
	else:
		open_pin_pad(PinPadMode.SET_NEW_ONLY)

func submit_pin_code(code: String) -> Dictionary:
	if not _is_valid_pin(code):
		return { "ok": false, "next_mode": _pin_pad_mode, "error_key": "pin_wrong" }
	match _pin_pad_mode:
		PinPadMode.SET_AND_ENTER_KIOSK:
			_pending_new_pin = code
			_pin_pad_mode = PinPadMode.CONFIRM_AND_ENTER_KIOSK
			pin_pad_state_changed.emit(true, PinPadMode.CONFIRM_AND_ENTER_KIOSK)
			return { "ok": true, "next_mode": PinPadMode.CONFIRM_AND_ENTER_KIOSK, "info_key": "pin_reenter", "error_key": "" }
		PinPadMode.CONFIRM_AND_ENTER_KIOSK:
			if code == _pending_new_pin:
				kiosk_pin = code
				_pending_new_pin = ""
				_save_view_settings()
				_enter_kiosk_mode()
				return { "ok": true, "next_mode": PinPadMode.NONE, "info_key": "", "error_key": "" }
			_pending_new_pin = ""
			_pin_pad_mode = PinPadMode.SET_AND_ENTER_KIOSK
			pin_pad_state_changed.emit(true, PinPadMode.SET_AND_ENTER_KIOSK)
			return { "ok": false, "next_mode": PinPadMode.SET_AND_ENTER_KIOSK, "error_key": "pin_mismatch" }
		PinPadMode.UNLOCK_KIOSK:
			if code == kiosk_pin:
				kiosk_mode_active = false
				kiosk_mode_changed.emit(false)
				close_pin_pad()
				show_ui()
				status_message.emit(_tr("status_kiosk_unlocked"))
				return { "ok": true, "next_mode": PinPadMode.NONE, "info_key": "", "error_key": "" }
			return { "ok": false, "next_mode": PinPadMode.UNLOCK_KIOSK, "error_key": "pin_wrong" }
		PinPadMode.SET_NEW_ONLY, PinPadMode.CHANGE_ENTER_NEW:
			_pending_new_pin = code
			_pin_pad_mode = PinPadMode.CONFIRM_NEW_ONLY
			pin_pad_state_changed.emit(true, PinPadMode.CONFIRM_NEW_ONLY)
			return { "ok": true, "next_mode": PinPadMode.CONFIRM_NEW_ONLY, "info_key": "pin_reenter", "error_key": "" }
		PinPadMode.CONFIRM_NEW_ONLY:
			if code == _pending_new_pin:
				kiosk_pin = code
				_pending_new_pin = ""
				_save_view_settings()
				close_pin_pad()
				status_message.emit(_tr("status_pin_updated"))
				return { "ok": true, "next_mode": PinPadMode.NONE, "info_key": "", "error_key": "" }
			_pending_new_pin = ""
			var retry_mode := PinPadMode.CHANGE_ENTER_NEW if has_kiosk_pin() else PinPadMode.SET_NEW_ONLY
			_pin_pad_mode = retry_mode
			pin_pad_state_changed.emit(true, retry_mode)
			return { "ok": false, "next_mode": retry_mode, "error_key": "pin_mismatch" }
		PinPadMode.CHANGE_VERIFY_OLD:
			if code == kiosk_pin:
				_pin_pad_mode = PinPadMode.CHANGE_ENTER_NEW
				pin_pad_state_changed.emit(true, PinPadMode.CHANGE_ENTER_NEW)
				return { "ok": true, "next_mode": PinPadMode.CHANGE_ENTER_NEW, "info_key": "pin_old_ok", "error_key": "" }
			return { "ok": false, "next_mode": PinPadMode.CHANGE_VERIFY_OLD, "error_key": "pin_wrong" }
	return { "ok": false, "next_mode": _pin_pad_mode, "error_key": "pin_wrong" }

func handle_ui_title_drag(pointer: Node, dragging: bool, _origin: Vector3, forward: Vector3) -> void:
	if xr_camera == null or ui_anchor == null:
		return
	if not dragging:
		if _drag_owner == pointer and _drag_is_webview:
			_drag_owner = null
			_drag_is_webview = false
			_save_view_settings()
		return
	if not ui_anchor.visible:
		return
	var dir := forward.normalized()
	if dir.length_squared() < 0.001:
		return
	if _drag_owner == null:
		_drag_owner = pointer
		_drag_is_webview = true
		_drag_start_dir = dir
		var head_pos := xr_camera.global_position
		var rel := ui_anchor.global_position - head_pos
		_wv_drag_dist = clampf(rel.length(), 0.75, 4.0)
		var horiz := Vector3(rel.x, 0.0, rel.z)
		if horiz.length_squared() < 0.001:
			horiz = -xr_camera.global_transform.basis.z
			horiz.y = 0.0
		if horiz.length_squared() < 0.001:
			horiz = Vector3.FORWARD
		_wv_drag_horiz_dir = horiz.normalized()
		_wv_drag_start_pitch = asin(clampf(rel.normalized().y, -0.98, 0.98)) if rel.length_squared() > 0.0001 else 0.0
		return
	if _drag_owner != pointer or not _drag_is_webview:
		return
	var start_pitch := asin(clampf(_drag_start_dir.y, -0.99, 0.99))
	var cur_pitch := asin(clampf(dir.y, -0.99, 0.99))
	var d_pitch := cur_pitch - start_pitch
	var head_pos := xr_camera.global_position
	var new_pitch := clampf(_wv_drag_start_pitch + d_pitch, deg_to_rad(-75.0), deg_to_rad(75.0))
	ui_vertical_pitch = new_pitch
	var arc_dir := _wv_drag_horiz_dir * cos(new_pitch) + Vector3.UP * sin(new_pitch)
	ui_anchor.global_position = head_pos + arc_dir * _wv_drag_dist
	ui_anchor.look_at(head_pos, Vector3.UP, true)

func handle_surface_drag(pointer: Node, dragging: bool, _origin: Vector3, forward: Vector3) -> void:
	if xr_camera == null:
		return
	if not dragging:
		if _drag_owner == pointer:
			var was_ui_drag := _drag_is_webview
			_drag_owner = null
			_drag_is_webview = false
			if was_ui_drag:
				_save_view_settings()
		return
	var dir := forward.normalized()
	if dir.length_squared() < 0.001:
		return

	var dragging_wv := webview_anchor != null and webview_anchor.visible and (ui_anchor == null or not ui_anchor.visible)
	var dragging_ui := dragging_wv or (ui_anchor != null and ui_anchor.visible and not is_playing)
	if _drag_owner == null:
		_drag_owner = pointer
		_drag_is_webview = dragging_ui
		_drag_start_dir = dir
		if _drag_is_webview:
			var target_node: Node3D = webview_anchor if dragging_wv else ui_anchor
			if target_node == null:
				_drag_owner = null
				return
			var head_pos := xr_camera.global_position
			var rel := target_node.global_position - head_pos
			_wv_drag_dist = clampf(rel.length(), 0.75, 4.0)
			var horiz := Vector3(rel.x, 0.0, rel.z)
			if horiz.length_squared() < 0.001:
				horiz = -xr_camera.global_transform.basis.z
				horiz.y = 0.0
			if horiz.length_squared() < 0.001:
				horiz = Vector3.FORWARD
			_wv_drag_horiz_dir = horiz.normalized()
			_wv_drag_start_pitch = asin(clampf(rel.normalized().y, -0.98, 0.98)) if rel.length_squared() > 0.0001 else 0.0
		else:
			if video_stage == null:
				_drag_owner = null
				return
			_drag_start_yaw = video_stage.global_rotation.y
			_drag_start_pitch = video_stage.global_rotation.x
		return

	if _drag_owner != pointer:
		return

	var start_pitch := asin(clampf(_drag_start_dir.y, -0.99, 0.99))
	var cur_pitch := asin(clampf(dir.y, -0.99, 0.99))
	var d_pitch := cur_pitch - start_pitch

	if _drag_is_webview:
		var target_node: Node3D = webview_anchor if dragging_wv else ui_anchor
		if target_node == null:
			return
		var head_pos := xr_camera.global_position
		var new_pitch := clampf(_wv_drag_start_pitch + d_pitch, deg_to_rad(-75.0), deg_to_rad(75.0))
		ui_vertical_pitch = new_pitch
		var arc_dir := _wv_drag_horiz_dir * cos(new_pitch) + Vector3.UP * sin(new_pitch)
		target_node.global_position = head_pos + arc_dir * _wv_drag_dist
		target_node.look_at(head_pos, Vector3.UP, true)
		return

	if video_stage == null:
		return
	# Vertical-only drag: keep horizontal yaw fixed and adjust pitch up/down.
	var new_pitch := clampf(_drag_start_pitch + d_pitch, deg_to_rad(-80.0), deg_to_rad(80.0))
	video_stage.global_position = xr_camera.global_position
	video_stage.global_rotation = Vector3(new_pitch, _drag_start_yaw, 0.0)

func quit_app() -> void:
	_stop_server_session()
	set_webview_open(false)
	if _exo_plugin:
		_exo_plugin.releasePlayer()
	if _win_player:
		_win_player.call("shutdown")
	get_tree().quit()

# --- DLNA DISCOVERY, BROWSING & PLAYBACK ---

func _init_dlna() -> void:
	_dlna = DlnaClientScript.new()
	_dlna.name = "DlnaClient"
	add_child(_dlna)
	_dlna.servers_updated.connect(func(servers: Array):
		dlna_servers_updated.emit(servers, _dlna.is_discovering())
	)
	_dlna.discovery_finished.connect(func(servers: Array):
		dlna_servers_updated.emit(servers, false)
		if servers.is_empty():
			status_message.emit(_tr("status_dlna_none"))
		else:
			status_message.emit(_tr("status_dlna_found", [servers.size()]))
	)
	_dlna.browse_completed.connect(func(result: Dictionary):
		dlna_browse_received.emit(result)
		if bool(result.get("ok", false)):
			var items: Array = result.get("items", [])
			status_message.emit("DLNA: %d item(s)" % items.size())
		else:
			status_message.emit("DLNA error: " + str(result.get("error", "Browse failed")))
	)
	_dlna.search_completed.connect(func(result: Dictionary):
		file_search_results_received.emit(result)
	)

func dlna_discover() -> void:
	if _dlna == null:
		return
	status_message.emit(_tr("status_dlna_scanning"))
	if _exo_plugin != null:
		_dlna.start_discovery(true)
		_exo_plugin.dlnaDiscover(2600)
	else:
		_dlna.start_discovery(false)
	dlna_servers_updated.emit([], true)

func _on_android_dlna_locations_ready(json_str: String) -> void:
	if _dlna == null:
		return
	var parsed = JSON.parse_string(json_str)
	if parsed is Array:
		_dlna.feed_external_locations(parsed, true)
	else:
		_dlna.feed_external_locations([], true)

func _on_android_file_search_ready(json_str: String) -> void:
	var parsed = JSON.parse_string(json_str)
	if parsed is Dictionary:
		file_search_results_received.emit(parsed)
	else:
		file_search_results_received.emit({"ok": false, "error": "Invalid search response", "items": []})

func _on_android_file_op_finished(json_str: String) -> void:
	var parsed = JSON.parse_string(json_str)
	if parsed is Dictionary:
		file_op_completed.emit(parsed)
	else:
		file_op_completed.emit({"ok": false, "error": "Invalid file operation response"})

func _on_win_file_search_done(req_id: int, res: Dictionary) -> void:
	if req_id != _file_search_req_id:
		return
	file_search_results_received.emit(res)

func _on_win_file_op_done(req_id: int, res: Dictionary) -> void:
	if req_id != _file_op_req_id:
		return
	file_op_completed.emit(res)

func search_local_files(dir_path: String, query: String, include_images: bool) -> void:
	_file_search_req_id += 1
	var req_id := _file_search_req_id
	if _exo_plugin != null:
		_exo_plugin.searchLocalDirectory(dir_path, query, include_images)
		return
	if OS.get_name() == "Windows":
		_win_run_bg(func():
			var res := WinMediaBridgeScript.search_local_directory(dir_path, query, include_images, _win_cancel_flag)
			if not bool(_win_cancel_flag[0]):
				call_deferred("_on_win_file_search_done", req_id, res)
		)
		return
	file_search_results_received.emit({"ok": false, "source": "local", "error": "Search unavailable on this platform.", "items": []})

func search_smb_files(server_input: String, username: String, password: String, share: String, rel_path: String, query: String, include_images: bool) -> void:
	_file_search_req_id += 1
	var req_id := _file_search_req_id
	if _exo_plugin != null:
		_exo_plugin.smbSearch(server_input, username, password, share, rel_path, query, include_images)
		return
	if OS.get_name() == "Windows":
		_win_run_bg(func():
			var res := WinMediaBridgeScript.smb_search(server_input, username, password, share, rel_path, query, include_images, _win_cancel_flag)
			if not bool(_win_cancel_flag[0]):
				call_deferred("_on_win_file_search_done", req_id, res)
		)
		return
	file_search_results_received.emit({"ok": false, "source": "smb", "error": "SMB search unavailable on this platform.", "items": []})

func search_dlna_files(server: Dictionary, start_object_id: String, start_nav_stack: Array, query: String, include_images: bool) -> void:
	if _dlna == null:
		file_search_results_received.emit({"ok": false, "source": "dlna", "error": "DLNA client unavailable.", "items": []})
		return
	_dlna.search(server, start_object_id, start_nav_stack, query, include_images)

func run_local_file_op(op: String, items: Array, dest_dir: String = "") -> void:
	_file_op_req_id += 1
	var req_id := _file_op_req_id
	if _exo_plugin != null:
		_exo_plugin.localFileOp(op, JSON.stringify(items), dest_dir)
		return
	if OS.get_name() == "Windows":
		var items_copy := items.duplicate(true)
		_win_run_bg(func():
			var res := WinMediaBridgeScript.run_fs_file_op(op, "local", items_copy, dest_dir, _win_cancel_flag)
			if not bool(_win_cancel_flag[0]):
				call_deferred("_on_win_file_op_done", req_id, res)
		)
		return
	file_op_completed.emit({"ok": false, "op": op, "source": "local", "error": "File modification unavailable."})

func run_smb_file_op(op: String, server_input: String, username: String, password: String, items: Array, dest_share: String = "", dest_rel: String = "") -> void:
	_file_op_req_id += 1
	var req_id := _file_op_req_id
	if _exo_plugin != null:
		_exo_plugin.smbFileOp(op, server_input, username, password, JSON.stringify(items), dest_share, dest_rel)
		return
	if OS.get_name() == "Windows":
		var items_copy := items.duplicate(true)
		_win_run_bg(func():
			var res := WinMediaBridgeScript.smb_file_op(op, server_input, username, password, items_copy, dest_share, dest_rel, _win_cancel_flag)
			if not bool(_win_cancel_flag[0]):
				call_deferred("_on_win_file_op_done", req_id, res)
		)
		return
	file_op_completed.emit({"ok": false, "op": op, "source": "smb", "error": "SMB file modification unavailable."})

func dlna_browse(server: Dictionary, object_id: String = "0") -> void:
	if _dlna == null:
		return
	_dlna.browse(server, object_id)

func dlna_play(
	url: String,
	display_name: String,
	is_image: bool = false,
	ext_hint: String = "",
	subtitle_url: String = "",
	subtitle_name: String = ""
) -> void:
	var trimmed := url.strip_edges()
	if trimmed.is_empty():
		return
	_dlna_play_seq += 1
	var my_seq := _dlna_play_seq
	if _dlna_sub_http != null:
		_dlna_sub_http.cancel_request()
	_stop_server_session()
	_clear_active_smb_info()
	_clear_active_local_info()
	_clear_subtitle()
	_clear_audio_tracks()
	active_source = MediaSource.DLNA
	_has_video_loaded = true
	_arm_ui_auto_hide()
	current_title = display_name if not display_name.is_empty() else trimmed.split("?")[0].get_file().uri_decode()
	_auto_detect_format(current_title)

	if is_image or is_image_path(current_title) or is_image_path(trimmed):
		var req_id := _begin_image_load_common()
		if _exo_plugin:
			_exo_plugin.closeVideo()
		_apply_projection_visibility()
		video_info_updated.emit(current_title, 0, 0)
		status_message.emit(_tr("status_loading_dlna", [current_title]))
		_fetch_remote_image_async(req_id, trimmed, ext_hint)
		return

	_cancel_active_image_mode()
	_prepare_video_resume("dlna:" + trimmed)
	_apply_projection_visibility()
	video_info_updated.emit(current_title, video_width, video_height)
	status_message.emit(_tr("status_loading_dlna", [current_title]))
	if _exo_plugin:
		_exo_plugin.setStereoMode(stereo_mode)
		_exo_plugin.setFisheyeMode(is_fisheye_active())
		_exo_plugin.setAlphaPackMode(is_alpha_pack_active())
		_exo_plugin.setSwapEyes(swap_eyes)
		_bind_active_surfaces(true)
		_exo_plugin.loadUri(trimmed)
	elif _win_player:
		_win_player.call("open_uri", trimmed)
	else:
		status_message.emit("Desktop preview cannot stream DLNA media: " + current_title)

	var sub_u := subtitle_url.strip_edges()
	if not sub_u.is_empty():
		_fetch_dlna_subtitle(my_seq, sub_u, subtitle_name if not subtitle_name.is_empty() else "DLNA.srt")

func _fetch_dlna_subtitle(play_seq: int, sub_url: String, sub_name: String) -> void:
	if _dlna_sub_http == null:
		_dlna_sub_http = HTTPRequest.new()
		_dlna_sub_http.name = "DlnaSubtitleHTTP"
		_dlna_sub_http.timeout = 10.0
		add_child(_dlna_sub_http)
		_dlna_sub_http.request_completed.connect(_on_dlna_sub_http_completed)
	_dlna_sub_http.set_meta("play_seq", play_seq)
	_dlna_sub_http.set_meta("sub_name", sub_name)
	_dlna_sub_http.cancel_request()
	_dlna_sub_http.request(sub_url)

func _on_dlna_sub_http_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var seq := int(_dlna_sub_http.get_meta("play_seq", -1))
	var sub_name := str(_dlna_sub_http.get_meta("sub_name", "DLNA.srt"))
	if seq != _dlna_play_seq or not _has_video_loaded or active_source != MediaSource.DLNA:
		return
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300 or body.is_empty():
		return
	var content := body.get_string_from_utf8()
	if not content.is_empty():
		_on_smb_sub_loaded(sub_name, content, "")

# --- JELLYFIN WEBSOCKET CAST & PLAYBACK SYNC ---

func _init_jellyfin() -> void:
	_jellyfin = JellyfinClientScript.new()
	_jellyfin.name = "JellyfinClient"
	add_child(_jellyfin)
	_jellyfin.connection_state_changed.connect(func(conn: bool, txt: String):
		jellyfin_state_changed.emit(conn, txt)
		if conn:
			status_message.emit("Jellyfin: " + txt)
	)
	_jellyfin.activity_logged.connect(func(msg: String):
		jellyfin_activity.emit(msg)
	)
	_jellyfin.display_message.connect(func(hdr: String, txt: String):
		status_message.emit("%s: %s" % [hdr, txt])
	)
	_jellyfin.play_requested.connect(func(payload: Dictionary): _on_cast_play_requested(_jellyfin, payload))
	_jellyfin.playstate_command.connect(_on_jellyfin_playstate_command)

func _init_emby() -> void:
	_emby = JellyfinClientScript.new()
	_emby.server_kind = "emby"
	_emby.name = "EmbyClient"
	add_child(_emby)
	_emby.connection_state_changed.connect(func(conn: bool, txt: String):
		emby_state_changed.emit(conn, txt)
		if conn:
			status_message.emit("Emby: " + txt)
	)
	_emby.activity_logged.connect(func(msg: String):
		emby_activity.emit(msg)
	)
	_emby.display_message.connect(func(hdr: String, txt: String):
		status_message.emit("%s: %s" % [hdr, txt])
	)
	_emby.play_requested.connect(func(payload: Dictionary): _on_cast_play_requested(_emby, payload))
	_emby.playstate_command.connect(_on_jellyfin_playstate_command)

func get_emby_config() -> Dictionary:
	if _emby == null:
		return { "server_url": "", "username": "", "password": "", "auto_connect": true, "connected": false }
	return {
		"server_url": _emby.server_url,
		"username": _emby.username,
		"password": _emby.password,
		"auto_connect": _emby.auto_connect,
		"connected": _emby.is_ws_connected()
	}

func emby_connect(url_in: String, user_in: String, pass_in: String, enable_auto: bool = true) -> void:
	if _emby:
		_emby.connect_to_server(url_in, user_in, pass_in, enable_auto)

func emby_disconnect() -> void:
	if _active_cast_client == _emby:
		_stop_server_session()
	if _emby:
		_emby.disconnect_from_server()

func emby_set_auto_connect(enabled: bool) -> void:
	if _emby:
		_emby.set_auto_connect(enabled)

func get_jellyfin_config() -> Dictionary:
	if _jellyfin == null:
		return { "server_url": "", "username": "", "password": "", "auto_connect": true, "connected": false }
	return {
		"server_url": _jellyfin.server_url,
		"username": _jellyfin.username,
		"password": _jellyfin.password,
		"auto_connect": _jellyfin.auto_connect,
		"connected": _jellyfin.is_ws_connected()
	}

func jellyfin_connect(url_in: String, user_in: String, pass_in: String, enable_auto: bool = true) -> void:
	if _jellyfin:
		_jellyfin.connect_to_server(url_in, user_in, pass_in, enable_auto)

func jellyfin_disconnect() -> void:
	if _active_cast_client == _jellyfin:
		_stop_server_session()
	if _jellyfin:
		_jellyfin.disconnect_from_server()

func jellyfin_set_auto_connect(enabled: bool) -> void:
	if _jellyfin:
		_jellyfin.set_auto_connect(enabled)

func _stop_server_session() -> void:
	if plex.active():
		var duration := _get_active_duration_ms()
		var pos_ms := duration if playback_state == "ended" and duration > 0 else _get_active_position_ms()
		plex.report("stopped", pos_ms, duration, true)
	if _jf_item_id.is_empty():
		return
	var pos := _get_active_position_ms()
	if _active_cast_client != null:
		_active_cast_client.report_playback_stopped(_jf_item_id, _jf_media_source_id, _jf_play_session_id, pos)
	_active_cast_client = null
	_jf_item_id = ""
	_jf_media_source_id = ""
	_jf_play_session_id = ""
	_jf_pending_seek_ms = 0
	_jf_progress_timer = 0.0
	_jf_last_pos_ms = 0

func _on_cast_play_requested(client: JellyfinClientScript, payload: Dictionary) -> void:
	var url := str(payload.get("url", "")).strip_edges()
	if url.is_empty():
		return
	var is_emby := (client == _emby)
	var title := str(payload.get("title", "Emby Video" if is_emby else "Jellyfin Video"))
	if _webview_open:
		set_webview_open(false)
	_stop_server_session()

	_active_cast_client = client
	_jf_item_id = str(payload.get("item_id", ""))
	_jf_media_source_id = str(payload.get("media_source_id", ""))
	_jf_play_session_id = str(payload.get("play_session_id", ""))
	_jf_pending_seek_ms = int(payload.get("start_position_ms", 0))
	_jf_last_pos_ms = _jf_pending_seek_ms
	_jf_progress_timer = 0.0

	var is_img := bool(payload.get("is_image", false))
	var ext_hint := str(payload.get("ext", ""))
	_loading_jellyfin_item = true
	if is_img:
		_folder_playlist.clear()
		_folder_playlist_index = -1
		_clear_active_smb_info()
		_clear_active_local_info()
		_clear_subtitle()
		_clear_audio_tracks()
		active_source = MediaSource.STREAM
		_has_video_loaded = true
		_arm_ui_auto_hide()
		current_title = title
		_auto_detect_format(current_title)
		var req_id := _begin_image_load_common()
		if _exo_plugin:
			_exo_plugin.closeVideo()
		_apply_projection_visibility()
		video_info_updated.emit(current_title, 0, 0)
		status_message.emit("Loading image: " + current_title)
		_fetch_remote_image_async(req_id, url, ext_hint)
	else:
		load_video(url, title)
	_loading_jellyfin_item = false

	if _active_cast_client != null:
		_active_cast_client.report_playback_start(_jf_item_id, _jf_media_source_id, _jf_play_session_id, _jf_pending_seek_ms, false)
		var sub_url := str(payload.get("subtitle_url", "")).strip_edges()
		var sub_name := str(payload.get("subtitle_name", "Emby.srt" if is_emby else "Jellyfin.srt"))
		if not sub_url.is_empty():
			var expected_item := _jf_item_id
			_active_cast_client.fetch_text_url(sub_url, func(ok: bool, content: String):
				if ok and not content.is_empty() and _jf_item_id == expected_item:
					_on_smb_sub_loaded(sub_name, content, "")
			)
	if is_emby:
		emby_cast_started.emit()
	else:
		jellyfin_cast_started.emit()

func _on_jellyfin_playstate_command(cmd: String, seek_ms: int) -> void:
	match cmd:
		"PlayPause":
			toggle_play_pause()
		"Pause":
			if _exo_plugin:
				_exo_plugin.pause()
			elif _win_player:
				_win_player.call("pause")
		"Unpause":
			if _exo_plugin:
				_exo_plugin.play()
			elif _win_player:
				_win_player.call("play")
		"Stop":
			close_video()
		"Seek":
			_jf_last_pos_ms = maxi(0, seek_ms)
			seek_to_ms(seek_ms)
			if not _jf_item_id.is_empty() and _active_cast_client != null:
				_active_cast_client.report_playback_progress(
					_jf_item_id, _jf_media_source_id, _jf_play_session_id,
					_jf_last_pos_ms, not is_playing, "TimeUpdate"
				)
		"Rewind":
			seek_relative(-10000)
		"FastForward":
			seek_relative(30000)

func _get_active_webview_layer() -> OpenXRCompositionLayer:
	if _webview_curved and webview_cylinder != null:
		return webview_cylinder
	return webview_quad

func _bind_webview_surface(force: bool) -> void:
	var active_layer := _get_active_webview_layer()
	if _exo_plugin == null or _exo_java_class == null or active_layer == null:
		return
	var surf = active_layer.get_android_surface()
	if surf == null:
		return
	if not force and surf == _last_webview_surface and _webview_surface_bound:
		return
	_last_webview_surface = surf
	var sz := active_layer.android_surface_size
	_exo_java_class.call("setWebViewSurfaceStatic", surf, sz.x, sz.y)
	_webview_surface_bound = true

func is_webview_open() -> bool:
	return _webview_open

func is_webview_curved() -> bool:
	return _webview_curved

func set_webview_curved(curved: bool) -> void:
	if _webview_curved == curved:
		webview_curved_changed.emit(_webview_curved)
		return
	_webview_curved = curved
	_save_view_settings()
	if _webview_open:
		if _exo_plugin != null:
			if webview_quad:
				webview_quad.visible = not _webview_curved
			if webview_cylinder:
				webview_cylinder.visible = _webview_curved
		_webview_surface_bound = false
		apply_webview_panel_size(_webview_size, true)
	webview_curved_changed.emit(_webview_curved)

func get_webview_size() -> Vector2:
	return _webview_size

func adjust_webview_size(dw: float, dh: float) -> void:
	_webview_size = Vector2(
		clampf(_webview_size.x + dw, WEBVIEW_MIN_SIZE.x, WEBVIEW_MAX_SIZE.x),
		clampf(_webview_size.y + dh, WEBVIEW_MIN_SIZE.y, WEBVIEW_MAX_SIZE.y)
	)
	apply_webview_panel_size(_webview_size, true)
	_save_view_settings()

func reset_webview_size() -> void:
	_webview_size = DEFAULT_UI_SIZE
	apply_webview_panel_size(_webview_size, true)
	_save_view_settings()

func get_webview_distance() -> float:
	return clampf(_wv_drag_dist, 0.85, 4.0)

func get_webview_pitch_deg() -> float:
	return rad_to_deg(ui_vertical_pitch)

func adjust_webview_position(delta_yaw_deg: float, delta_pitch_deg: float, delta_dist: float = 0.0) -> void:
	if xr_camera == null or webview_anchor == null:
		return
	var head_pos := xr_camera.global_position
	var rel := webview_anchor.global_position - head_pos
	var horiz := Vector3(rel.x, 0.0, rel.z)
	var cur_yaw := atan2(-horiz.x, -horiz.z) if horiz.length_squared() > 0.0001 else 0.0
	var new_yaw := cur_yaw - deg_to_rad(delta_yaw_deg)
	if absf(delta_pitch_deg) > 0.0001:
		ui_vertical_pitch = clampf(ui_vertical_pitch + deg_to_rad(delta_pitch_deg), deg_to_rad(-75.0), deg_to_rad(75.0))
	if absf(delta_dist) > 0.0001:
		_wv_drag_dist = clampf(_wv_drag_dist + delta_dist, 0.85, 4.0)
	_apply_webview_position_at_pitch(new_yaw)
	_save_view_settings()

func reset_webview_position() -> void:
	ui_vertical_pitch = -0.18
	_wv_drag_dist = 1.65
	_place_webview_in_front_of_head()
	_save_view_settings()

func get_webview_last_url() -> String:
	return _webview_last_url

func get_win_webview_texture() -> ImageTexture:
	return _win_wv_tex

func _set_plex_hook(script: String) -> void:
	if _exo_plugin:
		_exo_plugin.webViewSetPlexHook(script)
	elif _win_player and _win_player.has_method("webview_set_plex_hook"):
		_win_player.call("webview_set_plex_hook", script)

func _on_plex_request(source: String, payload: String) -> void:
	if _webview_open and not kiosk_mode_active and not _has_video_loaded:
		plex.handle_click(source, payload)

func _open_plex_stream(item: Dictionary) -> void:
	if not _webview_open or kiosk_mode_active or _has_video_loaded or not (_exo_plugin or _win_player):
		plex.finish_handoff(false)
		return
	_plex_opening = item
	# Keep the original Play click suspended until the decoder is ready.
	load_video(item.url, item.title, item)

func _send_plex_result(id: String, accepted: bool) -> void:
	# A cancelled or failed in-flight open must not leave a second player running.
	if not _plex_opening.is_empty():
		_plex_opening = {}
		close_video()
	if _exo_plugin:
		_exo_plugin.webViewPlexResult(id, accepted)
	elif _win_player and _win_player.has_method("webview_plex_result"):
		_win_player.call("webview_plex_result", id, accepted)

func _commit_plex_stream() -> void:
	var item := _plex_opening
	_plex_opening = {}
	_prepare_video_resume(item.media_key)
	_pending_resume_seek_ms = item.offset
	plex.begin_session(item)
	plex.finish_handoff(true)
	set_webview_open(false)
	if vr_ui:
		vr_ui._select_tab(0)
	show_ui()
	_arm_ui_auto_hide(false)

func _poll_win_webview() -> void:
	if _win_player == null:
		return
	var u := str(_win_player.call("webview_pop_url_changed"))
	while not u.is_empty():
		_on_webview_url_changed(u)
		u = str(_win_player.call("webview_pop_url_changed"))
	var vlink := str(_win_player.call("webview_pop_video_link"))
	while not vlink.is_empty():
		_on_webview_video_link_clicked(vlink)
		vlink = str(_win_player.call("webview_pop_video_link"))
	if plex.enabled and _win_player.has_method("webview_pop_plex_request"):
		var raw := str(_win_player.call("webview_pop_plex_request"))
		if not raw.is_empty():
			var event: Variant = JSON.parse_string(raw)
			if event is Dictionary and event.get("source") is String and event.get("payload") is String:
				_on_plex_request(event.source, event.payload)
	var st := str(_win_player.call("webview_get_status"))
	if st.begins_with("error:") and st != _win_wv_last_err:
		_win_wv_last_err = st
		status_message.emit("WebView: " + st)
	var seq := int(_win_player.call("webview_get_frame_seq"))
	if seq <= 0 or seq == _win_wv_last_seq:
		return
	_win_wv_last_seq = seq
	var w := int(_win_player.call("webview_get_frame_width"))
	var h := int(_win_player.call("webview_get_frame_height"))
	if w <= 0 or h <= 0:
		return
	var bytes: PackedByteArray = _win_player.call("webview_get_frame_rgba")
	if bytes.size() != w * h * 4:
		return
	if _win_wv_img == null or _win_wv_img.get_width() != w or _win_wv_img.get_height() != h:
		_win_wv_img = Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, bytes)
		_win_wv_tex = ImageTexture.create_from_image(_win_wv_img)
		webview_texture_updated.emit(_win_wv_tex)
	else:
		_win_wv_img.set_data(w, h, false, Image.FORMAT_RGBA8, bytes)
		_win_wv_tex.update(_win_wv_img)

func _compute_webview_surface_size(size_m: Vector2) -> Vector2i:
	var clamped := Vector2(
		clampf(size_m.x, WEBVIEW_MIN_SIZE.x, WEBVIEW_MAX_SIZE.x),
		clampf(size_m.y, WEBVIEW_MIN_SIZE.y, WEBVIEW_MAX_SIZE.y)
	)
	var vp_w := clampi((int(round(clamped.x / 0.0015)) / 2) * 2, 736, 2048)
	var vp_h := clampi((int(round(clamped.y / 0.0015)) / 2) * 2, 480, 1440)
	var web_vp_h := maxi(128, ((vp_h - int(WEBVIEW_BAR_PX)) / 2) * 2)
	return Vector2i(vp_w, web_vp_h)

func get_webview_surface_size() -> Vector2i:
	if _exo_plugin == null and _win_player != null:
		return _win_wv_surf_size
	var active_layer := _get_active_webview_layer()
	if active_layer:
		return active_layer.android_surface_size
	return Vector2i(1280, 684)

func _build_curved_ui_mesh(size_m: Vector2, radius: float) -> ArrayMesh:
	var segs := WEBVIEW_CURVE_SEGMENTS
	var half_h := size_m.y * 0.5
	var total_angle := clampf(size_m.x / radius, 0.05, PI * 0.92)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	verts.resize((segs + 1) * 2)
	norms.resize((segs + 1) * 2)
	uvs.resize((segs + 1) * 2)
	indices.resize(segs * 6)

	for i in range(segs + 1):
		var u := float(i) / float(segs)
		var theta := (u - 0.5) * total_angle
		var sx := sin(theta)
		var cx := cos(theta)
		var px := radius * sx
		var pz := radius * (1.0 - cx)
		var n := Vector3(-sx, 0.0, cx)
		var base := i * 2
		verts[base] = Vector3(px, half_h, pz)
		norms[base] = n
		uvs[base] = Vector2(u, 0.0)
		verts[base + 1] = Vector3(px, -half_h, pz)
		norms[base + 1] = n
		uvs[base + 1] = Vector2(u, 1.0)

	var idx := 0
	for i in range(segs):
		var tl := i * 2
		var bl := tl + 1
		var tr := tl + 2
		var br := tl + 3
		# Clockwise front-face winding when viewed from +Z toward -Z
		indices[idx] = tl
		indices[idx + 1] = tr
		indices[idx + 2] = br
		indices[idx + 3] = tl
		indices[idx + 4] = br
		indices[idx + 5] = bl
		idx += 6

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func apply_webview_panel_size(size_m: Vector2, sync_surface: bool) -> void:
	var clamped := Vector2(
		clampf(size_m.x, WEBVIEW_MIN_SIZE.x, WEBVIEW_MAX_SIZE.x),
		clampf(size_m.y, WEBVIEW_MIN_SIZE.y, WEBVIEW_MAX_SIZE.y)
	)
	var vp_w := clampi((int(round(clamped.x / 0.0015)) / 2) * 2, 736, 2048)
	var vp_h := clampi((int(round(clamped.y / 0.0015)) / 2) * 2, 480, 1440)
	var curved_now := _webview_open and _webview_curved and (webview_cylinder != null or _win_player != null)

	if webview_anchor:
		var panel_mesh := webview_anchor.get_node_or_null("WebViewPanelMesh") as MeshInstance3D
		if panel_mesh:
			if _flat_webview_mesh == null:
				if panel_mesh.mesh is QuadMesh:
					_flat_webview_mesh = panel_mesh.mesh as QuadMesh
				else:
					_flat_webview_mesh = QuadMesh.new()
			if curved_now:
				panel_mesh.mesh = _build_curved_ui_mesh(clamped, WEBVIEW_CURVE_RADIUS)
			else:
				_flat_webview_mesh.size = clamped
				if panel_mesh.mesh != _flat_webview_mesh:
					panel_mesh.mesh = _flat_webview_mesh
		var wv_vp := webview_anchor.get_node_or_null("WebViewSubViewport") as SubViewport
		if wv_vp and wv_vp.size != Vector2i(vp_w, vp_h):
			wv_vp.size = Vector2i(vp_w, vp_h)

	var bar_m := WEBVIEW_BAR_PX * (clamped.y / float(vp_h))
	var web_h_m := maxf(0.20, clamped.y - bar_m)
	if webview_quad:
		webview_quad.quad_size = Vector2(clamped.x, web_h_m)
		webview_quad.position = Vector3(0.0, -bar_m * 0.5, -0.004)
	if webview_cylinder:
		var cyl_r := WEBVIEW_CURVE_RADIUS + 0.005
		var cyl_angle := clampf(clamped.x / WEBVIEW_CURVE_RADIUS, 0.05, PI * 0.92)
		webview_cylinder.radius = cyl_r
		webview_cylinder.central_angle = cyl_angle
		webview_cylinder.aspect_ratio = (cyl_r * cyl_angle) / web_h_m
		webview_cylinder.position = Vector3(0.0, -bar_m * 0.5, WEBVIEW_CURVE_RADIUS)

	if sync_surface and _webview_open:
		var web_vp_h := maxi(128, ((vp_h - int(WEBVIEW_BAR_PX)) / 2) * 2)
		var target_surf := Vector2i(vp_w, web_vp_h)
		if _exo_plugin != null:
			var active_layer := _get_active_webview_layer()
			if active_layer:
				if active_layer.android_surface_size != target_surf:
					active_layer.android_surface_size = target_surf
					_webview_surface_bound = false
				_bind_webview_surface(true)
		elif _win_player != null:
			_win_wv_surf_size = target_surf
			_win_player.call("webview_resize", target_surf.x, target_surf.y)

	webview_panel_size_changed.emit(clamped)
	webview_panel_curve_changed.emit(WEBVIEW_CURVE_RADIUS if curved_now else 0.0)

func handle_webview_resize(pointer: Node, resizing: bool, edge: Vector2i, ray_origin: Vector3, ray_forward: Vector3) -> void:
	if not _webview_open or webview_anchor == null:
		if _resize_owner == pointer:
			_resize_owner = null
		return
	if not resizing:
		if _resize_owner == pointer:
			_resize_owner = null
			apply_webview_panel_size(_webview_size, true)
			_save_view_settings()
		return

	if _resize_owner == null:
		_resize_owner = pointer
		_resize_edge = edge
		_resize_start_size = _webview_size
		_resize_start_xf = webview_anchor.global_transform
		var hit0 := _project_ray_to_plane(ray_origin, ray_forward, _resize_start_xf)
		if not hit0.hit:
			_resize_owner = null
			return
		_resize_start_hit = hit0.local
		return

	if _resize_owner != pointer:
		return

	var cur := _project_ray_to_plane(ray_origin, ray_forward, _resize_start_xf)
	if not cur.hit:
		return
	var delta_local: Vector2 = cur.local - _resize_start_hit
	var new_w := _resize_start_size.x
	var new_h := _resize_start_size.y
	if _resize_edge.x != 0:
		new_w = clampf(_resize_start_size.x + float(_resize_edge.x) * delta_local.x, WEBVIEW_MIN_SIZE.x, WEBVIEW_MAX_SIZE.x)
	if _resize_edge.y != 0:
		new_h = clampf(_resize_start_size.y + float(_resize_edge.y) * delta_local.y, WEBVIEW_MIN_SIZE.y, WEBVIEW_MAX_SIZE.y)

	var dw := new_w - _resize_start_size.x
	var dh := new_h - _resize_start_size.y
	var shift := _resize_start_xf.basis.x * (float(_resize_edge.x) * dw * 0.5) + _resize_start_xf.basis.y * (float(_resize_edge.y) * dh * 0.5)
	webview_anchor.global_position = _resize_start_xf.origin + shift
	_webview_size = Vector2(new_w, new_h)
	apply_webview_panel_size(_webview_size, false)

func _project_ray_to_plane(origin: Vector3, direction: Vector3, plane_xf: Transform3D) -> Dictionary:
	if _webview_open and _webview_curved and (webview_cylinder != null or _win_player != null):
		var inv_xf := plane_xf.affine_inverse()
		var ro := inv_xf * origin
		var rd := ((inv_xf * (origin + direction)) - ro).normalized()
		var r := WEBVIEW_CURVE_RADIUS
		var oz := ro.z - r
		var a := rd.x * rd.x + rd.z * rd.z
		if a > 0.000001:
			var b := 2.0 * (ro.x * rd.x + oz * rd.z)
			var c := ro.x * ro.x + oz * oz - r * r
			var disc := b * b - 4.0 * a * c
			if disc >= 0.0:
				var sq := sqrt(disc)
				var roots: Array[float] = [(-b - sq) / (2.0 * a), (-b + sq) / (2.0 * a)]
				var best_t := -1.0
				for rt: float in roots:
					if rt >= 0.05 and rt <= 12.0:
						var hz: float = ro.z + rd.z * rt
						if r - hz > 0.0:
							if best_t < 0.0 or rt < best_t:
								best_t = rt
				if best_t > 0.0:
					var hit_l := ro + rd * best_t
					var theta := atan2(hit_l.x, r - hit_l.z)
					return { "hit": true, "local": Vector2(r * theta, hit_l.y) }
		return { "hit": false }
	var normal := plane_xf.basis.z.normalized()
	var denom := direction.dot(normal)
	if absf(denom) < 0.0001:
		return { "hit": false }
	var t := (plane_xf.origin - origin).dot(normal) / denom
	if t < 0.05 or t > 12.0:
		return { "hit": false }
	var hit_world := origin + direction * t
	var hit_local := plane_xf.affine_inverse() * hit_world
	return { "hit": true, "local": Vector2(hit_local.x, hit_local.y) }

func set_webview_open(open: bool) -> void:
	if not open:
		plex.cancel_handoff()
	_webview_open = open
	if open and _has_video_loaded:
		close_video()
	if not open and _resize_owner != null:
		_save_view_settings()
	_resize_owner = null
	_drag_owner = null
	_drag_is_webview = false
	_win_wv_buttons = 0
	if webview_anchor:
		webview_anchor.visible = open
	if _exo_plugin != null:
		if webview_quad:
			webview_quad.visible = open and not _webview_curved
		if webview_cylinder:
			webview_cylinder.visible = open and _webview_curved
	else:
		if webview_quad:
			webview_quad.visible = false
		if webview_cylinder:
			webview_cylinder.visible = false
	if open:
		_place_webview_in_front_of_head()
		# Keep Main UI independent: hide Main UI in VR so WebView isn't overlapped (Windows desktop window still shows ONLY Main UI).
		if ui_anchor:
			ui_anchor.visible = false
		if not _webview_initial_url_applied:
			_webview_initial_url_applied = true
			if not _webview_last_url.is_empty():
				if _exo_plugin:
					_exo_plugin.webViewLoadUrl(_webview_last_url)
				elif _win_player:
					_win_player.call("webview_load_url", _webview_last_url)
				webview_url_changed.emit(_webview_last_url)
		_webview_surface_bound = false
		apply_webview_panel_size(_webview_size, true)
	else:
		if (not kiosk_mode_active) and (not _has_video_loaded) and ui_anchor != null and not ui_anchor.visible:
			ui_anchor.visible = true
			_place_ui_in_front_of_head()
	if _exo_plugin:
		_exo_plugin.webViewSetVisible(open)
	elif _win_player:
		_win_player.call("webview_set_visible", open)
	webview_state_changed.emit(open)

static func is_sensitive_web_url(url: String) -> bool:
	var lower := url.uri_decode().to_lower()
	return "x-plex-token" in lower or "plex.tv/auth" in lower or "plex.tv/api/v2/pins" in lower

func webview_load_url(url: String) -> void:
	plex.cancel_handoff()
	var trimmed := url.strip_edges()
	if not trimmed.is_empty() and trimmed != "about:blank" and not is_sensitive_web_url(trimmed):
		_webview_last_url = trimmed
		_save_view_settings()
	_webview_initial_url_applied = true
	if _exo_plugin:
		_exo_plugin.webViewLoadUrl(trimmed)
	elif _win_player:
		_win_player.call("webview_load_url", trimmed)
	else:
		webview_url_changed.emit(trimmed)

func webview_go_back() -> void:
	plex.cancel_handoff()
	if _exo_plugin:
		_exo_plugin.webViewGoBack()
	elif _win_player:
		_win_player.call("webview_go_back")

func webview_go_forward() -> void:
	plex.cancel_handoff()
	if _exo_plugin:
		_exo_plugin.webViewGoForward()
	elif _win_player:
		_win_player.call("webview_go_forward")

func webview_reload() -> void:
	plex.cancel_handoff()
	if _exo_plugin:
		_exo_plugin.webViewReload()
	elif _win_player:
		_win_player.call("webview_reload")

func webview_touch(action: int, x: float, y: float) -> void:
	if _exo_plugin:
		_exo_plugin.webViewTouch(action, x, y)
	elif _win_player:
		if action == 0:
			_win_wv_buttons |= 1
		elif action == 2:
			_win_wv_buttons &= ~1
		_win_player.call("webview_mouse_event", action, x, y, _win_wv_buttons)

func webview_mouse_move(x: float, y: float) -> void:
	if _win_player:
		_win_player.call("webview_mouse_event", 1, x, y, _win_wv_buttons)

func webview_right_click(pressed: bool, x: float, y: float) -> void:
	if _win_player:
		if pressed:
			_win_wv_buttons |= 2
			_win_player.call("webview_mouse_event", 3, x, y, _win_wv_buttons)
		else:
			_win_wv_buttons &= ~2
			_win_player.call("webview_mouse_event", 4, x, y, _win_wv_buttons)

func webview_scroll(delta_y: float, x: float = 640.0, y: float = 342.0) -> void:
	if _exo_plugin:
		_exo_plugin.webViewScroll(delta_y, x, y)
	elif _win_player:
		_win_player.call("webview_scroll", delta_y, x, y)

func webview_inject_text(text: String) -> void:
	if text.is_empty():
		return
	if _exo_plugin:
		_exo_plugin.webViewInjectText(text)
	elif _win_player:
		_win_player.call("webview_inject_text", text)

func webview_send_key(vk: int, key_name: String, code_name: String, modifiers: int = 0) -> void:
	if _win_player:
		_win_player.call("webview_send_key", vk, key_name, code_name, modifiers)

func webview_backspace() -> void:
	if _exo_plugin:
		_exo_plugin.webViewBackspace()
	elif _win_player:
		_win_player.call("webview_send_key", 8, "Backspace", "Backspace", 0)

func webview_enter() -> void:
	if _exo_plugin:
		_exo_plugin.webViewEnter()
	elif _win_player:
		_win_player.call("webview_send_key", 13, "Enter", "Enter", 0)

func handle_stick_horizontal(delta_ms: int) -> void:
	if _webview_open and (ui_anchor == null or ui_anchor.visible):
		webview_arrow_key(-1 if delta_ms < 0 else 1)
	else:
		seek_relative(delta_ms)

func webview_arrow_key(direction: int) -> void:
	if _exo_plugin:
		_exo_plugin.webViewArrowKey(-1 if direction < 0 else 1)
	elif _win_player:
		if direction < 0:
			_win_player.call("webview_send_key", 37, "ArrowLeft", "ArrowLeft", 0)
		else:
			_win_player.call("webview_send_key", 39, "ArrowRight", "ArrowRight", 0)

func webview_clear_input() -> void:
	if _exo_plugin:
		_exo_plugin.webViewClearInput()
	elif _win_player:
		_win_player.call("webview_clear_input")

func _on_webview_url_changed(url: String) -> void:
	var trimmed := url.strip_edges()
	if trimmed != _webview_last_url:
		plex.cancel_handoff()
	if not trimmed.is_empty() and trimmed != "about:blank" and trimmed != _webview_last_url and not is_sensitive_web_url(trimmed):
		_webview_last_url = trimmed
		_save_view_settings()
	webview_url_changed.emit(url)

func _on_webview_video_link_clicked(url: String) -> void:
	plex.cancel_handoff()
	var trimmed := url.strip_edges()
	if trimmed.is_empty():
		return
	var clean_path := trimmed.split("?")[0].split("#")[0].trim_suffix("/")
	var title := clean_path.get_file().uri_decode()
	if title.to_lower() == "stream":
		var parent_seg := clean_path.get_base_dir().get_file().uri_decode()
		if not parent_seg.is_empty():
			title = "%s/stream" % parent_seg
	if title.is_empty():
		title = trimmed
	load_video(trimmed, title)
	webview_video_link_clicked.emit(trimmed)

func recenter_video() -> void:
	if xr_camera == null or video_stage == null:
		return
	var look_dir := -xr_camera.global_transform.basis.z.normalized()
	if look_dir.length_squared() < 0.001:
		look_dir = Vector3.FORWARD
	var yaw := atan2(-look_dir.x, -look_dir.z)
	var pitch := clampf(asin(clampf(look_dir.y, -0.99, 0.99)), deg_to_rad(-80.0), deg_to_rad(80.0))
	video_stage.global_position = xr_camera.global_position
	video_stage.global_rotation = Vector3(pitch, yaw, 0.0)
	status_message.emit(_tr("status_video_recentered"))

func recenter_view() -> void:
	if xr_camera == null:
		return
	var cam_fwd := -xr_camera.global_transform.basis.z
	cam_fwd.y = 0.0
	if cam_fwd.length_squared() < 0.001:
		cam_fwd = Vector3.FORWARD
	var yaw := atan2(-cam_fwd.x, -cam_fwd.z)
	var head_pos := xr_camera.global_position

	if video_stage:
		video_stage.global_position = Vector3(head_pos.x, head_pos.y, head_pos.z)
		video_stage.global_rotation = Vector3(0.0, yaw, 0.0)

	if ui_anchor:
		_apply_ui_position_at_pitch(yaw)
	if webview_anchor and webview_anchor.visible:
		_apply_webview_position_at_pitch(yaw)
	if adjustment_anchor and adjustment_anchor.visible:
		_apply_adjustment_position_at_pitch(yaw)
	if pin_pad_anchor and pin_pad_anchor.visible:
		_apply_pin_pad_position_at_pitch(yaw)

func _on_video_size_changed(w: int, h: int) -> void:
	if not _has_video_loaded:
		return
	video_width = w
	video_height = h
	if w > 0 and h > 0:
		_sync_layer_surface_sizes()
		_apply_screen_transform()
		_bind_active_surfaces(true)
	video_info_updated.emit(current_title, w, h)

func _on_codec_info_changed(v_codec: String, a_codec: String) -> void:
	video_codec = v_codec
	audio_codec = a_codec
	codec_info_updated.emit(v_codec, a_codec)

func _on_playback_state_changed(state: String) -> void:
	playback_state = state
	state_updated.emit(state, is_playing)
	if state == "buffering":
		status_message.emit(_tr("status_buffering"))
	elif state == "ready":
		if not _plex_opening.is_empty():
			_commit_plex_stream()
		status_message.emit(_tr("status_ready", [current_title]))
		if not _jf_item_id.is_empty() and _jf_pending_seek_ms > 0:
			var target_ms := _jf_pending_seek_ms
			_jf_pending_seek_ms = 0
			_pending_resume_seek_ms = 0
			seek_to_ms(target_ms)
		elif _pending_resume_seek_ms > 0:
			_try_apply_pending_resume_seek()
	elif state == "ended":
		if not _plex_opening.is_empty():
			plex.finish_handoff(false, true)
			return
		if (not looping_enabled) and (not _active_media_key.is_empty()) and _active_media_key == _last_video_key:
			_last_video_pos_ms = 0
			_save_view_settings()
			last_played_changed.emit(_last_video_key)
		status_message.emit(_tr("status_ended"))
		_stop_server_session()

func _on_is_playing_changed(playing: bool) -> void:
	is_playing = playing
	if not playing:
		_record_current_video_position(true)
	if playing and _has_video_loaded and _ui_auto_hide_armed:
		_ui_auto_hide_armed = false
		if ui_anchor != null and ui_anchor.visible and not _webview_open:
			_ui_auto_hide_countdown_active = true
			_ui_auto_hide_elapsed = 0.0
	elif not playing and _ui_auto_hide_countdown_active:
		_cancel_ui_auto_hide()
	_apply_overall_aa()
	state_updated.emit(playback_state, playing)
	if plex.active() and playback_state == "ready":
		plex.report("playing" if playing else "paused", _get_active_position_ms(), _get_active_duration_ms(), true)
	if not _jf_item_id.is_empty() and _active_cast_client != null:
		_jf_last_pos_ms = _get_active_position_ms()
		_active_cast_client.report_playback_progress(
			_jf_item_id, _jf_media_source_id, _jf_play_session_id,
			_jf_last_pos_ms, not playing, "Unpause" if playing else "Pause"
		)

func _on_player_error(msg: String) -> void:
	if not _plex_opening.is_empty():
		plex.finish_handoff(false, true)
		return
	if plex.active() or is_sensitive_web_url(msg):
		_stop_server_session()
		status_message.emit(_tr("plex_player_error"))
		return
	status_message.emit(_tr("status_error", [msg]))

func _on_permission_result(granted: bool) -> void:
	if granted:
		status_message.emit(_tr("status_perm_granted"))
		if _has_pending_android_local_dir and _exo_plugin != null:
			var target := _pending_android_local_dir
			_has_pending_android_local_dir = false
			_exo_plugin.listLocalDirectory(target)
	else:
		_has_pending_android_local_dir = false
		status_message.emit(_tr("status_perm_denied"))

func _on_win_local_scan_done(items: Array) -> void:
	_win_local_scan_busy = false
	media_list_received.emit(items)
	status_message.emit("Found %d local video(s)" % items.size())

func _on_win_smb_list_done(req_id: int, res: Dictionary) -> void:
	if req_id != _win_smb_req_id:
		return
	smb_list_received.emit(res)
	if bool(res.get("ok", false)):
		var items: Array = res.get("items", [])
		status_message.emit("SMB: %d item(s)" % items.size())
	else:
		status_message.emit("SMB error: " + str(res.get("error", "Unknown error")))

func _on_win_sub_list_done(req_id: int, res: Dictionary) -> void:
	if req_id != _win_sub_req_id:
		return
	smb_sub_list_received.emit(res)

func _on_win_sub_read_done(req_id: int, display_name: String, res: Dictionary) -> void:
	if req_id != _win_sub_req_id:
		return
	if bool(res.get("ok", false)):
		_on_smb_sub_loaded(display_name, str(res["content"]), "")
	else:
		_on_smb_sub_loaded(display_name, "", str(res.get("error", "Read failed")))

func smb_list(server_input: String, username: String, password: String, share: String = "", rel_path: String = "") -> void:
	if _exo_plugin == null:
		if OS.get_name() == "Windows":
			_win_smb_req_id += 1
			var req_id := _win_smb_req_id
			status_message.emit("Connecting to SMB: %s…" % server_input)
			_win_run_bg(func():
				var res := WinMediaBridgeScript.smb_list(server_input, username, password, share, rel_path, _win_cancel_flag)
				if not bool(_win_cancel_flag[0]):
					call_deferred("_on_win_smb_list_done", req_id, res)
			)
			return
		status_message.emit("SMB browsing is available on Meta Quest 3 (Android).")
		smb_list_received.emit({ "ok": false, "error": "Desktop preview cannot connect via SMB." })
		return
	status_message.emit("Connecting to SMB: %s…" % server_input)
	_exo_plugin.smbList(server_input, username, password, share, rel_path)

func smb_play(server_input: String, username: String, password: String, share: String, rel_path: String, display_name: String) -> void:
	_stop_server_session()
	_clear_active_local_info()
	_clear_subtitle()
	_clear_audio_tracks()
	active_source = MediaSource.SMB
	var norm_rel := rel_path.replace("\\", "/")
	var last_slash := norm_rel.rfind("/")
	_last_smb_server = server_input
	_last_smb_user = username
	_last_smb_pass = password
	_last_smb_share = share
	_last_smb_dir = "" if last_slash < 0 else norm_rel.left(last_slash)
	_has_video_loaded = true
	_arm_ui_auto_hide()
	current_title = display_name if not display_name.is_empty() else rel_path.get_file()
	_auto_detect_format(current_title)
	if is_image_path(current_title) or is_image_path(rel_path):
		var req_id := _begin_image_load_common()
		_apply_projection_visibility()
		video_info_updated.emit(current_title, 0, 0)
		status_message.emit("Loading SMB image: " + current_title)
		if _exo_plugin:
			_exo_plugin.smbLoadImage(server_input, username, password, share, rel_path)
		elif OS.get_name() == "Windows":
			var unc := WinMediaBridgeScript.build_unc_path(server_input, share, rel_path)
			_load_image_from_path_async(req_id, unc)
		else:
			status_message.emit("Desktop preview cannot load SMB image.")
		return
	_cancel_active_image_mode()
	_prepare_video_resume("smb:" + server_input.strip_edges().to_lower() + "/" + share + "/" + norm_rel)
	_apply_projection_visibility()
	video_info_updated.emit(current_title, video_width, video_height)
	status_message.emit("Loading SMB video: " + current_title)
	if _exo_plugin:
		_exo_plugin.setStereoMode(stereo_mode)
		_exo_plugin.setFisheyeMode(is_fisheye_active())
		_exo_plugin.setAlphaPackMode(is_alpha_pack_active())
		_exo_plugin.setSwapEyes(swap_eyes)
		_bind_active_surfaces(true)
		_exo_plugin.smbPlay(server_input, username, password, share, rel_path)
	elif _win_player:
		var unc := WinMediaBridgeScript.build_unc_path(server_input, share, rel_path)
		_win_player.call("open_uri", unc)
		_try_auto_load_win_subtitle(unc)
	else:
		status_message.emit("Desktop preview cannot stream SMB video.")

func _on_media_list_ready(json_str: String) -> void:
	var parsed = JSON.parse_string(json_str)
	if parsed is Array:
		media_list_received.emit(parsed)
		status_message.emit("Found %d local video(s)" % parsed.size())
	else:
		media_list_received.emit([])
		status_message.emit("No local videos found")

func _on_smb_list_ready(json_str: String) -> void:
	var parsed = JSON.parse_string(json_str)
	if parsed is Dictionary:
		smb_list_received.emit(parsed)
		if bool(parsed.get("ok", false)):
			var items: Array = parsed.get("items", [])
			status_message.emit("SMB: %d item(s)" % items.size())
		else:
			status_message.emit("SMB error: " + str(parsed.get("error", "Unknown error")))
	else:
		smb_list_received.emit({ "ok": false, "error": "Invalid SMB response" })

func _clear_active_smb_info() -> void:
	_last_smb_server = ""
	_last_smb_user = ""
	_last_smb_pass = ""
	_last_smb_share = ""
	_last_smb_dir = ""

func _clear_active_local_info() -> void:
	_last_local_uri = ""
	_last_local_file_path = ""
	_last_local_folder = ""

func _clear_audio_tracks() -> void:
	audio_tracks.clear()
	_active_audio_idx = -1
	audio_tracks_updated.emit([], -1)

func select_audio_track(list_idx: int) -> void:
	if list_idx < 0 or list_idx >= audio_tracks.size():
		return
	var track: Dictionary = audio_tracks[list_idx]
	_active_audio_idx = list_idx
	if _exo_plugin:
		_exo_plugin.selectAudioTrack(int(track.get("group_idx", 0)), int(track.get("track_idx", 0)))
	elif _win_player:
		_win_player.call("select_audio_track", int(track.get("track_idx", 0)))
	audio_tracks_updated.emit(audio_tracks, _active_audio_idx)
	status_message.emit(_tr("status_audio_track", [str(track.get("label", ""))]))

func _on_audio_tracks_changed(json_str: String) -> void:
	var parsed = JSON.parse_string(json_str)
	if not (parsed is Array):
		audio_tracks = []
		_active_audio_idx = -1
		audio_tracks_updated.emit([], -1)
		return
	audio_tracks = parsed
	var sel := -1
	for i in range(audio_tracks.size()):
		var item = audio_tracks[i]
		if item is Dictionary and bool(item.get("selected", false)):
			sel = i
			break
	if sel < 0 and not audio_tracks.is_empty():
		sel = 0
	_active_audio_idx = sel
	audio_tracks_updated.emit(audio_tracks, _active_audio_idx)

func _clear_subtitle() -> void:
	_subtitle_cues.clear()
	_subtitle_name = ""
	_last_sub_text = ""
	embedded_sub_tracks.clear()
	_using_embedded_sub = false
	_active_embedded_idx = -1
	_embedded_cue_text = ""
	_embedded_cue_texture = null
	_embedded_cue_bmp_size = Vector2i.ZERO
	if _subtitle_label:
		_subtitle_label.text = ""
		_subtitle_label.visible = false
	if _subtitle_sprite:
		_subtitle_sprite.texture = null
		_subtitle_sprite.visible = false
	subtitle_status_changed.emit(_subtitle_enabled, _subtitle_name)
	embedded_sub_tracks_updated.emit([], -1)

func _update_subtitle_display() -> void:
	if _subtitle_label == null:
		return
	if not _has_video_loaded or not _subtitle_enabled:
		if _subtitle_label.visible:
			_subtitle_label.visible = false
		if _subtitle_sprite and _subtitle_sprite.visible:
			_subtitle_sprite.visible = false
		_last_sub_text = ""
		return
	if _using_embedded_sub and _embedded_cue_texture != null:
		if _subtitle_label.visible:
			_subtitle_label.visible = false
		_last_sub_text = ""
		if _subtitle_sprite:
			_subtitle_sprite.texture = _embedded_cue_texture
			_apply_subtitle_sprite_scale()
			_subtitle_sprite.visible = true
		return
	if _subtitle_sprite and _subtitle_sprite.visible:
		_subtitle_sprite.visible = false
	var text := ""
	if _using_embedded_sub:
		text = _embedded_cue_text
	elif (_exo_plugin != null or _win_player != null) and not _subtitle_cues.is_empty():
		var pos_ms := _get_active_position_ms()
		text = SubtitleParserScript.find_cue_text(_subtitle_cues, pos_ms)
	if text != _last_sub_text:
		_last_sub_text = text
		_subtitle_label.text = text
		_subtitle_label.visible = not text.is_empty()

func select_embedded_subtitle(list_idx: int) -> void:
	if list_idx < 0 or list_idx >= embedded_sub_tracks.size():
		_using_embedded_sub = false
		_active_embedded_idx = -1
		_embedded_cue_text = ""
		_embedded_cue_texture = null
		_embedded_cue_bmp_size = Vector2i.ZERO
		if _exo_plugin:
			_exo_plugin.selectEmbeddedSubtitle(-1, -1)
		elif _win_player:
			_win_player.call("select_sub_track", -1)
		_last_sub_text = ""
		_update_subtitle_display()
		embedded_sub_tracks_updated.emit(embedded_sub_tracks, _active_embedded_idx)
		return
	var track: Dictionary = embedded_sub_tracks[list_idx]
	_subtitle_cues.clear()
	_subtitle_name = str(track.get("label", "Built-in Subtitle"))
	_using_embedded_sub = true
	_active_embedded_idx = list_idx
	_subtitle_enabled = true
	_embedded_cue_text = ""
	_embedded_cue_texture = null
	_embedded_cue_bmp_size = Vector2i.ZERO
	_last_sub_text = ""
	if _exo_plugin:
		_exo_plugin.selectEmbeddedSubtitle(int(track.get("group_idx", 0)), int(track.get("track_idx", 0)))
	elif _win_player:
		_win_player.call("select_sub_track", int(track.get("track_idx", 0)))
	_update_subtitle_display()
	subtitle_status_changed.emit(_subtitle_enabled, _subtitle_name)
	embedded_sub_tracks_updated.emit(embedded_sub_tracks, _active_embedded_idx)
	status_message.emit("Subtitle track: " + _subtitle_name)

func _on_embedded_sub_tracks_changed(json_str: String) -> void:
	var parsed = JSON.parse_string(json_str)
	if not (parsed is Array):
		embedded_sub_tracks = []
		_active_embedded_idx = -1
		embedded_sub_tracks_updated.emit([], -1)
		return
	embedded_sub_tracks = parsed
	var selected_idx := -1
	for i in range(embedded_sub_tracks.size()):
		var item = embedded_sub_tracks[i]
		if item is Dictionary and bool(item.get("selected", false)):
			selected_idx = i
			break
	if _subtitle_cues.is_empty():
		_active_embedded_idx = selected_idx
		_using_embedded_sub = (selected_idx >= 0)
		if selected_idx >= 0:
			_subtitle_name = str(embedded_sub_tracks[selected_idx].get("label", ""))
			subtitle_status_changed.emit(_subtitle_enabled, _subtitle_name)
	else:
		# External subtitle takes priority until the user picks a built-in track.
		_active_embedded_idx = -1
	embedded_sub_tracks_updated.emit(embedded_sub_tracks, _active_embedded_idx)

func _on_embedded_cue_changed(text: String) -> void:
	_embedded_cue_text = text
	if not text.is_empty():
		_embedded_cue_texture = null
		_embedded_cue_bmp_size = Vector2i.ZERO
	if _subtitle_cues.is_empty() and not embedded_sub_tracks.is_empty():
		_using_embedded_sub = true
	if _using_embedded_sub:
		_update_subtitle_display()

func _on_embedded_cue_bitmap_changed(b64_png: String) -> void:
	if b64_png.is_empty():
		_embedded_cue_texture = null
		_embedded_cue_bmp_size = Vector2i.ZERO
	else:
		var png_bytes := Marshalls.base64_to_raw(b64_png)
		var img := Image.new()
		if not png_bytes.is_empty() and img.load_png_from_buffer(png_bytes) == OK:
			_embedded_cue_bmp_size = Vector2i(img.get_width(), img.get_height())
			_embedded_cue_texture = ImageTexture.create_from_image(img)
			_embedded_cue_text = ""
			if _subtitle_cues.is_empty() and not embedded_sub_tracks.is_empty():
				_using_embedded_sub = true
		else:
			_embedded_cue_texture = null
			_embedded_cue_bmp_size = Vector2i.ZERO
	if _using_embedded_sub:
		_update_subtitle_display()

func has_active_subtitle() -> bool:
	if not _has_video_loaded or _viewing_image or not _subtitle_enabled:
		return false
	return (not _subtitle_cues.is_empty()) or _using_embedded_sub or (not _subtitle_name.is_empty())

func has_flat_video() -> bool:
	return _has_video_loaded and (not _viewing_image) and (projection_mode == ProjectionMode.FLAT)

func set_subtitle_enabled(enabled: bool) -> void:
	_subtitle_enabled = enabled
	_last_sub_text = ""
	if _win_player:
		_win_player.call("set_bitmap_sub_visible", enabled and _using_embedded_sub)
	_update_subtitle_display()
	subtitle_status_changed.emit(_subtitle_enabled, _subtitle_name)

func set_subtitle_size(scale_val: float) -> void:
	subtitle_size = clampf(scale_val, 0.5, 2.0)
	if _subtitle_label:
		_subtitle_label.pixel_size = SUBTITLE_BASE_PIXEL_SIZE * subtitle_size
	_apply_subtitle_sprite_scale()
	_save_view_settings()
	player_controls_synced.emit()

func set_subtitle_pos_y(angle_deg: float) -> void:
	var clamped := clampf(angle_deg, SUBTITLE_MIN_DEG, SUBTITLE_MAX_DEG)
	var changed := absf(clamped - subtitle_pos_deg) > 0.001
	subtitle_pos_deg = clamped
	_apply_subtitle_transform()
	_save_view_settings()
	player_controls_synced.emit()
	if changed:
		subtitle_pos_y_changed.emit(subtitle_pos_deg)

func _apply_subtitle_color() -> void:
	var col: Color = SUBTITLE_COLORS.get(subtitle_color_key, Color.WHITE)
	if _subtitle_label:
		_subtitle_label.modulate = col
	if _subtitle_sprite:
		_subtitle_sprite.modulate = col

func set_subtitle_color(color_key: String) -> void:
	var norm := color_key.to_lower()
	if not SUBTITLE_COLORS.has(norm):
		norm = "white"
	subtitle_color_key = norm
	_apply_subtitle_color()
	_save_view_settings()
	subtitle_color_changed.emit(subtitle_color_key)

func list_subtitles() -> void:
	if active_source == MediaSource.LOCAL:
		list_local_subtitles()
	elif active_source == MediaSource.SMB:
		list_smb_subtitles()
	else:
		smb_sub_list_received.emit({ "ok": false, "error": "Play a local or SMB video first to load subtitles from its folder." })

func list_local_subtitles() -> void:
	if _exo_plugin == null:
		if OS.get_name() == "Windows":
			var base_dir := _last_local_file_path.get_base_dir() if not _last_local_file_path.is_empty() else _last_local_uri.get_base_dir()
			var res := WinMediaBridgeScript.list_folder_subtitles(base_dir, "local")
			smb_sub_list_received.emit(res)
			return
		smb_sub_list_received.emit({ "ok": false, "source": "local", "error": "Local subtitle browsing is available on Meta Quest 3 (Android)." })
		return
	if _last_local_uri.is_empty() and _last_local_file_path.is_empty() and _last_local_folder.is_empty():
		smb_sub_list_received.emit({ "ok": false, "source": "local", "error": "Play a local video first to browse its folder for subtitles." })
		return
	status_message.emit("Scanning local video folder for subtitles…")
	_exo_plugin.localListSubtitles(_last_local_uri, _last_local_file_path, _last_local_folder)

func load_local_subtitle(path_or_uri: String, display_name: String) -> void:
	if _exo_plugin == null:
		if OS.get_name() == "Windows":
			var res := WinMediaBridgeScript.read_text_file(path_or_uri)
			if bool(res.get("ok", false)):
				_on_smb_sub_loaded(display_name, str(res["content"]), "")
			else:
				_on_smb_sub_loaded(display_name, "", str(res.get("error", "Read failed")))
			return
		status_message.emit("Local subtitle loading is available on Meta Quest 3 (Android).")
		return
	status_message.emit("Loading subtitle: " + display_name)
	_exo_plugin.localLoadSubtitle(path_or_uri, display_name)

func load_subtitle_item(item: Dictionary) -> void:
	var sub_name: String = str(item.get("name", ""))
	var sub_path: String = str(item.get("path", ""))
	if str(item.get("source", "")) == "local":
		load_local_subtitle(sub_path, sub_name)
	else:
		load_smb_subtitle(str(item.get("share", "")), sub_path, sub_name)

func request_all_files_permission() -> void:
	if _exo_plugin:
		status_message.emit("Opening All Files Access settings for PW Player…")
		_exo_plugin.requestAllFilesPermission()

func list_smb_subtitles() -> void:
	if _exo_plugin == null:
		if OS.get_name() == "Windows":
			if _last_smb_server.is_empty() or _last_smb_share.is_empty():
				smb_sub_list_received.emit({ "ok": false, "source": "smb", "error": "Play an SMB video first to load subtitles from its folder." })
				return
			_win_sub_req_id += 1
			var req_id := _win_sub_req_id
			var unc_dir := WinMediaBridgeScript.build_unc_path(_last_smb_server, _last_smb_share, _last_smb_dir)
			var sh := _last_smb_share
			status_message.emit("Scanning SMB folder for subtitles…")
			_win_run_bg(func():
				var res := WinMediaBridgeScript.list_folder_subtitles(unc_dir, "smb", sh, _win_cancel_flag)
				if not bool(_win_cancel_flag[0]):
					call_deferred("_on_win_sub_list_done", req_id, res)
			)
			return
		smb_sub_list_received.emit({ "ok": false, "source": "smb", "error": "Subtitle loading from SMB is available on Meta Quest 3 (Android)." })
		return
	if _last_smb_server.is_empty() or _last_smb_share.is_empty():
		smb_sub_list_received.emit({ "ok": false, "source": "smb", "error": "Play an SMB video first to load subtitles from its folder." })
		return
	status_message.emit("Scanning SMB folder for subtitles…")
	_exo_plugin.smbListSubtitles(_last_smb_server, _last_smb_user, _last_smb_pass, _last_smb_share, _last_smb_dir)

func load_smb_subtitle(share: String, rel_path: String, display_name: String) -> void:
	if _exo_plugin == null:
		if OS.get_name() == "Windows":
			_win_sub_req_id += 1
			var req_id := _win_sub_req_id
			var target_path := rel_path if rel_path.begins_with("\\\\") else WinMediaBridgeScript.build_unc_path(_last_smb_server, share, rel_path)
			status_message.emit("Loading subtitle: " + display_name)
			_win_run_bg(func():
				var res := WinMediaBridgeScript.read_text_file(target_path)
				if not bool(_win_cancel_flag[0]):
					call_deferred("_on_win_sub_read_done", req_id, display_name, res)
			)
			return
		status_message.emit("SMB subtitle loading is available on Meta Quest 3 (Android).")
		return
	if _last_smb_server.is_empty():
		status_message.emit("Play an SMB video first to load subtitles.")
		return
	status_message.emit("Loading subtitle: " + display_name)
	_exo_plugin.smbLoadSubtitle(_last_smb_server, _last_smb_user, _last_smb_pass, share, rel_path, display_name)

func _on_local_sub_list_ready(json_str: String) -> void:
	_on_smb_sub_list_ready(json_str)

func _on_smb_sub_list_ready(json_str: String) -> void:
	var parsed = JSON.parse_string(json_str)
	if parsed is Dictionary:
		smb_sub_list_received.emit(parsed)
		if bool(parsed.get("ok", false)):
			var items: Array = parsed.get("items", [])
			status_message.emit("Found %d subtitle file(s)" % items.size())
		else:
			status_message.emit("Subtitle list error: " + str(parsed.get("error", "Unknown error")))
	else:
		smb_sub_list_received.emit({ "ok": false, "error": "Invalid subtitle list response" })

func _on_smb_sub_loaded(display_name: String, content: String, err_msg: String) -> void:
	if not _has_video_loaded:
		return
	if not err_msg.is_empty():
		status_message.emit("Subtitle error: " + err_msg)
		return
	var cues: Array[Dictionary] = SubtitleParserScript.parse(display_name, content)
	if cues.is_empty():
		status_message.emit("No subtitle cues found in: " + display_name)
		return
	_subtitle_cues = cues
	_subtitle_name = display_name
	_subtitle_enabled = true
	_using_embedded_sub = false
	_active_embedded_idx = -1
	_embedded_cue_text = ""
	_embedded_cue_texture = null
	_embedded_cue_bmp_size = Vector2i.ZERO
	if _exo_plugin:
		_exo_plugin.selectEmbeddedSubtitle(-1, -1)
	elif _win_player:
		_win_player.call("select_sub_track", -1)
	_last_sub_text = ""
	_update_subtitle_display()
	subtitle_status_changed.emit(_subtitle_enabled, _subtitle_name)
	embedded_sub_tracks_updated.emit(embedded_sub_tracks, _active_embedded_idx)
	status_message.emit("Loaded subtitle: %s (%d cues)" % [display_name, cues.size()])
