extends "res://scripts/missions/mission_base.gd"
## Mission 13: SIGNAL - dawn on Mount Seth. Clear the old relay station, start the upload of the
## Zorin-Brandt recordings and hold the station while Jackal trucks come up the mountain roads (the
## upload stalls whenever they reach the uplink hut). Then blow the transmitter so the call can't be
## traced, and get clear down the goat trail.

const START := Vector3(-170, 0, 160)
const PEAK := Vector3(0, 0, 0)
const HUT := Vector3(-6, 0, 4)            # uplink hut with the console
const DISH := Vector3(10, 0, -8)
const MAST := Vector3(-14, 0, -14)
const EXIT := Vector3(-150, 0, -150)
const PEAK_H := 46.0
const UPLOAD_TIME := 140.0
const WAVE_ROADS := [
	[Vector3(90, 0, 170), Vector3(70, 0, 110), Vector3(30, 0, 50), Vector3(8, 0, 18)],
	[Vector3(180, 0, -50), Vector3(120, 0, -35), Vector3(50, 0, -10), Vector3(12, 0, 2)],
	[Vector3(-70, 0, 190), Vector3(-80, 0, 120), Vector3(-30, 0, 40), Vector3(-8, 0, 14)],
]

var console
var uploading := false
var upload := 0.0
var uploaded := false
var stalled := false
var stall_said := 0.0
var wave := 0
var half_said := false
var planted := false
var blown := false
var reached := false
var dish_head: Node3D


func _build_level() -> void:
	map_center = Vector3(0, 0, 0)
	map_size = 560.0
	atmosphere("belfast_sunset_puresky", Vector3(-8, 60, 0), Color(1.0, 0.62, 0.42), 1.1, Color(0.5, 0.48, 0.52), 0.0012, 0.9, 1.0)
	make_terrain({
		"amplitude": 9.0, "rim_start": 330.0, "rim_height": 80.0, "seed_value": 130,
		"layer_low": "dirt", "layer_mid": "rocky_terrain_02", "layer_rock": "rocky_terrain_02",
		"layer_high": "snow_02", "snow_line": 38.0,
		"patch_a": Color(0.5, 0.5, 0.4), "patch_b": Color(0.33, 0.33, 0.27),
		"flats": [
			{"pos": PEAK, "radius": 30.0, "blend": 26.0, "height": PEAK_H},
			{"pos": START, "radius": 14.0, "blend": 16.0, "height": 8.0},
			{"pos": EXIT, "radius": 16.0, "blend": 16.0, "height": 6.0},
		],
		"hills": [
			{"pos": PEAK, "radius": 170.0, "height": 40.0},
			{"pos": Vector3(-200, 0, -40), "radius": 90.0, "height": 22.0},
			{"pos": Vector3(200, 0, 160), "radius": 100.0, "height": 24.0},
		],
	})
	for r in WAVE_ROADS:
		road([r[0] * 1.8, r[0], r[1], r[2]], 5.0, "gravel")
	road([START, Vector3(-110, 0, 100), Vector3(-50, 0, 40), Vector3(-14, 0, 14)], 3.0, "dirt")
	road([Vector3(-20, 0, -10), Vector3(-80, 0, -70), EXIT], 2.5, "dirt")
	_station()
	var avoid := [[PEAK, 40.0], [START, 14.0], [EXIT, 16.0]]
	scatter("pine", 260, Vector3.ZERO, 420.0, avoid + [[PEAK, 95.0]], 0.0, "trunk", Vector2(0.7, 1.3))
	scatter("desert_rock3", 40, Vector3.ZERO, 300.0, avoid, 0.0, "box", Vector2(0.6, 1.6))
	scatter("rocks", 90, Vector3.ZERO, 420.0, avoid, 0.0, "none", Vector2(0.8, 2.6))
	grass(Color(0.2, 0.22, 0.1), Color(0.48, 0.46, 0.26), [[PEAK, 70.0]])
	_enemies()


