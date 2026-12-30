extends "res://scripts/missions/mission_base.gd"
## Mission 14: CONVOY - the Sarn desert highway at midday. Clear the roadside post, mine the highway
## where it runs through the pass, and stop Zorin's missile convoy. Take the launch trigger case from
## the command truck and blow both launchers. Only two are here: the third has gone for the coast.

const START := Vector3(74, 0, -84)
const RIDGE := Vector3(40, 0, -62)
const MINE_A := Vector3(-6, 0, -1.8)
const MINE_B := Vector3(6, 0, 1.8)
const POST := Vector3(70, 0, 12)
const CONVOY_SPEED := 9.0
const GAP := 17.0
const ORDER := ["jeep", "launcher", "ural", "launcher", "jeep"]

var mines := 0
var convoy: Array = []
var convoy_x := -430.0
var convoy_on := false
var stopped := false
var escorts: Array = []
var trigger_it
var has_trigger := false
var c4_left := 2
var launchers_blown := 0
var over := false


func _build_level() -> void:
	map_center = Vector3(0, 0, 0)
	map_size = 700.0
	atmosphere("kloofendal_48d_partly_cloudy_puresky", Vector3(-62, 30, 0), Color(1.0, 0.9, 0.74), 1.7, Color(0.8, 0.72, 0.6), 0.0009, 1.1, 0.95)
	make_terrain({
		"size": 1000.0, "amplitude": 5.0, "rim_start": 440.0, "rim_height": 70.0, "seed_value": 140,
		"layer_low": "dirt", "layer_mid": "coast_sand_rocks_02", "layer_rock": "rocky_terrain_02",
		"tint": Color(1.3, 1.08, 0.78),
		"patch_a": Color(0.78, 0.64, 0.46), "patch_b": Color(0.66, 0.52, 0.38),
		"flats": [
			{"pos": Vector3(0, 0, 0), "radius": 30.0, "blend": 30.0, "height": 0.0},
			{"pos": Vector3(-300, 0, 0), "radius": 30.0, "blend": 40.0, "height": 0.0},
			{"pos": Vector3(300, 0, 0), "radius": 30.0, "blend": 40.0, "height": 0.0},
			{"pos": Vector3(-420, 0, 0), "radius": 30.0, "blend": 40.0, "height": 0.0},
			{"pos": RIDGE, "radius": 20.0, "blend": 18.0, "height": 22.0},
			{"pos": START, "radius": 8.0, "blend": 14.0, "height": 22.0},
			{"pos": POST, "radius": 18.0, "blend": 12.0, "height": 0.0},
		],
		"hills": [
			{"pos": Vector3(20, 0, -150), "radius": 110.0, "height": 24.0},
			{"pos": Vector3(-60, 0, 120), "radius": 100.0, "height": 26.0},
			{"pos": Vector3(200, 0, 140), "radius": 110.0, "height": 18.0},
			{"pos": Vector3(-260, 0, -150), "radius": 120.0, "height": 20.0},
		],
	})
	road([Vector3(-700, 0, 0), Vector3(-300, 0, 0), Vector3(0, 0, 0), Vector3(300, 0, 0), Vector3(700, 0, 0)], 9.0, "asphalt_02")
	road([START, RIDGE + Vector3(20, 0, 6), Vector3(30, 0, -30), Vector3(30, 0, -6)], 2.5, "dirt")
	_post()
	var avoid := [[Vector3(0, 0, 0), 14.0], [RIDGE, 24.0], [POST, 18.0], [START, 10.0]]
	var road_avoid := []
	for x in range(-700, 701, 25):
		road_avoid.append([Vector3(x, 0, 0), 16.0])
	scatter("desert_rock", 26, Vector3.ZERO, 520.0, avoid + road_avoid, 40.0, "box", Vector2(0.8, 2.2))
	scatter("desert_rock2", 46, Vector3.ZERO, 520.0, avoid + road_avoid, 12.0, "box", Vector2(0.7, 1.6))
	scatter("desert_rock3", 90, Vector3.ZERO, 500.0, avoid + road_avoid, 0.0, "box", Vector2(0.5, 1.4))
	# cover rocks on the ridge for the sniper position
	place("desert_rock3", RIDGE.x - 14.0, RIDGE.z + 12.0, 0.4, "box")
	place("desert_rock3", RIDGE.x - 22.0, RIDGE.z + 6.0, 2.0, "box")
	_enemies()


