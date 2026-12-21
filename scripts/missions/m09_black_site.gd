extends "res://scripts/missions/mission_base.gd"
## Mission 9: BLACK SITE - night, Morvan forest prison camp. Cut the generator (searchlights die),
## take the commandant's keycard, open the interrogation block, free Rauf and get both of you to Raven.

const START := Vector3(-210, 0, 130)
const GEN := Vector3(44, 0, -6)
const COMMANDANT := Vector3(30, 0, -30)
const BLOCK := Vector3(26, 0, 18)
const LZ := Vector3(-40, 0, 236)
const TOWERS := [Vector3(-56, 0, -41), Vector3(56, 0, -41), Vector3(56, 0, 41), Vector3(-56, 0, 41)]
const POWER_OFF_TIME := 180.0

var drop_heli
var block: Node3D
var block_door: Node3D
var cell_gate: Node3D
var rauf
var lights: Array = []          # every powered light in the camp
var searchlights: Array = []    # [pivot Node3D, SpotLight3D, sweep phase]
var power_on := true
var power_t := 0.0
var has_key := false
var door_open := false
var freed := false
var spotted_t := 0.0
var extraction_called := false


func _build_level() -> void:
	map_center = Vector3(-40, 0, 80)
	map_size = 520.0
	atmosphere("dikhololo_night", Vector3(-38, -40, 0), Color(0.6, 0.68, 1.0), 0.45, Color(0.07, 0.09, 0.13), 0.0018, 1.5, 1.3)
	make_terrain({
		"amplitude": 6.0, "rim_start": 330.0, "rim_height": 90.0, "seed_value": 99,
		"layer_low": "forrest_ground_01", "layer_mid": "dirt", "layer_rock": "rocky_terrain_02",
		"patch_a": Color(0.42, 0.46, 0.3), "patch_b": Color(0.22, 0.26, 0.16),
		"flats": [
			{"pos": Vector3(0, 0, 0), "radius": 70.0, "blend": 26.0, "height": 2.0},
			{"pos": LZ, "radius": 24.0, "blend": 16.0, "height": 3.0},
			{"pos": START, "radius": 16.0, "blend": 14.0, "height": 4.0},
		],
		"hills": [
			{"pos": Vector3(-160, 0, -80), "radius": 110.0, "height": 30.0},
			{"pos": Vector3(150, 0, 120), "radius": 100.0, "height": 26.0},
		],
	})
	road([Vector3(0, 0, 45), Vector3(10, 0, 120), Vector3(60, 0, 260), Vector3(80, 0, 440)], 5.0, "gravel")
	road([Vector3(-30, 0, 46), Vector3(-36, 0, 140), Vector3(-40, 0, 236)], 3.5, "dirt")
	_camp()
	var avoid := [[Vector3.ZERO, 76.0], [LZ, 28.0], [START, 18.0]]
	scatter("pine", 380, Vector3(-40, 0, 80), 430.0, avoid, 0.0, "trunk", Vector2(0.8, 1.35))
	scatter("rocks", 60, Vector3(-40, 0, 80), 420.0, avoid, 0.0, "none", Vector2(0.7, 2.0))
	grass(Color(0.1, 0.13, 0.07), Color(0.26, 0.32, 0.16), [[Vector3.ZERO, 66.0]])
	_enemies()


