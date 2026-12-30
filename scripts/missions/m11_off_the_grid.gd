extends "res://scripts/missions/mission_base.gd"
## Mission 11: OFF THE GRID - hunted and alone, Kade raids a militia outpost for rifles, medicine and a
## satellite phone. Malik answers: suspended, helping in secret. Get clear to the river road.

const START := Vector3(-150, 0, 210)
const OUTPOST := Vector3(0, 0, 0)
const ARMOURY := Vector3(-18, 0, -14)
const MEDIC := Vector3(16, 0, 14)
const COMMS := Vector3(20, 0, -18)
const RIVER_ROAD := Vector3(120, 0, -300)

var has_rifles := false
var has_meds := false
var has_phone := false
var called := false
var reached := false


func _build_level() -> void:
	map_center = Vector3(0, 0, -30)
	map_size = 540.0
	atmosphere("kloofendal_48d_partly_cloudy_puresky", Vector3(-12, 40, 0), Color(1.0, 0.82, 0.62), 1.4, Color(0.66, 0.7, 0.76), 0.0011, 1.0, 0.92)
	make_terrain({
		"amplitude": 8.0, "rim_start": 340.0, "rim_height": 100.0, "seed_value": 111,
		"layer_low": "forrest_ground_01", "layer_mid": "dirt", "layer_rock": "rocky_terrain_02",
		"patch_a": Color(0.48, 0.54, 0.3), "patch_b": Color(0.25, 0.3, 0.17),
		"flats": [
			{"pos": OUTPOST, "radius": 48.0, "blend": 26.0, "height": 2.0},
			{"pos": START, "radius": 12.0, "blend": 14.0, "height": 18.0},
			{"pos": RIVER_ROAD, "radius": 20.0, "blend": 16.0, "height": 1.0},
		],
		"hills": [
			{"pos": Vector3(-140, 0, 190), "radius": 110.0, "height": 18.0},
			{"pos": Vector3(150, 0, 80), "radius": 110.0, "height": 30.0},
			{"pos": Vector3(-130, 0, -160), "radius": 100.0, "height": 28.0},
		],
	})
	road([Vector3(0, 0, 40), Vector3(-20, 0, 140), Vector3(-30, 0, 440)], 5.0, "gravel")
	road([Vector3(0, 0, -40), Vector3(40, 0, -150), Vector3(120, 0, -300), Vector3(300, 0, -340)], 5.0, "gravel")
	_outpost()
	var avoid := [[OUTPOST, 52.0], [START, 14.0], [RIVER_ROAD, 22.0]]
	scatter("pine", 380, Vector3(0, 0, -30), 430.0, avoid, 0.0, "trunk", Vector2(0.75, 1.35))
	scatter("rocks", 80, Vector3(0, 0, -30), 420.0, avoid, 0.0, "none", Vector2(0.7, 2.2))
	grass(Color(0.17, 0.21, 0.08), Color(0.46, 0.52, 0.24), [[OUTPOST, 44.0]])
	_enemies()


