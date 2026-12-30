extends "res://scripts/missions/mission_base.gd"
## Mission 15: HARBOUR - Port Vesk container terminal after midnight. The freighter Morning Star is
## loading Zorin's warheads. Cut the power to the gantry crane, read the loading manifest in the
## terminal office, find the warhead containers in the stacks and mark each with a navy beacon. Only
## three are here: the fourth left by road for an old missile silo. Get out on the pilot boat.

const START := Vector3(170, 0, 110)
const QUAY_Z := -32.0               # face of the quay wall
const QUAY_H := 1.5
const SEA_H := -8.0
const WATER_H := -1.0
const SHIP := Vector3(10, 0, -54)
const CRANE := Vector3(-8, 0, -24)
const POWER := Vector3(-24, 0, -10)
const OFFICE := Vector3(110, 0, 20)
const BOAT := Vector3(-170, 0, -40)
const WARHEADS := [Vector3(-72.8, 0, 39.4), Vector3(40.4, 0, 65.4), Vector3(-114, 0, 13.4)]

var crane_on := true
var trolley: Node3D
var hook_box: Node3D
var trolley_t := 0.0
var manifest := false
var beacons := 0
var marked := {}
var boat: Node3D
var reached := false


func _build_level() -> void:
	map_center = Vector3(0, 0, 20)
	map_size = 520.0
	atmosphere("rogland_clear_night", Vector3(-30, -60, 0), Color(0.55, 0.62, 0.95), 0.4, Color(0.06, 0.08, 0.11), 0.0016, 1.5, 1.3)
	var flats := [
		{"pos": START, "radius": 16.0, "blend": 14.0, "height": QUAY_H},
	]
	for x in range(-240, 241, 40):
		flats.append({"pos": Vector3(x, 0, 40), "radius": 72.0, "blend": 10.0, "height": QUAY_H})
		flats.append({"pos": Vector3(x, 0, 120), "radius": 72.0, "blend": 30.0, "height": QUAY_H})
		flats.append({"pos": Vector3(x, 0, -130), "radius": 86.0, "blend": 10.0, "height": SEA_H})
	make_terrain({
		"amplitude": 3.0, "rim_start": 330.0, "rim_height": 60.0, "seed_value": 150,
		"layer_low": "concrete_floor_worn_001", "layer_mid": "asphalt_02", "layer_rock": "rocky_terrain_02",
		"patch_a": Color(0.5, 0.5, 0.5), "patch_b": Color(0.38, 0.38, 0.38),
		"flats": flats,
		"hills": [{"pos": Vector3(0, 0, 330), "radius": 140.0, "height": 30.0}],
	})
	_quay()
	water(Vector3(0, WATER_H, -200), Vector2(900, 340), true)
	place("cargo_ship", SHIP.x, SHIP.z, 0.0, "trimesh", WATER_H - 6.5 - h(SHIP.x, SHIP.z))
	_crane()
	_yard()
	_office()
	_boat()
	_enemies()


func _quay() -> void:
	var conc := Fx.pbr("concrete_layers_02", 0.25)
	# quay wall from the sea bed up to the deck, plus an invisible rail so nobody walks into the sea
	Geo.solid_box(nav, Vector3(500, QUAY_H - SEA_H + 0.2, 6.0), Vector3(0, (QUAY_H + SEA_H) / 2.0, QUAY_Z - 3.0), conc)
	for seg in [[-250.0, BOAT.x - 2.5], [BOAT.x + 2.5, 250.0]]:
		var rail := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(seg[1] - seg[0], 1.4, 0.4)
		cs.shape = bs
		rail.add_child(cs)
		add_child(rail)
		rail.position = Vector3((seg[0] + seg[1]) / 2.0, QUAY_H + 0.7, QUAY_Z - 5.5)
	for x in range(-240, 241, 12):
		Geo.mesh_cyl(nav, 0.35, 0.7, Vector3(x, QUAY_H + 0.35, QUAY_Z - 4.6), Fx.mats["rust"])   # bollards
	Geo.mesh_box(nav, Vector3(500, 0.06, 0.25), Vector3(0, QUAY_H + 0.03, QUAY_Z - 2.0), Fx.pbr("metal_plate", 0.5, Color(0.9, 0.75, 0.1)))
	# crane rails
	for z in [QUAY_Z - 1.0, QUAY_Z + 14.0]:
		Geo.mesh_box(nav, Vector3(260, 0.08, 0.2), Vector3(0, QUAY_H + 0.04, z), Fx.mats["metal"])
	for x in range(-200, 201, 30):
		var p := Vector3(x, 0, QUAY_Z + 4.0)
		place("lamp", p.x, p.z, 0.0, "box")
		lamp_light(ground(p) + Vector3(0, 5.2, 0), 2.0, 22.0)


