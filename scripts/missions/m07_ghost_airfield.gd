extends "res://scripts/missions/mission_base.gd"
## Mission 7: GHOST AIRFIELD - dusk. Rauf covers Kade from the north ridge with a sniper rifle.
## Blow both fuel depots, download the flight logs in the hangar office, return to the ridge.

const RIDGE := Vector3(0, 0, -300)
const START := Vector3(-40, 0, -292)
const FUEL_A := Vector3(140, 0, -100)
const FUEL_B := Vector3(178, 0, -100)
const OFFICE := Vector3(-8, 0, -100)
const TOWER := Vector3(40, 0, -92)

var rauf
var c4_a := false
var c4_b := false
var fuel_done := false
var logs_done := false
var exfil_said := false
var fires: Array = []


func _build_level() -> void:
	map_center = Vector3(0, 0, -110)
	map_size = 560.0
	atmosphere("belfast_sunset_puresky", Vector3(-8, -120, 0), Color(1.0, 0.62, 0.42), 1.4, Color(0.62, 0.52, 0.5), 0.0009, 1.0, 0.9)
	make_terrain({
		"amplitude": 4.0, "rim_start": 340.0, "rim_height": 90.0, "seed_value": 77,
		"layer_low": "dirt", "layer_mid": "gravel", "layer_rock": "rocky_terrain_02",
		"patch_a": Color(0.56, 0.52, 0.34), "patch_b": Color(0.34, 0.33, 0.22),
		"flats": [
			{"pos": Vector3(0, 0, -45), "radius": 250.0, "blend": 40.0, "height": 2.0},
			{"pos": RIDGE, "radius": 12.0, "blend": 18.0, "height": 34.0},
			{"pos": START, "radius": 10.0, "blend": 16.0, "height": 30.0},
		],
		"hills": [
			{"pos": RIDGE, "radius": 120.0, "height": 32.0},
			{"pos": Vector3(-120, 0, -300), "radius": 110.0, "height": 30.0},
			{"pos": Vector3(150, 0, -320), "radius": 120.0, "height": 36.0},
		],
	})
	# runway, apron and taxiways
	road([Vector3(-330, 0, 0), Vector3(330, 0, 0)], 30.0, "asphalt_02")
	road([Vector3(-160, 0, -52), Vector3(200, 0, -52)], 18.0, "asphalt_02")
	for x in [-100.0, 0.0, 100.0]:
		road([Vector3(x, 0, -52), Vector3(x, 0, -10)], 12.0, "asphalt_02")
	road([Vector3(-60, 0, -140), Vector3(-40, 0, -230), Vector3(-40, 0, -292)], 4.0, "gravel")
	_airfield()
	var avoid := [[Vector3(0, 0, -45), 255.0], [RIDGE, 16.0], [START, 14.0]]
	scatter("pine", 220, Vector3(0, 0, -110), 430.0, avoid, 0.0, "trunk", Vector2(0.7, 1.25))
	scatter("rocks", 70, Vector3(0, 0, -110), 420.0, avoid, 0.0, "none", Vector2(0.7, 2.2))
	grass(Color(0.26, 0.26, 0.12), Color(0.62, 0.58, 0.32), [[Vector3(0, 0, -20), 40.0]])
	_enemies()


