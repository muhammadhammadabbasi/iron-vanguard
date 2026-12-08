extends "res://scripts/missions/mission_base.gd"
## Mission 5: IRON RAIL - night rail yard: find wagon VK-4417, plant a tracker on it,
## then get out through the east culvert before the train leaves and the yard locks down.

const START := Vector3(-60, 0, 190)
const EXIT := Vector3(118, 0, 34)
const SIGNAL := Vector3(-30, 0, -30)
const SHED := Vector3(40, 0, -30)
const TRACKS := [-12.0, 0.0, 12.0]
const TRAIN_Z := 0.0
const TARGET := "VK-4417"
const PLATES := ["VK-4402", "VK-4409", "VK-4411", "VK-4417", "VK-4420", "VK-4426"]
const LOCK_TIME := 110.0
const DEPART_DELAY := 18.0

var drop_heli
var train: Node3D
var wagons: Array = []
var target_wagon: Node3D
var found := false
var planted := false
var escaped := false
var lockdown := 0.0
var depart_t := 0.0
var train_moving := false
var train_speed := 0.0
var hurry_said := false
var tracker_it: Area3D


func _build_level() -> void:
	map_center = Vector3(0, 0, 70)
	map_size = 520.0
	atmosphere("dikhololo_night", Vector3(-42, -60, 0), Color(0.62, 0.7, 1.0), 0.55, Color(0.09, 0.11, 0.16), 0.0016, 1.6, 1.25)
	make_terrain({
		"amplitude": 5.0, "rim_start": 320.0, "rim_height": 90.0, "seed_value": 55,
		"layer_low": "dirt", "layer_mid": "gravel", "layer_rock": "rocky_terrain_02",
		"patch_a": Color(0.42, 0.44, 0.32), "patch_b": Color(0.26, 0.28, 0.2),
		"flats": [
			{"pos": Vector3(0, 0, 0), "radius": 112.0, "blend": 30.0, "height": 2.0},
			{"pos": Vector3(-300, 0, 0), "radius": 190.0, "blend": 20.0, "height": 2.0},
			{"pos": Vector3(300, 0, 0), "radius": 190.0, "blend": 20.0, "height": 2.0},
			{"pos": START, "radius": 16.0, "blend": 14.0, "height": 4.0},
		],
		"hills": [
			{"pos": Vector3(-150, 0, 140), "radius": 90.0, "height": 26.0},
			{"pos": Vector3(150, 0, 150), "radius": 100.0, "height": 30.0},
			{"pos": Vector3(0, 0, -170), "radius": 120.0, "height": 34.0},
		],
	})
	road([Vector3(-60, 0, 440), Vector3(-56, 0, 200), Vector3(-30, 0, 110), Vector3(-20, 0, 46)], 6.0, "gravel")
	road([Vector3(-100, 0, 26), Vector3(100, 0, 26)], 6.0, "gravel")
	for z in TRACKS:
		road([Vector3(-440, 0, z), Vector3(440, 0, z)], 4.2, "gravel")
		_track(z, -440.0, 440.0)
	_yard()
	_build_train()
	var avoid := [[Vector3.ZERO, 120.0], [START, 20.0], [Vector3(-300, 0, 0), 60.0], [Vector3(300, 0, 0), 60.0]]
	scatter("pine", 260, Vector3(0, 0, 80), 420.0, avoid, 0.0, "trunk", Vector2(0.75, 1.3))
	scatter("rocks", 50, Vector3(0, 0, 80), 400.0, avoid, 0.0, "none", Vector2(0.7, 2.0))
	grass(Color(0.12, 0.15, 0.08), Color(0.32, 0.36, 0.2), [[Vector3.ZERO, 118.0]])
	_enemies()


# ---------------------------------------------------------------- rails

func _track(z: float, x0: float, x1: float) -> void:
	var y := h(0, z) + 0.02
	var steel: Material = Fx.mats["metal"]
	for side in [-0.72, 0.72]:
		Geo.mesh_box(nav, Vector3(x1 - x0, 0.16, 0.08), Vector3((x0 + x1) * 0.5, y + 0.25, z + side), steel)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.22, 0.17, 0.12)
	wood.roughness = 0.95
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(0.24, 0.14, 2.5)
	bm.material = wood
	mm.mesh = bm
	var n := int((x1 - x0) / 0.7)
	mm.instance_count = n
	for i in n:
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(x0 + i * 0.7, y + 0.1, z)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.visibility_range_end = 700.0
	nav.add_child(mi)


# ---------------------------------------------------------------- yard

