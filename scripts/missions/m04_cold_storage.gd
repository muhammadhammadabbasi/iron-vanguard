extends "res://scripts/missions/mission_base.gd"
## Mission 4: COLD STORAGE - supply depot: take the quartermaster's keycard, get into the records office,
## photograph the warhead manifests, extract by helicopter.

const START := Vector3(-30, 0, 270)
const LZ := Vector3(20, 0, 160)
const GATE := Vector3(0, 0, 62)
const RECORDS := Vector3(4, 0, 0)
const QM := Vector3(-14, 0, -42)
const WH_NORTH := Vector3(-44, 0, -26)
const WH_EAST := Vector3(46, 0, -22)
const CONTAINERS := Vector3(-40, 0, 26)
const HOLE := Vector3(72, 0, 30)

var drop_heli
var records_node: Node3D
var door: StaticBody3D
var has_key := false
var door_open := false
var photos := 0
var photos_done := false
var extraction_called := false
var cameras: Array = []


func _build_level() -> void:
	map_center = Vector3(0, 0, 90)
	map_size = 500.0
	atmosphere("overcast_soil_puresky", Vector3(-38, 140, 0), Color(0.92, 0.94, 1.0), 1.15, Color(0.62, 0.66, 0.7), 0.0006, 1.0, 0.9)
	make_terrain({
		"amplitude": 6.0, "rim_start": 320.0, "rim_height": 100.0, "seed_value": 44,
		"layer_low": "dirt", "layer_mid": "gravel", "layer_rock": "rocky_terrain_02",
		"patch_a": Color(0.5, 0.52, 0.36), "patch_b": Color(0.3, 0.33, 0.22),
		"flats": [
			{"pos": Vector3(0, 0, 5), "radius": 92.0, "blend": 30.0, "height": 2.0},
			{"pos": LZ, "radius": 20.0, "blend": 16.0, "height": 2.5},
			{"pos": START, "radius": 16.0, "blend": 14.0, "height": 4.0},
		],
		"hills": [
			{"pos": Vector3(-170, 0, 120), "radius": 90.0, "height": 28.0},
			{"pos": Vector3(170, 0, 60), "radius": 100.0, "height": 32.0},
			{"pos": Vector3(60, 0, -180), "radius": 110.0, "height": 30.0},
			{"pos": Vector3(-120, 0, -170), "radius": 90.0, "height": 26.0},
		],
	})
	road([Vector3(-30, 0, 440), Vector3(-26, 0, 300), Vector3(-6, 0, 200), Vector3(0, 0, 120), Vector3(0, 0, 62), Vector3(0, 0, 30)], 7.0, "asphalt_02")
	road([Vector3(-60, 0, 30), Vector3(60, 0, 30)], 6.0, "asphalt_02")
	road([Vector3(0, 0, 30), Vector3(0, 0, -50), Vector3(-6, 0, -120), Vector3(-30, 0, -440)], 7.0, "asphalt_02")
	_depot()
	_bounds()
	var avoid := [[Vector3(0, 0, 5), 100.0], [LZ, 24.0], [START, 20.0]]
	scatter("pine", 260, Vector3(0, 0, 60), 420.0, avoid, 0.0, "trunk", Vector2(0.75, 1.3))
	scatter("rocks", 60, Vector3(0, 0, 60), 400.0, avoid, 0.0, "none", Vector2(0.7, 2.0))
	grass(Color(0.2, 0.23, 0.1), Color(0.5, 0.52, 0.28), [[Vector3(0, 0, 5), 95.0]])
	_enemies()


