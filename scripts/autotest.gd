extends Node
## Automated play-through:  godot --fixed-fps 60 -- --autotest --mission=1 [--shots=DIR]

var main
var shots_dir := ""
var fails := 0
var mid := 1


func _log(msg: String) -> void:
	print("AUTOTEST: ", msg)


func _check(cond: bool, msg: String) -> void:
	if cond:
		_log("PASS  " + msg)
	else:
		fails += 1
		_log("FAIL  " + msg)


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, false).timeout


func _shot(name: String) -> void:
	if shots_dir == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shots_dir.path_join("m%d_%s.png" % [mid, name]))
	_log("screenshot " + name)


## A single key tap delivered as an input event (so "just pressed" fires on the next frame).
func _tap(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await _wait(0.15)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)
	await _wait(0.1)


func _hold(action: String, secs: float) -> void:
	var tt := 0.0
	while tt < secs:
		Input.action_press(action)
		await _wait(0.1)
		tt += 0.1
	Input.action_release(action)


func _wait_until(cond: Callable, timeout: float) -> bool:
	var tt := 0.0
	while not cond.call() and tt < timeout:
		await _wait(0.25)
		tt += 0.25
	return cond.call()


func _stand(p, pos: Vector3, look: Vector3) -> void:
	p.global_position = pos + Vector3.UP * 0.3
	p.velocity = Vector3.ZERO
	await _wait(0.2)
	p.look_at_point(look)


func run(m) -> void:
	main = m
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots_dir = a.substr(8)
		if a.begins_with("--mission="):
			mid = int(a.substr(10))
	await _wait(0.2)
	if mid == 0:
		main.show_menu()
		await _wait(2.0)
		await _shot("menu")
		main._show_missions()
		await _wait(0.5)
		await _shot("missions")
		main._show_settings()
		await _wait(0.5)
		await _shot("settings")
		main._briefing(1)
		await _wait(4.5)
		await _shot("briefing")
		_finish()
		return
	await main.load_mission(mid)
	var p = main.player
	var ms = main.mission
	p.god = true
	_check(main.get_tree().get_nodes_in_group("enemy").size() >= 12, "enemies spawned (%d)" % main.get_tree().get_nodes_in_group("enemy").size())
	var nm: NavigationMesh = ms.nav.navigation_mesh
	_check(nm != null and nm.get_polygon_count() > 50, "navmesh baked (%d polygons)" % (nm.get_polygon_count() if nm != null else 0))
	if "--probe" in OS.get_cmdline_user_args():
		await _probe(p, ms)
		_finish()
		return
	match mid:
		1:
			await _m1(p, ms)
		2:
			await _m2(p, ms)
		3:
			await _m3(p, ms)
		4:
			await _m4(p, ms)
		5:
			await _m5(p, ms)
		6:
			await _m6(p, ms)
		7:
			await _m7(p, ms)
		8:
			await _m8(p, ms)
		9:
			await _m9(p, ms)
		10:
			await _m10(p, ms)
		11:
			await _m11(p, ms)
		12:
			await _m12(p, ms)
		13:
			await _m13(p, ms)
		14:
			await _m14(p, ms)
		15:
			await _m15(p, ms)
	_finish()


func _finish() -> void:
	_log("RESULT: %s (%d failures)" % ["PASS" if fails == 0 else "FAIL", fails])
	get_tree().quit(0 if fails == 0 else 1)


func _combat_checks(p, ms, look_from: Vector3) -> void:
	# shooting
	var enemies = main.get_tree().get_nodes_in_group("enemy")
	var target = null
	var best := INF
	for e in enemies:
		var d: float = e.global_position.distance_to(look_from)
		if d < best and not e.stationary:
			best = d
			target = e
	if target == null:
		_check(false, "no enemy to test shooting")
		return
	# stand where there is a clear line of fire
	var spot: Vector3 = target.global_position + Vector3(0, 0, 9)
	var space = p.get_world_3d().direct_space_state
	for off in [Vector3(0, 0, 9), Vector3(9, 0, 0), Vector3(-9, 0, 0), Vector3(0, 0, -9), Vector3(6, 0, 6), Vector3(-6, 0, -6)]:
		var c: Vector3 = ms.ground(target.global_position + off)
		var q := PhysicsRayQueryParameters3D.create(c + Vector3.UP * 1.6, target.global_position + Vector3.UP * 1.2, 1)
		if space.intersect_ray(q).is_empty():
			spot = c
			break
	await _stand(p, spot, target.global_position)
	var hp0: float = target.hp
	p.equip("m4", true)
	for i in 8:
		if not target.is_in_group("enemy"):
			break
		p.look_at_point(target.global_position + Vector3.UP * 1.2)
		p.ads = 1.0
		p.fire_cd = 0.0
		p._fire()
		await _wait(0.15)
	_check(target.hp < hp0, "rifle damages an enemy (hp %.0f -> %.0f)" % [hp0, target.hp])
	await _wait(2.5)
	var moving := 0
	for e in main.get_tree().get_nodes_in_group("enemy"):
		if Vector2(e.velocity.x, e.velocity.z).length() > 0.5:
			moving += 1
	_check(moving >= 2, "alerted enemies are moving (%d)" % moving)
	await _shot("combat")
	# binoculars + map
	p.binocs = true
	await _wait(0.6)
	await _shot("binoculars")
	p.binocs = false
	Input.action_press("map")
	await _wait(0.8)
	await _shot("map")
	Input.action_release("map")
	# grenade + medkit
	p.throw_grenade()
	await _wait(3.0)
	p.god = false
	p.hp = 40.0
	p.use_medkit()
	_check(p.hp > 90.0, "medkit heals (hp %.0f)" % p.hp)
	# death + checkpoint
	p.take_damage(1000.0, Vector3.ZERO, false, "explosion")
	_check(p.dead, "player can die")
	await _wait(3.0)
	_check(main.hud.panel_root != null, "mission failed screen shown")
	await _shot("failed")
	main._retry()
	await _wait(0.5)
	_check(not p.dead, "retry from checkpoint works")
	p.god = true
	for e in main.get_tree().get_nodes_in_group("enemy"):
		e.forget()


