extends "res://scripts/missions/mission_base.gd"
## Mission 12: THE DAM - winter night at the Kraal hydroelectric dam, General Zorin's headquarters.
## Through the powerhouse turbine hall, take the keycard from the shift office, ride the service lift
## to the crest and copy Zorin's command computer: recorded calls between Zorin and Brandt. Rappel
## down the dam face and get out along the river.

const START := Vector3(150, 0, 330)
const HALL := Vector3(42, 0, 30)          # powerhouse turbine hall (on the dam's downstream apron)
const OFFICE := Vector3(8, 0, 42)
const LIFT := Vector3(24, 0, 12)          # service lift shaft against the dam face
const CONTROL := Vector3(38, 0, -6.0)     # control room on the crest
const ROPE := Vector3(66, 0, -4.2)
const EXIT := Vector3(30, 0, 300)
const DAM_OFF := -5.55                    # the scan's apron sits ~5.6 m above its lowest point
const APRON_Y := 0.25                     # floors built on the apron
const CREST_Y := 21.1                     # top of the crest walkway (a slab laid over the scan)
const LAKE_Y := 17.9
const FLAT_H := -0.3                      # terrain height around the dam

var has_card := false
var on_crest := false
var hacked := false
var down := false
var reached := false
var hall_said := false
var computer


func _build_level() -> void:
	map_center = Vector3(40, 0, 100)
	map_size = 620.0
	atmosphere("rogland_clear_night", Vector3(-35, 150, 0), Color(0.62, 0.7, 1.0), 0.5, Color(0.08, 0.1, 0.14), 0.0014, 1.6, 1.25)
	make_terrain({
		"amplitude": 6.0, "rim_start": 330.0, "rim_height": 110.0, "seed_value": 120,
		"layer_low": "dirt", "layer_mid": "rocky_terrain_02", "layer_rock": "rocky_terrain_02",
		"layer_high": "snow_02", "snow_line": 6.0,
		"patch_a": Color(0.62, 0.64, 0.66), "patch_b": Color(0.42, 0.44, 0.45),
		"flats": [
			{"pos": Vector3(20, 0, 30), "radius": 120.0, "blend": 40.0, "height": -0.3},
			{"pos": Vector3(0, 0, -260), "radius": 180.0, "blend": 60.0, "height": -0.3},
			{"pos": START, "radius": 14.0, "blend": 18.0, "height": 6.0},
			{"pos": EXIT, "radius": 22.0, "blend": 16.0, "height": 0.0},
		],
		"hills": [
			{"pos": Vector3(-150, 0, -10), "radius": 95.0, "height": 34.0},
			{"pos": Vector3(170, 0, -20), "radius": 95.0, "height": 36.0},
			{"pos": Vector3(-150, 0, 200), "radius": 110.0, "height": 28.0},
			{"pos": Vector3(230, 0, 200), "radius": 110.0, "height": 26.0},
		],
	})
	# the dam: a scanned concrete gravity dam, reservoir to the north (-Z), apron and powerhouse south
	place("dam", 0.0, 0.0, 0.0, "trimesh", DAM_OFF - h(0.0, 0.0))
	water(Vector3(0, LAKE_Y, -300), Vector2(620, 500), true)
	# the river below the spillway
	water(Vector3(-6, -0.35, 190), Vector2(16, 300), true)
	road([Vector3(70, 0, 20), Vector3(110, 0, 120), Vector3(150, 0, 330), Vector3(160, 0, 500)], 6.0, "asphalt_02")
	road([Vector3(30, 0, 50), Vector3(40, 0, 160), Vector3(30, 0, 300)], 4.0, "gravel")
	_powerhouse()
	_crest()
	var avoid := [[Vector3(20, 0, 30), 90.0], [START, 14.0], [EXIT, 20.0], [Vector3(0, 0, -260), 200.0]]
	scatter("pine", 300, Vector3(40, 0, 140), 420.0, avoid, 0.0, "trunk", Vector2(0.8, 1.4))
	scatter("rocks", 70, Vector3(40, 0, 140), 400.0, avoid, 0.0, "none", Vector2(0.8, 2.4))
	_enemies()


