extends "res://scripts/missions/mission_base.gd"
## Mission 6: THE INFORMANT - Dravo village at dawn: take the cell keys from the police chief's office,
## free Nadia Varga from the police station and escort her alive to Raven at the old mill.

const START := Vector3(-60, 0, 250)
const STATION := Vector3(0, 0, 0)
const CHIEF := Vector3(24, 0, -14)
const MILL := Vector3(40, 0, -210)
const LZ := Vector3(18, 0, -196)

var drop_heli
var station: Node3D
var cell_door: Node3D
var nadia
var has_keys := false
var freed := false
var extraction_called := false


func _build_level() -> void:
	map_center = Vector3(0, 0, 10)
	map_size = 520.0
	atmosphere("kloofendal_48d_partly_cloudy_puresky", Vector3(-14, 60, 0), Color(1.0, 0.8, 0.6), 1.5, Color(0.7, 0.72, 0.78), 0.0009, 1.0, 0.92)
	make_terrain({
		"amplitude": 6.0, "rim_start": 330.0, "rim_height": 95.0, "seed_value": 66,
		"layer_low": "forrest_ground_01", "layer_mid": "dirt", "layer_rock": "rocky_terrain_02",
		"patch_a": Color(0.52, 0.56, 0.3), "patch_b": Color(0.28, 0.32, 0.18),
		"flats": [
			{"pos": Vector3(0, 0, 0), "radius": 75.0, "blend": 30.0, "height": 3.0},
			{"pos": START, "radius": 18.0, "blend": 16.0, "height": 4.0},
			{"pos": MILL, "radius": 30.0, "blend": 20.0, "height": 2.0},
		],
		"hills": [
			{"pos": Vector3(-160, 0, -40), "radius": 100.0, "height": 34.0},
			{"pos": Vector3(170, 0, 60), "radius": 110.0, "height": 30.0},
			{"pos": Vector3(-120, 0, -220), "radius": 90.0, "height": 26.0},
		],
	})
	road([Vector3(-60, 0, 440), Vector3(-56, 0, 260), Vector3(-30, 0, 140), Vector3(0, 0, 70), Vector3(0, 0, -70), Vector3(10, 0, -150), Vector3(40, 0, -210), Vector3(60, 0, -440)], 6.0, "gravel")
	road([Vector3(-70, 0, 6), Vector3(70, 0, 6)], 5.0, "gravel")
	_village()
	var avoid := [[Vector3.ZERO, 82.0], [START, 22.0], [MILL, 34.0]]
	scatter("pine", 280, Vector3(0, 0, 0), 420.0, avoid, 0.0, "trunk", Vector2(0.75, 1.3))
	scatter("rocks", 60, Vector3(0, 0, 0), 400.0, avoid, 0.0, "none", Vector2(0.6, 2.0))
	grass(Color(0.18, 0.22, 0.08), Color(0.5, 0.55, 0.24), [[Vector3.ZERO, 70.0]])
	_enemies()


