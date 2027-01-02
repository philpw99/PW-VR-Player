extends Node3D
class_name WinVideoStage

## Windows OpenXR 3D video projection stage (Flat, Curve, VR180 EquiRect/Fisheye, VR360 EquiRect)
## using a single unshaded multiview stereo (VIEW_INDEX) ShaderMaterial backed by libmpv frames.

var _mat: ShaderMaterial
var _tex: ImageTexture
var _tex_right: ImageTexture
var _tex_rd: Texture2DRD
var _tex_rd_right: Texture2DRD
var _rd: RenderingDevice = null
var _rd_tex_rid: RID = RID()
var _rd_tex_rid_right: RID = RID()
var _zc_rids: Array[RID] = []
var _zc_gen: int = 0
var _cur_stereo_mode: int = 0
var _fs_primed: bool = false
var _fs_toggle: int = 0
var _quad_mesh_inst: MeshInstance3D
var _quad_mesh: QuadMesh
var _cyl_mesh_inst: MeshInstance3D
var _vr180_mesh_inst: MeshInstance3D
var _vr360_mesh_inst: MeshInstance3D

var _last_cyl_radius: float = -1.0
var _last_cyl_angle: float = -1.0
var _last_cyl_aspect: float = -1.0
var _tex_w: int = 0
var _tex_h: int = 0

func _ready() -> void:
	_rd = RenderingServer.get_rendering_device()
	_build_shader_material()
	_build_meshes()
	hide_all()

func _exit_tree() -> void:
	_free_zc_textures()
	_free_rd_texture()

func _free_zc_textures() -> void:
	if _tex_rd != null:
		_tex_rd.texture_rd_rid = RID()
	if _tex_rd_right != null:
		_tex_rd_right.texture_rd_rid = RID()
	if _rd != null:
		for rid in _zc_rids:
			if rid.is_valid():
				_rd.free_rid(rid)
	_zc_rids.clear()
	_zc_gen = 0
	_fs_primed = false

func _free_rd_texture() -> void:
	if _tex_rd != null:
		_tex_rd.texture_rd_rid = RID()
	if _tex_rd_right != null:
		_tex_rd_right.texture_rd_rid = RID()
	if _rd != null and _rd_tex_rid.is_valid():
		_rd.free_rid(_rd_tex_rid)
		_rd_tex_rid = RID()
	if _rd != null and _rd_tex_rid_right.is_valid():
		_rd.free_rid(_rd_tex_rid_right)
		_rd_tex_rid_right = RID()
	_fs_primed = false

func reset_frame_sequential() -> void:
	_fs_primed = false
	_fs_toggle = 0

func configure_player_vulkan(win_player: Object) -> bool:
	if win_player == null:
		return false
	if _rd == null:
		_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		return false
	var vk_phys: int = int(_rd.get_driver_resource(RenderingDevice.DRIVER_RESOURCE_PHYSICAL_DEVICE, RID(), 0))
	var vk_dev: int = int(_rd.get_driver_resource(RenderingDevice.DRIVER_RESOURCE_LOGICAL_DEVICE, RID(), 0))
	if vk_phys == 0 or vk_dev == 0:
		return false
	var ok: bool = bool(win_player.call("configure_vulkan", vk_phys, vk_dev))
	if ok:
		print("PWWinPlayer Vulkan-GL GPU zero-copy enabled (up to 8K / 4K per eye)")
	else:
		print("PWWinPlayer Vulkan external memory unavailable (non-XR mode) — using PBO fallback")
	return ok

func _build_shader_material() -> void:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform sampler2D video_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D video_tex_right : source_color, filter_linear_mipmap, repeat_disable;
uniform int stereo_mode = 0;
uniform bool swap_eyes = false;
uniform bool fisheye_mode = false;
uniform bool bgra_swizzle = false;
uniform bool color_adjust = false;
uniform int color_profile = 0;
uniform int color_space = 0;
uniform float brightness = 0.0;
uniform float contrast = 1.0;
uniform float gamma_val = 1.0;
uniform vec2 hue_cos_sin = vec2(1.0, 0.0);
uniform float saturation = 1.0;
uniform float horiz_offset = 0.0;
uniform float zoom = 1.0;

