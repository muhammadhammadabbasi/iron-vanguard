extends "res://scripts/missions/mission_base.gd"
## Mission 10: BETRAYAL - evening at the forest safehouse. Colonel Brandt arrives to "arrest" Kade and
## Rauf. Rauf buys Kade a few seconds; Kade wakes in the root cellar with only his knife. Take a rifle
## from Brandt's men and reach the old logging road while a helicopter searches the woods.

const CABIN := Vector3(0, 0, 0)
const CELLAR := Vector3(10, 0, 12)
const ROAD := Vector3(60, 0, -340)
const ARRIVE := Vector3(-6, 0, 40)

var rauf
var brandt: Node3D
var brandt_ap: AnimationPlayer
var cine: Camera3D
var jeeps: Array = []
var squad: Array = []
var hatch: Node3D
var search_heli
var heli_light: SpotLight3D
var heli_ang := 0.0
var phase := 0          # 0 intro, 1 cellar, 2 get a weapon, 3 reach the road, 4 done
var spotted_t := 0.0
var reached := false


func _build_level() -> void:
	map_center = Vector3(20, 0, -120)
	map_size = 560.0
	enemy_uniform = "task_force"
	atmosphere("belfast_sunset_puresky", Vector3(-6, -130, 0), Color(1.0, 0.55, 0.38), 1.2, Color(0.42, 0.38, 0.4), 0.0016, 0.9, 0.95)
	make_terrain({
		"amplitude": 7.0, "rim_start": 340.0, "rim_height": 95.0, "seed_value": 110,
		"layer_low": "forrest_ground_01", "layer_mid": "dirt", "layer_rock": "rocky_terrain_02",
		"patch_a": Color(0.42, 0.46, 0.28), "patch_b": Color(0.22, 0.27, 0.15),
		"flats": [
			{"pos": Vector3(0, 0, 10), "radius": 30.0, "blend": 20.0, "height": 3.0},
			{"pos": ROAD, "radius": 18.0, "blend": 16.0, "height": 2.0},
		],
		"hills": [
			{"pos": Vector3(-120, 0, -140), "radius": 110.0, "height": 30.0},
			{"pos": Vector3(140, 0, -60), "radius": 100.0, "height": 26.0},
		],
	})
	road([Vector3(-6, 0, 440), Vector3(-10, 0, 200), Vector3(-6, 0, 40), Vector3(0, 0, 14)], 4.0, "dirt")
	road([Vector3(-200, 0, -350), Vector3(60, 0, -340), Vector3(300, 0, -360)], 6.0, "gravel")
	_safehouse()
	var avoid := [[Vector3(0, 0, 10), 34.0], [ROAD, 22.0]]
	scatter("pine", 460, Vector3(20, 0, -120), 440.0, avoid, 0.0, "trunk", Vector2(0.8, 1.4))
	scatter("rocks", 70, Vector3(20, 0, -120), 420.0, avoid, 0.0, "none", Vector2(0.7, 2.2))
	grass(Color(0.14, 0.18, 0.08), Color(0.38, 0.42, 0.2), [[Vector3(0, 0, 0), 10.0]])
	_enemies()