func _village() -> void:
	# police station: front office + cell block at the back
	station = house(STATION, Vector3(16, 3.4, 12), [["s", 2.5, 2.2, 0.0, 2.4], ["s", -4.5, 1.6, 1.1, 2.1], ["e", 2.0, 1.4, 1.1, 2.1], ["w", 3.0, 2.2, 0.0, 2.4]], "painted_plaster_wall", "flat")
	# inner wall between office and cells, with a doorway
	var wall_m := Fx.pbr("painted_plaster_wall", 0.45, Color(0.78, 0.76, 0.7))
	for seg in [[-5.0, 6.0], [4.6, 6.8]]:
		Geo.solid_box(station, Vector3(seg[1], 3.4, 0.2), Vector3(seg[0], 1.7, -1.0), wall_m)
	# the cell (back left corner): walls now, the barred door is added after the navmesh bake
	Geo.solid_box(station, Vector3(0.2, 3.4, 1.6), Vector3(-2.6, 1.7, -5.2), wall_m)
	place("table", STATION.x + 6.0, STATION.z + 1.0, 0.0, "box", 0.12)
	place("chair", STATION.x + 6.0, STATION.z + 1.8, PI, "box", 0.12)
	place("ammo_crate", STATION.x + 6.5, STATION.z - 4.5, 0.0, "box", 0.12)
	pickup("medkit", ground(STATION + Vector3(6.0, 0, 4.5)))
	for lp in [Vector3(4, 2.9, 2.5), Vector3(-4, 2.9, 3.0), Vector3(3, 2.9, -3.5), Vector3(-5, 2.9, -3.5)]:
		var il := lamp_light(station.global_transform * lp, 1.3, 7.0)
		il.light_color = Color(1.0, 0.92, 0.75)
	# chief's office across the street
	var chief := house(CHIEF, Vector3(9, 3.0, 7), [["w", 0.0, 1.4, 0.0, 2.2], ["s", 0.0, 1.4, 1.1, 2.0]], "red_brick", "pitched")
	lamp_light(chief.global_transform * Vector3(0, 2.6, 0), 1.2, 7.0)
	place("table", CHIEF.x + 1.5, CHIEF.z - 1.5, 0.0, "box", 0.12)
	place("chair", CHIEF.x + 1.5, CHIEF.z - 0.7, PI, "box", 0.12)
	var kp := ground(Vector3(CHIEF.x + 1.5, 0, CHIEF.z - 1.5)) + Vector3(0, 0.12 + 0.79, 0)
	var keys := Models.make("keycard", false)
	add_child(keys)
	keys.position = kp
	interact(kp, "Hold [E] to take the cell keys", "TAKING KEYS...", 1.0, _on_keys.bind(keys), 1.8)
	# the rest of the village
	var homes := [
		[Vector3(-26, 0, 24), Vector3(9, 3.0, 7), "red_brick", 0.1], [Vector3(-28, 0, -20), Vector3(10, 3.0, 7), "painted_plaster_wall", -0.05],
		[Vector3(26, 0, 26), Vector3(8, 2.8, 7), "painted_plaster_wall", 0.2], [Vector3(-50, 0, 4), Vector3(9, 3.0, 8), "red_brick", PI / 2.0],
		[Vector3(50, 0, 30), Vector3(10, 3.0, 7), "red_brick", -0.15], [Vector3(-10, 0, 46), Vector3(8, 2.8, 6), "painted_plaster_wall", 0.0],
		[Vector3(12, 0, -44), Vector3(9, 3.0, 7), "red_brick", 0.3], [Vector3(-22, 0, -50), Vector3(8, 2.8, 7), "painted_plaster_wall", -0.2],
		[Vector3(46, 0, -30), Vector3(9, 3.0, 7), "painted_plaster_wall", 0.0],
	]
	for hs in homes:
		house(hs[0], hs[1], [["s", 0.0, 1.3, 0.0, 2.2], ["e", 0.0, 1.2, 1.1, 2.0], ["w", 0.0, 1.2, 1.1, 2.0]], hs[2], "pitched", hs[3])
	if Models.has("police_car"):
		place("police_car", 9.0, 9.5, PI / 2.0, "box")
		place("police_car", -9.0, 10.0, PI / 2.0 + 0.2, "box")
	place("ural", 30.0, 8.0, PI / 2.0, "box")
	place("jeep", -14.0, -30.0, 0.4, "box")
	place("barrier", -3.0, 66.0, 0.0, "box")
	place("barrier", 3.0, 66.0, 0.0, "box")
	place("guard_booth", 9.0, 68.0, PI, "trimesh")
	place("sandbags", -6.0, 70.0, 0.0, "box")
	for p in [Vector3(-14, 0, 6), Vector3(14, 0, 6), Vector3(0, 0, 30), Vector3(0, 0, -30)]:
		place("lamp", p.x, p.z, 0.0, "box")
		lamp_light(ground(p) + Vector3(0, 5.0, 0), 1.0, 14.0)
	for i in 5:
		place("barrel", 20.0 + i * 0.8, -4.0, 0.0, "box")
	place("crates", -18.0, 14.0, 0.3, "box")
	place("watchtower", 34.0, -60.0, 0.4, "trimesh")
	# the old mill (extraction)
	house(MILL + Vector3(16, 0, -8), Vector3(10, 5.0, 8), [["w", 0.0, 1.6, 0.0, 2.4]], "red_brick", "pitched")
	place("water_tower", MILL.x + 24.0, MILL.z + 8.0, 0.2, "box")
	alarm_panel(Vector3(5, 0, 8))
	alarm_panel(Vector3(-20, 0, -8))
	security_camera(Vector3(8, 0, 6.5), PI * 0.9, 3.4)
	alarm.reinforcement_points = [ground(Vector3(0, 0, 160)) + Vector3.UP, ground(Vector3(40, 0, -300)) + Vector3.UP]
	pickup("grenade", ground(Vector3(-26, 0, 24)))