func _outpost() -> void:
	fence([Vector3(-36, 0, -32), Vector3(36, 0, -32), Vector3(36, 0, 34), Vector3(-36, 0, 34), Vector3(-36, 0, -32)],
		[[Vector3(0, 0, 34), 9.0], [Vector3(0, 0, -32), 9.0], [Vector3(-36, 0, 12), 3.0]], 3.0)
	place("watchtower", -32.0, 30.0, 0.5, "trimesh")
	place("watchtower", 32.0, -28.0, -2.4, "trimesh")
	place("guard_booth", 9.0, 37.0, PI, "trimesh")
	place("barrier", 0.0, 37.0, 0.0, "box")
	# armoury: a rifle rack inside
	house(ARMOURY, Vector3(10, 3.0, 7), [["s", 0.0, 2.2, 0.0, 2.3], ["e", 0.0, 1.3, 1.1, 2.0]], "red_brick", "pitched")
	var rack := ground(ARMOURY) + Vector3(0, 0.12, -3.0)
	Geo.solid_box(nav, Vector3(2.4, 1.6, 0.25), rack + Vector3(0, 0.8, 0), Fx.pbr("laminate_floor_02", 0.5, Color(0.55, 0.42, 0.3)))
	for i in 4:
		var g := Models.weapon("ak" if i % 2 == 0 else "m4", true)
		add_child(g)
		g.global_position = rack + Vector3(-0.9 + i * 0.6, 0.9, 0.2)
		g.rotation = Vector3(-PI / 2.0, 0, 0)
	interact(rack + Vector3(0, 1.0, 1.0), "Hold [E] to take rifles and ammunition", "TAKING WEAPONS...", 1.5, _on_rifles, 1.8)
	for i in 3:
		place("ammo_crate", ARMOURY.x - 3.0 + i * 1.4, ARMOURY.z + 1.6, 0.0, "box", 0.12)
	# medical tent
	place("tent", MEDIC.x, MEDIC.z, 0.3, "box")
	var med := ground(MEDIC) + Vector3(2.4, 0.5, 2.0)
	place("crates", MEDIC.x + 2.4, MEDIC.z + 2.0, 0.1, "box")
	interact(med + Vector3(0, 0.3, 0), "Hold [E] to take the medical supplies", "TAKING SUPPLIES...", 1.2, _on_meds, 1.8)
	# comms bunker with the satellite phone
	var comms := house(COMMS, Vector3(8, 2.8, 6), [["w", 0.0, 2.0, 0.0, 2.2], ["s", 0.0, 1.0, 1.4, 2.0]], "concrete_layers_02", "flat")
	place("table", COMMS.x + 1.5, COMMS.z - 1.2, 0.0, "box", 0.12)
	var pp := ground(Vector3(COMMS.x + 1.5, 0, COMMS.z - 1.2)) + Vector3(0, 0.12 + 0.79, 0)
	Geo.mesh_box(nav, Vector3(0.12, 0.05, 0.22), pp + Vector3(0, 0.03, 0), Fx.mats["gun_metal"])
	Geo.mesh_box(nav, Vector3(0.02, 0.18, 0.02), pp + Vector3(0.04, 0.12, -0.08), Fx.mats["gun_metal"])
	interact(pp, "Hold [E] to take the satellite phone", "TAKING THE PHONE...", 1.0, _on_phone, 1.8)
	lamp_light(comms.global_transform * Vector3(0, 2.4, 0), 1.2, 7.0)
	place("radio_tower", COMMS.x + 9.0, COMMS.z - 2.0, 0.0, "trimesh", -1.72)
	# the rest of the camp
	house(Vector3(-18, 0, 16), Vector3(14, 3.0, 7), [["e", 0.0, 1.6, 0.0, 2.3], ["n", 2.0, 1.2, 1.1, 2.0]], "red_brick", "pitched")
	place("ural", 6.0, 20.0, 0.3, "box")
	place("jeep", -6.0, -24.0, 1.7, "box")
	place("containers", 24.0, 0.0, PI / 2.0, "box")
	for i in 6:
		place("barrel", 4.0 + (i % 3) * 0.8, -4.0 + (i / 3) * 0.8, 0.0, "box")
	place("sandbags", -4.0, 30.0, 0.0, "box")
	place("crates", 0.0, 8.0, 0.6, "box")
	for p in [Vector3(-8, 0, 0), Vector3(12, 0, 2), Vector3(0, 0, 26)]:
		place("lamp", p.x, p.z, 0.0, "box")
		lamp_light(ground(p) + Vector3(0, 5.0, 0), 1.2, 15.0)
	alarm_panel(Vector3(-4, 0, -6))
	alarm_panel(Vector3(10, 0, 22))
	alarm.reinforcement_points = [ground(Vector3(-30, 0, 300)) + Vector3.UP, ground(Vector3(60, 0, -200)) + Vector3.UP]
	# what a man on the run finds in the woods
	pickup("medkit", ground(Vector3(-110, 0, 150)))