func _camp() -> void:
	fence([Vector3(-60, 0, -45), Vector3(60, 0, -45), Vector3(60, 0, 45), Vector3(-60, 0, 45), Vector3(-60, 0, -45)],
		[[Vector3(0, 0, 45), 9.0], [Vector3(-30, 0, 45), 3.0], [Vector3(-60, 0, 10), 3.0]], 3.2)
	place("guard_booth", 8.0, 48.0, PI, "trimesh")
	place("barrier", -2.0, 48.0, 0.0, "box")
	for tw in TOWERS:
		place("watchtower", tw.x, tw.z, 0.6, "trimesh")
		_searchlight(ground(tw) + Vector3(0, 9.6, 0), tw)
	# barracks, mess, commandant
	for z in [-26.0, 0.0, 26.0]:
		house(Vector3(-34, 0, z), Vector3(18, 3.0, 8), [["e", 0.0, 1.6, 0.0, 2.3], ["n", 4.0, 1.2, 1.1, 2.0], ["s", -4.0, 1.2, 1.1, 2.0]], "red_brick", "pitched")
	var hut := house(COMMANDANT, Vector3(10, 3.0, 7), [["w", 0.0, 1.6, 0.0, 2.3], ["s", 0.0, 1.4, 1.1, 2.0]], "painted_plaster_wall", "pitched")
	place("table", COMMANDANT.x + 2.0, COMMANDANT.z - 1.5, 0.0, "box", 0.12)
	place("chair", COMMANDANT.x + 2.0, COMMANDANT.z - 0.7, PI, "box", 0.12)
	var kp := ground(Vector3(COMMANDANT.x + 2.0, 0, COMMANDANT.z - 1.5)) + Vector3(0, 0.12 + 0.79, 0)
	var key := Models.make("keycard", false)
	add_child(key)
	key.position = kp
	interact(kp, "Hold [E] to take the commandant's keycard", "TAKING KEYCARD...", 1.0, _on_key.bind(key), 1.8)
	# interrogation block: concrete, one door on the west side, Rauf's cell at the back
	block = house(BLOCK, Vector3(14, 3.4, 10), [["w", 0.0, 3.0, 0.0, 2.6], ["n", -3.0, 1.0, 1.6, 2.2], ["s", 3.0, 1.0, 1.6, 2.2]], "concrete_layers_02", "flat")
	var wall_m := Fx.pbr("concrete_layers_02", 0.45)
	Geo.solid_box(block, Vector3(0.2, 3.4, 3.4), Vector3(2.0, 1.7, -3.3), wall_m)
	Geo.solid_box(block, Vector3(0.2, 3.4, 3.4), Vector3(2.0, 1.7, 3.3), wall_m)
	place("chair", BLOCK.x - 2.0, BLOCK.z, PI / 2.0, "box", 0.12)
	for lp in [Vector3(-3.5, 3.0, 0.0), Vector3(4.5, 3.0, 0.0)]:
		var bl := lamp_light(block.global_transform * lp, 1.4, 8.0)
		bl.light_color = Color(0.85, 0.95, 1.0)
	place("table", BLOCK.x - 3.4, BLOCK.z, 0.0, "box", 0.12)
	# generator + fuel
	if Models.has("generator"):
		place("generator", GEN.x, GEN.z, PI / 2.0, "box")
	for i in 4:
		place("barrel", GEN.x + 3.0, GEN.z - 1.5 + i * 0.8, 0.0, "box")
	interact(ground(GEN) + Vector3(-2.2, 1.0, 0), "Hold [E] to sabotage the generator", "CUTTING THE FUEL LINE...", 2.5, _on_generator, 2.4)
	# camp lights (all on the generator)
	for p in [Vector3(-20, 0, -14), Vector3(-20, 0, 14), Vector3(10, 0, 0), Vector3(14, 0, 30), Vector3(14, 0, -30), Vector3(0, 0, 40)]:
		place("lamp", p.x, p.z, 0.0, "box")
		lights.append(lamp_light(ground(p) + Vector3(0, 5.2, 0), 2.6, 22.0))
	place("ural", 10.0, 30.0, PI / 2.0, "box")
	place("jeep", -10.0, 34.0, 0.3, "box")
	place("tent", 8.0, -20.0, 0.2, "box")
	place("crates", 0.0, -36.0, 0.0, "box")
	pickup("medkit", ground(Vector3(-34, 0, -26)))
	pickup("grenade", ground(Vector3(-32, 0, 0)))
	alarm_panel(Vector3(-24, 0, 6))
	alarm_panel(Vector3(18, 0, -10))
	security_camera(Vector3(17, 0, 26), -PI * 0.6, 3.2)
	alarm.reinforcement_points = [ground(Vector3(60, 0, 260)) + Vector3.UP]
	if Models.has("barracks"):
		pass


func _searchlight(top: Vector3, tower: Vector3) -> void:
	var pivot := Node3D.new()
	add_child(pivot)
	pivot.global_position = top
	if Models.has("spotlight"):
		var m := Models.make("spotlight")
		pivot.add_child(m)
		m.rotation.x = -0.3
	var sl := SpotLight3D.new()
	sl.light_color = Color(1.0, 0.97, 0.88)
	sl.light_energy = 14.0
	sl.spot_range = 90.0
	sl.spot_angle = 11.0
	sl.shadow_enabled = true
	pivot.add_child(sl)
	sl.position = Vector3(0, 1.0, 0)
	sl.rotation.x = -0.42
	var to_center := Vector3.ZERO - tower
	pivot.rotation.y = atan2(-to_center.x, -to_center.z)
	searchlights.append([pivot, sl, randf() * TAU, pivot.rotation.y])
	lights.append(sl)


