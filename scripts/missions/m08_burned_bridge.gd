extends "res://scripts/missions/mission_base.gd"
## Mission 8: BURNED BRIDGE - grey morning on the Vel river. Rig both bridge piers with C4, reach the
## detonator on the west hill and drop the bridge before the armoured convoy crosses. The convoy is bait:
## Rauf's position on the east ridge is overrun. Get there.

const START := Vector3(-260, 0, 60)
const DET := Vector3(-90, 0, -70)
const RAUF_POS := Vector3(170, 0, -150)
const ROAD_H := 3.0
const WATER_Y := -3.6
const CONVOY_TIME := 240.0      # seconds until the convoy reaches the bridge
const CONVOY_SPEED := 9.0

var bridge: Node3D
var deck: StaticBody3D
var rails: Array = []
var convoy: Array = []
var convoy_x := 470.0
var convoy_on := false
var convoy_stopped := false
var c4_w := false
var c4_e := false
var blown := false
var ambush_started := false
var found_rifle := false
var clock := 0.0
var bait_done := false


func _build_level() -> void:
	map_center = Vector3(0, 0, -20)
	map_size = 600.0
	atmosphere("overcast_soil_puresky", Vector3(-30, 160, 0), Color(0.92, 0.94, 1.0), 1.1, Color(0.62, 0.66, 0.7), 0.0008, 1.0, 0.92)
	var flats := [
		{"pos": Vector3(-70, 0, 0), "radius": 40.0, "blend": 24.0, "height": ROAD_H},
		{"pos": Vector3(70, 0, 0), "radius": 40.0, "blend": 24.0, "height": ROAD_H},
		{"pos": START, "radius": 20.0, "blend": 16.0, "height": 4.0},
		{"pos": DET, "radius": 8.0, "blend": 12.0, "height": 16.0},
		{"pos": RAUF_POS, "radius": 9.0, "blend": 14.0, "height": 26.0},
	]
	for i in 31:
		flats.append({"pos": Vector3(sin(i * 0.35) * 6.0, 0, -450.0 + i * 30.0), "radius": 22.0, "blend": 18.0, "height": -5.0})
	make_terrain({
		"amplitude": 5.0, "rim_start": 340.0, "rim_height": 95.0, "seed_value": 88,
		"layer_low": "forrest_ground_01", "layer_mid": "dirt", "layer_rock": "rocky_terrain_02",
		"patch_a": Color(0.5, 0.55, 0.32), "patch_b": Color(0.27, 0.31, 0.18),
		"flats": flats,
		"hills": [
			{"pos": DET, "radius": 70.0, "height": 15.0},
			{"pos": RAUF_POS, "radius": 90.0, "height": 25.0},
			{"pos": Vector3(-180, 0, -200), "radius": 100.0, "height": 30.0},
			{"pos": Vector3(200, 0, 160), "radius": 100.0, "height": 28.0},
		],
	})
	road([Vector3(-440, 0, 70), Vector3(-260, 0, 60), Vector3(-120, 0, 10), Vector3(-34, 0, 0)], 7.0, "asphalt_02")
	road([Vector3(34, 0, 0), Vector3(140, 0, 6), Vector3(300, 0, -10), Vector3(470, 0, -20)], 7.0, "asphalt_02")
	road([Vector3(-80, 0, 4), Vector3(-90, 0, -40), Vector3(-90, 0, -70)], 3.5, "gravel")
	_river()
	_bridge()
	var avoid := [[Vector3(0, 0, 0), 46.0], [START, 24.0], [DET, 12.0], [RAUF_POS, 14.0]]
	for i in 31:
		avoid.append([Vector3(0, 0, -450.0 + i * 30.0), 26.0])
	scatter("pine", 300, Vector3(0, 0, -20), 440.0, avoid, 0.0, "trunk", Vector2(0.75, 1.3))
	scatter("rocks", 80, Vector3(0, 0, -20), 420.0, avoid, 0.0, "none", Vector2(0.7, 2.2))
	grass(Color(0.2, 0.24, 0.1), Color(0.5, 0.55, 0.28), [[Vector3.ZERO, 30.0]])
	_enemies()