func _post() -> void:
	place("guard_booth", POST.x, POST.z, PI / 2.0, "trimesh")
	place("barrier", POST.x - 4.0, 2.2, 0.0, "box")
	place("sandbags", POST.x - 2.0, POST.z - 4.0, 0.0, "box")
	place("tent", POST.x + 9.0, POST.z + 6.0, 0.2, "box")
	place("jeep", POST.x + 4.0, POST.z + 16.0, 0.9, "box")
	place("barrel", POST.x + 2.0, POST.z + 3.0)
	place("barrel", POST.x + 2.8, POST.z + 3.2)
	place("metal_crate", POST.x + 5.0, POST.z - 2.0, 0.3)
	pickup("medkit", ground(POST + Vector3(8, 0, 4)))
	pickup("ammo", ground(POST + Vector3(7, 0, 6)), "svd", 20)
	alarm_panel(POST + Vector3(-1.5, 0, 3.0), PI / 2.0)
	alarm.reinforcement_points = [ground(Vector3(600, 0, 8)) + Vector3.UP, ground(Vector3(-400, 0, -60)) + Vector3.UP]
	for m in [MINE_A, MINE_B]:
		var it := interact(ground(m) + Vector3(0, 0.4, 0), "Hold [E] to plant a mine", "ARMING THE MINE...", 2.5, _on_mine.bind(m), 2.2)
		it.marker_offset = Vector3(0, 0.6, 0)


func _enemies() -> void:
	spawn_enemy(POST + Vector3(-3, 0, -2), Vector3(-40, 0, -2))
	spawn_enemy(POST + Vector3(-3, 0, 4), Vector3(-40, 0, 4))
	spawn_enemy(POST + Vector3(2, 0, 8), Vector3(POST.x, 0, 60))
	spawn_enemy(POST + Vector3(8, 0, 2), Vector3.ZERO, [POST + Vector3(8, 0, 2), Vector3(10, 0, 6), Vector3(-30, 0, 6)])
	spawn_enemy(POST + Vector3(12, 0, 8), Vector3(POST.x + 40, 0, 8))
	spawn_enemy(Vector3(-20, 0, -8), Vector3.ZERO, [Vector3(-20, 0, -8), Vector3(40, 0, -8), Vector3(40, 0, 10)])
	spawn_enemy(Vector3(-40, 0, 30), Vector3(-40, 0, 0), [], true)
	spawn_enemy(Vector3(10, 0, 40), Vector3(10, 0, 0))
	spawn_enemy(Vector3(-10, 0, 44), Vector3(10, 0, 0))
	spawn_enemy(Vector3(120, 0, -40), Vector3.ZERO, [Vector3(120, 0, -40), Vector3(60, 0, -30), Vector3(140, 0, -90)])
	spawn_enemy(Vector3(-120, 0, -30), Vector3.ZERO, [Vector3(-120, 0, -30), Vector3(-40, 0, -40), Vector3(-160, 0, -10)])
	spawn_enemy(Vector3(200, 0, 10), Vector3(300, 0, 0))


func start() -> void:
	player.give_loadout(["knife", "m9", "ak", "svd"], "svd")
	player.grenades = 4
	player.medkits = 2
	player.global_position = ground(START) + Vector3(0, 0.3, 0)
	player.look_at_point(Vector3(0, 2, 0))
	player.controls_enabled = true
	step = 1
	save_checkpoint()
	say(["m14_intro_1", "m14_intro_2", "m14_intro_3"])
	objective("Mine the highway in the pass", ground(MINE_A) + Vector3.UP * 2.0)


func _on_mine(at: Vector3) -> void:
	mines += 1
	var m := Geo.mesh_cyl(actors, 0.16, 0.07, ground(at) + Vector3(0, 0.035, 0), Fx.mats["gun_tan"])
	m.add_to_group("mine")
	hud.notify("MINE ARMED  (%d/2)" % mines)
	if mines >= 2:
		next_step(2)
		say(["m14_mines"])
		objective("Get clear of the road and wait for the convoy", ground(RIDGE) + Vector3.UP * 2.0)
		get_tree().create_timer(6.0, false).timeout.connect(_start_convoy)


