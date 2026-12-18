# SPDX-FileCopyrightText: 2026 29551noname-code
# SPDX-License-Identifier: MIT AND PolyForm-Noncommercial-1.0.0
# Mist Light for Godot | https://github.com/29551noname-code/mist-light-godot
# Earlier Aster code: MIT. New work: PolyForm Noncommercial 1.0.0. See NOTICE.md.

extends Node3D
## Light transport study. All surfaces and geometry are procedural.
const LightWorld = preload("res://addons/mist_light/light_world.gd")
const Surface = preload("res://addons/mist_light/surface.gdshader")
var lights = LightWorld.new()
var camera := Camera3D.new()
var sun := DirectionalLight3D.new()
var lamp := OmniLight3D.new()
var fill := OmniLight3D.new()
var form: MeshInstance3D
var bounce_ready := false
const SOLID := 2
const DYNAMIC := 1
var status := Label.new()
var playing := false
var phase := 0.0
var released := false

func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("12222d")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("aecbd9")
	env.ambient_light_energy = 0.40
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	camera.environment = env
	add_child(camera)
	camera.position = Vector3(3.65, 2.92, 6.42)
	camera.look_at(Vector3(0.22, 0.97, 0))
	camera.fov = 35.0
	camera.current = true
	add_child(sun)
	sun.position = Vector3(-4.7, 5.2, 2.2)
	sun.look_at(Vector3.ZERO)
	sun.light_color = Color("fff0d7")
	sun.light_energy = 1.08
	sun.light_angular_distance = 6.5
	sun.shadow_enabled = true
	add_child(lamp)
	lamp.position = Vector3(1.6, 2.0, 0.65)
	lamp.light_energy = 3.15
	lamp.light_color = Color("ffd3a3")
	lamp.omni_range = 6.8
	lamp.light_size = 0.24
	lamp.shadow_enabled = true

	# The blue practical contributes light to the set but does not use
	# a direct ray-shadow slot. The E key isolates its bounce contribution.
	add_child(fill)
	fill.position = Vector3(-1.9, 1.15, -0.38)
	fill.omni_range = 4.7
	fill.light_energy = 2.2
	fill.light_color = Color("78b8ff")
	var use_rt := not OS.get_cmdline_user_args().has("--native")
	lights.setup(camera, sun, lamp, use_rt)
	lights.samples_per_pass = 2
	lights.max_passes = 12
	lights.probe_rays = 64
	lights.secondary_lamps = [fill]
	bounce_ready = lights.set_bounce_volume(Vector3(-6, 0.10, -1.71), Vector3(6, 4.5, 4.1), SOLID)
	if use_rt and not lights.available:
		print("Mist Light fallback: ", lights.reason)
	_build()
	_hud()
	refresh()

func _add(mesh: Mesh, pos: Vector3, tone: String, gloss := 0.09, mask := SOLID) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.mesh = mesh
	obj.position = pos
	var mat := ShaderMaterial.new()
	mat.shader = Surface
	mat.set_shader_parameter("base_color", Color(tone))
	mat.set_shader_parameter("gloss", gloss)
	obj.material_override = mat
	add_child(obj)
	if not lights.track(obj, mask):
		push_error("Shadow geometry rejected: " + lights.reason)
	lights.add_receiver(mat)
	return obj

func _box(size: Vector3, pos: Vector3, tone: String) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _add(mesh, pos, tone)

func _plinth(x: float, z: float, radius: float, h: float, tone: String) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = h
	_add(mesh, Vector3(x, h * 0.5, z), tone)