func _depot() -> void:
	fence([Vector3(-74, 0, -56), Vector3(74, 0, -56), Vector3(74, 0, 62), Vector3(-74, 0, 62), Vector3(-74, 0, -56)],
		[[GATE, 10.0], [HOLE, 3.0], [Vector3(0, 0, -56), 10.0]], 3.0)
	place("guard_booth", 9.0, 65.0, PI, "trimesh")
	place("barrier", -2.5, 66.0, 0.0, "box")
	place("barrier", 2.5, 66.0, 0.0, "box")
	place("sandbags", -8.0, 66.0, 0.0, "box")
	place("watchtower", -70.0, 58.0, 0.6, "trimesh")
	place("watchtower", 70.0, -52.0, -2.4, "trimesh")
	place("watchtower", -70.0, -52.0, 2.2, "trimesh")
	# two big warehouses
	house(WH_NORTH, Vector3(30, 7.5, 18), [["s", -6.0, 7.0, 0.0, 5.5], ["s", 8.0, 2.0, 0.0, 2.4], ["e", 0.0, 2.0, 0.0, 2.4], ["n", 4.0, 2.0, 0.0, 2.4]], "factory_wall", "pitched")
	house(WH_EAST, Vector3(26, 7.5, 18), [["s", 4.0, 7.0, 0.0, 5.5], ["w", 0.0, 2.0, 0.0, 2.4], ["n", -6.0, 2.0, 0.0, 2.4]], "factory_wall", "pitched")
	for i in 5:
		place("crates", WH_NORTH.x - 11.0 + i * 4.5, WH_NORTH.z - 5.5, 0.1 * i, "box", 0.12)
	for i in 4:
		place("ammo_crate", WH_NORTH.x - 10.0 + i * 3.0, WH_NORTH.z + 2.0, 0.3, "box", 0.12)
	for i in 4:
		place("crates", WH_EAST.x - 9.0 + i * 5.0, WH_EAST.z - 5.0, -0.2 * i, "box", 0.12)
	place("ural", WH_EAST.x + 6.0, WH_EAST.z + 2.0, PI / 2.0, "box", 0.12)
	if Models.has("forklift"):
		place("forklift", WH_NORTH.x + 6.0, WH_NORTH.z + 1.0, 0.6, "box", 0.12)
		place("forklift", -18.0, 40.0, -1.1, "box")
		place("forklift", 30.0, 8.0, 2.2, "box")
	pickup("weapon", ground(Vector3(WH_EAST.x - 8.0, 0, WH_EAST.z + 4.0)), "svd", 10)
	pickup("medkit", ground(Vector3(WH_NORTH.x + 10.0, 0, WH_NORTH.z + 3.0)))
	# container yard
	for row in 3:
		for col in 4:
			var c := CONTAINERS + Vector3(col * 7.5 - 11.0, 0, row * 9.0 - 9.0)
			place("containers", c.x, c.z, PI / 2.0 if (row + col) % 2 == 0 else 0.0, "box")
	for p in [Vector3(30, 0, 40), Vector3(42, 0, 40), Vector3(54, 0, 40)]:
		place("containers", p.x, p.z, 0.0, "box")
	# quartermaster's cabin (keycard)
	house(QM, Vector3(8, 3.0, 6), [["s", 0.0, 1.4, 0.0, 2.2], ["e", 0.0, 1.3, 1.0, 2.0], ["w", 0.0, 1.3, 1.0, 2.0]], "red_brick", "pitched")
	place("table", QM.x, QM.z - 1.2, 0.0, "box", 0.12)
	place("chair", QM.x, QM.z - 0.4, PI, "box", 0.12)
	var kp := ground(Vector3(QM.x, 0, QM.z - 1.2)) + Vector3(0, 0.12 + 0.79, 0)
	var key := Models.make("keycard", false)
	add_child(key)
	key.position = kp
	interact(kp, "Hold [E] to take the quartermaster's keycard", "TAKING KEYCARD...", 1.0, _on_key.bind(key), 1.8)
	# records office (locked)
	records_node = house(RECORDS, Vector3(12, 3.4, 9), [["s", 0.0, 1.4, 0.0, 2.2], ["e", 0.0, 1.4, 1.1, 2.1], ["w", 0.0, 1.4, 1.1, 2.1]], "concrete_layers_02", "flat")
	door = StaticBody3D.new()
	door.collision_layer = 1
	records_node.add_child(door)
	door.position = Vector3(0, 1.1, 4.5)
	Geo.solid_box(door, Vector3(1.45, 2.2, 0.12), Vector3.ZERO, Fx.pbr("metal_plate", 0.6, Color(0.45, 0.5, 0.48)))
	Geo.mesh_box(door, Vector3(0.18, 0.12, 0.05), Vector3(0.5, 0.0, 0.09), Fx.mats["red_dot"])
	place("table", RECORDS.x - 3.0, RECORDS.z - 2.0, 0.0, "box", 0.12)
	place("chair", RECORDS.x - 3.0, RECORDS.z - 1.2, PI, "box", 0.12)
	var cab := house_point(records_node, Vector3(4.8, 0, -3.4))
	Geo.solid_box(nav, Vector3(1.2, 1.8, 0.6), cab + Vector3(0, 1.0, 0), Fx.pbr("metal_plate", 0.5, Color(0.36, 0.42, 0.4)))
	var board := house_point(records_node, Vector3(0, 0, -4.3))
	Geo.mesh_box(nav, Vector3(2.4, 1.3, 0.05), board + Vector3(0, 1.7, 0), Fx.mats["concrete_dark"])
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color(0.86, 0.84, 0.76)
	paper.roughness = 0.9
	for i in 6:
		Geo.mesh_box(nav, Vector3(0.3, 0.4, 0.01), board + Vector3(-0.9 + (i % 3) * 0.9, 1.95 - (i / 3) * 0.55, 0.03), paper)
	# yard dressing
	for p in [Vector3(-20, 0, 30), Vector3(20, 0, 30), Vector3(0, 0, -20), Vector3(-40, 0, 4), Vector3(40, 0, 4), Vector3(0, 0, 52)]:
		place("lamp", p.x, p.z, 0.0, "box")
		lamp_light(ground(p) + Vector3(0, 5.0, 0), 1.2, 16.0)
	if Models.has("water_tower"):
		place("water_tower", 58.0, 50.0, 0.3, "box")
	place("ural", -6.0, 44.0, 0.1, "box")
	place("ural", 18.0, 18.0, -1.5, "box")
	place("jeep", 10.0, 52.0, 2.8, "box")
	for p in [Vector3(25, 0, -46), Vector3(29, 0, -46), Vector3(33, 0, -46)]:
		place("chem_tank", p.x, p.z, 0.0, "box")
	for i in 8:
		place("barrel", 14.0 + (i % 4) * 0.8, -12.0 + (i / 4) * 0.8, 0.0, "box")
	place("tent", -56.0, -8.0, 0.4, "box")
	place("tent", -58.0, 6.0, 0.1, "box")
	place("sandbags", 14.0, 4.0, 0.3, "box")
	place("crates", -12.0, 10.0, 0.4, "box")
	place("crates", 26.0, 26.0, -0.6, "box")
	alarm_panel(Vector3(-6, 0, 10))
	alarm_panel(Vector3(38, 0, -8))
	for spec in [[Vector3(-24, 0, 40), PI * 0.25], [Vector3(14, 0, 14), PI * 0.9], [Vector3(-30, 0, -14), -PI * 0.2]]:
		cameras.append(security_camera(spec[0], spec[1], 4.0))
	alarm.reinforcement_points = [ground(Vector3(0, 0, -200)) + Vector3.UP, ground(Vector3(-20, 0, 240)) + Vector3.UP]
	pickup("medkit", ground(Vector3(-56, 0, -2)))
	pickup("grenade", ground(Vector3(-54, 0, 8)))