func _station() -> void:
	fence([Vector3(-26, 0, -26), Vector3(26, 0, -26), Vector3(26, 0, 22), Vector3(-26, 0, 22), Vector3(-26, 0, -26)],
		[[Vector3(0, 0, 22), 8.0], [Vector3(26, 0, 0), 8.0], [Vector3(-26, 0, 8), 6.0], [Vector3(-26, 0, -12), 4.0]], 2.6)
	var hut := house(HUT, Vector3(8, 3.0, 6), [["s", 0.0, 1.6, 0.0, 2.2], ["e", 0.0, 1.6, 0.0, 2.2], ["w", 1.0, 1.4, 1.1, 2.0], ["n", 0.0, 2.0, 1.1, 2.0]], "concrete_layers_02", "flat")
	var fy := ground(HUT).y + 0.12
	place("table", HUT.x, HUT.z - 2.0, 0.0, "box", 0.12)
	for i in 2:
		place("server_rack", HUT.x - 3.2, HUT.z - 1.8 + i * 0.7, PI / 2.0, "box", 0.12)
	var scr := Vector3(HUT.x, fy + 0.79, HUT.z - 2.2)
	Geo.mesh_box(nav, Vector3(0.55, 0.36, 0.04), scr + Vector3(0, 0.22, -0.1), Fx.mats["screen"])
	Geo.mesh_box(nav, Vector3(0.45, 0.02, 0.16), scr + Vector3(0, 0.01, 0.12), Fx.mats["gun_metal"])
	console = interact(scr + Vector3(0, 0.2, 0.4), "Hold [E] to start the upload", "CONNECTING UPLINK...", 2.5, _on_upload, 1.8)
	console.enabled = false
	lamp_light(hut.global_position + Vector3(0, 2.6, 0), 1.4, 8.0)
	# satellite dish (procedural): pedestal, yoke, dish, feed horn
	var base := ground(DISH)
	var conc := Fx.pbr("concrete_layers_02", 0.3)
	var white := Fx.pbr("metal_plate", 0.4, Color(0.86, 0.86, 0.84))
	Geo.solid_box(nav, Vector3(4, 0.8, 4), base + Vector3(0, 0.4, 0), conc)
	Geo.solid_cyl(nav, 0.7, 4.5, base + Vector3(0, 3.05, 0), white)
	dish_head = Node3D.new()
	nav.add_child(dish_head)
	dish_head.position = base + Vector3(0, 5.5, 0)
	dish_head.rotation = Vector3(0.55, 2.4, 0)
	Geo.mesh_sphere(dish_head, 4.2, Vector3(0, 0, 0.9), white, Vector3(1, 1, 0.28), 24)
	Geo.mesh_cyl(dish_head, 0.08, 3.4, Vector3(0, 0, -1.8), Fx.mats["metal"], Vector3(PI / 2.0, 0, 0))
	Geo.mesh_box(dish_head, Vector3(0.4, 0.4, 0.6), Vector3(0, 0, -3.5), Fx.mats["metal"])
	interact(base + Vector3(0, 1.0, 2.6), "Hold [E] to plant C4 on the transmitter", "PLANTING C4...", 3.0, _on_c4, 2.6)
	place("radio_tower", MAST.x, MAST.z, 0.4, "trimesh", -1.72)
	place("gen_unit", HUT.x + 6.0, HUT.z - 1.0, PI / 2.0, "box", 0.0)
	place("generator", DISH.x - 6.0, DISH.z + 5.0, 0.0, "box")
	place("propane_tank", 16.0, 12.0, 0.4, "box")
	for p in [Vector3(-4, 0, 18), Vector3(6, 0, 18), Vector3(22, 0, -6), Vector3(22, 0, 6), Vector3(-20, 0, 0)]:
		place("sandbags", p.x, p.z, atan2(p.x, p.z), "box")
	place("ammo_crate", HUT.x + 4.5, HUT.z + 3.5, 0.3, "box")
	place("ammo_crate", HUT.x + 5.5, HUT.z + 3.6, 0.0, "box")
	pickup("ammo", ground(HUT + Vector3(4.6, 0, 4.6)), "m4", 120)
	pickup("ammo", ground(HUT + Vector3(5.8, 0, 4.6)), "ak", 90)
	pickup("medkit", ground(HUT + Vector3(2.5, 0, 0.5)) + Vector3(0, 0.12, 0))
	pickup("grenade", ground(HUT + Vector3(6.6, 0, 4.4)))
	for p in [Vector3(-16, 0, 16), Vector3(16, 0, -18)]:
		place("lamp", p.x, p.z, 0.0, "box")
		lamp_light(ground(p) + Vector3(0, 5.0, 0), 1.2, 15.0)
	alarm_panel(Vector3(-2, 0, 9))
	alarm.reinforcement_points = [ground(WAVE_ROADS[0][0]) + Vector3.UP, ground(WAVE_ROADS[1][0]) + Vector3.UP]


func _enemies() -> void:
	spawn_enemy(Vector3(-4, 0, 16), Vector3(-30, 0, 80))
	spawn_enemy(Vector3(6, 0, 16), Vector3(30, 0, 80))
	spawn_enemy(Vector3(20, 0, 0), Vector3(80, 0, 0))
	spawn_enemy(HUT + Vector3(1, 0, 0.5), HUT + Vector3(1, 0, 6))
	spawn_enemy(DISH + Vector3(-3, 0, 3), Vector3.ZERO, [DISH + Vector3(-3, 0, 3), MAST + Vector3(4, 0, 4), Vector3(18, 0, 14)])
	spawn_enemy(Vector3(-22, 0, -20), Vector3.ZERO, [Vector3(-22, 0, -20), Vector3(22, 0, -20), Vector3(22, 0, 18), Vector3(-22, 0, 18)])
	spawn_enemy(MAST + Vector3(2, 0, 2), MAST + Vector3(-20, 0, -20))
	spawn_enemy(Vector3(-50, 0, 40), Vector3.ZERO, [Vector3(-50, 0, 40), Vector3(-110, 0, 100), Vector3(-30, 0, 70)])
	spawn_enemy(Vector3(30, 0, 60), Vector3(60, 0, 140))
	spawn_enemy(Vector3(40, 0, 66), Vector3(60, 0, 140))
	spawn_enemy(Vector3(50, 0, -10), Vector3(150, 0, -40))
	spawn_enemy(Vector3(-80, 0, -70), Vector3(-150, 0, -150))