func _start_convoy() -> void:
	if convoy_on:
		return
	convoy_on = true
	for id in ORDER:
		var v := Models.make_static(id, "box")
		actors.add_child(v)
		convoy.append(v)
	_place_convoy()
	say(["m14_coming"])
	next_step(3)
	objective("Stop the convoy", convoy[0].global_position + Vector3.UP * 3.0)


func _place_convoy() -> void:
	for i in convoy.size():
		var x := convoy_x - i * GAP
		var v: Node3D = convoy[i]
		v.global_position = Vector3(x, h(x, -1.8), -1.8)
		v.rotation.y = -PI / 2.0 if ORDER[i] != "launcher" else PI / 2.0


func _boom() -> void:
	stopped = true
	var lead: Node3D = convoy[0]
	Fx.explosion(lead.global_position + Vector3(0, 0.8, 0), 6.0, 120.0)
	Fx.smoke_emitter(lead.global_position + Vector3(0, 1.2, 0))
	var tw := create_tween()
	tw.tween_property(lead, "rotation:z", 0.35, 0.5)
	for m in get_tree().get_nodes_in_group("mine"):
		m.queue_free()
	say(["m14_boom"])
	# the escort bails out of the trucks and hunts for the ambusher
	for i in range(1, convoy.size()):
		var v: Node3D = convoy[i]
		for k in 2:
			var e = spawn_enemy(v.global_position + Vector3(randf_range(-3, 3), 0, 4.0 + k * 1.5), RIDGE, [], false, ["escort"])
			escorts.append(e)
			e.warned(player.global_position)
	# trigger case in the command truck, C4 points on the launchers
	var cmd: Node3D = convoy[2]
	trigger_it = interact(cmd.global_position + Vector3(-1.0, 1.2, 1.9), "Hold [E] to take the launch trigger case", "OPENING THE CAB...", 2.0, _on_trigger, 2.2)
	next_step(4)
	objective("Kill the escort and take the launch trigger", cmd.global_position + Vector3.UP * 3.0)


func _on_trigger() -> void:
	has_trigger = true
	hud.notify("LAUNCH TRIGGER CASE")
	say(["m14_trigger"])
	next_step(5)
	for i in [1, 3]:
		var v: Node3D = convoy[i]
		interact(v.global_position + Vector3(0, 1.0, 2.2), "Hold [E] to plant C4 on the launcher", "PLANTING C4...", 2.5, _on_c4.bind(v), 2.4)
	objective("Plant C4 on both launchers", convoy[1].global_position + Vector3.UP * 3.0)


func _on_c4(v: Node3D) -> void:
	c4_left -= 1
	hud.notify("C4 PLANTED")
	plant_c4(v.global_position + Vector3(0, 0.6, 1.9), 12.0 + c4_left * 4.0, _on_launcher_blown.bind(v))
	if c4_left == 0:
		objective("Get clear!", ground(RIDGE) + Vector3.UP * 2.0)
	else:
		objective("Plant C4 on the other launcher", convoy[3 if v == convoy[1] else 1].global_position + Vector3.UP * 3.0)


func _on_launcher_blown(v: Node3D) -> void:
	launchers_blown += 1
	for i in 3:
		var p: Vector3 = v.global_position + Vector3(randf_range(-3, 3), 1.5 + i, randf_range(-1, 1))
		get_tree().create_timer(i * 0.25, false).timeout.connect(func(): Fx.explosion(p, 7.0, 130.0))
	Fx.smoke_emitter(v.global_position + Vector3(0, 2.0, 0))
	var tw := create_tween()
	tw.tween_property(v, "rotation:x", 0.12, 0.4)
	if launchers_blown >= 2 and not over:
		over = true
		next_step(6, false)
		objective("Mission complete")
		hud.set_marker(null)
		say(["m14_count", "m14_end"], finish)


func _step(delta: float) -> void:
	if convoy_on and not stopped:
		convoy_x += CONVOY_SPEED * delta
		_place_convoy()
		if objective_marker != null:
			hud.set_marker(convoy[0].global_position + Vector3.UP * 3.0)
		if convoy_x >= MINE_A.x - 1.0:
			_boom()
	if step == 4 and trigger_it != null:
		var left := 0
		for e in escorts:
			if is_instance_valid(e) and e.is_in_group("enemy"):
				left += 1
		trigger_it.enabled = left <= 2