func _crane() -> void:
	# ship-to-shore gantry crane: legs straddling the quay rails, boom out over the ship
	var steel := Fx.pbr("metal_plate", 0.5, Color(0.85, 0.55, 0.12))
	var base := Vector3(CRANE.x, QUAY_H, CRANE.z)
	for dx in [-7.0, 7.0]:
		for z in [QUAY_Z - 1.0, QUAY_Z + 14.0]:
			Geo.solid_box(nav, Vector3(1.2, 30.0, 1.2), Vector3(base.x + dx, QUAY_H + 15.0, z), steel)
		Geo.solid_box(nav, Vector3(1.4, 1.6, 17.0), Vector3(base.x + dx, QUAY_H + 1.2, QUAY_Z + 6.5), steel)
		Geo.mesh_box(nav, Vector3(1.0, 1.4, 70.0), Vector3(base.x + dx, QUAY_H + 30.0, QUAY_Z - 12.0), steel)
	for z in [QUAY_Z - 1.0, QUAY_Z + 14.0, QUAY_Z - 40.0]:
		Geo.mesh_box(nav, Vector3(15.0, 1.2, 1.0), Vector3(base.x, QUAY_H + 30.0, z), steel)
	Geo.mesh_box(nav, Vector3(5, 3, 4), Vector3(base.x, QUAY_H + 27.5, QUAY_Z + 18.0), Fx.pbr("metal_plate", 0.5, Color(0.5, 0.5, 0.52)))
	trolley = Node3D.new()
	nav.add_child(trolley)
	trolley.position = Vector3(base.x, QUAY_H + 29.0, QUAY_Z)
	Geo.mesh_box(trolley, Vector3(14.0, 1.4, 4.0), Vector3.ZERO, Fx.mats["metal"])
	for dx in [-1.0, 1.0]:
		Geo.mesh_cyl(trolley, 0.04, 16.0, Vector3(dx, -8.0, 0), Fx.mats["metal"])
	hook_box = Models.make("box_olive")
	trolley.add_child(hook_box)
	hook_box.position = Vector3(0, -18.5, 0)
	hook_box.rotation.y = PI / 2.0
	var cab := ground(POWER)
	Geo.solid_box(nav, Vector3(2.2, 2.4, 1.2), cab + Vector3(0, 1.2, 0), Fx.pbr("metal_plate", 0.5, Color(0.6, 0.62, 0.6)))
	Geo.mesh_box(nav, Vector3(0.5, 0.3, 0.05), cab + Vector3(0.4, 1.6, 0.62), Fx.mats["red_dot"])
	interact(cab + Vector3(0, 1.0, 1.2), "Hold [E] to cut the crane power", "SWITCHING OFF...", 2.0, _on_power, 2.0)
	lamp_light(cab + Vector3(0, 3.0, 1.5), 1.2, 8.0)
	place("transformer", POWER.x + 3.0, POWER.z, 0.0, "box")
	place("transformer", POWER.x + 4.5, POWER.z, 0.0, "box")