func _m1(p, ms) -> void:
	await _wait(3.0)
	await _shot("plane_bay")
	_check(ms.kade_npc.visible and ms.bay.visible, "Kade visible in the cargo bay")
	await _wait(4.0)
	await _shot("plane_outside")
	var pa: Vector3 = ms.plane.global_position
	_check(absf(pa.x - ms.DZ.x) < 260.0 and absf(pa.z - ms.DZ.z) < 260.0, "plane circles over the map")
	ms._jump()
	await _wait(1.2)
	await _shot("kade_runs")
	await _wait(1.8)
	_check(p.mode == 1, "freefall after jump")
	await _wait(1.0)
	await _shot("freefall")
	var fp: Vector3 = p.global_position
	_check(absf(fp.x) < 440.0 and absf(fp.z) < 440.0, "jump point is inside the map")
	p.global_position = ms.ground(ms.DZ) + Vector3(0, 120, 30)
	p.velocity = Vector3(0, -40, 0)
	await _wait(0.5)
	p.open_chute()
	await _wait(1.5)
	p.pitch = 0.6
	await _wait(0.4)
	await _shot("canopy")
	_check(await _wait_until(func(): return p.mode == 0, 40.0), "landed with parachute")
	await _wait(1.0)
	_check(ms.step == 2, "step 2 after landing")
	await _wait(2.0)
	_check(p.global_position.y > ms.h(p.global_position.x, p.global_position.z) - 0.5, "stays on the ground after landing")
	# a long fall anywhere on the map must stop on the terrain
	p.global_position = ms.ground(Vector3(150, 0, -200)) + Vector3(0, 40, 0)
	p.velocity = Vector3.ZERO
	await _wait(4.0)
	_check(absf(p.global_position.y - ms.h(p.global_position.x, p.global_position.z)) < 2.5, "terrain collision catches a fall far from base")
	await _stand(p, ms.ground(Vector3(-60, 0, 50)), ms.ground(Vector3(-10, 0, 10)) + Vector3.UP * 3.0)
	await _wait(1.0)
	await _shot("outpost")
	await _combat_checks(p, ms, Vector3(0, 0, 30))
	await _stand(p, ms.ground(ms.MAST) + Vector3(7.6, 0, 0.0), ms.ground(ms.MAST) + Vector3.UP * 2.0)
	await _hold("interact", 3.6)
	_check(ms.mast_planted, "C4 planted on mast")
	await _stand(p, ms.ground(Vector3(-50, 0, 30)), ms.ground(ms.MAST) + Vector3.UP * 8.0)
	_check(await _wait_until(func(): return ms.mast_done, 12.0), "radio mast destroyed")
	await _wait(1.0)
	await _shot("mast_down")
	_check(not ms.alarm.radio_up, "reinforcements cut off")
	var lap: Vector3 = ms.ground(Vector3(ms.OFFICE.x + 2.5, 0, ms.OFFICE.z - 1.0))
	await _stand(p, lap, lap + Vector3(0, 0.9, -1.4))
	await _shot("office")
	await _hold("interact", 4.6)
	_check(ms.laptop_done, "laptop downloaded")
	await _wait(1.0)
	_check(ms.extraction_called, "extraction called")
	_check(await _wait_until(func(): return ms.heli_ready, 30.0), "helicopter landed")
	await _stand(p, ms.ground(ms.LZ) + Vector3(-14, 0, 12), ms.heli.global_position + Vector3.UP * 2.0)
	await _shot("helicopter")
	await _stand(p, ms.heli.global_position + ms.heli.global_transform.basis.x * 2.6, ms.heli.global_position)
	await _hold("interact", 1.4)
	_check(await _wait_until(func(): return ms.done, 10.0), "mission 1 complete")
	await _wait(2.5)
	await _shot("complete")


func _m2(p, ms) -> void:
	await _wait(6.0)
	await _shot("insertion")
	_check(await _wait_until(func(): return ms.step == 1, 30.0), "inserted by helicopter")
	var ap: Vector3 = ms.antenna_node.global_position
	# the model's concrete pad is 1.72 m above its origin: origin sunk 1.72 m puts the pad on the ground
	_check(absf(ap.y + 1.72 - ms.h(ap.x, ap.z)) < 0.5, "antenna pad sits on the ground (dy %.2f)" % (ap.y + 1.72 - ms.h(ap.x, ap.z)))
	await _wait(1.0)
	await _stand(p, ms.ground(Vector3(0, 0, 96)), ms.ground(Vector3(0, 0, 40)) + Vector3.UP * 3.0)
	await _shot("village")
	await _combat_checks(p, ms, Vector3(0, 0, 50))
	await _stand(p, ms.ground(ms.ANTENNA) + Vector3(7.6, 0, 0.0), ms.ground(ms.ANTENNA) + Vector3.UP * 2.0)
	await _hold("interact", 3.6)
	await _stand(p, ms.ground(Vector3(0, 0, 50)), ms.ground(ms.ANTENNA) + Vector3.UP * 8.0)
	_check(await _wait_until(func(): return ms.antenna_done, 12.0), "antenna destroyed")
	var kp: Vector3 = ms.ground(Vector3(ms.CMD_HOUSE.x - 3.0, 0, ms.CMD_HOUSE.z + 3.2))
	await _stand(p, kp, kp + Vector3(0, 0.8, -1.2))
	await _shot("commander_house")
	await _hold("interact", 1.6)
	_check(ms.has_key, "keycard taken")
	await _stand(p, ms.ground(ms.BOOTH) + Vector3(-1.0, 0, 0.5), ms.ground(ms.GATE))
	await _hold("interact", 2.6)
	_check(ms.gate_open, "gate opened")
	await _wait(4.5)
	await _stand(p, ms.ground(Vector3(0, 0, 10)), ms.ground(Vector3(0, 0, -30)) + Vector3.UP * 1.5)
	await _shot("gate_open")
	await _stand(p, ms.ground(ms.RAUF) + Vector3(0, 0, 4.0), ms.ground(ms.RAUF) + Vector3.UP * 1.6)
	_check(await _wait_until(func(): return ms.met, 5.0), "met Rauf")
	await _wait(1.5)
	await _shot("rauf")
	_check(await _wait_until(func(): return ms.done, 40.0), "mission 2 complete")


func _max_slope(ms, a: Vector3, b: Vector3) -> float:
	var worst := 0.0
	var n := int(a.distance_to(b) / 2.0)
	for i in n:
		var p0 := a.lerp(b, float(i) / n)
		var p1 := a.lerp(b, float(i + 1) / n)
		var dh := absf(ms.h(p1.x, p1.z) - ms.h(p0.x, p0.z))
		worst = maxf(worst, rad_to_deg(atan2(dh, Vector2(p1.x - p0.x, p1.z - p0.z).length())))
	return worst


func _m3(p, ms) -> void:
	for d in [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(0.7, 0, 0.7)]:
		var sl := _max_slope(ms, d * 200.0, Vector3.ZERO)
		_check(sl < 30.0, "hill climbable from %s (max slope %.0f deg)" % [d, sl])
	await _wait(2.0)
	await _shot("start")
	await _stand(p, ms.ground(Vector3(20, 0, 70)), ms.ground(Vector3(0, 0, 0)) + Vector3.UP * 6.0)
	await _wait(0.5)
	await _shot("hill")
	await _combat_checks(p, ms, Vector3(0, 0, 30))
	var con: Vector3 = ms.ground(Vector3(ms.CONTROL.x - 1.8, 0, ms.CONTROL.z - 1.4))
	await _stand(p, con, con + Vector3(0, 1.2, -2.0))
	await _shot("control_room")
	await _hold("interact", 3.6)
	_check(ms.cams_done, "cameras shut down")
	await _stand(p, ms.ground(ms.RADAR) + Vector3(-3.0, 0, 3.0), ms.ground(ms.RADAR) + Vector3.UP * 4.0)
	await _hold("interact", 3.6)
	_check(ms.radar_planted, "C4 planted on radar")
	await _stand(p, ms.ground(Vector3(-20, 0, 25)), ms.ground(ms.RADAR) + Vector3.UP * 6.0)
	_check(await _wait_until(func(): return ms.radar_done, 14.0), "radar destroyed")
	await _wait(1.2)
	await _shot("radar_down")
	_check(await _wait_until(func(): return ms.heli_ready, 30.0), "helicopter landed on the pad")
	await _stand(p, ms.heli.global_position + ms.heli.global_transform.basis.x * 2.6, ms.heli.global_position)
	await _shot("pad")
	await _hold("interact", 1.4)
	_check(await _wait_until(func(): return ms.done, 10.0), "mission 3 complete")
	await _wait(2.5)
	await _shot("complete")