func _enemies() -> void:
	# station
	spawn_enemy(STATION + Vector3(4, 0, 2), STATION + Vector3(4, 0, 20))
	spawn_enemy(STATION + Vector3(-4, 0, -4), STATION + Vector3(-1, 0, -4))
	spawn_enemy(STATION + Vector3(3, 0, 8), STATION + Vector3(3, 0, 30))
	spawn_enemy(STATION + Vector3(-6, 0, 8), Vector3.ZERO, [STATION + Vector3(-6, 0, 8), STATION + Vector3(-14, 0, -10), STATION + Vector3(12, 0, -10)])
	# chief's house
	spawn_enemy(CHIEF + Vector3(-1, 0, 1), CHIEF + Vector3(-10, 0, 1))
	spawn_enemy(CHIEF + Vector3(-7, 0, 4), CHIEF + Vector3(-20, 0, 10))
	# streets
	spawn_enemy(Vector3(-40, 0, 6), Vector3.ZERO, [Vector3(-40, 0, 6), Vector3(40, 0, 6)])
	spawn_enemy(Vector3(0, 0, 40), Vector3.ZERO, [Vector3(0, 0, 40), Vector3(0, 0, -40)])
	spawn_enemy(Vector3(-24, 0, -34), Vector3(-24, 0, 0))
	spawn_enemy(Vector3(30, 0, 16), Vector3(0, 0, 16))
	spawn_enemy(Vector3(46, 0, -16), Vector3.ZERO, [Vector3(46, 0, -16), Vector3(20, 0, -40), Vector3(46, 0, 14)])
	# north checkpoint
	spawn_enemy(Vector3(4, 0, 70), Vector3(0, 0, 110))
	spawn_enemy(Vector3(-5, 0, 70), Vector3(0, 0, 110))
	spawn_enemy(ground(Vector3(34, 0, -60)) + Vector3(0, 9.0, 0), Vector3(0, 0, 0), [], true)
	# the road to the mill
	spawn_enemy(Vector3(8, 0, -110), Vector3.ZERO, [Vector3(8, 0, -110), Vector3(30, 0, -170), Vector3(0, 0, -80)])
	spawn_enemy(Vector3(-10, 0, -130), Vector3(10, 0, -150))
	spawn_enemy(MILL + Vector3(6, 0, 4), MILL + Vector3(-10, 0, 30))
	spawn_enemy(MILL + Vector3(14, 0, -2), MILL + Vector3(30, 0, -10))
	spawn_enemy(Vector3(-40, 0, 120), Vector3.ZERO, [Vector3(-40, 0, 120), Vector3(-10, 0, 80), Vector3(-60, 0, 170)])


# ================================================================ flow