func _safehouse() -> void:
	house(CABIN, Vector3(10, 3.0, 8), [["s", 0.0, 2.2, 0.0, 2.3], ["e", 0.0, 1.4, 1.1, 2.1], ["w", 0.0, 1.4, 1.1, 2.1], ["n", 2.0, 1.4, 1.1, 2.1]], "laminate_floor_02", "pitched")
	place("table", CABIN.x - 1.5, CABIN.z - 1.0, 0.0, "box", 0.12)
	place("chair", CABIN.x - 1.5, CABIN.z - 0.2, PI, "box", 0.12)
	place("ammo_crate", CABIN.x + 3.0, CABIN.z - 2.5, 0.0, "box", 0.12)
	# root cellar: a low concrete room dug into the slope, hatch on the north side
	house(CELLAR, Vector3(4.5, 2.4, 4.5), [["n", 0.0, 1.6, 0.0, 2.1]], "concrete_layers_02", "flat")
	place("crates", CELLAR.x - 1.0, CELLAR.z + 1.2, 0.2, "box", 0.12)
	place("barrel", CELLAR.x + 1.4, CELLAR.z + 1.4, 0.0, "box", 0.12)
	place("jeep", 8.0, 24.0, 0.4, "box")
	place("tent", -18.0, 12.0, 0.6, "box")
	for p in [Vector3(-14, 0, -4), Vector3(14, 0, -4)]:
		place("barrel", p.x, p.z, 0.0, "box")
	lamp_light(ground(CABIN) + Vector3(0, 2.6, 4.6), 1.6, 9.0)
	# the old logging road: a gate and a hut at the far end of the woods
	place("barrier", ROAD.x, ROAD.z + 6.0, PI / 2.0, "box")
	house(ROAD + Vector3(14, 0, 10), Vector3(6, 2.8, 5), [["w", 0.0, 1.4, 0.0, 2.2]], "red_brick", "pitched")
	pickup("medkit", ground(ROAD + Vector3(14, 0, 10)))


func _enemies() -> void:
	# forest search patrols (Brandt's men)
	var pts := [
		[Vector3(-40, 0, -60), Vector3(20, 0, -90), Vector3(-30, 0, -130)],
		[Vector3(40, 0, -120), Vector3(90, 0, -170), Vector3(30, 0, -200)],
		[Vector3(-60, 0, -200), Vector3(0, 0, -240), Vector3(-80, 0, -280)],
		[Vector3(80, 0, -260), Vector3(30, 0, -300), Vector3(100, 0, -310)],
		[Vector3(-20, 0, -160), Vector3(40, 0, -160)],
		[Vector3(0, 0, -280), Vector3(70, 0, -290)],
		[Vector3(-30, 0, -20), Vector3(-60, 0, -40), Vector3(-20, 0, -60)],
		[Vector3(60, 0, -20), Vector3(40, 0, -60), Vector3(80, 0, -50)],
		[Vector3(-100, 0, -100), Vector3(-60, 0, -160)],
		[Vector3(120, 0, -200), Vector3(80, 0, -240)],
	]
	for p in pts:
		spawn_enemy(p[0], Vector3.ZERO, p)
	spawn_enemy(ROAD + Vector3(-4, 0, 4), ROAD + Vector3(0, 0, 40))
	spawn_enemy(ROAD + Vector3(6, 0, 4), ROAD + Vector3(0, 0, 40))
	spawn_enemy(ROAD + Vector3(14, 0, 6), ROAD + Vector3(14, 0, 30))


# ================================================================ intro

func start() -> void:
	player.give_loadout(["knife", "m9", "m4", "svd"], "m4")
	player.grenades = 2
	player.medkits = 2
	player.global_position = ground(CABIN) + Vector3(1.0, 0.3, 5.2)
	player.set_yaw(0.0)
	player.controls_enabled = false
	player.vm.visible = false
	player.third_person(true, "idle")
	rauf = spawn_ally("rauf", "RAUF", CABIN + Vector3(-1.4, 0, 5.4), true, 160.0, Color(0.72, 0.78, 0.66), "", false)
	rauf.name_tag.visible = false
	rauf.set_physics_process(false)    # just stands on the porch during the scene
	cine = Camera3D.new()
	cine.fov = 55.0
	cine.far = 3000.0
	add_child(cine)
	cine.current = true
	hud.cinematic(true, 0.01)
	_shot(Vector3(6, 2.2, 14), Vector3(0, 1.4, 5))
	objective("Wait for Colonel Brandt")
	say(["m10_intro_1", "m10_intro_2"], _brandt_arrives)


func _shot(cam_pos: Vector3, look: Vector3) -> void:
	cine.global_position = ground(CABIN) + cam_pos
	cine.look_at(ground(CABIN) + look, Vector3.UP)