func _use(p, it_pos: Vector3, from: Vector3, secs: float) -> void:
	await _stand(p, from, it_pos)
	await _wait(0.25)
	await _hold("interact", secs)
	await _wait(0.4)


func _interactables(prefix: String) -> Array:
	var out := []
	for it in main.get_tree().get_nodes_in_group("interactable"):
		if it.prompt.begins_with(prefix):
			out.append(it)
	return out


func _alarm_behaviour(p, ms) -> void:
	# player hidden far away; the alarm goes off: guards patrol, they must not converge on him
	await _stand(p, ms.ground(ms.START), ms.ground(Vector3.ZERO))
	var en: Array = main.get_tree().get_nodes_in_group("enemy")
	var d0 := 0.0
	for e in en:
		d0 += e.global_position.distance_to(p.global_position)
	d0 /= en.size()
	ms.alarm.raise(Vector3.ZERO)
	await _wait(14.0)
	var en2: Array = main.get_tree().get_nodes_in_group("enemy")
	var d1 := 0.0
	var alerted := 0
	for e in en:
		d1 += e.global_position.distance_to(p.global_position)
	for e in en2:
		if e.alerted:
			alerted += 1
	d1 /= en.size()   # the original guards only (reinforcements arrive from the roads)
	_check(alerted >= en.size() - 2, "alarm puts every guard on alert patrol (%d/%d)" % [alerted, en2.size()])
	_check(d1 > d0 - 15.0, "guards don't converge on the hidden player (mean dist %.0f -> %.0f m)" % [d0, d1])
	_check(ms.alarm.spawned <= 4, "reinforcements are limited (%d)" % ms.alarm.spawned)
	ms.alarm.stop()


func _m4(p, ms) -> void:
	await _wait(3.0)
	await _shot("start")
	await _alarm_behaviour(p, ms)
	await _stand(p, ms.ground(Vector3(0, 0, 80)), ms.ground(Vector3(0, 0, 0)) + Vector3.UP * 3.0)
	await _wait(0.8)
	await _shot("depot")
	await _combat_checks(p, ms, Vector3(0, 0, 40))
	var door_pos: Vector3 = ms.ground(ms.RECORDS) + Vector3(0.6, 1.1, 5.4)
	await _use(p, door_pos, ms.ground(ms.RECORDS) + Vector3(0.6, 0, 6.6), 2.0)
	_check(not ms.door_open, "records office stays locked without the keycard")
	var kp: Vector3 = ms.ground(Vector3(ms.QM.x, 0, ms.QM.z - 1.2)) + Vector3(0, 0.9, 0)
	await _use(p, kp, ms.ground(Vector3(ms.QM.x, 0, ms.QM.z + 0.2)), 1.5)
	_check(ms.has_key, "quartermaster keycard taken")
	await _wait(0.8)
	await _use(p, door_pos, ms.ground(ms.RECORDS) + Vector3(0.6, 0, 6.6), 2.0)
	_check(ms.door_open, "records office unlocked")
	await _wait(1.6)
	await _stand(p, ms.ground(ms.RECORDS) + Vector3(0, 0, 3.0), ms.ground(ms.RECORDS) + Vector3(0, 1.4, -4.0))
	await _wait(0.5)
	await _shot("records_office")
	var its := _interactables("Hold [E] to photograph")
	_check(its.size() == 3, "three manifests to photograph (%d)" % its.size())
	var c: Vector3 = ms.ground(ms.RECORDS)
	for it in its:
		var ip: Vector3 = it.global_position
		var dir := Vector3(c.x - ip.x, 0, c.z - ip.z).normalized()
		await _use(p, ip, Vector3(ip.x, c.y, ip.z) + dir * 1.0, 2.0)
	_check(ms.photos == 3 and ms.photos_done, "all manifests photographed (%d)" % ms.photos)
	await _wait(1.0)
	_check(ms.extraction_called, "extraction called")
	_check(await _wait_until(func(): return ms.heli_ready, 40.0), "helicopter landed")
	await _stand(p, ms.ground(ms.LZ) + Vector3(-14, 0, 12), ms.heli.global_position + Vector3.UP * 2.0)
	await _shot("helicopter")
	await _stand(p, ms.heli.global_position + ms.heli.global_transform.basis.x * 2.6, ms.heli.global_position)
	await _hold("interact", 1.0)
	_check(await _wait_until(func(): return ms.done, 10.0), "mission 4 complete")


func _m5(p, ms) -> void:
	await _wait(3.0)
	await _shot("start")
	await _stand(p, ms.ground(Vector3(-40, 0, 60)), ms.ground(Vector3(0, 0, 0)) + Vector3.UP * 3.0)
	await _wait(0.8)
	await _shot("yard")
	_check(ms.wagons.size() == 6 and ms.target_wagon != null, "train with 6 wagons built")
	await _combat_checks(p, ms, Vector3(-20, 0, 40))
	var w0: Node3D = ms.wagons[0]
	await _stand(p, w0.global_position + Vector3(0, 0, 4.0), w0.global_position + Vector3.UP * 2.0)
	await _wait(0.6)
	_check(w0.has_meta("checked"), "wrong wagon recognised")
	await _shot("wagon_plate")
	var tp: Vector3 = ms.tracker_it.global_position
	await _use(p, tp, Vector3(tp.x, ms.h(tp.x, tp.z), tp.z + 1.2), 3.0)
	_check(ms.planted, "tracker planted on " + ms.TARGET)
	_check(ms.found, "target wagon recognised")
	await _wait(1.0)
	_check(main.hud.timer_lbl.visible, "lockdown timer shown")
	await _shot("tracker")
	# lockdown failure + retry
	ms.lockdown = 1.0
	await _wait(3.5)
	_check(p.dead, "lockdown fails the mission")
	_check(main.hud.panel_root != null, "failed screen after lockdown")
	await _shot("lockdown_failed")
	main._retry()
	await _wait(0.6)
	_check(not p.dead and ms.lockdown > 90.0, "retry restarts the escape (%.0f s)" % ms.lockdown)
	p.god = true
	for e in main.get_tree().get_nodes_in_group("enemy"):
		e.forget()
	_check(await _wait_until(func(): return ms.train_moving, 25.0), "train departs")
	await _wait(4.0)
	await _stand(p, ms.ground(Vector3(60, 0, 30)), ms.train.global_position + Vector3(60, 2, 0))
	await _shot("train_leaving")
	_check(ms.train.position.x > 5.0, "train is moving (x %.0f)" % ms.train.position.x)
	await _stand(p, ms.ground(ms.EXIT) + Vector3(-6, 0, 0), ms.ground(ms.EXIT) + Vector3(4, 1, 0))
	Input.action_press("move_forward")
	await _wait(1.5)
	Input.action_release("move_forward")
	_check(await _wait_until(func(): return ms.escaped, 6.0), "escaped through the culvert")
	_check(await _wait_until(func(): return ms.done, 30.0), "mission 5 complete")