func _turbine(at: Vector3) -> void:
	var yel := Fx.pbr("metal_plate", 0.6, Color(0.85, 0.62, 0.12))
	var grey := Fx.pbr("metal_plate", 0.6, Color(0.5, 0.52, 0.54))
	Geo.solid_cyl(nav, 2.3, 2.6, at + Vector3(0, 1.3, 0), yel)
	Geo.mesh_cyl(nav, 1.6, 1.0, at + Vector3(0, 3.1, 0), grey, Vector3.ZERO, 1.1)
	Geo.mesh_cyl(nav, 0.5, 1.2, at + Vector3(0, 4.2, 0), grey)
	Geo.mesh_cyl(nav, 2.45, 0.25, at + Vector3(0, 2.62, 0), Fx.mats["metal"])
	for i in 8:
		var a := i * TAU / 8.0
		Geo.mesh_box(nav, Vector3(0.12, 2.2, 0.12), at + Vector3(cos(a) * 2.34, 1.2, sin(a) * 2.34), Fx.mats["metal"])
	# penstock pipe into the dam
	Geo.mesh_cyl(nav, 0.9, 9.0, at + Vector3(0, 1.0, -7.5), grey, Vector3(PI / 2.0, 0, 0))


func _powerhouse() -> void:
	var hall := house(HALL, Vector3(36, 9.0, 16), [["s", -10.0, 3.4, 0.0, 3.4], ["s", 10.0, 3.4, 0.0, 3.4], ["w", 0.0, 3.0, 0.0, 3.0],
		["e", 0.0, 3.0, 0.0, 3.0], ["s", 0.0, 8.0, 5.2, 7.2], ["n", -14.0, 3.0, 0.0, 3.0]], "factory_wall", "flat", 0.0, APRON_Y)
	for i in 3:
		_turbine(hall.global_position + Vector3(-11.0 + i * 11.0, 0.12, -1.0))
	for x in [-12.0, 0.0, 12.0]:
		lamp_light(hall.global_position + Vector3(x, 8.2, 0), 2.2, 16.0)
	# gantry walkway along the north wall
	Geo.solid_box(nav, Vector3(34, 0.15, 2.0), hall.global_position + Vector3(0, 4.2, -6.8), Fx.pbr("metal_grate_rusty", 0.5))
	for x in [-14.0, -4.0, 6.0, 14.0]:
		Geo.mesh_box(nav, Vector3(0.2, 4.2, 0.2), hall.global_position + Vector3(x, 2.1, -5.9), Fx.mats["metal"])
	for i in 4:
		place("locker", HALL.x + 15.0, HALL.z - 4.0 + i * 1.6, -PI / 2.0, "box", APRON_Y + 0.12 - FLAT_H)
	place("gen_unit", HALL.x - 15.5, HALL.z + 5.5, 0.0, "box", APRON_Y + 0.12 - FLAT_H)
	place("transformer", HALL.x + 19.5, HALL.z + 3.0, PI / 2.0, "box", APRON_Y - 0.1 - FLAT_H)
	place("transformer", HALL.x + 19.5, HALL.z - 3.0, PI / 2.0, "box", APRON_Y - 0.1 - FLAT_H)
	place("propane_tank", HALL.x - 22.0, HALL.z + 4.0, 0.0, "box", APRON_Y - 0.1 - FLAT_H)
	place("spool", HALL.x + 8.0, HALL.z + 11.0, 0.0, "box", APRON_Y - 0.1 - FLAT_H)
	place("pipes", HALL.x - 4.0, HALL.z + 11.0, 0.3, "box", APRON_Y - 0.1 - FLAT_H)
	place("ural", HALL.x + 4.0, HALL.z + 16.0, 1.6, "box", APRON_Y - 0.1 - FLAT_H)
	place("jeep", HALL.x - 14.0, HALL.z + 16.0, 1.4, "box", APRON_Y - 0.1 - FLAT_H)
	# shift office with the control room keycard
	var off := house(OFFICE, Vector3(8, 3.0, 6), [["e", 0.0, 1.4, 0.0, 2.2], ["s", 1.5, 1.4, 1.1, 2.0]], "concrete_layers_02", "flat", 0.0, APRON_Y + 0.25)
	place("table", OFFICE.x - 1.5, OFFICE.z - 1.6, 0.0, "box", APRON_Y + 0.37 - h(OFFICE.x, OFFICE.z))
	place("chair", OFFICE.x - 1.5, OFFICE.z - 0.8, PI, "box", APRON_Y + 0.37 - h(OFFICE.x, OFFICE.z))
	place("server_rack", OFFICE.x + 3.0, OFFICE.z - 2.4, 0.0, "box", APRON_Y + 0.37 - h(OFFICE.x, OFFICE.z))
	lamp_light(off.global_position + Vector3(0, 2.6, 0), 1.3, 8.0)
	var card_pos := Vector3(OFFICE.x - 1.5, APRON_Y + 0.37 + 0.8, OFFICE.z - 1.6)
	Geo.mesh_box(nav, Vector3(0.09, 0.01, 0.055), card_pos + Vector3(0, 0.01, 0), Fx.pbr("metal_plate", 0.5, Color(0.9, 0.85, 0.2)))
	interact(card_pos, "Hold [E] to take the control room keycard", "TAKING THE KEYCARD...", 0.8, _on_card, 1.8)
	# service lift shaft up the dam face
	var conc := Fx.pbr("concrete_layers_02", 0.25)
	var base := Vector3(LIFT.x, APRON_Y, LIFT.z)
	Geo.solid_box(nav, Vector3(5, CREST_Y - APRON_Y + 2.6, 5), base + Vector3(0, (CREST_Y - APRON_Y + 2.6) / 2.0, -1.0), conc)
	Geo.mesh_box(nav, Vector3(1.6, 2.4, 0.1), base + Vector3(0, 1.2, 1.56), Fx.mats["metal"])
	lamp_light(base + Vector3(0, 3.0, 2.4), 1.4, 9.0)
	var lift := interact(base + Vector3(0, 1.1, 2.0), "Hold [E] to call the service lift", "LIFT COMING DOWN...", 1.5, _on_lift, 2.0)
	lift.once = false
	for p in [Vector3(4, 0, 22), Vector3(64, 0, 44), Vector3(30, 0, 60)]:
		place("lamp", p.x, p.z, 0.0, "box", APRON_Y - 0.1 - FLAT_H)
		lamp_light(Vector3(p.x, APRON_Y + 5.0, p.z), 1.6, 18.0)
	security_camera(Vector3(HALL.x - 18.0, APRON_Y, HALL.z + 8.2), PI * 0.8, 7.5)
	security_camera(Vector3(LIFT.x + 2.6, APRON_Y, LIFT.z + 1.6), PI * 0.25, 4.0)
	alarm_panel(Vector3(HALL.x + 6.0, 0, HALL.z + 8.5))
	alarm_panel(Vector3(OFFICE.x + 4.2, 0, OFFICE.z + 4.0), PI / 2.0)
	alarm.reinforcement_points = [ground(Vector3(160, 0, 480)) + Vector3.UP, ground(Vector3(40, 0, 160)) + Vector3.UP]
	pickup("medkit", Vector3(HALL.x + 15.0, APRON_Y + 0.2, HALL.z + 5.0))
	pickup("ammo", Vector3(LIFT.x - 3.0, APRON_Y + 0.2, LIFT.z + 3.0), "m4", 60)