func _enemies() -> void:
	for tw in TOWERS:
		spawn_enemy(ground(tw) + Vector3(0, 9.0, 0), Vector3.ZERO, [], true)
	spawn_enemy(Vector3(4, 0, 48), Vector3(0, 0, 90))
	spawn_enemy(Vector3(-4, 0, 48), Vector3(0, 0, 90))
	spawn_enemy(Vector3(-52, 0, -36), Vector3.ZERO, [Vector3(-52, 0, -36), Vector3(52, 0, -36), Vector3(52, 0, 36), Vector3(-52, 0, 36)])
	spawn_enemy(Vector3(-20, 0, -10), Vector3.ZERO, [Vector3(-20, 0, -10), Vector3(-20, 0, 20), Vector3(10, 0, 20)])
	spawn_enemy(Vector3(-34, 0, -20), Vector3(-34, 0, -10))
	spawn_enemy(Vector3(-28, 0, 6), Vector3(-10, 0, 6))
	spawn_enemy(Vector3(-34, 0, 30), Vector3(-20, 0, 30))
	spawn_enemy(COMMANDANT + Vector3(-1, 0, 1), COMMANDANT + Vector3(-10, 0, 1))
	spawn_enemy(COMMANDANT + Vector3(-8, 0, 6), Vector3.ZERO, [COMMANDANT + Vector3(-8, 0, 6), COMMANDANT + Vector3(-8, 0, -10)])
	spawn_enemy(BLOCK + Vector3(-9, 0, 2), BLOCK + Vector3(-20, 0, 2))
	spawn_enemy(BLOCK + Vector3(-3, 0, -1), BLOCK + Vector3(2, 0, -1))
	spawn_enemy(GEN + Vector3(-4, 0, 5), GEN + Vector3(-20, 0, 5))
	spawn_enemy(Vector3(-100, 0, 60), Vector3.ZERO, [Vector3(-100, 0, 60), Vector3(-60, 0, 120), Vector3(-130, 0, 20)])
	spawn_enemy(Vector3(-36, 0, 150), Vector3.ZERO, [Vector3(-36, 0, 150), Vector3(-30, 0, 80)])
	spawn_enemy(LZ + Vector3(10, 0, -10), LZ + Vector3(0, 0, -40))


# ================================================================ flow

func start() -> void:
	player.give_loadout(["knife", "m9", "m4", "svd"], "m9")
	player.grenades = 2
	player.medkits = 3
	player.global_position = ground(START) + Vector3(0, 0.3, 0)
	player.set_yaw(-2.2)
	player.controls_enabled = true
	drop_heli = HeliScript.new()
	actors.add_child(drop_heli)
	drop_heli.global_position = ground(START) + Vector3(-12, 0.1, 10)
	drop_heli.rotation.y = 0.5
	drop_heli.take_off(ground(START) + Vector3(-200, 120, 160), 16.0)
	get_tree().create_timer(18.0, false).timeout.connect(drop_heli.queue_free)
	# the block's steel door and Rauf's cell gate (outside the navmesh bake)
	block_door = StaticBody3D.new()
	actors.add_child(block_door)
	block_door.global_transform = block.global_transform * Transform3D(Basis(), Vector3(-7.0, 1.2, 0.0))
	Geo.solid_box(block_door, Vector3(0.14, 2.6, 3.0), Vector3.ZERO, Fx.pbr("metal_plate", 0.6, Color(0.4, 0.45, 0.42)))
	cell_gate = StaticBody3D.new()
	actors.add_child(cell_gate)
	cell_gate.global_transform = block.global_transform * Transform3D(Basis(), Vector3(2.0, 1.15, 0.0))
	Geo.solid_box(cell_gate, Vector3(0.06, 2.3, 3.2), Vector3.ZERO, Fx.mats["gun_metal"])
	for i in 16:
		Geo.mesh_box(cell_gate, Vector3(0.04, 2.3, 0.04), Vector3(-0.06, 0, -1.5 + i * 0.2), Fx.mats["metal"])
	rauf = spawn_ally("rauf", "RAUF", BLOCK + Vector3(4.6, 0, 0.5), false, 160.0, Color(0.72, 0.78, 0.66), "Lt. Rauf was killed.", false)
	rauf.rotation.y = PI / 2.0
	step = 1
	save_checkpoint()
	say(["m9_intro_1", "m9_intro_2", "m9_intro_3"])
	interact(block.global_transform * Vector3(-7.7, 1.1, 0.8), "Hold [E] to open the interrogation block", "UNLOCKING...", 1.5, _on_door, 1.8)
	interact(block.global_transform * Vector3(1.4, 1.1, 0.0), "Hold [E] to open Rauf's cell", "CUTTING THE LOCK...", 2.0, _on_cell, 1.8)
	_update_objective()