## Visual probe: every weapon in first person, an enemy up close, the M2 antenna.
func _probe(p, ms) -> void:
	# --view=x,y,z,lx,ly,lz[;...]: screenshots from given spots (y is above the ground)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--view="):
			var n := 0
			for v in a.substr(7).split(";"):
				var f := v.split_floats(",")
				await _stand(p, ms.ground(Vector3(f[0], 0, f[2])) + Vector3(0, f[1], 0), Vector3(f[3], f[4], f[5]))
				await _wait(1.5)
				await _shot("view_%d" % n)
				n += 1
			return
	if mid == 2 and not "--quick" in OS.get_cmdline_user_args():
		for i in 6:
			await _wait(2.6)
			await _shot("ride_%d" % i)
	if mid == 2:
		await _wait_until(func(): return ms.step == 1, 30.0)
		await _wait(1.0)
		await _shot("landed")
		if "--rideonly" in OS.get_cmdline_user_args():
			return
	if mid == 1:
		for i in 4:
			await _wait(2.5)
			await _shot("plane_%d" % i)
		return
	await _wait(2.0)
	p.give_loadout(["knife", "m9", "m4", "ak", "svd"], "m4")
	p.controls_enabled = true
	await _stand(p, ms.ground(Vector3(0, 0, 120)), ms.ground(Vector3(0, 0, 60)) + Vector3.UP * 1.6)
	for id in ["knife", "m9", "m4", "ak", "svd"]:
		p.equip(id, true)
		await _wait(1.2)
		var hm = p.gun_models[id]
		var aabb_info := ""
		for mi in hm.find_children("*", "MeshInstance3D", true, false):
			if mi.is_visible_in_tree():
				aabb_info += " %s@%s" % [mi.name, p.cam.global_transform.affine_inverse() * mi.global_position]
				break
		_log("VM %s hip=%s ads=%s first_mesh=%s" % [id, p.fp_hip.get(id), p.fp_ads.get(id), aabb_info])
		if p.fp_muzzle.has(id):
			_log("VM %s muzzle(cam space)=%s" % [id, p.cam.global_transform.affine_inverse() * p.fp_muzzle[id].global_position])
		await _shot("vm_" + id)
	p.equip("m9", true)
	Input.action_press("aim")
	await _wait(0.8)
	await _shot("vm_m9_ads")
	Input.action_release("aim")
	p.equip("ak", true)
	Input.action_press("aim")
	await _wait(0.8)
	await _shot("vm_ak_ads")
	Input.action_release("aim")
	var e = main.get_tree().get_nodes_in_group("enemy")[0]
	for en in main.get_tree().get_nodes_in_group("enemy"):
		en.process_mode = Node.PROCESS_MODE_DISABLED
	var ep: Vector3 = e.global_position
	var side: Vector3 = e.global_transform.basis.x
	await _stand(p, ep + side * 2.5, ep + Vector3.UP * 1.2)
	await _wait(0.3)
	await _shot("enemy_side")
	await _stand(p, ep - e.global_transform.basis.z * 3.0, ep + Vector3.UP * 1.2)
	await _wait(0.3)
	await _shot("enemy_front")
	if mid == 2:
		var a: Vector3 = ms.ground(ms.ANTENNA)
		await _stand(p, a + Vector3(-18, 0, 6), a + Vector3.UP * 8.0)
		await _wait(0.5)
		await _shot("antenna")
		await _stand(p, a + Vector3(-9, 0, 1), a + Vector3.UP * 1.0)
		await _wait(0.5)
		await _shot("antenna_base")



func _board_heli(p, ms, label: String) -> void:
	_check(await _wait_until(func(): return ms.heli_ready, 45.0), "helicopter landed")
	await _stand(p, ms.heli.global_position + ms.heli.global_transform.basis.x * 2.6, ms.heli.global_position)
	await _hold("interact", 1.0)
	_check(await _wait_until(func(): return ms.done, 14.0), label + " complete")


func _bring_ally(p, ms, ally, to: Vector3) -> void:
	# walk the ally there in hops (as a player leading them would); the route has been cleared
	for e in main.get_tree().get_nodes_in_group("enemy"):
		e.process_mode = Node.PROCESS_MODE_DISABLED
	var from: Vector3 = ally.global_position
	var hops := int(from.distance_to(to) / 25.0) + 1
	for i in hops:
		var pt: Vector3 = ms.ground(from.lerp(to, float(i + 1) / hops))
		p.global_position = pt + Vector3.UP * 0.3
		await _wait_until(func(): return ally.global_position.distance_to(pt) < 6.0, 12.0)
		if ally.global_position.distance_to(pt) >= 6.0:
			ally.global_position = pt + Vector3(1.5, 0.3, 1.5)    # path blocked by a test shortcut


func _m6(p, ms) -> void:
	await _wait(3.0)
	await _shot("start")
	p.god = true
	_check(ms.nadia != null and not ms.nadia.following, "Nadia waits in her cell")
	var cell_it := _interactables("Hold [E] to unlock the cell")
	_check(cell_it.size() == 1, "cell door can be unlocked")
	var cp: Vector3 = cell_it[0].global_position
	await _use(p, cp, Vector3(cp.x + 1.2, ms.h(cp.x, cp.z), cp.z), 2.0)
	_check(not ms.freed, "cell stays locked without the keys")
	var kp: Vector3 = ms.ground(Vector3(ms.CHIEF.x + 1.5, 0, ms.CHIEF.z - 1.5)) + Vector3(0, 0.9, 0)
	await _use(p, kp, ms.ground(Vector3(ms.CHIEF.x + 1.5, 0, ms.CHIEF.z - 0.1)), 1.5)
	_check(ms.has_keys, "cell keys taken")
	await _wait(0.8)
	await _use(p, cp, Vector3(cp.x + 1.2, ms.h(cp.x, cp.z), cp.z), 2.2)
	_check(ms.freed and ms.nadia.following, "Nadia freed and following")
	await _wait(1.0)
	await _stand(p, ms.ground(ms.STATION) + Vector3(1.0, 0, -3.0), ms.nadia.global_position + Vector3.UP * 1.2)
	await _shot("cell")
	# she must find her own way out of the cell (guards nearby have been dealt with)
	for e in main.get_tree().get_nodes_in_group("enemy"):
		e.forget()
		e.process_mode = Node.PROCESS_MODE_DISABLED
	ms.nadia.cower_t = 0.0
	await _stand(p, ms.ground(ms.STATION) + Vector3(3.0, 0, 8.0), ms.ground(ms.STATION))
	var ok_out: bool = await _wait_until(func(): return ms.nadia.global_position.distance_to(p.global_position) < 5.0, 20.0)
	var mp = ms.nadia.agent.get_navigation_map()
	for q in [Vector3(-4.5, 0, -3.5), Vector3(-1.5, 0, -2.75), Vector3(2, 0, -3.5), Vector3(0, 0, -0.5), Vector3(2, 0, 3), Vector3(3, 0, 8)]:
		var gp: Vector3 = ms.ground(ms.STATION + q)
		var path := NavigationServer3D.map_get_path(mp, ms.ground(ms.STATION + Vector3(-5.5, 0, -3.8)), gp, true)
		_log("nav from cell to %s: %d pts, end %s, closest %s" % [q, path.size(), path[path.size() - 1] if path.size() > 0 else "-", NavigationServer3D.map_get_closest_point(mp, gp)])
	_log("nadia at %s player %s path_end %s reachable %s" % [ms.nadia.global_position, p.global_position, ms.nadia.agent.get_final_position(), ms.nadia.agent.is_target_reachable()])
	_check(ok_out, "Nadia walks out of the station after Kade")
	# order: wait / follow
	_log("before order: following=%s dist=%.1f" % [ms.nadia.following, ms.nadia.global_position.distance_to(p.global_position)])
	await _tap("order")
	_log("after order: following=%s" % ms.nadia.following)
	_check(not ms.nadia.following, "[T] tells Nadia to wait")
	await _tap("order")
	_check(ms.nadia.following, "[T] tells Nadia to follow")
	for e in main.get_tree().get_nodes_in_group("enemy"):
		e.forget()
	await _bring_ally(p, ms, ms.nadia, ms.LZ + Vector3(-12, 0, 6))
	await _shot("escort")
	# refusing to board without her
	ms.nadia.global_position = ms.ground(ms.STATION)
	ms.nadia.following = false
	_check(await _wait_until(func(): return ms.heli_ready, 45.0), "helicopter landed")
	await _stand(p, ms.heli.global_position + ms.heli.global_transform.basis.x * 2.6, ms.heli.global_position)
	Input.action_press("interact")
	await _wait(0.1)
	_log("interact pressed? %s" % Input.is_action_pressed("interact"))
	await _hold("interact", 1.0)
	await _wait(0.5)
	_check(not ms.done and p.mode != 3, "cannot leave without Nadia")
	ms.nadia.global_position = ms.heli.global_position + ms.heli.global_transform.basis.x * 4.0
	ms.nadia.following = true
	await _stand(p, ms.heli.global_position + ms.heli.global_transform.basis.x * 12.0, ms.heli.global_position)
	await _wait(1.6)
	await _stand(p, ms.heli.global_position + ms.heli.global_transform.basis.x * 2.6, ms.heli.global_position)
	await _hold("interact", 1.0)
	_log("board2: nadia %s heli %s near=%s prompts=%s mode=%s" % [ms.nadia.global_position, ms.heli.global_position, ms.allies_near(ms.heli.global_position, 16.0), _interactables("Hold [E] to board").map(func(i): return [i.enabled, i.inside, i.progress, i.global_position.distance_to(p.global_position)]), p.mode])
	_check(await _wait_until(func(): return ms.done, 14.0), "mission 6 complete with Nadia aboard")