func _brandt_arrives() -> void:
	# two jeeps up the track, Brandt and his men climb out
	for i in 2:
		var j := Models.make_static("jeep", "box")
		actors.add_child(j)
		j.global_position = ground(Vector3(-8 + i * 7, 0, 120))
		j.rotation.y = 0.0
		jeeps.append(j)
		var tw := j.create_tween()
		tw.tween_property(j, "global_position", ground(ARRIVE + Vector3(i * 7.0 - 4.0, 0, i * 3.0)), 6.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_shot(Vector3(-10, 3.0, 22), Vector3(-4, 1.0, 50))
	get_tree().create_timer(6.5, false).timeout.connect(_brandt_talks)


func _brandt_talks() -> void:
	brandt = Models.character("brandt")
	brandt.rotation.y = PI
	actors.add_child(brandt)
	var face := Node3D.new()
	actors.add_child(face)
	brandt.reparent(face)
	face.global_position = ground(CABIN + Vector3(1.0, 0, 14))
	face.rotation.y = 0.0   # faces -Z, at the cabin
	for mi in brandt.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var src = mi.get_active_material(i)
			if src is BaseMaterial3D:
				var m: BaseMaterial3D = src.duplicate()
				m.albedo_color = m.albedo_color * Color(0.45, 0.45, 0.5)
				mi.set_surface_override_material(i, m)
	brandt_ap = AnimationPlayer.new()
	brandt.add_child(brandt_ap)
	brandt_ap.add_animation_library("", Models.anim_library("brandt"))
	brandt_ap.play("idle")
	var tag := Label3D.new()
	tag.text = "COL. BRANDT"
	tag.font_size = 40
	tag.pixel_size = 0.004
	tag.outline_size = 10
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position = Vector3(0, 2.15, 0)
	face.add_child(tag)
	# his squad fans out around the cabin, rifles up (frozen until the shooting starts)
	for i in 6:
		var a := PI * (0.15 + 0.7 * i / 5.0)
		var pos := CABIN + Vector3(cos(a) * 16.0, 0, 6.0 + sin(a) * 10.0)
		var e = spawn_enemy(pos, CABIN)
		e.process_mode = Node.PROCESS_MODE_DISABLED
		squad.append(e)
	_shot(Vector3(-3.5, 1.9, 8.5), Vector3(1.0, 1.6, 14))
	say(["m10_brandt_1", "m10_brandt_2"], func():
		_shot(Vector3(3.5, 1.9, 9.0), Vector3(1.0, 1.4, 5.0))
		say(["m10_kade_no", "m10_brandt_3"], func():
			_shot(Vector3(-4.0, 2.4, 3.0), Vector3(-1.4, 1.4, 5.4))
			say(["m10_rauf_go"], _ambush)))


func _ambush() -> void:
	Sfx.play("explosion", -2.0)
	for e in squad:
		Sfx.play3d("rifle_shot", e.global_position + Vector3.UP * 1.4, -2.0, 120.0)
	var tw: Tween = hud.fade(1.0, 0.15)
	tw.tween_interval(1.4)
	tw.tween_callback(_wake_in_cellar)
	tw.tween_property(hud.fade_rect, "color:a", 0.0, 1.6)


func _wake_in_cellar() -> void:
	# Rauf held them off and was taken; Brandt drives off; Kade dropped into the cellar with his knife
	if is_instance_valid(rauf):
		allies.erase(rauf)
		rauf.queue_free()
	if is_instance_valid(brandt):
		brandt.get_parent().queue_free()
	for j in jeeps:
		j.queue_free()
	jeeps.clear()
	for e in squad:
		if is_instance_valid(e):
			e.process_mode = Node.PROCESS_MODE_INHERIT
			e.patrol_points = [e.global_position, ground(CABIN + Vector3(randf_range(-25, 25), 0, randf_range(-30, 25))), ground(CABIN + Vector3(randf_range(-40, 40), 0, randf_range(-50, -10)))]
			e.alarm_patrol()
	cine.current = false
	player.third_person(false)
	player.vm.visible = true
	hud.cinematic(false)
	player.inv.clear()
	player.give_loadout(["knife"], "knife")
	player.grenades = 0
	player.medkits = 1
	player.global_position = ground(CELLAR) + Vector3(0, 0.4, 0.6)
	player.set_yaw(0.0)
	player.controls_enabled = true
	# the hatch (outside the navmesh bake)
	hatch = StaticBody3D.new()
	actors.add_child(hatch)
	hatch.global_position = ground(CELLAR) + Vector3(0, 1.05, -2.25)
	Geo.solid_box(hatch, Vector3(1.6, 2.1, 0.12), Vector3.ZERO, Fx.pbr("laminate_floor_02", 0.5, Color(0.6, 0.5, 0.4)))
	interact(ground(CELLAR) + Vector3(0, 1.0, -1.5), "Hold [E] to force the cellar hatch", "FORCING THE HATCH...", 2.0, _on_hatch, 1.6)
	phase = 1
	step = 1
	save_checkpoint()
	say(["m10_cellar"])
	_update_objective()
	search_heli = HeliScript.new()
	actors.add_child(search_heli)
	heli_light = SpotLight3D.new()
	heli_light.light_energy = 16.0
	heli_light.spot_range = 120.0
	heli_light.spot_angle = 13.0
	heli_light.light_color = Color(1.0, 0.97, 0.9)
	search_heli.add_child(heli_light)
	heli_light.position = Vector3(0, -0.5, -2.0)
	heli_light.rotation.x = -1.25


func _on_hatch() -> void:
	var tw := hatch.create_tween()
	tw.tween_property(hatch, "position:y", hatch.position.y + 2.3, 0.8)
	phase = 2
	next_step(2)
	_update_objective()


func _update_objective() -> void:
	match phase:
		1:
			objective("Get out of the cellar")
		2:
			objective("Take a rifle from one of Brandt's men (knife them quietly)")
		3:
			objective("Reach the old logging road", ground(ROAD) + Vector3.UP * 2.0)


func _has_rifle() -> bool:
	for w in ["ak", "m4", "svd"]:
		if player.inv.has(w):
			return true
	return false


func _step(delta: float) -> void:
	if phase == 2 and _has_rifle():
		phase = 3
		say(["m10_weapon", "m10_heli"])
		next_step(3)
		_update_objective()
	_search(delta)
	if phase == 3 and not reached:
		if Vector2(player.global_position.x - ROAD.x, player.global_position.z - ROAD.z).length() < 14.0:
			reached = true
			phase = 4
			next_step(4, false)
			objective("Mission complete")
			hud.set_marker(null)
			say(["m10_road", "m10_malik_1", "m10_malik_2"], finish)


func _search(delta: float) -> void:
	if search_heli == null or not is_instance_valid(search_heli):
		return
	# the helicopter flies wide loops over the woods between the cabin and the road
	heli_ang += delta * 0.09
	var centre := Vector3(25, 0, -150)
	var p := centre + Vector3(cos(heli_ang) * 120.0, 0, sin(heli_ang * 1.3) * 150.0)
	p.y = h(p.x, p.z) + 45.0
	var dir: Vector3 = p - search_heli.global_position
	search_heli.global_position = p
	if dir.length() > 0.01:
		search_heli.rotation = Vector3(-0.1, atan2(-dir.x, -dir.z), 0)
	if phase < 2 or player.dead:
		return
	var from := heli_light.global_position
	var to: Vector3 = player.get_eye_position()
	var lit := from.distance_to(to) < heli_light.spot_range \
		and (-heli_light.global_transform.basis.z).angle_to((to - from).normalized()) < deg_to_rad(heli_light.spot_angle)
	if lit:
		var q := PhysicsRayQueryParameters3D.create(from, to, 1)
		lit = get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	if lit:
		spotted_t += delta
		if spotted_t > 1.5:
			spotted_t = -6.0
			hud.notify("THE HELICOPTER HAS SPOTTED YOU")
			for e in get_tree().get_nodes_in_group("enemy"):
				if e.global_position.distance_to(player.global_position) < 60.0:
					e.warned(player.global_position)
	else:
		spotted_t = maxf(spotted_t - delta, 0.0)