vec3 apply_color_space_linear(vec3 lin, int cs) {
	if (cs == 0) {
		return lin;
	}
	vec3 c = max(lin, vec3(0.0));
	if (cs == 1) {
		// Rec.709 / BT.1886 gamma 2.4 mastering curve on sRGB 2.2 display.
		return pow(c, vec3(2.4 / 2.2));
	} else if (cs == 2) {
		// DCI-P3 (D65) -> sRGB/Rec.709 gamut conversion.
		vec3 m = vec3(
			1.22494 * c.r - 0.22470 * c.g,
			-0.04206 * c.r + 1.04190 * c.g,
			-0.01964 * c.r - 0.07864 * c.g + 1.09790 * c.b
		);
		return clamp(m, vec3(0.0), vec3(1.0));
	} else if (cs == 3) {
		// sRGB/Rec.709 -> DCI-P3 (D65) gamut clamping for wide-gamut displays.
		vec3 m = vec3(
			0.82246 * c.r + 0.17754 * c.g,
			0.03319 * c.r + 0.96681 * c.g,
			0.01708 * c.r + 0.07240 * c.g + 0.91052 * c.b
		);
		return clamp(m, vec3(0.0), vec3(1.0));
	} else if (cs == 4) {
		// Rec.2020 -> sRGB gamut mapping + filmic HDR-to-SDR contrast curve.
		vec3 r2020 = vec3(
			1.66050 * c.r - 0.58765 * c.g - 0.07285 * c.b,
			-0.12455 * c.r + 1.13290 * c.g - 0.00835 * c.b,
			-0.01815 * c.r - 0.10058 * c.g + 1.11873 * c.b
		);
		vec3 mapped = clamp(mix(c, max(r2020, vec3(0.0)), 0.75), vec3(0.0), vec3(1.0));
		mapped = pow(mapped, vec3(1.22));
		return clamp((mapped * 1.25) / (vec3(1.0) + mapped * 0.25), vec3(0.0), vec3(1.0));
	}
	return lin;
}

vec3 apply_color_profile_srgb(vec3 c, int prof) {
	c = clamp(c, vec3(0.0), vec3(1.0));
	if (prof == 1) {
		// Cinema: gentle filmic S-curve, richer blacks, subtle warm theater balance.
		c = max(c - vec3(0.015), vec3(0.0)) / 0.985;
		vec3 sc = c * c * (vec3(3.0) - 2.0 * c);
		c = mix(c, sc, 0.30);
		c *= vec3(1.03, 1.00, 0.95);
		float luma = dot(c, vec3(0.2126, 0.7152, 0.0722));
		c = mix(vec3(luma), c, 1.06);
	} else if (prof == 2) {
		// Vivid: punchy contrast & vibrance-weighted saturation for LCD headsets.
		c = (c - vec3(0.5)) * 1.12 + vec3(0.5);
		c = clamp(c, vec3(0.0), vec3(1.0));
		float maxc = max(c.r, max(c.g, c.b));
		float luma = dot(c, vec3(0.2126, 0.7152, 0.0722));
		float vib = 1.24 - 0.12 * maxc;
		c = mix(vec3(luma), c, vib);
	} else if (prof == 3) {
		// Warm (Eye Care): reduced blue light + gentle contrast.
		c = (c - vec3(0.5)) * 0.96 + vec3(0.5);
		c *= vec3(1.06, 0.99, 0.83);
	} else if (prof == 4) {
		// Cool (Crisp): cleaner whites + subtle clarity boost.
		c = (c - vec3(0.5)) * 1.05 + vec3(0.5);
		c *= vec3(0.94, 1.00, 1.07);
	} else if (prof == 5) {
		// Shadow Boost: lifts dark detail while preserving highlights.
		float luma = dot(c, vec3(0.2126, 0.7152, 0.0722));
		float sh_w = pow(clamp(1.0 - luma, 0.0, 1.0), 1.4);
		vec3 lifted = pow(max(c, vec3(0.0001)), vec3(0.78));
		c = mix(c, lifted, sh_w * 0.85);
	} else if (prof == 6) {
		// B&W: high-contrast filmic monochrome.
		float luma = dot(c, vec3(0.2126, 0.7152, 0.0722));
		float sc = luma * luma * (3.0 - 2.0 * luma);
		c = vec3(mix(luma, sc, 0.25));
	}
	return clamp(c, vec3(0.0), vec3(1.0));
}