func _m7(p, ms) -> void:
	await _wait(3.0)
	await _shot("start")
	await _stand(p, ms.ground(ms.START), ms.ground(Vector3(0, 0, -60)))
	await _wait(0.5)
	await _shot("ridge_view")
	# Rauf's cover: a guard on the apron starts hunting -> Rauf should drop him
	var tgt = null
	for e in main.get_tree().get_nodes_in_group("enemy"):
		if not e.stationary and e.global_position.distance_to(ms.rauf.global_position) < 330.0:
			var q := PhysicsRayQueryParameters3D.create(ms.rauf.eye(), e.global_position + Vector3.UP * 1.6, 1)
			if p.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				tgt = e
				break
	_check(tgt != null, "Rauf can see guards on the airfield from the ridge")
	if tgt != null:
		tgt.state = tgt.State.ALERT
		tgt.last_known = tgt.global_position
		_check(await _wait_until(func(): return ms.rauf.kills >= 1, 15.0), "Rauf snipes a hunting guard (%d kills)" % ms.rauf.kills)
	p.god = true
	for e in main.get_tree().get_nodes_in_group("enemy"):
		e.forget()
	for spot in [ms.FUEL_A, ms.FUEL_B]:
		var ip: Vector3 = ms.ground(spot) + Vector3(0, 1.0, 5.0)
		await _use(p, ip, ms.ground(spot) + Vector3(0, 0, 6.5), 3.5)
	_check(ms.c4_a and ms.c4_b, "both fuel depots rigged")
	await _stand(p, ms.ground(ms.FUEL_A) + Vector3(-30, 0, 60), ms.ground(ms.FUEL_A))
	_check(await _wait_until(func(): return ms.fuel_done, 14.0), "fuel depots destroyed")
	await _wait(1.5)
	await _shot("fuel_fire")
	var lp: Vector3 = ms.ground(Vector3(ms.OFFICE.x + 3.0, 0, ms.OFFICE.z - 2.5)) + Vector3(0, 0.9, 0)
	await _use(p, lp, ms.ground(Vector3(ms.OFFICE.x + 3.0, 0, ms.OFFICE.z - 1.0)), 4.5)
	_check(ms.logs_done, "flight logs downloaded")
	await _stand(p, ms.ground(ms.RIDGE) + Vector3(0, 0, 8), ms.ground(Vector3(0, 0, -60)))
	_check(ms.exfil_said, "back on the ridge with Rauf")
	_check(await _wait_until(func(): return ms.done, 60.0), "mission 7 complete")


func _m8(p, ms) -> void:
	await _wait(3.0)
	await _shot("start")
	_check(main.hud.timer_lbl.visible, "convoy countdown shown")
	await _stand(p, ms.ground(Vector3(-70, 0, 30)), Vector3(0, ms.ROAD_H, 0))
	await _wait(0.5)
	await _shot("bridge")
	# walk across the bridge deck
	p.global_position = Vector3(-25, ms.ROAD_H + 1.0, 0)
	await _wait(1.0)
	_check(absf(p.global_position.y - ms.ROAD_H) < 1.2, "bridge deck carries the player (y %.1f)" % p.global_position.y)
	p.god = true
	for e in main.get_tree().get_nodes_in_group("enemy"):
		e.forget()
	# detonator refuses before the charges
	var det: Vector3 = ms.ground(ms.DET) + Vector3(0, 0.85, 0)
	await _use(p, det, ms.ground(ms.DET) + Vector3(0, 0, 1.4), 1.0)
	_check(not ms.blown, "detonator needs both charges")
	await _use(p, Vector3(-24.0, ms.h(-24, 4.5) + 1.0, 4.5), Vector3(-24.0, ms.h(-24, 6.0), 6.0), 3.5)
	await _use(p, Vector3(24.0, ms.h(24, -4.5) + 1.0, -4.5), Vector3(24.0, ms.h(24, -6.0), -6.0), 3.5)
	_check(ms.c4_w and ms.c4_e, "both piers rigged")
	ms.clock = ms.CONVOY_TIME - 40.0
	await _wait(1.0)
	_check(ms.convoy.size() == 3, "convoy on the road")
	await _wait(8.0)
	await _stand(p, ms.ground(ms.DET) + Vector3(0, 0, 1.4), Vector3(60, ms.ROAD_H, 0))
	await _shot("convoy")
	await _stand(p, ms.ground(ms.DET) + Vector3(0, 0, 1.4), det)
	await _hold("interact", 1.0)
	_check(ms.blown, "bridge blown")
	await _wait(3.0)
	await _stand(p, ms.ground(ms.DET) + Vector3(0, 0, 1.4), Vector3(0, 0, 0))
	await _shot("bridge_down")
	_check(ms.convoy_x > 40.0, "convoy stopped short of the bridge (x %.0f)" % ms.convoy_x)
	_check(await _wait_until(func(): return ms.ambush_started, 40.0), "Rauf's position is overrun")
	await _wait(1.0)
	for e in main.get_tree().get_nodes_in_group("enemy"):
		e.take_damage(999.0, e.global_position)
	await _wait(1.0)
	var rp: Vector3 = ms.ground(ms.RAUF_POS) + Vector3(1.0, 0.8, 0.5)
	await _use(p, rp, ms.ground(ms.RAUF_POS) + Vector3(1.0, 0, 2.2), 1.6)
	_check(ms.found_rifle, "found Rauf's rifle")
	_check(await _wait_until(func(): return ms.done, 40.0), "mission 8 complete")