func _crest() -> void:
	# clean concrete walkway and parapets along the crest (the scan is rough up close)
	var conc := Fx.pbr("concrete_layers_02", 0.22)
	Geo.solid_box(nav, Vector3(146, 0.5, 5.4), Vector3(2, CREST_Y - 0.25, -6.0), conc)
	Geo.solid_box(nav, Vector3(146, 1.1, 0.4), Vector3(2, CREST_Y + 0.55, -8.5), conc)
	Geo.solid_box(nav, Vector3(146, 1.1, 0.4), Vector3(2, CREST_Y + 0.55, -3.5), conc)
	# control room on the crest, its windows over the frozen lake
	var room := house(CONTROL, Vector3(10, 3.2, 4.4), [["e", 0.0, 1.4, 0.0, 2.2], ["w", 0.0, 1.4, 0.0, 2.2],
		["n", -2.5, 2.0, 1.1, 2.4], ["n", 2.5, 2.0, 1.1, 2.4], ["s", 0.0, 3.0, 1.1, 2.4]], "painted_plaster_wall", "flat", 0.0, CREST_Y)
	var fy := CREST_Y + 0.12
	for i in 3:
		place("server_rack", CONTROL.x - 4.2, CONTROL.z - 1.4 + i * 0.7, PI / 2.0, "box", fy - h(CONTROL.x - 4.2, CONTROL.z))
	place("table", CONTROL.x + 1.0, CONTROL.z - 1.4, 0.0, "box", fy - h(CONTROL.x + 1.0, CONTROL.z - 1.4))
	var scr := Vector3(CONTROL.x + 1.0, fy + 0.79, CONTROL.z - 1.6)
	Geo.mesh_box(nav, Vector3(0.6, 0.38, 0.04), scr + Vector3(0, 0.24, -0.1), Fx.mats["screen"])
	Geo.mesh_box(nav, Vector3(0.5, 0.02, 0.18), scr + Vector3(0, 0.01, 0.12), Fx.mats["gun_metal"])
	computer = interact(scr + Vector3(0, 0.2, 0.4), "Hold [E] to copy Zorin's files", "COPYING FILES...", 6.0, _on_hack, 1.8)
	computer.enabled = false
	lamp_light(room.global_position + Vector3(0, 2.8, 0), 1.6, 9.0)
	# rope anchor at the crest railing for the way down
	Geo.mesh_box(nav, Vector3(0.3, 1.4, 0.3), Vector3(ROPE.x, CREST_Y + 0.7, ROPE.z - 0.5), Fx.mats["metal"])
	for x in [-40.0, 0.0, 70.0]:
		lamp_light(Vector3(x, CREST_Y + 4.0, -5.0), 1.4, 16.0)