func _build() -> void:
	var floor_plane := _box(Vector3(36,0.1,14), Vector3(0,-0.05,0), "b7b4a4")
	var back := _box(Vector3(36,7,0.12), Vector3(0,3.5,-2.1), "497073")
	if bounce_ready:
		var floor_ok: bool = lights.set_reflector(floor_plane, Vector3.UP, Vector3(0.48, 0.46, 0.38))
		var wall_ok: bool = lights.set_reflector(back, Vector3.BACK, Vector3(0.10, 0.18, 0.18))
		bounce_ready = floor_ok and wall_ok
		if not bounce_ready:
			lights.indirect = false
			push_error("Could not register diffuse receivers")
	_box(Vector3(2.9,7,0.11), Vector3(-1.65,3.5,-1.86), "9b6046")
	for i in 9:
		_box(Vector3(0.115,5.0,0.32), Vector3(-4.52 + 0.25*i,2.5,-1.58), "d2a978")
	_plinth(-1.06,-0.07,0.68,0.72,"295058")
	_plinth(0.95,0.1,0.77,0.28,"e0c698")
	var ring := TorusMesh.new()
	ring.inner_radius = 0.46
	ring.outer_radius = 0.82
	var wheel := _add(ring,Vector3(-1.06,1.54,-0.07),"f8e8cb",0.28)
	wheel.rotation_degrees = Vector3(90,21,0)
	var sphere := SphereMesh.new()
	sphere.radius = 0.55
	sphere.height = 1.10
	form = _add(sphere,Vector3(0.95,0.83,0.1),"c25736",0.35,DYNAMIC)
	_box(Vector3(0.55,1.65,0.55),Vector3(2.23,0.825,-1.07),"16535b")
	_box(Vector3(0.47,1.18,0.47),Vector3(2.87,0.59,-1.02),"e1b477")

func _hud() -> void:
	var hud := CanvasLayer.new()
	add_child(hud)
	for top in [true,false]:
		var bar := ColorRect.new()
		bar.color = Color("091b22ed")
		bar.position.y = 0.0 if top else 594.0
		bar.size = Vector2(1152,54)
		hud.add_child(bar)
		var line := Label.new()
		line.position = Vector2(26,11 if top else 608)
		line.text = "MIST LIGHT    /    Studio" if top else "R   Shadows       G   Bounce       B   Second bounce       E   Fill GI       Space   Move light       A / D   Sphere       Esc   Quit"
		line.add_theme_font_size_override("font_size",22 if top else 17)
		hud.add_child(line)
	status.position = Vector2(365,14)
	status.size.x = 760
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status.add_theme_color_override("font_color",Color("7fe4d0"))
	status.add_theme_font_size_override("font_size",18)
	hud.add_child(status)

func refresh() -> void:
	lights.centre_probes(form.position)
	lights.sync()
	if not lights.enabled:
		status.text = "Native shadows   /   R to compare" if lights.available else "Native shadows"
	elif not bounce_ready or not lights.indirect:
		status.text = "Vulkan RT   /   Direct only"
	else:
		var passes := "Two bounces" if lights.feedback > 0.0 else "One bounce"
		var extra := "Fill GI on" if lights.extra_limit > 0 else "Fill GI off"
		status.text = "Vulkan RT   /   " + passes + "   /   " + extra

func _process(delta: float) -> void:
	if released:
		return
	if playing:
		phase += delta * 0.88
		lamp.position = Vector3(1.6 + 1.8 * sin(phase),2.0,0.65 + 0.48 * sin(phase*2))
	var direction := float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A))
	form.position.x = clampf(form.position.x + direction*delta,0.47,1.43)
	refresh()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_R:
				lights.set_enabled(not lights.enabled)
				refresh()
			KEY_G:
				if lights.enabled and bounce_ready:
					lights.indirect = not lights.indirect
			KEY_B:
				if lights.enabled and bounce_ready and lights.indirect:
					lights.feedback = 0.0 if lights.feedback > 0.0 else 0.9
			KEY_E:
				if lights.enabled and bounce_ready and lights.indirect:
					lights.extra_limit = 0 if lights.extra_limit > 0 else 12
			KEY_SPACE: playing = not playing
			KEY_ESCAPE: get_tree().quit()

func shutdown() -> void:
	if not released:
		released = true
		lights.release()

func _exit_tree() -> void:
	shutdown()