func _m9(p, ms) -> void:
	await _wait(3.0)
	await _shot("start")
	await _stand(p, ms.ground(Vector3(-20, 0, 90)), ms.ground(Vector3.ZERO) + Vector3.UP * 4.0)
	await _wait(0.6)
	await _shot("camp_lit")
	p.god = true
	for e in main.get_tree().get_nodes_in_group("enemy"):
		e.forget()
	# searchlight: stand in a beam -> alarm
	var sl = ms.searchlights[0][1]
	ms.searchlights[0][3] = ms.searchlights[0][0].rotation.y
	ms.searchlights[0][2] = -ms.t * 0.32
	await _wait(0.1)
	var bq := PhysicsRayQueryParameters3D.create(sl.global_position, sl.global_position - sl.global_transform.basis.z * 90.0, 1)
	var bh: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(bq)
	var beam_pt: Vector3 = bh.position if not bh.is_empty() else sl.global_position - sl.global_transform.basis.z * 30.0
	ms.searchlights[0][3] = ms.searchlights[0][0].rotation.y
	ms.searchlights[0][2] = -ms.t * 0.32
	await _stand(p, ms.ground(beam_pt), sl.global_position)
	for i in 12:
		ms.searchlights[0][2] = -ms.t * 0.32
		await _wait(0.15)
	await _wait(1.8)
	_check(ms.alarm.raised, "a searchlight on Kade raises the alarm")
	ms.alarm.stop()
	for e in main.get_tree().get_nodes_in_group("enemy"):
		e.forget()
	var gp: Vector3 = ms.ground(ms.GEN) + Vector3(-2.2, 1.0, 0)
	await _use(p, gp, ms.ground(ms.GEN) + Vector3(-3.4, 0, 0), 3.0)
	_check(not ms.power_on, "generator cut, lights off")
	await _stand(p, ms.ground(Vector3(-20, 0, 90)), ms.ground(Vector3.ZERO) + Vector3.UP * 4.0)
	await _wait(0.4)
	await _shot("camp_dark")
	var door_it: Vector3 = ms.block.global_transform * Vector3(-7.7, 1.1, 0.8)
	await _use(p, door_it, ms.block.global_transform * Vector3(-8.8, 0, 0.8), 2.0)
	_check(not ms.door_open, "block stays shut without the keycard")
	var kp: Vector3 = ms.ground(Vector3(ms.COMMANDANT.x + 2.0, 0, ms.COMMANDANT.z - 1.5)) + Vector3(0, 0.9, 0)
	await _use(p, kp, ms.ground(Vector3(ms.COMMANDANT.x + 2.0, 0, ms.COMMANDANT.z - 0.1)), 1.5)
	_check(ms.has_key, "commandant's keycard taken")
	await _wait(0.8)
	await _use(p, door_it, ms.block.global_transform * Vector3(-8.8, 0, 0.8), 2.0)
	_check(ms.door_open, "interrogation block opened")
	await _wait(1.5)
	var cell_it: Vector3 = ms.block.global_transform * Vector3(1.4, 1.1, 0.0)
	await _use(p, cell_it, ms.block.global_transform * Vector3(0.2, 0, 0.0), 2.5)
	_check(ms.freed and ms.rauf.armed and ms.rauf.following, "Rauf freed, armed and following")
	await _wait(1.6)
	await _stand(p, ms.block.global_transform * Vector3(-1.0, 0, 1.5), ms.rauf.global_position + Vector3.UP * 1.3)
	await _shot("rauf")
	await _stand(p, ms.block.global_transform * Vector3(-12.0, 0, 3.0), ms.block.global_position)
	var rok: bool = await _wait_until(func(): return ms.rauf.global_position.distance_to(p.global_position) < 5.0, 25.0)
	_log("rauf at %s player %s reachable %s end %s" % [ms.rauf.global_position, p.global_position, ms.rauf.agent.is_target_reachable(), ms.rauf.agent.get_final_position()])
	_check(rok, "Rauf follows Kade out of the block")
	# Rauf fights: a guard close by in the open
	var en = main.get_tree().get_nodes_in_group("enemy")
	var guard = null
	for e in en:
		if not e.stationary:
			guard = e
			break
	var gspot: Vector3 = ms.rauf.global_position + Vector3(-10, 0.2, 4)
	for off in [Vector3(-10, 0, 4), Vector3(-8, 0, -8), Vector3(0, 0, 12), Vector3(-12, 0, 0), Vector3(8, 0, 10)]:
		var c: Vector3 = ms.ground(ms.rauf.global_position + off)
		var q := PhysicsRayQueryParameters3D.create(ms.rauf.global_position + Vector3.UP * 1.5, c + Vector3.UP * 1.4, 1)
		if p.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			gspot = c + Vector3.UP * 0.2
			break
	guard.global_position = gspot
	guard.state = guard.State.ALERT
	guard.last_known = guard.global_position
	guard.process_mode = Node.PROCESS_MODE_DISABLED
	_check(await _wait_until(func(): return guard.state == guard.State.DEAD, 15.0), "Rauf shoots a hunting guard")
	await _bring_ally(p, ms, ms.rauf, ms.LZ + Vector3(-12, 0, 6))
	await _board_heli(p, ms, "mission 9")


func _m10(p, ms) -> void:
	await _wait(2.0)
	await _shot("porch")
	_check(await _wait_until(func(): return ms.brandt != null, 60.0), "Colonel Brandt arrives")
	await _wait(1.0)
	await _shot("brandt")
	_check(await _wait_until(func(): return ms.phase == 1, 90.0), "the ambush: Kade wakes in the cellar")
	_check(p.inv.size() == 1 and p.inv.has("knife"), "only the knife left (%s)" % [p.inv])
	_check(not ms.allies.has(ms.rauf), "Rauf is gone")
	await _wait(2.0)
	await _shot("cellar")
	p.god = true
	var hp: Vector3 = ms.ground(ms.CELLAR) + Vector3(0, 1.0, -1.5)
	await _use(p, hp, ms.ground(ms.CELLAR) + Vector3(0, 0, -0.4), 2.5)
	_check(ms.phase == 2, "hatch forced open")
	await _wait(1.0)
	await _stand(p, ms.ground(ms.CELLAR) + Vector3(0, 0, -5.0), ms.ground(ms.CELLAR) + Vector3(0, 0, -20))
	_check(absf(p.global_position.z - (ms.CELLAR.z - 5.0)) < 1.0, "out of the cellar")
	# take a rifle from one of Brandt's men
	var e = ms.squad[0]
	e.take_damage(999.0, p.global_position)
	await _wait(1.0)
	var loot = null
	for pk in main.get_tree().root.find_children("*", "Area3D", true, false):
		if "kind" in pk and "item" in pk and pk.kind == "weapon" and pk.global_position.distance_to(e.global_position) < 3.0:
			loot = pk
	_check(loot != null, "the dead soldier dropped his rifle")
	if loot != null:
		await _stand(p, loot.global_position, loot.global_position + Vector3(0, 0, -5))
		await _wait(1.0)
	_check(await _wait_until(func(): return ms.phase == 3, 5.0), "rifle taken (%s)" % [p.inv])
	await _stand(p, ms.ground(ms.ROAD) + Vector3(-30, 0, 30), ms.search_heli.global_position)
	await _shot("search_heli")
	for en in main.get_tree().get_nodes_in_group("enemy"):
		en.forget()
	await _stand(p, ms.ground(ms.ROAD) + Vector3(-4, 0, 6), ms.ground(ms.ROAD))
	_check(await _wait_until(func(): return ms.done, 60.0), "mission 10 complete")