func _river() -> void:
	var water := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(70, 940)
	pm.subdivide_depth = 60
	pm.subdivide_width = 6
	water.mesh = pm
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_always;
uniform vec4 deep : source_color = vec4(0.12, 0.2, 0.2, 0.86);
uniform vec4 shallow : source_color = vec4(0.32, 0.42, 0.38, 0.7);
void vertex() {
	VERTEX.y += sin(VERTEX.z * 0.25 + TIME * 1.3) * 0.05 + sin(VERTEX.x * 0.6 + TIME * 0.8) * 0.03;
}
void fragment() {
	vec2 uv = UV * vec2(8.0, 110.0) + vec2(0.0, -TIME * 0.35);
	float n = sin(uv.x * 6.0 + sin(uv.y * 3.1)) * 0.5 + sin(uv.y * 5.3 + uv.x * 1.7) * 0.5;
	float edge = smoothstep(0.0, 0.25, min(UV.x, 1.0 - UV.x));
	ALBEDO = mix(shallow.rgb, deep.rgb, edge) + n * 0.02;
	ALPHA = mix(shallow.a, deep.a, edge);
	ROUGHNESS = 0.08;
	METALLIC = 0.0;
	SPECULAR = 0.6;
	NORMAL_MAP = normalize(vec3(0.5 + n * 0.06, 0.5 + cos(uv.y * 4.0) * 0.06, 1.0));
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	water.material_override = mat
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	water.global_position = Vector3(0, WATER_Y, 0)


func _bridge() -> void:
	# the model's deck is 7.75 m above its base: sink it so the deck meets the road on both banks
	var y_off := (ROAD_H - 7.75) - h(0, 0)
	bridge = place("bridge", 0.0, 0.0, 0.0, "none", y_off)
	deck = Geo.solid_box(nav, Vector3(64.0, 0.4, 5.6), Vector3(0, ROAD_H - 0.2, 0), null)
	for side in [-1.0, 1.0]:
		rails.append(Geo.solid_box(nav, Vector3(64.0, 1.1, 0.2), Vector3(0, ROAD_H + 0.55, side * 2.9), null))
	# guard post at the west end
	place("guard_booth", -46.0, 7.0, PI, "trimesh")
	place("sandbags", -40.0, -6.0, 0.0, "box")
	place("sandbags", 40.0, 6.0, PI, "box")
	place("barrier", -44.0, 0.0, PI / 2.0, "box")
	place("jeep", -54.0, -10.0, 0.6, "box")
	place("tent", -60.0, 16.0, 0.3, "box")
	place("crates", -58.0, -16.0, 0.1, "box")
	pickup("medkit", ground(Vector3(-60, 0, 16)))
	pickup("grenade", ground(Vector3(-56, 0, -16)))
	for p in [Vector3(-36, 0, 6), Vector3(36, 0, -6)]:
		place("lamp", p.x, p.z, 0.0, "box")
	# charge points on both piers (down on the banks, under the deck)
	interact(Vector3(-24.0, h(-24, 4.5) + 1.0, 4.5), "Hold [E] to plant C4 on the west pier", "PLANTING C4...", 3.0, _on_c4.bind("w"), 2.8)
	interact(Vector3(24.0, h(24, -4.5) + 1.0, -4.5), "Hold [E] to plant C4 on the east pier", "PLANTING C4...", 3.0, _on_c4.bind("e"), 2.8)
	# the detonator on the west hill
	place("sandbags", DET.x + 2.0, DET.z + 3.0, 0.6, "box")
	var box := ground(DET) + Vector3(0, 0.45, 0)
	Geo.solid_box(nav, Vector3(0.5, 0.4, 0.35), box, Fx.mats["gun_metal"])
	Geo.mesh_box(nav, Vector3(0.05, 0.35, 0.05), box + Vector3(0, 0.35, 0), Fx.mats["metal"])
	interact(box + Vector3(0, 0.4, 0), "Hold [E] to detonate", "DETONATING...", 0.6, _on_detonate, 2.2)
	alarm_panel(Vector3(-50, 0, -4))
	alarm.reinforcement_points = [ground(Vector3(-300, 0, 64)) + Vector3.UP]


func _enemies() -> void:
	spawn_enemy(Vector3(-42, 0, 4), Vector3(-80, 0, 4))
	spawn_enemy(Vector3(-46, 0, -4), Vector3(-80, 0, -8))
	spawn_enemy(Vector3(-20, 0, 0), Vector3.ZERO, [Vector3(-20, 0, 0), Vector3(22, 0, 0)])
	spawn_enemy(Vector3(-60, 0, 12), Vector3(-60, 0, 40))
	spawn_enemy(Vector3(-56, 0, -14), Vector3.ZERO, [Vector3(-56, 0, -14), Vector3(-30, 0, -30), Vector3(-70, 0, -40)])
	spawn_enemy(Vector3(42, 0, -4), Vector3(80, 0, 0))
	spawn_enemy(Vector3(46, 0, 6), Vector3(80, 0, 10))
	spawn_enemy(Vector3(60, 0, 0), Vector3.ZERO, [Vector3(60, 0, 0), Vector3(120, 0, 4)])
	spawn_enemy(Vector3(-140, 0, 20), Vector3.ZERO, [Vector3(-140, 0, 20), Vector3(-200, 0, 50), Vector3(-100, 0, 0)])
	spawn_enemy(Vector3(-110, 0, -50), Vector3(-90, 0, -70))
	spawn_enemy(Vector3(-24, 0, 12), Vector3(-24, 0, 30))
	spawn_enemy(Vector3(-200, 0, 70), Vector3.ZERO, [Vector3(-200, 0, 70), Vector3(-120, 0, 14)])
	spawn_enemy(Vector3(-80, 0, -20), Vector3.ZERO, [Vector3(-80, 0, -20), Vector3(-90, 0, -60)])
	spawn_enemy(Vector3(100, 0, -30), Vector3.ZERO, [Vector3(100, 0, -30), Vector3(150, 0, -100), Vector3(80, 0, 10)])
	spawn_enemy(Vector3(-34, 0, 40), Vector3(-10, 0, 60))


# ================================================================ flow

func start() -> void:
	player.give_loadout(["knife", "m9", "m4", "svd"], "m4")
	player.grenades = 3
	player.medkits = 2
	player.global_position = ground(START) + Vector3(0, 0.3, 0)
	player.set_yaw(-1.3)
	player.controls_enabled = true
	step = 1
	save_checkpoint()
	say(["m8_intro_1", "m8_intro_2", "m8_intro_3"])
	_update_objective()


func _update_objective() -> void:
	if not (c4_w and c4_e):
		var tgt := Vector3(-24, 0, 4.5) if not c4_w else Vector3(24, 0, -4.5)
		objective("Plant C4 on both bridge piers (%d left)" % (2 - int(c4_w) - int(c4_e)), ground(tgt) + Vector3.UP * 1.5)
	elif not blown:
		objective("Get to the detonator on the west hill and blow the bridge", ground(DET) + Vector3.UP * 1.5)
	elif not found_rifle:
		objective("Get to Rauf's position on the east ridge", ground(RAUF_POS) + Vector3.UP * 1.5)


func _on_c4(which: String) -> void:
	if which == "w":
		c4_w = true
	else:
		c4_e = true
	say(["m8_c4_1" if not (c4_w and c4_e) else "m8_c4_2"])
	hud.notify("C4 PLANTED")
	save_checkpoint()
	_update_objective()


func _on_detonate() -> void:
	if not (c4_w and c4_e):
		hud.notify("BOTH PIERS MUST BE RIGGED FIRST")
		get_tree().create_timer(0.8, false).timeout.connect(func():
			for it in get_tree().get_nodes_in_group("interactable"):
				if it.prompt == "Hold [E] to detonate":
					it.enabled = true)
		return
	blown = true
	hud.set_timer(-1.0)
	for x in [-24.0, 24.0, 0.0]:
		var p := Vector3(x, ROAD_H - 1.0, 0)
		get_tree().create_timer(absf(x) * 0.01, false).timeout.connect(func(): Fx.explosion(p, 9.0, 150.0))
	deck.queue_free()
	for r in rails:
		r.queue_free()
	var tw := bridge.create_tween()
	tw.tween_property(bridge, "rotation:z", 0.32, 2.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(bridge, "position:y", bridge.position.y - 11.0, 2.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): Fx.smoke_emitter(Vector3(0, WATER_Y, 0)))
	if convoy_on:
		convoy_stopped = true
	say(["m8_blow"], _bait)
	_update_objective()


func _bait() -> void:
	if bait_done:
		return
	bait_done = true
	# the convoy was a decoy: Rauf's ridge is overrun
	say(["m8_bait_1", "m8_bait_2", "m8_bait_3"])
	next_step(3)
	_start_ambush()
	_update_objective()


func _start_ambush() -> void:
	if ambush_started:
		return
	ambush_started = true
	for i in 6:
		var a := TAU * i / 6.0
		var pos := RAUF_POS + Vector3(cos(a), 0, sin(a)) * randf_range(7.0, 14.0)
		spawn_enemy(pos, RAUF_POS + Vector3(-60, 0, 60), [pos, pos + Vector3(randf_range(-10, 10), 0, randf_range(-10, 10))])
	var rifle := Models.weapon("svd", true)
	add_child(rifle)
	rifle.global_position = ground(RAUF_POS) + Vector3(1.0, 0.08, 0.5)
	rifle.rotate_object_local(Vector3.FORWARD, PI / 2.0)
	interact(ground(RAUF_POS) + Vector3(1.0, 0.8, 0.5), "Hold [E] to examine Rauf's position", "...", 1.2, _on_rifle, 2.4)


func _on_rifle() -> void:
	found_rifle = true
	objective("Mission complete")
	hud.set_marker(null)
	next_step(5, false)
	say(["m8_ridge", "m8_end"], finish)


func _step(delta: float) -> void:
	if blown or done:
		_move_convoy(delta)
		return
	clock += delta
	var left := CONVOY_TIME - clock
	hud.set_timer(maxf(left, 0.0), "CONVOY")
	if not convoy_on and left < 52.0:
		convoy_on = true
		_spawn_convoy()
		say(["m8_convoy"])
	_move_convoy(delta)
	if convoy_on and convoy_x < 31.0 and not blown and not player.dead:
		hud.fail_reason = "The convoy crossed the bridge."
		hud.set_timer(-1.0)
		say(["m8_fail_convoy"])
		player._die()


func _spawn_convoy() -> void:
	for id in ["ural", "jeep", "ural"]:
		var v := Models.make_static(id, "box")
		actors.add_child(v)
		convoy.append(v)
	convoy_x = 30.0 + CONVOY_SPEED * (CONVOY_TIME - clock)
	_place_convoy()


func _move_convoy(delta: float) -> void:
	if convoy.is_empty():
		return
	if convoy_stopped:
		return
	if blown and convoy_x < 60.0:
		convoy_stopped = true
		return
	convoy_x -= CONVOY_SPEED * delta
	_place_convoy()


func _road_z(x: float) -> float:
	# the east road: (34,0)->(140,6)->(300,-10)->(470,-20)
	if x < 140.0:
		return lerpf(0.0, 6.0, (x - 34.0) / 106.0)
	elif x < 300.0:
		return lerpf(6.0, -10.0, (x - 140.0) / 160.0)
	return lerpf(-10.0, -20.0, (x - 300.0) / 170.0)


func _place_convoy() -> void:
	for i in convoy.size():
		var x := convoy_x + i * 14.0
		var z := _road_z(x) - 1.6
		var v: Node3D = convoy[i]
		v.global_position = Vector3(x, h(x, z), z)
		v.rotation.y = PI / 2.0 + atan2(_road_z(x + 1.0) - _road_z(x), 1.0)


func respawn() -> void:
	super.respawn()
	if not blown:
		# give the player a fair new run at the convoy
		clock = minf(clock, CONVOY_TIME - 120.0)
		for v in convoy:
			v.queue_free()
		convoy.clear()
		convoy_on = false