func start() -> void:
	player.give_loadout(["knife", "m9", "m4", "svd"], "svd")
	player.grenades = 3
	player.medkits = 2
	player.global_position = ground(START) + Vector3(0, 0.3, 0)
	player.look_at_point(ground(PEAK) + Vector3(0, 8, 0))
	player.controls_enabled = true
	step = 1
	save_checkpoint()
	say(["m13_intro_1", "m13_intro_2", "m13_intro_3"])
	objective("Clear the relay station on the summit", ground(HUT) + Vector3.UP * 3.0)


func _station_clear() -> bool:
	for e in get_tree().get_nodes_in_group("enemy"):
		if Vector2(e.global_position.x - PEAK.x, e.global_position.z - PEAK.z).length() < 30.0:
			return false
	return true


func _on_upload() -> void:
	if uploading or uploaded:
		return
	uploading = true
	console.enabled = false
	next_step(3)
	say(["m13_upload_start"])
	objective("Hold the station until the upload is complete", ground(HUT) + Vector3.UP * 3.0)
	_wave()


func _wave() -> void:
	var r: Array = WAVE_ROADS[wave % WAVE_ROADS.size()]
	var n := 3 + wave
	for i in n:
		var st: Vector3 = r[0] + Vector3((i % 3) * 3.0, 0, (i / 3) * 3.0)
		var e = spawn_enemy(st, r[3], [r[2], r[3] + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4)), HUT + Vector3(randf_range(-6, 6), 0, randf_range(5, 9))], false, ["wave"])
		e.alarm_patrol()
	if wave >= 1:
		say(["m13_wave"])
	wave += 1


func _on_c4() -> void:
	if not uploaded or planted:
		if not uploaded:
			hud.notify("NOT YET  -  THE UPLOAD MUST FINISH FIRST")
		return
	planted = true
	hud.notify("C4 PLANTED  -  GET CLEAR")
	say(["m13_c4"])
	plant_c4(ground(DISH) + Vector3(0, 1.0, 2.1), 25.0, _on_blown)
	next_step(5)
	objective("Get clear down the goat trail", ground(EXIT) + Vector3.UP * 2.0)


func _on_blown() -> void:
	blown = true
	for i in 4:
		var p: Vector3 = ground(DISH) + Vector3(randf_range(-3, 3), 2.0 + i * 1.2, randf_range(-3, 3))
		get_tree().create_timer(i * 0.3, false).timeout.connect(func(): Fx.explosion(p, 8.0, 140.0))
	var tw := create_tween()
	tw.tween_property(dish_head, "rotation:x", 1.5, 1.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(dish_head, "position:y", dish_head.position.y - 4.5, 1.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _step(delta: float) -> void:
	if step == 1 and _station_clear():
		next_step(2)
		console.enabled = true
		hud.notify("STATION CLEAR")
		objective("Start the upload in the uplink hut", console.global_position + Vector3.UP)
	if uploading and not uploaded:
		stalled = false
		for e in get_tree().get_nodes_in_group("enemy"):
			if e.global_position.distance_to(ground(HUT)) < 9.0:
				stalled = true
				break
		if not stalled:
			upload += delta
		elif t - stall_said > 20.0:
			stall_said = t
			hud.notify("UPLOAD STALLED  -  THEY'RE AT THE HUT")
		hud.set_timer(maxf(UPLOAD_TIME - upload, 0.0), "UPLOAD %d%%%s" % [int(upload / UPLOAD_TIME * 100.0), "  STALLED" if stalled else ""])
		if wave < 4 and upload > wave * 38.0:
			_wave()
		if not half_said and upload > UPLOAD_TIME * 0.5:
			half_said = true
			say(["m13_half"])
		if upload >= UPLOAD_TIME:
			uploaded = true
			uploading = false
			hud.set_timer(-1.0)
			next_step(4)
			say(["m13_done"])
			objective("Plant C4 on the transmitter dish", ground(DISH) + Vector3.UP * 3.0)
	if step == 5 and blown and not reached and Vector2(player.global_position.x - EXIT.x, player.global_position.z - EXIT.z).length() < 14.0:
		reached = true
		next_step(6, false)
		objective("Mission complete")
		hud.set_marker(null)
		say(["m13_end"], finish)