func _m11(p, ms) -> void:
	await _wait(1.5)
	await _shot("ridge")
	_check(p.inv.size() == 2 and p.inv.has("m9") and not p.inv.has("m4"), "starts with only a pistol and a knife (%s)" % [p.inv])
	_check(p.medkits == 0 and p.hp < 60.0, "starts hurt with no medkits")
	for en in main.get_tree().get_nodes_in_group("enemy"):
		en.forget()
	var rk = _interactables("Hold [E] to take rifles")
	_check(rk.size() == 1, "rifle rack in the armoury")
	if rk.size() == 1:
		await _use(p, rk[0].global_position, rk[0].global_position + Vector3(0, 0, 1.2), 2.0)
	_check(ms.has_rifles and p.inv.has("m4") and p.inv.has("ak"), "rifles taken (%s)" % [p.inv])
	await _shot("armoury")
	var md = _interactables("Hold [E] to take the medical")
	if md.size() == 1:
		await _use(p, md[0].global_position, md[0].global_position + Vector3(1.4, 0, 0), 1.7)
	_check(ms.has_meds and p.medkits == 3 and p.hp >= p.max_hp - 0.1, "medical supplies restore health")
	var ph = _interactables("Hold [E] to take the satellite")
	if ph.size() == 1:
		await _use(p, ph[0].global_position, ph[0].global_position + Vector3(0, 0, 1.3), 1.5)
	await _shot("comms")
	_check(ms.has_phone, "satellite phone taken")
	_check(await _wait_until(func(): return ms.called, 3.0), "Kade calls Malik")
	await _alarm_behaviour(p, ms)
	for en in main.get_tree().get_nodes_in_group("enemy"):
		en.forget()
	await _stand(p, ms.ground(ms.RIVER_ROAD) + Vector3(0, 0, 4), ms.ground(ms.RIVER_ROAD) + Vector3(20, 0, -20))
	_check(await _wait_until(func(): return ms.done, 90.0), "mission 11 complete")


func _m12(p, ms) -> void:
	await _wait(1.5)
	await _shot("approach")
	for en in main.get_tree().get_nodes_in_group("enemy"):
		en.forget()
	# the dam must be solid where the level expects it: apron, crest, lake
	var st = p.get_world_3d().direct_space_state
	for q in [[Vector3(50, 0, 14), ms.APRON_Y], [Vector3(10, 0, -6.0), ms.CREST_Y], [Vector3(60, 0, 40), ms.APRON_Y]]:
		var r = st.intersect_ray(PhysicsRayQueryParameters3D.create(q[0] + Vector3.UP * 60, q[0] + Vector3.DOWN * 20, 1))
		_check(r and absf(r.position.y - q[1]) < 1.2, "dam surface at %s is at %.1f m (got %s)" % [q[0], q[1], r.position.y if r else "nothing"])
	await _stand(p, ms.ground(ms.HALL) + Vector3(-5, ms.APRON_Y, 5), ms.ground(ms.HALL) + Vector3(5, 3, -2))
	await _shot("turbine_hall")
	_check(await _wait_until(func(): return ms.step == 2, 3.0), "turbine hall reached")
	var card = _interactables("Hold [E] to take the control room")
	_check(card.size() == 1, "keycard in the shift office")
	var lift = _interactables("Hold [E] to call the service lift")
	await _use(p, lift[0].global_position, lift[0].global_position + Vector3(0, -1.0, 1.0), 2.0)
	_check(not ms.on_crest, "the lift refuses without the keycard")
	if card.size() == 1:
		await _use(p, card[0].global_position, card[0].global_position + Vector3(0, -0.9, 1.2), 1.2)
	_check(ms.has_card, "keycard taken")
	await _use(p, lift[0].global_position, lift[0].global_position + Vector3(0, -1.0, 1.0), 2.0)
	_check(await _wait_until(func(): return ms.step == 4, 5.0), "service lift to the crest")
	await _wait(1.5)
	_check(absf(p.global_position.y - ms.CREST_Y) < 1.5, "standing on the crest (y %.1f)" % p.global_position.y)
	await _shot("crest")
	for en in main.get_tree().get_nodes_in_group("enemy"):
		if en.global_position.y > ms.CREST_Y - 2.0:
			en.take_damage(999.0, p.global_position)
	await _use(p, ms.computer.global_position, ms.computer.global_position + Vector3(0, -1.0, 0.8), 6.8)
	_check(ms.hacked, "Zorin's files copied")
	await _shot("computer")
	# (a camera or guard may already have raised the alarm; the rope appears when the recordings end)
	_check(await _wait_until(func(): return _interactables("Hold [E] to rappel").size() == 1, 60.0), "recordings played, way down offered")
	_check(ms.alarm.raised, "the alarm goes off after the recordings")
	ms.alarm.stop()
	var rope = _interactables("Hold [E] to rappel")
	_check(rope.size() == 1, "rope at the crest railing")
	if rope.size() == 1:
		await _use(p, rope[0].global_position, rope[0].global_position + Vector3(0, -1.0, 0.8), 1.8)
	_check(await _wait_until(func(): return ms.step == 6, 5.0), "rappelled down the dam face")
	await _wait(1.0)
	_check(p.global_position.y < 3.0, "at the foot of the dam (y %.1f)" % p.global_position.y)
	await _shot("dam_face")
	for en in main.get_tree().get_nodes_in_group("enemy"):
		en.forget()
	await _stand(p, ms.ground(ms.EXIT) + Vector3(0, 0, -4), ms.ground(ms.EXIT) + Vector3(0, 0, 20))
	_check(await _wait_until(func(): return ms.done, 60.0), "mission 12 complete")


