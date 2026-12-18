# SPDX-FileCopyrightText: 2026 29551noname-code
# SPDX-License-Identifier: MIT AND PolyForm-Noncommercial-1.0.0
# Mist Light for Godot | https://github.com/29551noname-code/mist-light-godot
# Earlier Aster code: MIT. New work: PolyForm Noncommercial 1.0.0. See NOTICE.md.

extends SceneTree
## Optional flags after -- are --native and --require-rt.
var studio
var errors := PackedStringArray()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, note: String) -> void:
	if not ok:
		errors.append(note)

func frame() -> void:
	if DisplayServer.get_name()=="headless":
		await process_frame
	else:
		await RenderingServer.frame_post_draw

func settle_rt() -> void:
	for i in 100:
		await frame()
		if not studio.lights.enabled or studio.lights.settled():
			break
	var state: Dictionary = studio.lights.report()
	check(state.backend=="vulkan_rt" and state.get("passes",0)>0 and studio.lights.settled(), "RT did not converge")
	check(not studio.sun.shadow_enabled and not studio.lamp.shadow_enabled, "native lights still casting shadows")
	check(studio.form.material_override.get_shader_parameter("ml_rt")==true,"receiver has no RT input")
	print("TRACE ",state)

func snapshot(mode: String) -> void:
	var prefix := OS.get_environment("MIST_PREVIEW_DIR")
	if DisplayServer.get_name()=="headless":
		return
	var shot := root.get_texture().get_image()
	check(not shot.is_empty() and shot.get_pixel(shot.get_width() >> 1, shot.get_height() >> 1).v > 0.02, "empty frame")
	if not prefix.is_empty():
		check(shot.save_png(prefix.path_join(mode+".png"))==OK,"could not save preview")

func toggle(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	studio._unhandled_key_input(event)
	studio.refresh()

func check_transport() -> void:
	var w = studio.lights
	check(studio.bounce_ready and w.report().get("indirect", false), "GI missing")
	check(w.report().get("room_updates", 0) > 0, "empty probe history")
	var builds: int = w.report().get("probe_rebuilds", 0)
	var updates: int = w.report().get("room_updates", 0)
	check(builds > 0, "no initial geometry pass")
	for i in 4:
		await frame()
	check(w.report().room_updates == updates, "stationary volume keeps updating")

	toggle(KEY_B)
	await settle_rt()
	check(w.feedback == 0.0 and w.report().room_updates > updates, "bounce toggle ignored")
	check(w.report().probe_rebuilds == builds, "second bounce retraced geometry")
	snapshot("single")
	toggle(KEY_B)
	await settle_rt()
	check(w.feedback > 0.0, "second bounce not restored")
	toggle(KEY_E)
	await settle_rt()
	check(w.extra_limit == 0 and studio.fill.visible, "fill switch affected direct light")
	toggle(KEY_E)
	await settle_rt()
	check(w.extra_limit > 0, "fill bounce not restored")
	updates = w.report().room_updates
	studio.lamp.position.x += 0.35
	studio.refresh()
	await settle_rt()
	check(w.report().room_updates > updates and w.report().probe_rebuilds == builds, "moving emitter could not reuse hit data")
	studio.lamp.position.x -= 0.35
	studio.refresh()
	await settle_rt()
	toggle(KEY_G)
	await settle_rt()
	check(not w.report().indirect, "GI stayed on")
	check(studio.form.material_override.get_shader_parameter("ml_indirect") == 0.0, "stale GI receiver")
	snapshot("direct")
	toggle(KEY_G)
	await settle_rt()
	check(w.report().indirect, "GI not restored")

func run() -> void:
	studio = load("res://demo/studio.tscn").instantiate()
	root.add_child(studio)
	var lights = studio.lights
	var args := OS.get_cmdline_user_args()
	var forced := args.has("--native")
	check(not lights.set_bounce_volume(Vector3.ONE, Vector3.ZERO, 2), "invalid volume accepted")
	check(not lights.set_bounce_volume(Vector3.ZERO, Vector3.ONE, 0), "empty mask accepted")
	check(lights.local_slot(studio.lamp) == 0, "primary lamp slot missing")
	check(not forced or not lights.available,"native override ignored")
	check(not args.has("--require-rt") or lights.available, "RT explicitly requested but unavailable")
	if lights.available:
		await settle_rt()
		await frame()
		snapshot("ray")
		await check_transport()
		var revision: int = lights.revision
		studio.form.position.x += 0.35
		studio.refresh()
		await settle_rt()
		check(lights.revision>revision,"moving geometry did not invalidate the shadow")
		studio.form.position.x -= 0.35
	else:
		check(forced or lights.reason=="Vulkan RT unavailable", "unexpected fallback: "+lights.reason)
	lights.set_enabled(false)
	studio.refresh()
	for i in 4:
		await frame()
	check(lights.report().backend=="shadow map", "native fallback missing")
	check(studio.sun.shadow_enabled and studio.lamp.shadow_enabled, "native shadows not restored")
	check(studio.form.material_override.get_shader_parameter("ml_rt")!=true,"receiver still uses RT")
	snapshot("native")
	if lights.available:
		lights.set_enabled(true)
		studio.refresh()
		await settle_rt()
	studio.shutdown()
	check(studio.camera.compositor==null and studio.sun.shadow_enabled and studio.lamp.shadow_enabled, "camera or light state leaked")
	print("LIGHT_TEST ", errors.is_empty(), " ", errors)
	quit(0 if errors.is_empty() else 1)