func _yard() -> void:
	fence([Vector3(-110, 0, -42), Vector3(110, 0, -42), Vector3(110, 0, 44), Vector3(-110, 0, 44), Vector3(-110, 0, -42)],
		[[Vector3(-20, 0, 44), 9.0], [Vector3(-110, 0, -12), 4.0], [Vector3(-110, 0, 0), 4.0], [Vector3(-110, 0, 12), 4.0],
		 [Vector3(110, 0, -12), 4.0], [Vector3(110, 0, 0), 4.0], [Vector3(110, 0, 12), 4.0], [Vector3(110, 0, 34), 3.0]], 3.0)
	place("guard_booth", -11.0, 48.0, PI, "trimesh")
	place("barrier", -22.0, 47.0, 0.0, "box")
	place("barrier", -17.0, 47.0, 0.0, "box")
	# east culvert (the way out)
	var pipe := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.1
	cm.bottom_radius = 1.1
	cm.height = 6.0
	cm.material = Fx.pbr("concrete_layers_02", 0.5)
	pipe.mesh = cm
	nav.add_child(pipe)
	pipe.global_position = ground(EXIT) + Vector3(-8.0, 0.3, 0)
	pipe.rotation.z = PI / 2.0
	# signal tower + engine shed
	place("watchtower", SIGNAL.x, SIGNAL.z, 0.3, "trimesh")
	house(SHED, Vector3(34, 8.0, 14), [["w", 0.0, 6.0, 0.0, 6.0], ["e", 0.0, 6.0, 0.0, 6.0], ["s", 8.0, 2.0, 0.0, 2.4]], "factory_wall", "pitched")
	house(Vector3(-70, 0, 34), Vector3(12, 3.2, 7), [["n", 0.0, 1.4, 0.0, 2.2], ["e", 0.0, 1.4, 1.1, 2.1]], "red_brick", "pitched")
	place("table", -72.0, 35.0, 0.0, "box", 0.12)
	pickup("medkit", ground(Vector3(-68, 0, 33)))
	pickup("weapon", ground(Vector3(-66, 0, 35)), "svd", 10)
	if Models.has("water_tower"):
		place("water_tower", 80.0, -30.0, 0.0, "box")
	# freight standing on the other tracks
	for i in 5:
		_wagon(Vector3(-70.0 + i * 15.5, 0, -12.0), "flatcar" if i % 2 == 0 else "boxcar", "")
	for i in 4:
		_wagon(Vector3(20.0 + i * 15.5, 0, 12.0), "boxcar" if i % 2 == 0 else "flatcar", "")
	for p in [Vector3(-70, 0, -12), Vector3(-39, 0, -12), Vector3(-8, 0, -12), Vector3(51, 0, 12)]:
		place("containers", p.x, p.z, 0.0, "none", 1.4)
	for p in [Vector3(-60, 0, 30), Vector3(-30, 0, 32), Vector3(40, 0, 32), Vector3(70, 0, 30)]:
		place("containers", p.x, p.z, 0.0, "box")
	for p in [Vector3(-90, 0, 22), Vector3(-45, 0, -24), Vector3(0, 0, 22), Vector3(45, 0, 22), Vector3(90, 0, -24), Vector3(-90, 0, -24)]:
		place("lamp", p.x, p.z, 0.0, "box")
		lamp_light(ground(p) + Vector3(0, 5.2, 0), 3.2, 26.0)
	place("ural", -40.0, 36.0, 0.2, "box")
	place("jeep", 10.0, 34.0, 1.5, "box")
	place("crates", 26.0, 22.0, 0.1, "box")
	place("crates", -84.0, 30.0, 0.5, "box")
	for i in 6:
		place("barrel", -98.0 + (i % 3) * 0.8, 30.0 + (i / 3) * 0.8, 0.0, "box")
	place("sandbags", SIGNAL.x + 6.0, SIGNAL.z + 6.0, 0.2, "box")
	alarm_panel(Vector3(-62, 0, 30))
	alarm_panel(Vector3(30, 0, -22))
	security_camera(Vector3(-24, 0, 40), PI * 0.1, 4.2)
	security_camera(Vector3(60, 0, 20), PI * 0.6, 4.2)
	alarm.reinforcement_points = [ground(Vector3(-20, 0, 120)) + Vector3.UP, ground(Vector3(-200, 0, 0)) + Vector3.UP]