func _m13(p, ms) -> void:
	await _wait(1.5)
	await _shot("trail")
	_check(ms.h(0, 0) > 40.0, "relay station on the summit (%.0f m)" % ms.h(0, 0))
	_check(not ms.console.enabled, "upload locked until the station is clear")
	for en in main.get_tree().get_nodes_in_group("enemy"):
		if Vector2(en.global_position.x, en.global_position.z).length() < 32.0:
			en.take_damage(999.0, p.global_position)
	_check(await _wait_until(func(): return ms.step == 2, 3.0), "station cleared")
	await _use(p, ms.console.global_position, ms.console.global_position + Vector3(0, -1.0, 1.0), 3.0)
	_check(ms.uploading, "upload started")
	_check(main.get_tree().get_nodes_in_group("wave").size() >= 3, "first wave of trucks")
	await _stand(p, ms.ground(ms.HUT) + Vector3(2, 0, 6), ms.ground(ms.WAVE_ROADS[0][1]))
	await _shot("hold")
	# the upload must stall while the Jackals are at the hut, and run when they're not
	var w = main.get_tree().get_nodes_in_group("wave")[0]
	w.global_position = ms.ground(ms.HUT) + Vector3(3, 0.2, 5)
	await _wait(1.0)
	var u0: float = ms.upload
	await _wait(2.0)
	_check(ms.stalled and absf(ms.upload - u0) < 0.01, "upload stalls with an enemy at the hut")
	w.take_damage(999.0, p.global_position)
	await _wait(1.0)
	_check(not ms.stalled, "upload resumes")
	# waves: they must come up the roads (not stand still) - check one has moved towards the summit
	var e2 = null
	for en in main.get_tree().get_nodes_in_group("wave"):
		if en.is_in_group("enemy") and (e2 == null or en.global_position.distance_to(ms.ground(ms.HUT)) > e2.global_position.distance_to(ms.ground(ms.HUT))):
			e2 = en
	var d0: float = e2.global_position.distance_to(ms.ground(ms.HUT))
	await _wait(12.0)
	_check(is_instance_valid(e2) and e2.global_position.distance_to(ms.ground(ms.HUT)) < d0 - 10.0, "waves advance up the mountain (%.0f m)" % d0)
	for en in main.get_tree().get_nodes_in_group("wave"):
		en.take_damage(999.0, p.global_position)
	ms.upload = ms.UPLOAD_TIME - 3.0
	_check(await _wait_until(func(): return ms.uploaded, 30.0), "upload complete")
	_check(ms.wave >= 2, "more waves arrived (%d)" % ms.wave)
	for en in main.get_tree().get_nodes_in_group("wave"):
		en.take_damage(999.0, p.global_position)
	var c4 = _interactables("Hold [E] to plant C4 on the transmitter")
	await _use(p, c4[0].global_position, c4[0].global_position + Vector3(0, -1.0, 1.2), 3.5)
	_check(ms.planted, "C4 on the transmitter")
	await _stand(p, ms.ground(ms.HUT) + Vector3(-30, 0, 30), ms.ground(ms.DISH) + Vector3(0, 4, 0))
	_check(await _wait_until(func(): return ms.blown, 40.0), "transmitter destroyed")
	await _wait(0.6)
	await _shot("dish_blown")
	for en in main.get_tree().get_nodes_in_group("enemy"):
		en.forget()
	await _stand(p, ms.ground(ms.EXIT) + Vector3(0, 0, 4), ms.ground(ms.EXIT) + Vector3(-20, 0, -20))
	_check(await _wait_until(func(): return ms.done, 60.0), "mission 13 complete")


func _m14(p, ms) -> void:
	await _wait(1.5)
	await _shot("ridge")
	for en in main.get_tree().get_nodes_in_group("enemy"):
		en.forget()
	var mines = _interactables("Hold [E] to plant a mine")
	_check(mines.size() == 2, "two mine points on the highway")
	for m in mines:
		await _use(p, m.global_position, m.global_position + Vector3(0, -0.4, 1.4), 3.0)
	_check(ms.mines == 2, "both mines armed")
	await _stand(p, ms.ground(ms.RIDGE) + Vector3(0, 0, 16), Vector3(-60, 2, 0))
	_check(await _wait_until(func(): return ms.convoy_on, 10.0), "the convoy comes")
	await _wait(3.0)
	var x0: float = ms.convoy[0].global_position.x
	await _wait(2.0)
	_check(ms.convoy[0].global_position.x > x0 + 10.0, "convoy driving east (%.0f -> %.0f)" % [x0, ms.convoy[0].global_position.x])
	await _shot("convoy")
	_check(await _wait_until(func(): return ms.stopped, 90.0), "lead truck hits the mine")
	await _wait(1.0)
	await _shot("boom")
	var pv: Vector3 = p.global_position
	await _stand(p, ms.convoy[1].global_position + Vector3(14, 0, -12), ms.convoy[1].global_position + Vector3(0, 1.5, 0))
	await _shot("launcher_close")
	await _stand(p, pv - Vector3(0, 0.3, 0), ms.convoy[0].global_position)
	_check(ms.escorts.size() >= 6, "escort bails out (%d)" % ms.escorts.size())
	_check(not ms.trigger_it.enabled, "trigger case locked while the escort fights")
	for e in ms.escorts:
		if is_instance_valid(e) and e.is_in_group("enemy"):
			e.take_damage(999.0, p.global_position)
	await _wait(0.5)
	_check(ms.trigger_it.enabled, "trigger case reachable once the escort is down")
	await _use(p, ms.trigger_it.global_position, ms.trigger_it.global_position + Vector3(0, -1.2, 1.3), 2.6)
	_check(ms.has_trigger, "launch trigger recovered")
	for en in main.get_tree().get_nodes_in_group("enemy"):
		en.forget()
	var c4 = _interactables("Hold [E] to plant C4 on the launcher")
	_check(c4.size() == 2, "C4 points on both launchers")
	for it in c4:
		await _use(p, it.global_position, it.global_position + Vector3(0, -1.0, 1.4), 3.0)
	_check(ms.c4_left == 0, "both launchers rigged")
	await _stand(p, ms.ground(ms.RIDGE) + Vector3(0, 0, 16), ms.convoy[1].global_position)
	_check(await _wait_until(func(): return ms.launchers_blown == 2, 30.0), "both launchers destroyed")
	await _wait(0.5)
	await _shot("launchers")
	_check(await _wait_until(func(): return ms.done, 60.0), "mission 14 complete")


func _m15(p, ms) -> void:
	await _wait(1.5)
	await _shot("gate")
	for en in main.get_tree().get_nodes_in_group("enemy"):
		en.forget()
	var z0: float = ms.trolley.position.z
	await _wait(3.0)
	_check(absf(ms.trolley.position.z - z0) > 0.5, "crane is loading the ship")
	var pw = _interactables("Hold [E] to cut the crane power")
	await _use(p, pw[0].global_position, pw[0].global_position + Vector3(0, -1.0, 1.2), 2.6)
	_check(not ms.crane_on, "crane power cut")
	await _shot("crane")
	await _stand(p, Vector3(ms.SHIP.x + 70.0, ms.QUAY_H, ms.QUAY_Z + 10.0), Vector3(ms.SHIP.x, 8.0, ms.SHIP.z))
	await _shot("ship")
	var bc = _interactables("Hold [E] to fix a navy beacon")
	_check(bc.size() == 3 and not bc[0].enabled, "beacons locked until the manifest is read")
	var mf = _interactables("Hold [E] to read the loading manifest")
	await _use(p, mf[0].global_position, mf[0].global_position + Vector3(0, -0.9, 1.2), 2.6)
	_check(ms.manifest and bc[0].enabled, "manifest read")
	# each warhead container door must be reachable on foot from the lane in front of it
	for it in bc:
		var path := NavigationServer3D.map_get_path(p.get_world_3d().navigation_map, ms.ground(ms.START), it.global_position, true)
		_check(path.size() > 1 and path[path.size() - 1].distance_to(it.global_position) < 2.5, "warhead container at %s reachable" % it.global_position)
	for it in bc:
		await _use(p, it.global_position, it.global_position + Vector3(0, -1.0, 1.4), 2.6)
	_check(ms.beacons == 3, "three beacons fixed (%d)" % ms.beacons)
	await _shot("beacon")
	for en in main.get_tree().get_nodes_in_group("enemy"):
		en.forget()
	await _stand(p, Vector3(ms.BOAT.x, ms.QUAY_H, ms.QUAY_Z + 3.0), ms.boat.global_position)
	await _hold("move_forward", 5.0)
	_check(await _wait_until(func(): return ms.reached, 6.0), "walked down the steps onto the pilot boat")
	if not ms.reached:
		await _stand(p, ms.boat.global_position + Vector3(0, 1.0, 0), ms.SHIP)
	await _wait(3.0)
	await _shot("boat")
	_check(await _wait_until(func(): return ms.done, 60.0), "mission 15 complete")