func _enemies() -> void:
	spawn_enemy(ground(Vector3(-32, 0, 30)) + Vector3(0, 9.0, 0), Vector3(-80, 0, 80), [], true)
	spawn_enemy(ground(Vector3(32, 0, -28)) + Vector3(0, 9.0, 0), Vector3(60, 0, -80), [], true)
	spawn_enemy(Vector3(4, 0, 38), Vector3(-10, 0, 90))
	spawn_enemy(Vector3(-5, 0, 38), Vector3(-10, 0, 90))
	spawn_enemy(Vector3(-30, 0, -26), Vector3.ZERO, [Vector3(-30, 0, -26), Vector3(30, 0, -26), Vector3(30, 0, 28), Vector3(-30, 0, 28)])
	spawn_enemy(ARMOURY + Vector3(2, 0, 2), ARMOURY + Vector3(2, 0, 14))
	spawn_enemy(ARMOURY + Vector3(-3, 0, 5), Vector3.ZERO, [ARMOURY + Vector3(-3, 0, 5), ARMOURY + Vector3(12, 0, 5)])
	spawn_enemy(MEDIC + Vector3(-3, 0, 0), MEDIC + Vector3(-10, 0, 0))
	spawn_enemy(COMMS + Vector3(-6, 0, 1), COMMS + Vector3(-18, 0, 1))
	spawn_enemy(COMMS + Vector3(1, 0, 0), COMMS + Vector3(-3, 0, 0))
	spawn_enemy(Vector3(-18, 0, 12), Vector3(-18, 0, 0))
	spawn_enemy(Vector3(-12, 0, 20), Vector3(-30, 0, 20))
	spawn_enemy(Vector3(6, 0, 2), Vector3.ZERO, [Vector3(6, 0, 2), Vector3(-10, 0, -10), Vector3(14, 0, -10)])
	spawn_enemy(Vector3(0, 0, -38), Vector3(20, 0, -100))
	spawn_enemy(Vector3(30, 0, -130), Vector3.ZERO, [Vector3(30, 0, -130), Vector3(90, 0, -240), Vector3(10, 0, -60)])
	spawn_enemy(Vector3(-60, 0, 110), Vector3.ZERO, [Vector3(-60, 0, 110), Vector3(-20, 0, 60), Vector3(-90, 0, 160)])
	spawn_enemy(RIVER_ROAD + Vector3(-8, 0, 6), RIVER_ROAD + Vector3(-40, 0, 40))
	spawn_enemy(RIVER_ROAD + Vector3(6, 0, -4), RIVER_ROAD + Vector3(40, 0, -10))


func start() -> void:
	player.inv.clear()
	player.give_loadout(["knife", "m9"], "m9")
	player.grenades = 0
	player.medkits = 0
	player.hp = 55.0
	player.global_position = ground(START) + Vector3(0, 0.3, 0)
	player.set_yaw(-2.6)
	player.controls_enabled = true
	step = 1
	save_checkpoint()
	say(["m11_intro_1", "m11_intro_2"])
	_update_objective()


func _update_objective() -> void:
	if not (has_rifles and has_meds and has_phone):
		var tasks := []
		if not has_rifles:
			tasks.append("rifles (armoury)")
		if not has_meds:
			tasks.append("medicine (tent)")
		if not has_phone:
			tasks.append("satellite phone (comms bunker)")
		var tgt := ARMOURY if not has_rifles else (MEDIC if not has_meds else COMMS)
		objective("Raid the outpost: " + ", ".join(tasks), ground(tgt) + Vector3.UP * 2.0)
	elif not reached:
		objective("Get clear of the outpost: reach the river road", ground(RIVER_ROAD) + Vector3.UP * 2.0)


func _on_rifles() -> void:
	has_rifles = true
	player.give_loadout(["m4", "ak"], "m4")
	player.grenades = 2
	hud.notify("M4 AND AK-47 TAKEN")
	say(["m11_rifle"])
	save_checkpoint()
	_update_objective()


func _on_meds() -> void:
	has_meds = true
	player.medkits = 3
	player.hp = player.max_hp
	hud.notify("MEDICAL SUPPLIES  -  HEALTH RESTORED")
	say(["m11_food"])
	save_checkpoint()
	_update_objective()


func _on_phone() -> void:
	has_phone = true
	hud.notify("SATELLITE PHONE")
	say(["m11_phone"])
	save_checkpoint()
	_update_objective()


func _step(_delta: float) -> void:
	if has_rifles and has_meds and has_phone and not called:
		called = true
		next_step(2)
		say(["m11_call_1", "m11_call_2", "m11_call_3", "m11_call_4"])
		_update_objective()
	if called and not reached:
		if Vector2(player.global_position.x - RIVER_ROAD.x, player.global_position.z - RIVER_ROAD.z).length() < 14.0:
			reached = true
			next_step(4, false)
			objective("Mission complete")
			hud.set_marker(null)
			say(["m11_end"], finish)