func _yard() -> void:
	# container stacks in blocks, with the warhead containers (olive, military) among them
	var ids := ["box_red", "box_blue", "box_green", "box_red", "containers", "box_blue"]
	var r := RandomNumberGenerator.new()
	r.seed = 1515
	for bx in range(-144, 145, 36):
		for bz in [10.0, 36.0, 62.0]:
			if Vector2(bx - OFFICE.x, bz - OFFICE.z).length() < 26.0 or Vector2(bx - POWER.x, bz - POWER.z).length() < 16.0:
				continue
			for row in 2:
				for col in 5:
					var x: float = bx - 6.0 + col * 2.6
					var z: float = bz - 3.4 + row * 6.8
					var skip := false
					for wh in WARHEADS:
						if Vector2(x - wh.x, z - wh.z).length() < 4.0:
							skip = true
					if skip or r.randf() < 0.12:
						continue
					var hgt := r.randi_range(1, 3)
					for k in hgt:
						var id: String = ids[r.randi_range(0, ids.size() - 1)]
						if id == "containers":
							if k > 0 or col % 2 != 0:
								id = "box_green"
						var c := place(id, x, z, 0.0, "box", k * 2.33)
						c.rotation.y = (PI if r.randf() < 0.5 else 0.0)
	for i in WARHEADS.size():
		var wh: Vector3 = WARHEADS[i]
		place("box_olive", wh.x, wh.z, 0.0, "box")
		var sign_pos := ground(wh) + Vector3(0, 1.7, 3.08)
		Geo.mesh_box(nav, Vector3(0.7, 0.7, 0.02), sign_pos, Fx.pbr("metal_plate", 0.5, Color(0.95, 0.8, 0.1)))
		Geo.mesh_cyl(nav, 0.12, 0.03, sign_pos + Vector3(0, 0, 0.02), Fx.mats["gun_dark"], Vector3(PI / 2.0, 0, 0))
		lamp_light(ground(wh) + Vector3(0, 3.0, 5.0), 0.8, 7.0)
		var it := interact(ground(wh) + Vector3(0, 1.2, 3.4), "Hold [E] to fix a navy beacon to the container", "FIXING THE BEACON...", 2.0, _on_beacon.bind(i), 2.0)
		it.enabled = false
		it.add_to_group("warhead_beacon")
	# lanes, forklifts and reach stackers
	place("forklift", 20.0, 23.0, 0.4, "box")
	place("forklift", -90.0, 49.0, 2.0, "box")
	place("ural", 54.0, 75.0, 1.57, "box")
	place("ural", -120.0, 86.0, 0.2, "box")
	for x in range(-150, 151, 60):
		for z in [23.0, 49.0]:
			lamp_light(ground(Vector3(x, 0, z)) + Vector3(0, 8.0, 0), 1.6, 20.0)
			Geo.mesh_cyl(nav, 0.15, 8.0, ground(Vector3(x, 0, z)) + Vector3(0, 4.0, 0), Fx.mats["metal"])


func _office() -> void:
	var off := house(OFFICE, Vector3(12, 3.2, 8), [["w", 0.0, 1.6, 0.0, 2.3], ["s", -3.0, 1.6, 0.0, 2.3], ["s", 3.0, 2.0, 1.1, 2.3], ["n", 0.0, 3.0, 1.1, 2.3]], "painted_plaster_wall", "flat")
	place("table", OFFICE.x - 2.0, OFFICE.z - 2.4, 0.0, "box", 0.12)
	place("chair", OFFICE.x - 2.0, OFFICE.z - 1.6, PI, "box", 0.12)
	place("locker", OFFICE.x + 5.2, OFFICE.z - 2.0, -PI / 2.0, "box", 0.12)
	place("server_rack", OFFICE.x + 5.4, OFFICE.z + 2.0, -PI / 2.0, "box", 0.12)
	var pp := ground(Vector3(OFFICE.x - 2.0, 0, OFFICE.z - 2.4)) + Vector3(0, 0.12 + 0.8, 0)
	Geo.mesh_box(nav, Vector3(0.3, 0.02, 0.4), pp + Vector3(0, 0.01, 0), Fx.mats["map"])
	interact(pp, "Hold [E] to read the loading manifest", "READING...", 2.0, _on_manifest, 1.8)
	lamp_light(off.global_position + Vector3(0, 2.8, 0), 1.6, 10.0)
	alarm_panel(OFFICE + Vector3(-6.4, 0, 3.0), PI / 2.0)
	alarm_panel(Vector3(-30, 0, -14))
	security_camera(OFFICE + Vector3(-6.2, 0, -4.2), -PI * 0.75, 3.4)
	security_camera(Vector3(-54, 0, 23), PI * 0.5, 6.0)
	security_camera(Vector3(54, 0, 49), -PI * 0.5, 6.0)
	alarm.reinforcement_points = [ground(Vector3(200, 0, 160)) + Vector3.UP, ground(Vector3(-200, 0, 150)) + Vector3.UP]
	pickup("medkit", ground(OFFICE + Vector3(4.0, 0, 2.8)) + Vector3(0, 0.12, 0))
	pickup("ammo", ground(Vector3(-24, 0, -6)), "m4", 90)
	fence([Vector3(140, 0, -30), Vector3(140, 0, 150)], [[Vector3(140, 0, 110), 10.0]], 3.0)
	place("guard_booth", 146.0, 104.0, PI / 2.0, "trimesh")
	place("barrier", 146.0, 110.0, PI / 2.0, "box")