func _bounds() -> void:
	# keep the player in the depot valley
	for spec in [[Vector3(-150, 100, 60), Vector3(2, 300, 600)], [Vector3(150, 100, 60), Vector3(2, 300, 600)]]:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		add_child(sb)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = spec[1]
		cs.shape = bs
		sb.add_child(cs)
		sb.position = spec[0]


func _enemies() -> void:
	# gate
	spawn_enemy(Vector3(5, 0, 66), Vector3(0, 0, 110))
	spawn_enemy(Vector3(-5, 0, 66), Vector3(0, 0, 110))
	spawn_enemy(Vector3(9, 0, 62), Vector3(-10, 0, 40))
	# towers
	spawn_enemy(ground(Vector3(-70, 0, 58)) + Vector3(0, 9.0, 0), Vector3(-20, 0, 20), [], true)
	spawn_enemy(ground(Vector3(70, 0, -52)) + Vector3(0, 9.0, 0), Vector3(20, 0, 0), [], true)
	spawn_enemy(ground(Vector3(-70, 0, -52)) + Vector3(0, 9.0, 0), Vector3(-20, 0, 0), [], true)
	# perimeter + yard patrols
	spawn_enemy(Vector3(-66, 0, 50), Vector3.ZERO, [Vector3(-66, 0, 50), Vector3(-66, 0, -48), Vector3(66, 0, -48), Vector3(66, 0, 50)])
	spawn_enemy(Vector3(30, 0, 30), Vector3.ZERO, [Vector3(30, 0, 30), Vector3(-30, 0, 30), Vector3(-30, 0, 4), Vector3(30, 0, 4)])
	spawn_enemy(Vector3(-50, 0, 18), Vector3.ZERO, [Vector3(-50, 0, 18), Vector3(-50, 0, 36), Vector3(-26, 0, 36), Vector3(-26, 0, 18)])
	spawn_enemy(Vector3(-36, 0, 22), Vector3(-36, 0, 40))
	# warehouses
	spawn_enemy(Vector3(WH_NORTH.x - 4, 0, WH_NORTH.z), Vector3(WH_NORTH.x - 4, 0, WH_NORTH.z + 20))
	spawn_enemy(Vector3(WH_NORTH.x + 8, 0, WH_NORTH.z + 12), Vector3.ZERO, [Vector3(WH_NORTH.x + 8, 0, WH_NORTH.z + 12), Vector3(WH_NORTH.x - 12, 0, WH_NORTH.z + 12)])
	spawn_enemy(Vector3(WH_EAST.x - 2, 0, WH_EAST.z + 2), Vector3(WH_EAST.x, 0, WH_EAST.z + 20))
	spawn_enemy(Vector3(WH_EAST.x - 10, 0, WH_EAST.z + 12), Vector3(0, 0, 0))
	# quartermaster + records office
	spawn_enemy(Vector3(QM.x + 1.5, 0, QM.z + 0.5), Vector3(QM.x, 0, QM.z + 10))
	spawn_enemy(Vector3(QM.x - 6, 0, QM.z + 6), Vector3.ZERO, [Vector3(QM.x - 6, 0, QM.z + 6), Vector3(QM.x + 10, 0, QM.z + 6)])
	spawn_enemy(Vector3(RECORDS.x + 2, 0, RECORDS.z + 7), Vector3(RECORDS.x, 0, RECORDS.z + 25))
	spawn_enemy(Vector3(RECORDS.x - 8, 0, RECORDS.z + 2), Vector3.ZERO, [Vector3(RECORDS.x - 8, 0, RECORDS.z + 2), Vector3(RECORDS.x - 8, 0, RECORDS.z - 10), Vector3(RECORDS.x + 10, 0, RECORDS.z - 10)])
	spawn_enemy(Vector3(16, 0, -10), Vector3(0, 0, 0))
	# outside: road + south field
	spawn_enemy(Vector3(0, 0, 110), Vector3.ZERO, [Vector3(0, 0, 110), Vector3(-8, 0, 190), Vector3(2, 0, 80)])
	spawn_enemy(Vector3(30, 0, 130), Vector3(0, 0, 100))
	spawn_enemy(Vector3(-40, 0, 110), Vector3.ZERO, [Vector3(-40, 0, 110), Vector3(-70, 0, 80), Vector3(-30, 0, 150)])