func _airfield() -> void:
	fence([Vector3(-230, 0, -140), Vector3(230, 0, -140), Vector3(230, 0, 50), Vector3(-230, 0, 50), Vector3(-230, 0, -140)],
		[[Vector3(-60, 0, -140), 4.0], [Vector3(-230, 0, 0), 32.0], [Vector3(230, 0, 0), 32.0], [Vector3(120, 0, 50), 8.0]], 3.0)
	for c in [Vector3(-226, 0, -136), Vector3(226, 0, -136), Vector3(226, 0, 46), Vector3(-226, 0, 46)]:
		place("watchtower", c.x, c.z, 0.7, "trimesh")
	# hangars and aircraft
	place("hangar", -90.0, -100.0, 0.0, "trimesh")
	place("hangar", -55.0, -100.0, 0.0, "trimesh")
	place("mig23", -95.0, -62.0, PI, "box")
	place("mig23", -70.0, -62.0, PI, "box")
	place("mig23", -45.0, -64.0, PI + 0.1, "box")
	var c130 := place("c130", 95.0, -66.0, 0.0, "box", 6.15)
	c130.rotation.y = deg_to_rad(232.85) + PI / 2.0
	if Models.has("control_tower"):
		place("control_tower", TOWER.x, TOWER.z, 0.0, "trimesh")
	house(TOWER + Vector3(12, 0, 2), Vector3(12, 3.2, 8), [["s", 0.0, 1.6, 0.0, 2.3], ["w", 0.0, 1.4, 1.1, 2.1]], "concrete_layers_02", "flat")
	# hangar office with the flight logs
	var office := house(OFFICE, Vector3(12, 3.2, 9), [["s", -2.0, 1.8, 0.0, 2.3], ["e", 0.0, 1.4, 1.1, 2.1], ["w", 1.0, 1.6, 0.0, 2.3]], "concrete_layers_02", "flat")
	place("table", OFFICE.x + 3.0, OFFICE.z - 2.5, 0.0, "box", 0.12)
	place("chair", OFFICE.x + 3.0, OFFICE.z - 1.7, PI, "box", 0.12)
	place("ammo_crate", OFFICE.x - 4.0, OFFICE.z - 3.0, 0.0, "box", 0.12)
	var lp := ground(Vector3(OFFICE.x + 3.0, 0, OFFICE.z - 2.5)) + Vector3(0, 0.12 + 0.78, 0)
	Geo.mesh_box(nav, Vector3(0.38, 0.025, 0.27), lp + Vector3(0, 0.013, 0), Fx.mats["gun_metal"])
	Geo.mesh_box(nav, Vector3(0.38, 0.26, 0.015), lp + Vector3(0, 0.14, -0.14), Fx.mats["screen"], Vector3(-0.25, 0, 0))
	interact(lp, "Hold [E] to download the flight logs", "DOWNLOADING LOGS...", 4.0, _on_logs, 1.8)
	# fuel farm: two depots
	for base in [FUEL_A, FUEL_B]:
		for i in 3:
			place("chem_tank", base.x - 8.0 + i * 8.0, base.z, PI / 2.0, "box")
		place("sandbags", base.x, base.z + 9.0, 0.0, "box")
		for i in 4:
			place("barrel", base.x - 6.0 + i * 0.9, base.z + 5.5, 0.0, "box")
	interact(ground(FUEL_A) + Vector3(0, 1.0, 5.0), "Hold [E] to plant C4 on the fuel depot", "PLANTING C4...", 3.0, _on_c4.bind("a"), 2.6)
	interact(ground(FUEL_B) + Vector3(0, 1.0, 5.0), "Hold [E] to plant C4 on the fuel depot", "PLANTING C4...", 3.0, _on_c4.bind("b"), 2.6)
	# dressing
	place("ural", 60.0, -60.0, PI / 2.0, "box")
	place("ural", 150.0, -70.0, 0.2, "box")
	place("jeep", 20.0, -64.0, 1.6, "box")
	for p in [Vector3(-30, 0, -110), Vector3(20, 0, -110), Vector3(120, 0, -112)]:
		place("containers", p.x, p.z, 0.0, "box")
	for i in 6:
		place("crates", -20.0 + i * 3.0, -70.0, 0.2 * i, "box")
	for x in range(-200, 220, 40):
		place("lamp", float(x), -36.0, 0.0, "box")
		lamp_light(ground(Vector3(x, 0, -36)) + Vector3(0, 5.0, 0), 1.6, 18.0)
	house(Vector3(-150, 0, -110), Vector3(16, 3.0, 8), [["s", 0.0, 1.6, 0.0, 2.3], ["n", 3.0, 1.4, 1.1, 2.1]], "red_brick", "pitched")
	house(Vector3(-150, 0, -85), Vector3(16, 3.0, 8), [["n", 0.0, 1.6, 0.0, 2.3], ["s", 3.0, 1.4, 1.1, 2.1]], "red_brick", "pitched")
	pickup("medkit", ground(Vector3(-150, 0, -110)))
	pickup("medkit", ground(Vector3(40, 0, -80)))
	pickup("grenade", ground(Vector3(-148, 0, -85)))
	alarm_panel(Vector3(20, 0, -84))
	alarm_panel(Vector3(-120, 0, -96))
	security_camera(Vector3(-8, 0, -94), PI * 0.95, 3.4)
	security_camera(Vector3(150, 0, -84), PI * 0.75, 3.6)
	alarm.reinforcement_points = [ground(Vector3(-300, 0, 0)) + Vector3.UP, ground(Vector3(300, 0, 0)) + Vector3.UP]