func _enemies() -> void:
	var cy := CREST_Y + 0.1
	# apron and powerhouse
	spawn_enemy(Vector3(HALL.x - 10, 0, HALL.z + 10), Vector3.ZERO, [Vector3(HALL.x - 10, 0, HALL.z + 10), Vector3(HALL.x + 22, 0, HALL.z + 10), Vector3(HALL.x + 22, 0, HALL.z - 12)])
	spawn_enemy(Vector3(HALL.x + 10, 0, HALL.z + 12), Vector3(HALL.x + 30, 0, HALL.z + 60))
	spawn_enemy(Vector3(HALL.x - 6, APRON_Y + 0.2, HALL.z + 2.5), Vector3.ZERO, [Vector3(HALL.x - 14, APRON_Y + 0.2, HALL.z + 4.0), Vector3(HALL.x + 14, APRON_Y + 0.2, HALL.z + 4.0)])
	spawn_enemy(Vector3(HALL.x + 6, APRON_Y + 0.2, HALL.z + 5.0), Vector3(HALL.x, 0, HALL.z))
	spawn_enemy(Vector3(HALL.x + 2, APRON_Y + 4.45, HALL.z - 6.8), Vector3(HALL.x, 0, HALL.z + 5), [], true)
	spawn_enemy(Vector3(OFFICE.x + 6, 0, OFFICE.z + 2), Vector3(OFFICE.x + 20, 0, OFFICE.z + 20))
	spawn_enemy(Vector3(OFFICE.x + 1, APRON_Y + 0.2, OFFICE.z), Vector3(OFFICE.x + 4, 0, OFFICE.z))
	spawn_enemy(Vector3(LIFT.x - 3, 0, LIFT.z + 5), Vector3(LIFT.x, 0, LIFT.z + 30))
	spawn_enemy(Vector3(60, 0, 50), Vector3.ZERO, [Vector3(60, 0, 50), Vector3(90, 0, 100), Vector3(40, 0, 80)])
	spawn_enemy(Vector3(100, 0, 110), Vector3(130, 0, 200))
	spawn_enemy(Vector3(112, 0, 118), Vector3(130, 0, 200))
	spawn_enemy(Vector3(36, 0, 150), Vector3.ZERO, [Vector3(36, 0, 150), Vector3(30, 0, 240), Vector3(50, 0, 120)])
	# crest
	spawn_enemy(Vector3(CONTROL.x + 1.5, CREST_Y + 0.3, CONTROL.z + 0.6), Vector3(CONTROL.x + 1.5, 0, CONTROL.z + 10))
	spawn_enemy(Vector3(CONTROL.x - 9.0, cy, -4.8), Vector3(CONTROL.x - 60, 0, -4.8), [], true)
	spawn_enemy(Vector3(CONTROL.x + 9.0, cy, -4.8), Vector3(CONTROL.x + 60, 0, -4.8), [], true)
	spawn_enemy(Vector3(-30, cy, -4.8), Vector3(0, 0, 60), [], true)