func _update_objective() -> void:
	if not has_key:
		var hint := "  (optional: cut the generator first)" if power_on else ""
		objective("Take the commandant's keycard" + hint, ground(COMMANDANT) + Vector3.UP * 2.0)
	elif not door_open:
		objective("Open the interrogation block", ground(BLOCK) + Vector3(-7.5, 2.0, 0.8))
	elif not freed:
		objective("Free Rauf", ground(BLOCK) + Vector3(2.0, 2.0, 0))
	else:
		objective("Get Rauf to Raven in the forest clearing", ground(LZ) + Vector3.UP * 2.0)


func _on_generator() -> void:
	_set_power(false)
	say(["m9_power", "m9_power_ok"])
	save_checkpoint()
	_update_objective()


func _set_power(on: bool) -> void:
	power_on = on
	power_t = POWER_OFF_TIME
	for l in lights:
		if is_instance_valid(l):
			l.visible = on
	if on:
		hud.notify("GENERATOR RESTARTED  -  SEARCHLIGHTS ARE BACK")
		for it in get_tree().get_nodes_in_group("interactable"):
			if it.prompt.begins_with("Hold [E] to sabotage"):
				it.enabled = true
	else:
		hud.notify("POWER CUT  -  SEARCHLIGHTS DOWN")


func _on_key(key: Node3D) -> void:
	has_key = true
	key.queue_free()
	hud.notify("COMMANDANT'S KEYCARD")
	say(["m9_key"])
	save_checkpoint()
	_update_objective()


func _on_door() -> void:
	if not has_key:
		hud.notify("LOCKED  -  YOU NEED THE COMMANDANT'S KEYCARD")
		get_tree().create_timer(0.6, false).timeout.connect(func():
			for it in get_tree().get_nodes_in_group("interactable"):
				if it.prompt.begins_with("Hold [E] to open the interrogation"):
					it.enabled = true)
		return
	door_open = true
	var tw := block_door.create_tween()
	tw.tween_property(block_door, "position", block_door.position + block.global_transform.basis.z * 3.1, 1.2).set_trans(Tween.TRANS_SINE)
	save_checkpoint()
	_update_objective()


func _on_cell() -> void:
	if not door_open:
		return
	freed = true
	var tw := cell_gate.create_tween()
	tw.tween_property(cell_gate, "position", cell_gate.position + Vector3.UP * 2.6, 1.4).set_trans(Tween.TRANS_SINE)
	rauf.arm()
	rauf.following = true
	say(["m9_cell_1", "m9_cell_2", "m9_cell_3", "m9_follow"])
	next_step(3)
	save_checkpoint()
	_update_objective()
	if not extraction_called:
		extraction_called = true
		call_extraction(LZ, ground(LZ) + Vector3(-200, 90, 220), PI * 0.2, "m9_raven")


func _step(delta: float) -> void:
	if not power_on:
		power_t -= delta
		if power_t <= 0.0:
			_set_power(true)
	# sweeping searchlights; a beam on Kade for over a second brings the alarm
	var lit := false
	for s in searchlights:
		var pivot: Node3D = s[0]
		pivot.rotation.y = s[3] + sin(t * 0.32 + s[2]) * 0.75
		if power_on and _in_beam(s[1]):
			lit = true
	if lit and not player.dead:
		spotted_t += delta
		if spotted_t > 1.2 and not alarm.raised:
			hud.notify("CAUGHT IN A SEARCHLIGHT")
			alarm.raise(player.global_position)
	else:
		spotted_t = maxf(spotted_t - delta, 0.0)


func _in_beam(sl: SpotLight3D) -> bool:
	var from := sl.global_position
	var to: Vector3 = player.get_eye_position()
	var d := from.distance_to(to)
	if d > sl.spot_range:
		return false
	var fwd := -sl.global_transform.basis.z
	if fwd.angle_to((to - from).normalized()) > deg_to_rad(sl.spot_angle):
		return false
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _board() -> void:
	if allies_near(heli.global_position, 16.0):
		say(["m9_end"])
	super._board()