# ================================================================ flow

func start() -> void:
	player.give_loadout(["knife", "m9", "m4", "svd"], "m9")
	player.grenades = 2
	player.medkits = 2
	player.global_position = ground(START) + Vector3(0, 0.3, 0)
	player.set_yaw(-0.15)
	player.controls_enabled = true
	drop_heli = HeliScript.new()
	actors.add_child(drop_heli)
	drop_heli.global_position = ground(START) + Vector3(-14, 0.1, 8)
	drop_heli.rotation.y = -0.3
	drop_heli.take_off(ground(START) + Vector3(-200, 120, 160), 16.0)
	get_tree().create_timer(18.0, false).timeout.connect(drop_heli.queue_free)
	step = 1
	save_checkpoint()
	say(["m4_intro_1", "m4_intro_2", "m4_intro_3", "m4_cam_hint"])
	interact(ground(RECORDS) + Vector3(0.6, 1.1, 5.4), "Hold [E] to unlock the records office", "UNLOCKING...", 1.5, _on_door, 1.8)
	_update_objective()


func _update_objective() -> void:
	if not has_key:
		objective("Take the keycard from the quartermaster's cabin", ground(QM) + Vector3.UP * 2.0)
	elif not door_open:
		objective("Unlock the records office", ground(RECORDS) + Vector3(0, 2.0, 5.0))
	elif not photos_done:
		objective("Photograph the shipping manifests (%d/3)" % photos, ground(RECORDS) + Vector3.UP * 2.0)
	else:
		objective("Get to the extraction point", ground(LZ) + Vector3.UP * 2.0)