func _enemies() -> void:
	for c in [Vector3(-226, 0, -136), Vector3(226, 0, -136), Vector3(226, 0, 46), Vector3(-226, 0, 46)]:
		spawn_enemy(ground(c) + Vector3(0, 9.0, 0), Vector3(0, 0, -50), [], true)
	# fuel farm
	spawn_enemy(FUEL_A + Vector3(-4, 0, 8), FUEL_A + Vector3(-4, 0, 30))
	spawn_enemy(FUEL_B + Vector3(4, 0, 8), FUEL_B + Vector3(4, 0, 30))
	spawn_enemy(FUEL_A + Vector3(18, 0, 14), Vector3.ZERO, [FUEL_A + Vector3(18, 0, 14), FUEL_A + Vector3(-20, 0, 14), FUEL_B + Vector3(20, 0, 14)])
	# hangars, office, tower
	spawn_enemy(Vector3(-90, 0, -80), Vector3(-90, 0, -40))
	spawn_enemy(Vector3(-55, 0, -82), Vector3(-55, 0, -40))
	spawn_enemy(OFFICE + Vector3(2, 0, 1), OFFICE + Vector3(2, 0, 20))
	spawn_enemy(OFFICE + Vector3(-3, 0, 7), Vector3.ZERO, [OFFICE + Vector3(-3, 0, 7), OFFICE + Vector3(25, 0, 7), OFFICE + Vector3(-25, 0, 7)])
	spawn_enemy(TOWER + Vector3(4, 0, 6), TOWER + Vector3(4, 0, 30))
	spawn_enemy(TOWER + Vector3(14, 0, 2), TOWER + Vector3(14, 0, 20))
	# apron and runway patrols
	spawn_enemy(Vector3(-120, 0, -45), Vector3.ZERO, [Vector3(-120, 0, -45), Vector3(120, 0, -45)])
	spawn_enemy(Vector3(100, 0, -55), Vector3.ZERO, [Vector3(100, 0, -55), Vector3(-60, 0, -55), Vector3(0, 0, -10)])
	spawn_enemy(Vector3(-150, 0, 6), Vector3.ZERO, [Vector3(-150, 0, 6), Vector3(150, 0, 6)])
	spawn_enemy(Vector3(95, 0, -50), Vector3(95, 0, -10))
	spawn_enemy(Vector3(-70, 0, -50), Vector3(-70, 0, -10))
	# barracks
	spawn_enemy(Vector3(-150, 0, -98), Vector3(-150, 0, -60))
	spawn_enemy(Vector3(-140, 0, -100), Vector3.ZERO, [Vector3(-140, 0, -100), Vector3(-200, 0, -100), Vector3(-200, 0, -60)])
	# north fence and the gap
	spawn_enemy(Vector3(-100, 0, -132), Vector3.ZERO, [Vector3(-100, 0, -132), Vector3(60, 0, -132)])
	spawn_enemy(Vector3(-62, 0, -128), Vector3(-62, 0, -160))


func start() -> void:
	player.give_loadout(["knife", "m9", "m4", "svd"], "m9")
	player.grenades = 2
	player.medkits = 2
	player.global_position = ground(START) + Vector3(0, 0.3, 0)
	player.set_yaw(PI * 0.9)
	player.controls_enabled = true
	rauf = SniperCoverScript.new()
	add_child(rauf)
	rauf.global_position = ground(RIDGE) + Vector3(0, 0.05, 6.0)
	rauf.rotation.y = PI    # faces +Z, down onto the airfield
	step = 1
	save_checkpoint()
	say(["m7_intro_1", "m7_intro_2", "m7_intro_3", "m7_intro_4"])
	_update_objective()


func _update_objective() -> void:
	if not fuel_done:
		var left := 2 - int(c4_a) - int(c4_b)
		var tgt := FUEL_A if not c4_a else FUEL_B
		objective("Plant C4 on the fuel depots (%d left)" % left, ground(tgt) + Vector3(0, 2.0, 5.0))
	elif not logs_done:
		objective("Download the flight logs in the hangar office", ground(OFFICE) + Vector3.UP * 2.0)
	else:
		objective("Return to Rauf on the north ridge", ground(RIDGE) + Vector3(0, 2.0, 6.0))


func _on_c4(which: String) -> void:
	if which == "a":
		c4_a = true
	else:
		c4_b = true
	say(["m7_c4_1" if not (c4_a and c4_b) else "m7_c4_2"])
	hud.notify("C4 PLANTED")
	if c4_a and c4_b:
		hud.notify("FUEL DEPOTS WILL BLOW IN 10 SECONDS")
		get_tree().create_timer(10.0, false).timeout.connect(_blow_fuel)
	save_checkpoint()
	_update_objective()


func _blow_fuel() -> void:
	fuel_done = true
	for base in [FUEL_A, FUEL_B]:
		for i in 3:
			var p: Vector3 = ground(base) + Vector3(-8.0 + i * 8.0, 3.0, 0)
			get_tree().create_timer(i * 0.35, false).timeout.connect(func(): Fx.explosion(p, 8.0, 120.0))
		var fire := OmniLight3D.new()
		fire.light_color = Color(1.0, 0.5, 0.15)
		fire.light_energy = 6.0
		fire.omni_range = 45.0
		add_child(fire)
		fire.global_position = ground(base) + Vector3(0, 6, 0)
		fires.append(fire)
		Fx.smoke_emitter(ground(base) + Vector3(0, 3, 0))
	alarm.raise(ground(FUEL_A))
	say(["m7_fuel_ok"])
	save_checkpoint()
	_update_objective()


func _on_logs() -> void:
	logs_done = true
	say(["m7_logs", "m7_logs_ok", "m7_exfil"])
	save_checkpoint()
	_update_objective()


func _step(_delta: float) -> void:
	for f in fires:
		f.light_energy = 5.0 + sin(t * 13.0 + f.global_position.x) * 1.5 + randf() * 0.8
	if fuel_done and logs_done and not done:
		if player.global_position.distance_to(ground(RIDGE) + Vector3(0, 0, 6)) < 10.0 and not exfil_said:
			exfil_said = true
			next_step(4, false)
			objective("Mission complete")
			hud.set_marker(null)
			say(["m7_end"], finish)