func start() -> void:
	player.give_loadout(["knife", "m9", "m4", "svd"], "m9")
	player.grenades = 2
	player.medkits = 2
	player.global_position = ground(START) + Vector3(0, 0.3, 0)
	player.set_yaw(-0.3)
	player.controls_enabled = true
	drop_heli = HeliScript.new()
	actors.add_child(drop_heli)
	drop_heli.global_position = ground(START) + Vector3(-12, 0.1, 10)
	drop_heli.rotation.y = -0.3
	drop_heli.take_off(ground(START) + Vector3(-220, 120, 160), 16.0)
	get_tree().create_timer(18.0, false).timeout.connect(drop_heli.queue_free)
	# barred cell door (built after the navmesh bake so the doorway stays walkable once it opens)
	cell_door = Node3D.new()
	actors.add_child(cell_door)      # not under the navigation root: it must not be baked into the navmesh
	cell_door.global_transform = station.global_transform * Transform3D(Basis(), Vector3(-2.6, 0.0, -1.1))
	var bars := StaticBody3D.new()
	cell_door.add_child(bars)
	Geo.solid_box(bars, Vector3(0.06, 2.3, 3.3), Vector3(0, 1.15, -1.65), Fx.mats["gun_metal"])
	for i in 19:
		Geo.mesh_box(bars, Vector3(0.04, 2.3, 0.04), Vector3(0.05, 1.15, -0.05 - i * 0.18), Fx.mats["metal"])
	# Nadia waits in her cell
	nadia = spawn_ally("nadia", "NADIA", STATION + Vector3(-5.5, 0, -3.8), false, 120.0, Color(0.95, 0.88, 0.85), "Nadia Varga was killed. The informant is lost.", false)
	nadia.rotation.y = -PI / 2.0
	step = 1
	save_checkpoint()
	say(["m6_intro_1", "m6_intro_2", "m6_intro_3", "m6_village"])
	interact(station.global_transform * Vector3(-2.0, 1.1, -2.75), "Hold [E] to unlock the cell", "UNLOCKING...", 1.5, _on_cell, 1.8)
	_update_objective()


func _update_objective() -> void:
	if not has_keys:
		objective("Take the cell keys from the police chief's office", ground(CHIEF) + Vector3.UP * 2.0)
	elif not freed:
		objective("Free Nadia from the cell in the police station", ground(STATION) + Vector3.UP * 2.0)
	else:
		objective("Escort Nadia to Raven at the old mill", ground(LZ) + Vector3.UP * 2.0)


func _on_keys(keys: Node3D) -> void:
	has_keys = true
	keys.queue_free()
	hud.notify("CELL KEYS")
	say(["m6_keys"])
	save_checkpoint()
	_update_objective()


func _on_cell() -> void:
	if not has_keys:
		hud.notify("LOCKED  -  THE KEYS ARE IN THE CHIEF'S OFFICE")
		get_tree().create_timer(0.6, false).timeout.connect(func():
			for it in get_tree().get_nodes_in_group("interactable"):
				if it.prompt.begins_with("Hold [E] to unlock the cell"):
					it.enabled = true)
		return
	freed = true
	var tw := cell_door.create_tween()
	tw.tween_property(cell_door, "rotation:y", cell_door.rotation.y + 1.6, 1.0).set_trans(Tween.TRANS_SINE)   # swings back into the cell
	nadia.following = true
	say(["m6_cell", "m6_nadia_1", "m6_nadia_2"])
	next_step(2)
	save_checkpoint()
	_update_objective()
	if not extraction_called:
		extraction_called = true
		call_extraction(LZ, ground(LZ) + Vector3(220, 90, -160), PI * 0.6, "m6_raven")


func _step(_delta: float) -> void:
	if nadia != null and not nadia.dead and freed and nadia.hp < nadia.max_hp * 0.5 and not has_meta("hurt_said"):
		set_meta("hurt_said", true)
		say(["m6_nadia_hurt"])


func _board() -> void:
	if allies_near(heli.global_position, 16.0):
		say(["m6_end_1", "m6_end_2"])
	super._board()