func _boat() -> void:
	# pilot boat at the west steps
	var steps := Fx.pbr("concrete_layers_02", 0.3)
	for i in 6:
		Geo.solid_box(nav, Vector3(4.0, 0.4, 1.0), Vector3(BOAT.x, QUAY_H - 0.4 - i * 0.4, QUAY_Z - 6.0 - i * 1.0 + 0.5), steps)
	boat = Node3D.new()
	add_child(boat)
	boat.position = Vector3(BOAT.x, WATER_H, QUAY_Z - 14.0)
	var hull := Fx.pbr("metal_plate", 0.5, Color(0.85, 0.85, 0.82))
	Geo.mesh_box(boat, Vector3(2.8, 1.0, 8.0), Vector3(0, 0.3, 0), hull)
	Geo.mesh_box(boat, Vector3(2.0, 1.0, 2.5), Vector3(0, 1.3, -0.5), Fx.mats["glass"])
	Geo.mesh_box(boat, Vector3(2.9, 0.2, 8.1), Vector3(0, 0.85, 0), Fx.pbr("metal_plate", 0.5, Color(0.8, 0.2, 0.12)))
	var deck := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.8, 0.4, 8.0)
	cs.shape = bs
	deck.add_child(cs)
	boat.add_child(deck)
	deck.position = Vector3(0, 0.65, 0)


func _enemies() -> void:
	var qy := QUAY_Z + 6.0
	spawn_enemy(Vector3(POWER.x + 2, 0, POWER.z + 2), Vector3(POWER.x + 2, 0, POWER.z + 20))
	spawn_enemy(Vector3(CRANE.x + 6, 0, qy), Vector3.ZERO, [Vector3(CRANE.x + 6, 0, qy), Vector3(90, 0, qy), Vector3(CRANE.x + 6, 0, qy)])
	spawn_enemy(Vector3(-60, 0, qy), Vector3.ZERO, [Vector3(-60, 0, qy), Vector3(-150, 0, qy)])
	spawn_enemy(Vector3(SHIP.x - 30, 0, qy - 2), Vector3(SHIP.x - 30, 0, SHIP.z))
	spawn_enemy(Vector3(SHIP.x + 30, 0, qy - 2), Vector3(SHIP.x + 30, 0, SHIP.z))
	spawn_enemy(Vector3(OFFICE.x - 8, 0, OFFICE.z), Vector3(OFFICE.x - 30, 0, OFFICE.z))
	spawn_enemy(Vector3(OFFICE.x + 1, 0, OFFICE.z + 1), Vector3(OFFICE.x - 3, 0, OFFICE.z + 1))
	spawn_enemy(Vector3(146, 0, 100), Vector3(200, 0, 110))
	spawn_enemy(Vector3(146, 0, 118), Vector3(200, 0, 110))
	spawn_enemy(Vector3(-40, 0, 23), Vector3.ZERO, [Vector3(-40, 0, 23), Vector3(60, 0, 23), Vector3(54, 0, 49), Vector3(-40, 0, 49)])
	spawn_enemy(Vector3(-100, 0, 75), Vector3.ZERO, [Vector3(-100, 0, 75), Vector3(0, 0, 75), Vector3(-18, 0, 49)])
	spawn_enemy(Vector3(80, 0, 85), Vector3.ZERO, [Vector3(80, 0, 85), Vector3(90, 0, 49), Vector3(126, 0, 49)])
	for wh in WARHEADS:
		spawn_enemy(wh + Vector3(2.0, 0, 5.0), wh + Vector3(2.0, 0, 30.0))
	spawn_enemy(Vector3(BOAT.x + 6, 0, QUAY_Z + 4), Vector3(BOAT.x + 40, 0, QUAY_Z + 4))


