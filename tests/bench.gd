# SPDX-FileCopyrightText: 2026 29551noname-code
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# Mist Light for Godot | https://github.com/29551noname-code/mist-light-godot

extends SceneTree
## Fixed motion path. Timings cover frame intervals, including CPU work.
## Never include window setup, screenshots or file I/O in a timed interval.
const WARMUP := 60
const COUNT := 240

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Run this benchmark with a display and GPU")
		quit(2)
		return
	var studio = load("res://demo/studio.tscn").instantiate()
	root.add_child(studio)
	studio.set_process(false)
	studio.set_process_unhandled_key_input(false)
	var w = studio.lights
	var native := OS.get_cmdline_user_args().has("--native")
	if not native and (not w.enabled or not studio.bounce_ready):
		printerr("The benchmark requires Vulkan RT and indirect light. Use --native for a separate baseline.")
		studio.shutdown()
		quit(2)
		return
	var times := PackedFloat64Array()
	var before: Dictionary = {}
	var last := 0
	var eye: Vector3 = studio.camera.position
	for i in range(-WARMUP, COUNT):
		var t := TAU * float(i) / COUNT
		studio.form.position.x = 0.95 + 0.42 * sin(t)
		studio.lamp.position = Vector3(1.6 + 1.8 * sin(t), 2.0, 0.65 + 0.48 * sin(2.0 * t))
		studio.camera.position = eye + Vector3(0.45 * sin(t), 0.0, 0.12 * cos(t))
		studio.camera.look_at(Vector3(0.22, 0.97, 0.0))
		studio.refresh()
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if i >= 0:
			times.append((now - last) / 1000.0)
		if i == -1:
			before = w.report()
			now = Time.get_ticks_usec()
		last = now
	var after: Dictionary = w.report()
	if not native and (not w.enabled or not after.get("indirect", false) or after.room_updates <= before.room_updates):
		printerr("RT or GI failed during capture")
		studio.shutdown()
		quit(1)
		return
	var sorted := times.duplicate()
	sorted.sort()
	var duration := 0.0
	var slow := 0
	for ms in times:
		duration += ms
		if ms > 20.0:
			slow += 1
	var result := {
		"godot": Engine.get_version_info().string, "os": OS.get_name(),
		"adapter": RenderingServer.get_video_adapter_name(), "size": str(root.size),
		"cap": Engine.max_fps, "vsync": DisplayServer.window_get_vsync_mode(),
		"backend": after.backend, "indirect": after.get("indirect", false),
		"warmup": WARMUP, "frames": COUNT, "fps": COUNT * 1000.0 / duration,
		"p95_ms": sorted[ceili(COUNT * 0.95) - 1], "max_ms": sorted[-1],
		"over_20_ms": slow, "intervals_ms": Array(times)
	}
	for field in ["room_updates", "probe_rebuilds", "probe_relights", "probe_near_only"]:
		result[field] = after.get(field, 0) - before.get(field, 0)
	print("LIGHT_BENCH ", JSON.stringify(result))
	studio.shutdown()
	quit(0)