func start() -> void:
	player.give_loadout(["knife", "m9", "m4", "svd"], "m4")
	player.grenades = 3
	player.medkits = 2
	player.global_position = ground(START) + Vector3(0, 0.3, 0)
	player.look_at_point(Vector3(30, 10, 0))
	player.controls_enabled = true
	step = 1
	save_checkpoint()
	say(["m12_intro_1", "m12_intro_2", "m12_intro_3"])
	objective("Get into the powerhouse at the foot of the dam", Vector3(HALL.x, 3.0, HALL.z + 8.0))


func _on_card() -> void:
	has_card = true
	hud.notify("CONTROL ROOM KEYCARD")
	say(["m12_keycard"])
	next_step(3)
	objective("Take the service lift to the crest", Vector3(LIFT.x, 2.5, LIFT.z + 2.0))


func _on_lift() -> void:
	if not has_card:
		hud.notify("THE LIFT NEEDS A KEYCARD")
		return
	if on_crest:
		return
	on_crest = true
	controls_enabled_off(true)
	var tw: Tween = hud.fade(1.0, 0.5)
	tw.tween_interval(1.2)
	tw.tween_callback(func():
		player.global_position = Vector3(CONTROL.x + 8.0, CREST_Y + 0.3, -4.8)
		player.look_at_point(Vector3(CONTROL.x, CREST_Y + 5.5, CONTROL.z))
		controls_enabled_off(false)
		computer.enabled = true
		next_step(4)
		objective("Copy the files on Zorin's command computer", computer.global_position + Vector3.UP))
	tw.tween_property(hud.fade_rect, "color:a", 0.0, 0.8)


func controls_enabled_off(off: bool) -> void:
	player.controls_enabled = not off
	player.velocity = Vector3.ZERO


func _on_hack() -> void:
	if hacked:
		return
	hacked = true
	hud.notify("FILES COPIED  -  ZORIN / BRANDT CALL RECORDINGS")
	next_step(5)
	objective("Listen", null)
	say(["m12_hack_1", "m12_hack_2", "m12_hack_3", "m12_hack_4"], func():
		alarm.raise(Vector3(CONTROL.x, CREST_Y, CONTROL.z))
		say(["m12_exit"])
		interact(Vector3(ROPE.x, CREST_Y + 1.0, ROPE.z - 1.0), "Hold [E] to rappel down the dam face", "ROPE OUT...", 1.2, _on_rappel, 2.0)
		objective("Rappel down the dam face", Vector3(ROPE.x, CREST_Y + 6.0, ROPE.z)))


func _on_rappel() -> void:
	if down:
		return
	down = true
	controls_enabled_off(true)
	var tw: Tween = hud.fade(1.0, 0.4)
	tw.tween_interval(1.6)
	tw.tween_callback(func():
		player.global_position = Vector3(ROPE.x, APRON_Y + 0.4, 16.0)
		player.look_at_point(Vector3(30, 1.5, 200))
		controls_enabled_off(false)
		next_step(6)
		objective("Escape down the river road", ground(EXIT) + Vector3.UP * 2.0))
	tw.tween_property(hud.fade_rect, "color:a", 0.0, 0.8)


func _step(_delta: float) -> void:
	if step == 1 and not hall_said and Vector2(player.global_position.x - HALL.x, player.global_position.z - HALL.z).length() < 14.0:
		hall_said = true
		say(["m12_hall"])
		next_step(2)
		objective("Find the control room keycard in the shift office", Vector3(OFFICE.x, 2.5, OFFICE.z))
	if step == 6 and not reached and Vector2(player.global_position.x - EXIT.x, player.global_position.z - EXIT.z).length() < 14.0:
		reached = true
		next_step(7, false)
		objective("Mission complete")
		hud.set_marker(null)
		say(["m12_end"], finish)