func start() -> void:
	player.give_loadout(["knife", "m9", "m4", "svd"], "m4")
	player.grenades = 3
	player.medkits = 2
	player.global_position = ground(START) + Vector3(0, 0.3, 0)
	player.look_at_point(Vector3(0, 10, -40))
	player.controls_enabled = true
	step = 1
	save_checkpoint()
	say(["m15_intro_1", "m15_intro_2", "m15_intro_3"], func(): say(["m15_crane"]))
	objective("Cut the power to the loading crane", ground(POWER) + Vector3.UP * 2.5)


func _on_power() -> void:
	if not crane_on:
		return
	crane_on = false
	hud.notify("CRANE POWER CUT")
	say(["m15_crane_off"])
	next_step(2)
	objective("Read the loading manifest in the terminal office", ground(OFFICE) + Vector3.UP * 2.5)


func _on_manifest() -> void:
	manifest = true
	hud.notify("MANIFEST: 4 CONTAINERS, MILITARY GREEN")
	for it in get_tree().get_nodes_in_group("warhead_beacon"):
		it.enabled = true
	next_step(3)
	_next_warhead_marker()


func _next_warhead_marker() -> void:
	for i in WARHEADS.size():
		if not marked.has(i):
			objective("Mark the warhead containers with beacons (%d/3)" % beacons, ground(WARHEADS[i]) + Vector3.UP * 3.5)
			return


func _on_beacon(i: int) -> void:
	if marked.has(i):
		return
	marked[i] = true
	beacons += 1
	var b := Geo.mesh_sphere(actors, 0.12, ground(WARHEADS[i]) + Vector3(0, 2.45, 3.1), Fx.mats["red_dot"])
	var l := OmniLight3D.new()
	l.light_color = Color(1, 0.15, 0.1)
	l.light_energy = 1.4
	l.omni_range = 5.0
	b.add_child(l)
	say(["m15_found"])
	if beacons < 3:
		_next_warhead_marker()
		return
	next_step(4)
	objective("Get to the pilot boat at the west steps", Vector3(BOAT.x, WATER_H + 2.0, QUAY_Z - 14.0))
	say(["m15_three", "m15_four_1", "m15_four_2"])


func _step(delta: float) -> void:
	if crane_on:
		trolley_t += delta
		var k := (sin(trolley_t * 0.25) + 1.0) * 0.5
		trolley.position.z = lerpf(QUAY_Z + 6.0, QUAY_Z - 22.0, k)
		hook_box.position.y = -18.5 + sin(trolley_t * 0.5) * 2.0
	if step == 4 and not reached and player.global_position.distance_to(boat.global_position + Vector3(0, 1.0, 0)) < 5.0:
		reached = true
		next_step(5, false)
		objective("Mission complete")
		hud.set_marker(null)
		player.controls_enabled = false
		var tw := create_tween()
		tw.tween_interval(0.6)
		tw.tween_property(boat, "position", boat.position + Vector3(-60, 0, -80), 14.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		player.ride(boat, Vector3(0, 1.0, 1.5), false, 0.0)
		say(["m15_end"], finish)