func _wagon(pos: Vector3, kind: String, plate: String, parent: Node = null) -> Node3D:
	var w: Node3D
	var y := h(pos.x, pos.z) + 0.25
	if Models.has(kind):
		w = Models.make_static(kind, "box")
	else:
		w = StaticBody3D.new()
		var steel := Fx.pbr("metal_plate", 0.4, Color(0.36, 0.22, 0.16) if kind == "boxcar" else Color(0.3, 0.3, 0.3))
		Geo.solid_box(w, Vector3(14.0, 3.6 if kind == "boxcar" else 0.6, 3.0), Vector3(0, 2.6 if kind == "boxcar" else 1.2, 0), steel)
		for wx in [-5.0, 5.0]:
			Geo.mesh_box(w, Vector3(2.0, 0.8, 2.6), Vector3(wx, 0.5, 0), Fx.mats["gun_metal"])
	(parent if parent != null else nav).add_child(w)
	w.global_position = Vector3(pos.x, y, pos.z)
	w.rotation.y = PI / 2.0 if Models.has(kind) and Models.aabb(kind).size.z > Models.aabb(kind).size.x else 0.0
	if plate != "":
		for side in [-1.0, 1.0]:
			var l := Label3D.new()
			l.text = plate
			l.font_size = 96
			l.pixel_size = 0.0045
			l.outline_size = 18
			l.modulate = Color(1.0, 0.92, 0.55)
			l.shaded = false
			l.no_depth_test = false
			w.add_child(l)
			l.global_position = Vector3(pos.x, y + 2.2, pos.z + side * 1.62)
			l.global_rotation = Vector3(0, 0.0 if side > 0.0 else PI, 0)
	return w


func _build_train() -> void:
	train = Node3D.new()
	nav.add_child(train)
	train.position = Vector3.ZERO
	var x := -58.0
	# locomotive at the east end (heads out east)
	var loco_pos := Vector3(x + (PLATES.size() - 1) * 15.5 + 16.6, 0, TRAIN_Z)
	if Models.has("locomotive"):
		var loco := Models.make_static("locomotive", "box")
		train.add_child(loco)
		loco.global_position = Vector3(loco_pos.x, h(loco_pos.x, TRAIN_Z) + 0.25, TRAIN_Z)
	else:
		var lb := StaticBody3D.new()
		train.add_child(lb)
		lb.global_position = Vector3(loco_pos.x, h(loco_pos.x, TRAIN_Z) + 0.25, TRAIN_Z)
		var body := Fx.pbr("metal_plate", 0.4, Color(0.18, 0.28, 0.22))
		Geo.solid_box(lb, Vector3(17.0, 2.6, 3.0), Vector3(0, 2.3, 0), body)
		Geo.solid_box(lb, Vector3(4.0, 1.4, 3.0), Vector3(6.5, 4.3, 0), body)
		Geo.mesh_box(lb, Vector3(0.05, 0.6, 2.2), Vector3(8.52, 4.4, 0), Fx.mats["screen"])
		for wx in [-6.0, -3.0, 3.0, 6.0]:
			Geo.mesh_box(lb, Vector3(1.6, 0.9, 2.6), Vector3(wx, 0.6, 0), Fx.mats["gun_metal"])
		var head := SpotLight3D.new()
		head.light_energy = 6.0
		head.spot_range = 60.0
		head.spot_angle = 22.0
		lb.add_child(head)
		head.position = Vector3(8.7, 3.4, 0)
		head.rotation.y = -PI / 2.0
	for i in PLATES.size():
		var w := _wagon(Vector3(x + i * 15.5, 0, TRAIN_Z), "boxcar", PLATES[i], train)
		wagons.append(w)
		if PLATES[i] == TARGET:
			target_wagon = w


func _enemies() -> void:
	spawn_enemy(Vector3(-15, 0, 48), Vector3(-20, 0, 90))
	spawn_enemy(Vector3(-25, 0, 48), Vector3(-20, 0, 90))
	spawn_enemy(ground(SIGNAL) + Vector3(0, 9.0, 0), Vector3(0, 0, 0), [], true)
	spawn_enemy(Vector3(-100, 0, 20), Vector3.ZERO, [Vector3(-100, 0, 20), Vector3(100, 0, 20), Vector3(100, 0, 38), Vector3(-100, 0, 38)])
	spawn_enemy(Vector3(-90, 0, -6), Vector3.ZERO, [Vector3(-90, 0, -6), Vector3(60, 0, -6)])
	spawn_enemy(Vector3(60, 0, 6), Vector3.ZERO, [Vector3(60, 0, 6), Vector3(-90, 0, 6)])
	spawn_enemy(Vector3(-100, 0, -30), Vector3.ZERO, [Vector3(-100, 0, -30), Vector3(100, 0, -30)])
	spawn_enemy(Vector3(-4, 0, 5), Vector3(-4, 0, 30))
	spawn_enemy(Vector3(-30, 0, -5), Vector3(-30, 0, -30))
	spawn_enemy(Vector3(SHED.x - 8, 0, SHED.z), Vector3(SHED.x - 20, 0, SHED.z + 20))
	spawn_enemy(Vector3(SHED.x + 6, 0, SHED.z + 2), Vector3(SHED.x, 0, SHED.z + 20))
	spawn_enemy(Vector3(-68, 0, 30), Vector3(-68, 0, 10))
	spawn_enemy(Vector3(-50, 0, 30), Vector3(-30, 0, 10))
	spawn_enemy(Vector3(42, 0, 30), Vector3(30, 0, 10))
	spawn_enemy(Vector3(80, 0, 30), Vector3(110, 0, 30))
	spawn_enemy(Vector3(100, 0, 20), Vector3(118, 0, 34))
	spawn_enemy(Vector3(-30, 0, 100), Vector3.ZERO, [Vector3(-30, 0, 100), Vector3(-56, 0, 180), Vector3(-20, 0, 60)])
	spawn_enemy(Vector3(30, 0, 80), Vector3(0, 0, 30))