void fragment() {
	int eye = VIEW_INDEX;
	if (swap_eyes) {
		eye = 1 - eye;
	}
	float eye_sign = (stereo_mode == 0) ? 1.0 : ((eye == 0) ? 1.0 : -1.0);
	vec2 uv = (UV - vec2(0.5)) / max(zoom, 0.1) + vec2(0.5) + vec2(horiz_offset * eye_sign, 0.0);
	bool out_of_bounds = (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0);
	if (!out_of_bounds && fisheye_mode) {
		float lon = (uv.x - 0.5) * 3.14159265;
		float lat = (0.5 - uv.y) * 3.14159265;
		float cos_lat = cos(lat);
		float x = cos_lat * sin(lon);
		float y = sin(lat);
		float z = cos_lat * cos(lon);
		float theta = acos(clamp(z, -1.0, 1.0));
		float r = theta / 1.57079633;
		if (r > 1.0) {
			out_of_bounds = true;
		} else {
			float phi = atan(y, x);
			uv = vec2(0.5 + 0.5 * r * cos(phi), 0.5 - 0.5 * r * sin(phi));
		}
	}
	if (stereo_mode == 1) {
		uv.x = uv.x * 0.5 + (eye == 1 ? 0.5 : 0.0);
	} else if (stereo_mode == 2) {
		uv.y = uv.y * 0.5 + (eye == 1 ? 0.5 : 0.0);
	}
	vec2 clamped_uv = clamp(uv, vec2(0.0), vec2(1.0));
	vec3 col;
	if (stereo_mode == 3) {
		col = (eye == 0) ? texture(video_tex, clamped_uv).rgb : texture(video_tex_right, clamped_uv).rgb;
	} else {
		col = texture(video_tex, clamped_uv).rgb;
	}
	if (bgra_swizzle) {
		col = col.bgr;
	}
	if (color_adjust) {
		if (color_space != 0) {
			col = apply_color_space_linear(col, color_space);
		}
		if (color_profile != 0 || abs(contrast - 1.0) > 0.001 || abs(gamma_val - 1.0) > 0.001) {
			vec3 srgb = pow(max(col, vec3(0.0)), vec3(1.0 / 2.2));
			if (color_profile != 0) {
				srgb = apply_color_profile_srgb(srgb, color_profile);
			}
			if (abs(contrast - 1.0) > 0.001) {
				srgb = clamp((srgb - vec3(0.5)) * contrast + vec3(0.5), vec3(0.0), vec3(1.0));
			}
			if (abs(gamma_val - 1.0) > 0.001) {
				srgb = pow(max(srgb, vec3(0.0)), vec3(1.0 / max(gamma_val, 0.1)));
			}
			col = pow(max(srgb, vec3(0.0)), vec3(2.2));
		}
		col = clamp(col + vec3(brightness * 0.65), 0.0, 1.0);
		vec3 k = vec3(0.57735027);
		col = col * hue_cos_sin.x + cross(k, col) * hue_cos_sin.y + k * dot(k, col) * (1.0 - hue_cos_sin.x);
		float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
		col = clamp(mix(vec3(luma), col, saturation), 0.0, 1.0);
	}
	ALBEDO = out_of_bounds ? vec3(0.0) : col;
}
"""
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	var blank := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	blank.fill(Color(0.0, 0.0, 0.0, 1.0))
	_tex = ImageTexture.create_from_image(blank)
	_mat.set_shader_parameter("video_tex", _tex)
	_mat.set_shader_parameter("bgra_swizzle", false)

func _build_meshes() -> void:
	_quad_mesh = QuadMesh.new()
	_quad_mesh.size = Vector2(3.6, 2.025)
	_quad_mesh_inst = MeshInstance3D.new()
	_quad_mesh_inst.name = "WinFlatQuad"
	_quad_mesh_inst.mesh = _quad_mesh
	_quad_mesh_inst.material_override = _mat
	_quad_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_quad_mesh_inst)

	_cyl_mesh_inst = MeshInstance3D.new()
	_cyl_mesh_inst.name = "WinCurveCylinder"
	_cyl_mesh_inst.material_override = _mat
	_cyl_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_cyl_mesh_inst)

	_vr180_mesh_inst = MeshInstance3D.new()
	_vr180_mesh_inst.name = "WinVR180Dome"
	_vr180_mesh_inst.mesh = _build_equirect_sphere_mesh(12.0, PI, 64, 48)
	_vr180_mesh_inst.material_override = _mat
	_vr180_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_vr180_mesh_inst)

	_vr360_mesh_inst = MeshInstance3D.new()
	_vr360_mesh_inst.name = "WinVR360Dome"
	_vr360_mesh_inst.mesh = _build_equirect_sphere_mesh(12.0, TAU, 96, 48)
	_vr360_mesh_inst.material_override = _mat
	_vr360_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_vr360_mesh_inst)

func _build_cylinder_mesh(radius: float, central_angle: float, aspect: float, segs: int = 48) -> ArrayMesh:
	var arc_w := radius * central_angle
	var h := arc_w / maxf(0.1, aspect)
	var half_h := h * 0.5
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	verts.resize((segs + 1) * 2)
	uvs.resize((segs + 1) * 2)
	indices.resize(segs * 6)

	for i in range(segs + 1):
		var u := float(i) / float(segs)
		var theta := (u - 0.5) * central_angle
		var px := radius * sin(theta)
		var pz := -radius * cos(theta)
		var base := i * 2
		verts[base] = Vector3(px, half_h, pz)
		uvs[base] = Vector2(u, 0.0)
		verts[base + 1] = Vector3(px, -half_h, pz)
		uvs[base + 1] = Vector2(u, 1.0)

	var idx := 0
	for i in range(segs):
		var tl := i * 2
		var bl := tl + 1
		var tr := tl + 2
		var br := tl + 3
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
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _build_equirect_sphere_mesh(radius: float, horiz_angle: float, lon_segs: int, lat_segs: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var cols := lon_segs + 1
	var rows := lat_segs + 1
	verts.resize(cols * rows)
	uvs.resize(cols * rows)
	indices.resize(lon_segs * lat_segs * 6)

	for j in range(rows):
		var v := float(j) / float(lat_segs)
		var lat := (0.5 - v) * PI # +PI/2 at top (v=0), -PI/2 at bottom (v=1)
		var cl := cos(lat)
		var sl := sin(lat)
		for i in range(cols):
			var u := float(i) / float(lon_segs)
			var lon := (u - 0.5) * horiz_angle # 0 at center (-Z), -angle/2 left (-X), +angle/2 right (+X)
			var idx_v := j * cols + i
			verts[idx_v] = Vector3(radius * cl * sin(lon), radius * sl, -radius * cl * cos(lon))
			uvs[idx_v] = Vector2(u, v)

	var idx := 0
	for j in range(lat_segs):
		for i in range(lon_segs):
			var tl := j * cols + i
			var tr := tl + 1
			var bl := tl + cols
			var br := bl + 1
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
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _ensure_rd_texture(w: int, h: int, need_right: bool = false) -> bool:
	if _rd == null:
		return false
	var have_left := _rd_tex_rid.is_valid() and w == _tex_w and h == _tex_h
	var have_right := (not need_right) or (_rd_tex_rid_right.is_valid() and w == _tex_w and h == _tex_h)
	if have_left and have_right:
		return true
	if not have_left:
		_free_rd_texture()
	var fmt := RDTextureFormat.new()
	fmt.width = w
	fmt.height = h
	fmt.format = RenderingDevice.DATA_FORMAT_B8G8R8A8_SRGB
	fmt.texture_type = RenderingDevice.TEXTURE_TYPE_2D
	fmt.mipmaps = 1
	fmt.array_layers = 1
	fmt.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT
	var view := RDTextureView.new()
	if not _rd_tex_rid.is_valid():
		_rd_tex_rid = _rd.texture_create(fmt, view)
		if not _rd_tex_rid.is_valid():
			return false
		if _tex_rd == null:
			_tex_rd = Texture2DRD.new()
		_tex_rd.texture_rd_rid = _rd_tex_rid
	if need_right and not _rd_tex_rid_right.is_valid():
		_rd_tex_rid_right = _rd.texture_create(fmt, view)
		if not _rd_tex_rid_right.is_valid():
			return false
		if _tex_rd_right == null:
			_tex_rd_right = Texture2DRD.new()
		_tex_rd_right.texture_rd_rid = _rd_tex_rid_right
	_tex_w = w
	_tex_h = h
	if _mat:
		_mat.set_shader_parameter("video_tex", _tex_rd)
		_mat.set_shader_parameter("video_tex_right", _tex_rd_right if (_tex_rd_right != null and _rd_tex_rid_right.is_valid()) else _tex_rd)
		_mat.set_shader_parameter("bgra_swizzle", false)
	return true

func _ensure_zc_textures(win_player: Object, w: int, h: int) -> bool:
	if _rd == null or win_player == null:
		return false
	var gen: int = int(win_player.call("get_zc_generation"))
	if gen <= 0:
		return false
	if gen == _zc_gen and _zc_rids.size() == 2 and _zc_rids[0].is_valid() and _zc_rids[1].is_valid():
		return true
	var img0: int = int(win_player.call("get_zc_vk_image", 0))
	var img1: int = int(win_player.call("get_zc_vk_image", 1))
	if img0 == 0 or img1 == 0:
		return false
	_free_zc_textures()
	_free_rd_texture()
	var usage := RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_COLOR_ATTACHMENT_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	var rid0 := _rd.texture_create_from_extension(
		RenderingDevice.TEXTURE_TYPE_2D,
		RenderingDevice.DATA_FORMAT_R8G8B8A8_SRGB,
		RenderingDevice.TEXTURE_SAMPLES_1,
		usage,
		img0, w, h, 1, 1, 1
	)
	var rid1 := _rd.texture_create_from_extension(
		RenderingDevice.TEXTURE_TYPE_2D,
		RenderingDevice.DATA_FORMAT_R8G8B8A8_SRGB,
		RenderingDevice.TEXTURE_SAMPLES_1,
		usage,
		img1, w, h, 1, 1, 1
	)
	if not rid0.is_valid() or not rid1.is_valid():
		if rid0.is_valid():
			_rd.free_rid(rid0)
		if rid1.is_valid():
			_rd.free_rid(rid1)
		return false
	_zc_rids = [rid0, rid1]
	_zc_gen = gen
	_tex_w = w
	_tex_h = h
	if _tex_rd == null:
		_tex_rd = Texture2DRD.new()
	if _tex_rd_right == null:
		_tex_rd_right = Texture2DRD.new()
	if _mat:
		_mat.set_shader_parameter("video_tex", _tex_rd)
		_mat.set_shader_parameter("video_tex_right", _tex_rd_right)
		_mat.set_shader_parameter("bgra_swizzle", false)
	win_player.call("ack_zc_generation", gen)
	return true

func update_from_player(win_player: Object, w: int, h: int, frame_seq: int = -1) -> void:
	if win_player == null or w <= 0 or h <= 0:
		return
	var is_fs := (_cur_stereo_mode == 3)
	var is_right := ((frame_seq & 1) == 1) if frame_seq >= 0 else ((_fs_toggle & 1) == 1)
	_fs_toggle += 1
	if _rd != null and bool(win_player.call("is_zero_copy_active")):
		if _ensure_zc_textures(win_player, w, h):
			var slot: int = clampi(int(win_player.call("get_zc_active_slot")), 0, 1)
			if is_fs:
				if not _fs_primed:
					_tex_rd.texture_rd_rid = _zc_rids[slot]
					_tex_rd_right.texture_rd_rid = _zc_rids[slot]
					_fs_primed = true
				elif is_right:
					_tex_rd_right.texture_rd_rid = _zc_rids[slot]
				else:
					_tex_rd.texture_rd_rid = _zc_rids[slot]
			else:
				_tex_rd.texture_rd_rid = _zc_rids[slot]
				if _tex_rd_right:
					_tex_rd_right.texture_rd_rid = _zc_rids[slot]
			return
	if _rd != null and _ensure_rd_texture(w, h, is_fs):
		if is_fs:
			if not _fs_primed:
				var ok_l := bool(win_player.call("upload_frame_to_rd", _rd, _rd_tex_rid))
				var ok_r := bool(win_player.call("upload_frame_to_rd", _rd, _rd_tex_rid_right))
				if ok_l or ok_r:
					_fs_primed = true
					return
			else:
				var target_rid := _rd_tex_rid_right if is_right else _rd_tex_rid
				if bool(win_player.call("upload_frame_to_rd", _rd, target_rid)):
					return
		else:
			if bool(win_player.call("upload_frame_to_rd", _rd, _rd_tex_rid)):
				return
	var bgra: PackedByteArray = win_player.call("get_frame_rgba")
	update_frame(w, h, bgra, frame_seq)

func update_frame(w: int, h: int, bgra_bytes: PackedByteArray, frame_seq: int = -1) -> void:
	if w <= 0 or h <= 0 or bgra_bytes.size() != w * h * 4:
		return
	var is_fs := (_cur_stereo_mode == 3)
	var is_right := ((frame_seq & 1) == 1) if frame_seq >= 0 else ((_fs_toggle & 1) == 1)
	if frame_seq < 0:
		_fs_toggle += 1
	var img := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, bgra_bytes)
	var reset_needed := (w != _tex_w or h != _tex_h or _tex == null or _rd_tex_rid.is_valid() or not _zc_rids.is_empty())
	if reset_needed:
		_free_zc_textures()
		_free_rd_texture()
		_tex_w = w
		_tex_h = h
		_tex = ImageTexture.create_from_image(img)
		_tex_right = ImageTexture.create_from_image(img)
		_fs_primed = is_fs
		if _mat:
			_mat.set_shader_parameter("video_tex", _tex)
			_mat.set_shader_parameter("video_tex_right", _tex_right)
			_mat.set_shader_parameter("bgra_swizzle", true)
	else:
		if is_fs:
			if _tex_right == null:
				_tex_right = ImageTexture.create_from_image(img)
				if _mat:
					_mat.set_shader_parameter("video_tex_right", _tex_right)
			if not _fs_primed:
				_tex.update(img)
				_tex_right.update(img)
				_fs_primed = true
			elif is_right:
				_tex_right.update(img)
			else:
				_tex.update(img)
		else:
			_tex.update(img)

func set_static_image(img: Image) -> bool:
	if img == null or img.is_empty():
		return false
	_free_zc_textures()
	_free_rd_texture()
	if not img.has_mipmaps():
		img.generate_mipmaps()
	_tex_w = img.get_width()
	_tex_h = img.get_height()
	_tex = ImageTexture.create_from_image(img)
	_tex_right = _tex
	if _mat:
		_mat.set_shader_parameter("video_tex", _tex)
		_mat.set_shader_parameter("video_tex_right", _tex_right)
		_mat.set_shader_parameter("bgra_swizzle", false)
	return true

func clear_frame() -> void:
	_free_zc_textures()
	_free_rd_texture()
	_tex_w = 0
	_tex_h = 0
	_fs_primed = false
	_fs_toggle = 0
	var blank := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	blank.fill(Color(0.0, 0.0, 0.0, 1.0))
	_tex = ImageTexture.create_from_image(blank)
	_tex_right = _tex
	if _mat:
		_mat.set_shader_parameter("video_tex", _tex)
		_mat.set_shader_parameter("video_tex_right", _tex_right)
		_mat.set_shader_parameter("bgra_swizzle", false)
	hide_all()

func hide_all() -> void:
	for n in [_quad_mesh_inst, _cyl_mesh_inst, _vr180_mesh_inst, _vr360_mesh_inst]:
		if n:
			n.visible = false

var _cur_color_profile: int = 0
var _cur_color_space: int = 0
var _cur_brightness: float = 0.0
var _cur_contrast: float = 1.0
var _cur_gamma: float = 1.0
var _cur_hue_deg: float = 0.0
var _cur_saturation: float = 1.0

func _update_color_adjust_flag() -> void:
	if _mat == null:
		return
	var needs_color := (
		_cur_color_profile != 0
		or _cur_color_space != 0
		or absf(_cur_brightness) > 0.001
		or absf(_cur_contrast - 1.0) > 0.001
		or absf(_cur_gamma - 1.0) > 0.001
		or absf(_cur_hue_deg) > 0.1
		or absf(_cur_saturation - 1.0) > 0.001
	)
	_mat.set_shader_parameter("color_adjust", needs_color)

func set_video_color_profile(profile: int, space: int) -> void:
	_cur_color_profile = clampi(profile, 0, 6)
	_cur_color_space = clampi(space, 0, 4)
	if _mat == null:
		return
	_mat.set_shader_parameter("color_profile", _cur_color_profile)
	_mat.set_shader_parameter("color_space", _cur_color_space)
	_update_color_adjust_flag()

func set_video_contrast_gamma(ct: float, gm: float) -> void:
	_cur_contrast = clampf(ct, 0.5, 2.0)
	_cur_gamma = clampf(gm, 0.5, 2.0)
	if _mat == null:
		return
	_mat.set_shader_parameter("contrast", _cur_contrast)
	_mat.set_shader_parameter("gamma_val", _cur_gamma)
	_update_color_adjust_flag()

func set_video_adjustments(br: float, hue_deg: float, sat: float, h_off: float, z: float) -> void:
	_cur_brightness = br
	_cur_hue_deg = hue_deg
	_cur_saturation = sat
	if _mat == null:
		return
	var hr := deg_to_rad(hue_deg)
	_mat.set_shader_parameter("brightness", br)
	_mat.set_shader_parameter("hue_cos_sin", Vector2(cos(hr), sin(hr)))
	_mat.set_shader_parameter("saturation", sat)
	_mat.set_shader_parameter("horiz_offset", h_off)
	_mat.set_shader_parameter("zoom", clampf(z, 0.5, 2.0))
	_update_color_adjust_flag()

func configure(
	has_video: bool,
	projection_mode: int,
	flat_sub_mode: int,
	vr180_sub_mode: int,
	stereo_mode: int,
	swap_eyes: bool,
	quad_size: Vector2,
	screen_distance: float,
	cyl_radius: float,
	cyl_angle: float,
	aspect: float,
	screen_pos_y_deg: float = 0.0
) -> void:
	var prev_stereo := _cur_stereo_mode
	_cur_stereo_mode = stereo_mode
	if stereo_mode == 3 and prev_stereo != 3:
		_fs_primed = false
	if _mat:
		_mat.set_shader_parameter("stereo_mode", stereo_mode)
		_mat.set_shader_parameter("swap_eyes", swap_eyes)
		_mat.set_shader_parameter("fisheye_mode", projection_mode == 1 and vr180_sub_mode == 1)

	if not has_video:
		hide_all()
		return

	var show_quad := (projection_mode == 0 and flat_sub_mode == 0)
	var show_cyl := (projection_mode == 0 and flat_sub_mode == 1)
	var show_180 := (projection_mode == 1)
	var show_360 := (projection_mode == 2)
	var pos_y_rad := deg_to_rad(screen_pos_y_deg)

	if _quad_mesh_inst:
		_quad_mesh.size = quad_size
		_quad_mesh_inst.position = Vector3(0.0, screen_distance * sin(pos_y_rad), -screen_distance * cos(pos_y_rad))
		_quad_mesh_inst.rotation = Vector3(pos_y_rad, 0.0, 0.0)
		_quad_mesh_inst.visible = show_quad

	if _cyl_mesh_inst:
		if absf(cyl_radius - _last_cyl_radius) > 0.002 or absf(cyl_angle - _last_cyl_angle) > 0.002 or absf(aspect - _last_cyl_aspect) > 0.002:
			_last_cyl_radius = cyl_radius
			_last_cyl_angle = cyl_angle
			_last_cyl_aspect = aspect
			_cyl_mesh_inst.mesh = _build_cylinder_mesh(cyl_radius, cyl_angle, aspect, 48)
		_cyl_mesh_inst.position = Vector3.ZERO
		_cyl_mesh_inst.rotation = Vector3(pos_y_rad, 0.0, 0.0)
		_cyl_mesh_inst.visible = show_cyl

	if _vr180_mesh_inst:
		_vr180_mesh_inst.rotation = Vector3(pos_y_rad, 0.0, 0.0)
		_vr180_mesh_inst.visible = show_180
	if _vr360_mesh_inst:
		_vr360_mesh_inst.rotation = Vector3(pos_y_rad, 0.0, 0.0)
		_vr360_mesh_inst.visible = show_360