func _on_key(key: Node3D) -> void:
	has_key = true
	key.queue_free()
	hud.notify("QUARTERMASTER'S KEYCARD")
	say(["m4_key", "m4_key_ok"])
	save_checkpoint()
	_update_objective()


func _on_door() -> void:
	if not has_key:
		hud.notify("LOCKED  -  YOU NEED THE QUARTERMASTER'S KEYCARD")
		get_tree().create_timer(0.5, false).timeout.connect(_reenable("unlock the records office"))
		return
	door_open = true
	Sfx.play3d("ui_click", door.global_position, 0.0, 20.0, 0.0)
	var tw := door.create_tween()
	tw.tween_property(door, "position:x", door.position.x - 1.5, 1.2).set_trans(Tween.TRANS_SINE)
	say(["m4_door", "m4_door_ok"])
	var desk := ground(Vector3(RECORDS.x - 3.0, 0, RECORDS.z - 2.0)) + Vector3(0, 0.95, 0)
	var cab := house_point(records_node, Vector3(4.8, 1.2, -3.0))
	var board := house_point(records_node, Vector3(0, 1.6, -3.9))
	for spec in [[desk, "the manifest on the desk"], [cab, "the files in the cabinet"], [board, "the shipping board"]]:
		interact(spec[0], "Hold [E] to photograph " + spec[1], "PHOTOGRAPHING...", 1.5, _on_photo.bind(spec[0]), 1.6)
	save_checkpoint()
	_update_objective()


func _reenable(prefix: String) -> Callable:
	return func():
		for it in get_tree().get_nodes_in_group("interactable"):
			if it.prompt.contains(prefix):
				it.enabled = true


func _on_photo(at: Vector3) -> void:
	photos += 1
	var flash := OmniLight3D.new()
	flash.light_energy = 6.0
	flash.omni_range = 4.0
	add_child(flash)
	flash.global_position = at + Vector3.UP * 0.4
	var tw := flash.create_tween()
	tw.tween_property(flash, "light_energy", 0.0, 0.25)
	tw.tween_callback(flash.queue_free)
	Sfx.play("ui_click", -2.0, 0.0)
	hud.notify("MANIFEST PHOTOGRAPHED  %d/3" % photos)
	say(["m4_photo_%d" % photos])
	if photos >= 3:
		photos_done = true
		say(["m4_photos_ok"])
		save_checkpoint()
	_update_objective()


func _step(_delta: float) -> void:
	if photos_done and not extraction_called:
		extraction_called = true
		next_step(4)
		call_extraction(LZ, ground(LZ) + Vector3(220, 90, 200), PI * 0.7, "m4_raven")


func _board() -> void:
	say(["m4_end"])
	super._board()