# ================================================================ flow

func start() -> void:
	player.give_loadout(["knife", "m9", "m4", "svd"], "m9")
	player.grenades = 3
	player.medkits = 2
	player.global_position = ground(START) + Vector3(0, 0.3, 0)
	player.set_yaw(0.3)
	player.controls_enabled = true
	drop_heli = HeliScript.new()
	actors.add_child(drop_heli)
	drop_heli.global_position = ground(START) + Vector3(-12, 0.1, 10)
	drop_heli.rotation.y = 0.3
	drop_heli.take_off(ground(START) + Vector3(-220, 120, 160), 16.0)
	get_tree().create_timer(18.0, false).timeout.connect(drop_heli.queue_free)
	step = 1
	save_checkpoint()
	say(["m5_intro_1", "m5_intro_2", "m5_intro_3", "m5_floodlights"])
	tracker_it = interact(target_wagon.global_position + Vector3(0, 1.3, 1.9), "Hold [E] to plant the tracker on wagon " + TARGET, "PLANTING TRACKER...", 2.5, _on_tracker, 2.2)
	_update_objective()


func _update_objective() -> void:
	if not planted:
		objective("Find wagon %s and plant the tracker" % TARGET, ground(Vector3(0, 0, TRAIN_Z)) + Vector3.UP * 5.0)
	elif not escaped:
		objective("Get out through the east culvert before lockdown", ground(EXIT) + Vector3.UP * 1.5)


func _on_tracker() -> void:
	planted = true
	var blink := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.06
	sm.height = 0.12
	blink.mesh = sm
	blink.material_override = Fx.mats["red_dot"]
	target_wagon.add_child(blink)
	blink.global_position = tracker_it.global_position + Vector3(0, 0.2, 0.1)
	say(["m5_planted", "m5_planted_ok"])
	hud.notify("TRACKER PLANTED")
	next_step(2)
	_start_escape()
	_update_objective()


func _start_escape() -> void:
	lockdown = LOCK_TIME
	depart_t = DEPART_DELAY
	train_moving = false
	train_speed = 0.0
	train.position = Vector3.ZERO
	hurry_said = false


func respawn() -> void:
	super.respawn()
	if planted and not escaped:
		_start_escape()


func _step(delta: float) -> void:
	if not planted:
		if not found and player.global_position.distance_to(target_wagon.global_position) < 9.0:
			found = true
			say(["m5_found"])
		elif not found and player.mode == 0:
			for w in wagons:
				if w != target_wagon and not w.has_meta("checked") and player.global_position.distance_to(w.global_position) < 6.0:
					w.set_meta("checked", true)
					say(["m5_wrong"])
		return
	if escaped or player.dead:
		hud.set_timer(-1.0)
		return
	lockdown -= delta
	hud.set_timer(maxf(lockdown, 0.0), "LOCKDOWN")
	if not train_moving:
		depart_t -= delta
		if depart_t <= 0.0:
			train_moving = true
			say(["m5_train_go"])
			Sfx.play3d("alarm", train.global_position + Vector3(60, 3, 0), -10.0, 200.0, 0.0)
	else:
		train_speed = minf(train_speed + 1.1 * delta, 16.0)
		train.position.x += train_speed * delta
		if train.position.x > 700.0:
			train.visible = false
	if lockdown < 30.0 and not hurry_said:
		hurry_said = true
		say(["m5_hurry"])
	var p: Vector3 = player.global_position
	if Vector2(p.x - EXIT.x, p.z - EXIT.z).length() < 5.0 or p.x > EXIT.x + 2.0:
		escaped = true
		hud.set_timer(-1.0)
		objective("Mission complete")
		hud.set_marker(null)
		next_step(4, false)
		say(["m5_out", "m5_end"], finish)
	elif lockdown <= 0.0:
		hud.fail_reason = "The train left and the yard was locked down with you inside."
		hud.set_timer(-1.0)
		player._die()
