extends CharacterBody3D
## First-person player: movement, IGI-style arsenal, medkits, binoculars, parachute and ride modes.

signal died
signal hit_confirmed(killed: bool, headshot: bool)
signal damaged(from_pos: Vector3)
signal weapon_changed(id: String)
signal landed

const Weapons = preload("res://scripts/player/weapons.gd")
const GrenadeScript = preload("res://scripts/world/grenade.gd")

enum Mode { WALK, FREEFALL, CANOPY, RIDE }

const WALK := 4.4
const SPRINT := 7.2
const CROUCH := 2.2
const ADS_MOVE := 2.6
const JUMP_V := 4.6
const GRAVITY := 14.0
const STAND_H := 1.8
const CROUCH_H := 1.15
const EYE_STAND := 1.62
const EYE_CROUCH := 1.0

var mode := Mode.WALK
var hp := 100.0
var max_hp := 100.0
var medkits := 2
var dead := false
var god := false
var controls_enabled := true
var invuln := 0.0
var clock := 0.0
var last_hurt := -10.0

# inventory: weapon id -> {"mag": int, "reserve": int}
var inv := {}
var current := ""
var grenades := 3
var fire_cd := 0.0
var reloading := false
var reload_t := 0.0
var switching := 0.0
var melee_t := 0.0
var ads := 0.0
var sprint_blend := 0.0
var crouching := false
var sprinting := false
var spread := 0.0
var recoil := 0.0
var kick := 0.0
var shake := 0.0
var bob_t := 0.0
var step_dist := 0.0
var grenade_cd := 0.0
var binocs := false
var yaw := 0.0
var pitch := 0.0
var sway := Vector2.ZERO
var noise_level := 0.0   # how loud the player is right now (0..1), read by enemies

var head: Node3D
var cam: Camera3D
var vm: Node3D
var gun_holder: Node3D
var gun_models := {}
var flash_mesh: MeshInstance3D
var flash_light: OmniLight3D
var flash_t := 0.0
var shape: CapsuleShape3D
var col: CollisionShape3D
var chute: Node3D
var chute_speed := 9.0
var ride_target: Node3D = null
var ride_offset := Vector3.ZERO
var wind_player: AudioStreamPlayer

var stats := {"shots": 0, "hits": 0, "headshots": 0, "kills": 0, "stealth_kills": 0}


func _ready() -> void:
	add_to_group("player")
	add_to_group("damageable")
	collision_layer = 2
	collision_mask = 1 | 4
	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(50)
	shape = CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = STAND_H
	col = CollisionShape3D.new()
	col.shape = shape
	col.position.y = STAND_H / 2.0
	add_child(col)
	head = Node3D.new()
	head.position.y = EYE_STAND
	add_child(head)
	cam = Camera3D.new()
	cam.fov = 75.0
	cam.near = 0.01
	cam.far = 2500.0
	head.add_child(cam)
	cam.current = true
	vm = Node3D.new()
	vm.scale = Vector3.ONE * 0.1   # tiny + close = never clips into walls
	cam.add_child(vm)
	gun_holder = Node3D.new()
	vm.add_child(gun_holder)
	flash_light = OmniLight3D.new()
	flash_light.light_color = Color(1.0, 0.75, 0.4)
	flash_light.omni_range = 7.0
	flash_light.light_energy = 0.0
	flash_light.position = Vector3(0.05, -0.05, -0.6)
	cam.add_child(flash_light)
	flash_mesh = MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = 0.05
	fm.height = 0.1
	flash_mesh.mesh = fm
	flash_mesh.material_override = Fx.mats["flash"]
	flash_mesh.scale = Vector3(1.2, 1.2, 2.6)
	flash_mesh.visible = false
	flash_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gun_holder.add_child(flash_mesh)
	wind_player = AudioStreamPlayer.new()
	wind_player.stream = Sfx.streams.get("freefall")
	wind_player.volume_db = -80.0
	add_child(wind_player)


## Give the player a loadout: ["knife", "m9", "m4"] etc.
func give_loadout(ids: Array, start: String) -> void:
	for id in ids:
		give_weapon(id, true)
	equip(start, true)


func give_weapon(id: String, quiet := false) -> bool:
	var d: Dictionary = Weapons.get_def(id)
	if d.is_empty():
		return false
	if inv.has(id):
		if d.get("melee", false):
			return false
		var before: int = inv[id].reserve
		inv[id].reserve = mini(inv[id].reserve + d.mag, d.max_reserve)
		return inv[id].reserve > before
	inv[id] = {"mag": d.get("mag", 0), "reserve": d.get("start_reserve", 0)}
	_build_gun_model(id)
	if not quiet:
		Sfx.play("pickup", -6.0)
	return true


var _sleeve_mat: Material
var _glove_mat: Material


func _build_gun_model(id: String) -> void:
	var d: Dictionary = Weapons.get_def(id)
	var holder := Node3D.new()
	holder.visible = false
	gun_holder.add_child(holder)
	gun_models[id] = holder
	if _build_body_view(id, holder, d):
		Geo_no_shadow(holder)
		return
	var model: Node3D = Models.weapon(d.model)
	holder.add_child(model)
	model.position = d.get("vm_offset", Vector3.ZERO)
	model.rotation += d.get("vm_rot", Vector3.ZERO)
	_build_arms(holder, d)
	Geo_no_shadow(holder)


# ---- first-person body: Kade's own arms and gloves, posed in the Mixamo "Firing Rifle" stance,
# ---- with the camera at his eyes and the weapon in his right hand.
var fp_hip := {}      # weapon id -> gun_holder position at the hip
var fp_ads := {}      # weapon id -> gun_holder position when aiming
var fp_muzzle := {}   # weapon id -> Node3D at the muzzle (for the flash)
const FP_GRIP := {"m4": 0.17, "ak": 0.2, "svd": 0.3, "m9": 0.03, "knife": 0.08}
## height of the sight line above the hand (rigged weapon meshes have unreliable bounds, so these are measured by eye)
const FP_SIGHT := {"m4": 0.095, "ak": 0.085, "svd": 0.14, "m9": 0.075, "knife": 0.06}


func _mesh_aabb(n: Node3D, space: Node3D) -> AABB:
	var inv := space.global_transform.affine_inverse()
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = (inv * mi.global_transform) * mi.mesh.get_aabb()
		out = a if first else out.merge(a)
		first = false
	if n is MeshInstance3D:
		out = (inv * n.global_transform) * n.mesh.get_aabb()
	return out


func _build_body_view(id: String, holder: Node3D, d: Dictionary) -> bool:
	if not FP_GRIP.has(id) or not Models.has(d.model):
		return false
	var root := Node3D.new()
	holder.add_child(root)
	var k := Models.character("kade")
	root.add_child(k)
	var skel: Skeleton3D = k.find_children("*", "Skeleton3D", true, false)[0] if k.find_children("*", "Skeleton3D", true, false).size() > 0 else null
	if skel == null:
		holder.remove_child(root)
		root.free()
		return false
	var ap := AnimationPlayer.new()
	k.add_child(ap)
	ap.add_animation_library("", Models.anim_library("kade"))
	ap.play("fire")
	ap.seek(0.05, true)
	ap.pause()
	skel.force_update_all_bone_transforms()
	var rh := skel.find_bone("mixamorig_RightHand")
	var lh := skel.find_bone("mixamorig_LeftHand")
	var hd := skel.find_bone("mixamorig_Head")
	if rh < 0 or lh < 0 or hd < 0:
		holder.remove_child(root)
		root.free()
		return false
	# work in root space (= real-size metres; the character model carries its own import scale)
	var to_r := root.global_transform.affine_inverse() * skel.global_transform
	var rt: Transform3D = to_r * skel.get_bone_global_pose(rh)
	var lt: Transform3D = to_r * skel.get_bone_global_pose(lh)
	var ht: Transform3D = to_r * skel.get_bone_global_pose(hd)
	var aim := (lt.origin - rt.origin).normalized()
	var flat := Vector3(aim.x, 0, aim.z).normalized()
	var eye := ht.origin + Vector3(0, 0.07, 0) + flat * 0.1
	# the camera is the head: fold the neck and head away (into the base of the neck, behind the camera)
	var nk := skel.find_bone("mixamorig_Neck")
	skel.set_bone_pose_scale(nk if nk >= 0 else hd, Vector3.ZERO)
	# the weapon in the right hand, barrel along the aim line
	var ba := BoneAttachment3D.new()
	ba.bone_name = "mixamorig_RightHand"
	skel.add_child(ba)
	var gun := Node3D.new()
	ba.add_child(gun)
	var gun_k := Transform3D(Basis.looking_at(aim, Vector3.UP), rt.origin)
	gun.transform = rt.affine_inverse() * gun_k   # cancels the bone's scale too
	var m := Models.weapon(d.model)
	gun.add_child(m)
	m.position = Vector3(0, 0.035 if id != "knife" else 0.0, -FP_GRIP[id])
	var gun_len: float = float(Models.DEFS[d.model].size)
	var muzzle := Node3D.new()
	gun.add_child(muzzle)
	muzzle.position = Vector3(0, FP_SIGHT[id] * 0.6, -FP_GRIP[id] - gun_len * 0.5)
	fp_muzzle[id] = muzzle
	# line the aim up with the camera: eye -> origin, aim -> -Z
	var r := Basis.looking_at(aim, Vector3.UP).inverse()
	root.transform = Transform3D(r, -(r * eye))
	# sight picture: the top of the weapon just in front of the grip sits on the screen centre
	var sight_k: Vector3 = gun_k * Vector3(0, FP_SIGHT[id], -FP_GRIP[id] + 0.02)
	var sight_v: Vector3 = root.transform * sight_k
	# aiming: rear sight just under the screen centre, 30 cm in front of the eye
	var ads_p := Vector3(-sight_v.x, -sight_v.y - 0.035, -0.34 - sight_v.z)
	fp_ads[id] = ads_p
	# hip: lower right and further out, so both forearms and gloves are in view
	var hip_shift: Vector3 = {"knife": Vector3(0.07, -0.09, -0.06)}.get(id, Vector3(0.06, -0.075, -0.06))
	fp_hip[id] = ads_p + hip_shift
	return true


func _arm_materials() -> void:
	if _sleeve_mat != null:
		return
	var k := Models.character("kade")
	for mi in k.find_children("*", "MeshInstance3D", true, false):
		var m = mi.get_active_material(0)
		if m != null:
			_sleeve_mat = m
			break
	k.free()
	if _sleeve_mat == null:
		_sleeve_mat = Fx.mats["sleeve"]
	var g := StandardMaterial3D.new()
	g.albedo_color = Color(0.09, 0.085, 0.08)
	g.roughness = 0.75
	_glove_mat = g


## Forearms + gloved hands holding the weapon (in weapon-holder space).
func _build_arms(holder: Node3D, d: Dictionary) -> void:
	_arm_materials()
	var grip: Vector3 = d.get("grip", Vector3(0, -0.06, 0.0))
	_arm(holder, Vector3(0.2, -0.42, 0.38), grip + Vector3(0.012, 0, 0), true)
	if d.has("fore"):
		_arm(holder, Vector3(-0.36, -0.4, 0.16), d.fore + Vector3(-0.012, -0.012, 0), false)


func _arm(holder: Node3D, elbow: Vector3, hand: Vector3, right: bool) -> void:
	var v := hand - elbow
	var length := v.length()
	var y := v / length
	var x := y.cross(Vector3.FORWARD).normalized()
	if x.length() < 0.1:
		x = Vector3.RIGHT
	var z := x.cross(y).normalized()
	var fore := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.036
	cm.height = length + 0.08
	cm.radial_segments = 12
	fore.mesh = cm
	fore.material_override = _sleeve_mat
	fore.transform = Transform3D(Basis(x, y, z), elbow + v * 0.5)
	holder.add_child(fore)
	var cuff := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 0.04
	cy.bottom_radius = 0.04
	cy.height = 0.05
	cuff.mesh = cy
	cuff.material_override = _glove_mat
	cuff.transform = Transform3D(Basis(x, y, z), hand - y * 0.06)
	holder.add_child(cuff)
	var glove := MeshInstance3D.new()
	var gm := CapsuleMesh.new()
	gm.radius = 0.03
	gm.height = 0.12
	glove.mesh = gm
	glove.material_override = _glove_mat
	# fist wrapped around the grip: lying across the weapon
	glove.transform = Transform3D(Basis(Vector3.FORWARD, PI / 2.0 if right else -PI / 2.0).rotated(Vector3.UP, 0.25 if right else -0.25), hand + Vector3(0, 0.0, 0.0))
	holder.add_child(glove)
	var thumb := MeshInstance3D.new()
	var tm := CapsuleMesh.new()
	tm.radius = 0.014
	tm.height = 0.06
	thumb.mesh = tm
	thumb.material_override = _glove_mat
	thumb.position = hand + Vector3(-0.02 if right else 0.02, 0.025, -0.02)
	thumb.rotation = Vector3(-1.1, 0, 0)
	holder.add_child(thumb)


func Geo_no_shadow(n: Node) -> void:
	if n is GeometryInstance3D:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		Geo_no_shadow(c)


func equip(id: String, instant := false) -> void:
	if not inv.has(id) or id == current:
		return
	reloading = false
	for k in gun_models:
		gun_models[k].visible = false
	current = id
	gun_models[id].visible = true
	switching = 0.0 if instant else 0.45
	ads = 0.0
	weapon_changed.emit(id)
	if not instant:
		Sfx.play("pickup", -12.0, 0.1)


func wdef() -> Dictionary:
	return Weapons.get_def(current)


func _cycle(dirn: int) -> void:
	var owned := []
	for id in Weapons.ORDER:
		if inv.has(id):
			owned.append(id)
	if owned.is_empty():
		return
	var i := owned.find(current)
	equip(owned[(i + dirn + owned.size()) % owned.size()])


func _slot(n: int) -> void:
	var options := []
	for id in Weapons.ORDER:
		if inv.has(id) and Weapons.get_def(id).slot == n:
			options.append(id)
	if options.is_empty():
		return
	var i := options.find(current)
	equip(options[(i + 1) % options.size()])


# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if dead or not controls_enabled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var zoom := 1.0
		if binocs:
			zoom = 0.25
		elif ads > 0.5 and wdef().get("scope", false):
			zoom = 0.18
		var s: float = Game.sensitivity * 0.01 * lerpf(1.0, 0.55, ads) * zoom
		yaw -= event.relative.x * s
		pitch = clampf(pitch - event.relative.y * s, -1.45, 1.45)
		sway += Vector2(event.relative.x, event.relative.y) * 0.00012
		sway = sway.limit_length(0.04)
		return
	if mode != Mode.WALK:
		return
	if event.is_action_pressed("crouch"):
		crouching = not crouching
	elif event.is_action_pressed("reload"):
		start_reload()
	elif event.is_action_pressed("grenade"):
		throw_grenade()
	elif event.is_action_pressed("medkit"):
		use_medkit()
	elif event.is_action_pressed("binoculars"):
		binocs = not binocs
		Sfx.play("pickup", -14.0, 0.0)
	elif event.is_action_pressed("next_weapon"):
		_cycle(1)
	elif event.is_action_pressed("prev_weapon"):
		_cycle(-1)
	else:
		for n in range(1, 6):
			if event.is_action_pressed("slot%d" % n):
				_slot(n)


# ---------------------------------------------------------------- physics

func _physics_process(delta: float) -> void:
	clock += delta
	invuln = maxf(invuln - delta, 0.0)
	noise_level = move_toward(noise_level, 0.0, delta * 1.5)
	match mode:
		Mode.FREEFALL:
			_freefall(delta)
			return
		Mode.CANOPY:
			_canopy(delta)
			return
		Mode.RIDE:
			if ride_target != null and is_instance_valid(ride_target):
				global_position = ride_target.global_transform * ride_offset
				global_rotation = Vector3(0, ride_target.global_rotation.y + ride_yaw, 0)
				yaw = rotation.y
			velocity = Vector3.ZERO
			return
	if dead:
		velocity.x = 0.0
		velocity.z = 0.0
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
		move_and_slide()
		return
	var input_dir := Vector2.ZERO
	if controls_enabled:
		input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var firing := controls_enabled and Input.is_action_pressed("fire")
	var want_ads: bool = controls_enabled and Input.is_action_pressed("aim") and not reloading and not binocs and switching <= 0.0 and not wdef().get("melee", false)
	ads = move_toward(ads, 1.0 if want_ads else 0.0, delta * 7.0)
	sprinting = controls_enabled and Input.is_action_pressed("sprint") and input_dir.y < -0.3 and ads < 0.2 and not firing and not binocs
	if sprinting and crouching:
		crouching = false
	sprint_blend = move_toward(sprint_blend, 1.0 if sprinting else 0.0, delta * 6.0)
	var speed := WALK
	if sprinting:
		speed = SPRINT
	elif crouching:
		speed = CROUCH
	speed = lerpf(speed, minf(speed, ADS_MOVE), ads)
	if binocs:
		speed = minf(speed, 1.5)
	var wish := Basis(Vector3.UP, yaw) * Vector3(input_dir.x, 0.0, input_dir.y)
	var accel := 11.0 if is_on_floor() else 2.5
	var k := 1.0 - exp(-accel * delta)
	velocity.x = lerpf(velocity.x, wish.x * speed, k)
	velocity.z = lerpf(velocity.z, wish.z * speed, k)
	if is_on_floor():
		if controls_enabled and Input.is_action_just_pressed("jump"):
			if crouching:
				crouching = false
			else:
				velocity.y = JUMP_V
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()
	rotation.y = yaw
	var target_h := CROUCH_H if crouching else STAND_H
	shape.height = move_toward(shape.height, target_h, delta * 4.0)
	col.position.y = shape.height / 2.0
	head.position.y = move_toward(head.position.y, EYE_CROUCH if crouching else EYE_STAND, delta * 4.0)
	var hs := Vector2(velocity.x, velocity.z).length()
	if sprinting and hs > 4.0:
		noise_level = maxf(noise_level, 0.5)
	elif hs > 2.0 and not crouching:
		noise_level = maxf(noise_level, 0.2)
	_weapon_logic(delta)
	_footsteps(delta)


func _weapon_logic(delta: float) -> void:
	fire_cd -= delta
	grenade_cd -= delta
	melee_t = maxf(melee_t - delta, 0.0)
	spread = move_toward(spread, 0.0, delta * 0.08)
	if switching > 0.0:
		switching -= delta
		return
	if current == "":
		return
	var d := wdef()
	if reloading:
		reload_t -= delta
		if reload_t <= 0.0:
			var st: Dictionary = inv[current]
			var take := mini(d.mag - st.mag, st.reserve)
			st.mag += take
			st.reserve -= take
			reloading = false
	if not controls_enabled or binocs:
		return
	var trigger: bool = Input.is_action_pressed("fire") if d.get("auto", false) else Input.is_action_just_pressed("fire")
	if d.get("melee", false):
		if trigger and fire_cd <= 0.0:
			_melee()
		return
	if trigger and fire_cd <= 0.0 and not reloading and sprint_blend < 0.35:
		if inv[current].mag > 0:
			_fire()
		else:
			Sfx.play("empty_click", -6.0)
			fire_cd = 0.25
			start_reload()


func _fire() -> void:
	var d := wdef()
	inv[current].mag -= 1
	fire_cd = d.rate
	stats.shots += 1
	Sfx.play(d.sound, -3.0 if not d.silenced else -6.0, 0.05)
	var loud := 9.0 if d.silenced else 55.0
	noise_level = 1.0 if not d.silenced else 0.3
	get_tree().call_group("enemy", "hear_noise", global_position, loud, not d.silenced)
	if not d.silenced:
		flash_t = 0.045
		flash_mesh.visible = true
		flash_mesh.rotation.z = randf() * TAU
		if fp_muzzle.has(current):
			flash_mesh.global_position = fp_muzzle[current].global_position
		flash_light.light_energy = 3.0
	var hspeed := Vector2(velocity.x, velocity.z).length()
	var cone: float = lerpf(d.hip, d.ads_spread, ads) + spread + hspeed * 0.0025 * (1.0 - ads * 0.7)
	if crouching:
		cone *= 0.75
	if not is_on_floor():
		cone += 0.03
	spread = minf(spread + d.recoil * 0.3 * (1.0 - ads * 0.75), 0.035)
	var b := cam.global_transform.basis
	var dir := (-b.z + b.x * randf_range(-cone, cone) + b.y * randf_range(-cone, cone)).normalized()
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 900.0, 1 | 4, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		_process_hit(hit, from, d)
	var k_amt: float = d.recoil * randf_range(0.8, 1.2) * lerpf(1.0, 0.6, ads) * (0.75 if crouching else 1.0)
	pitch = clampf(pitch + k_amt * 0.55, -1.45, 1.45)
	recoil += k_amt * 0.45
	yaw += randf_range(-0.3, 0.35) * k_amt * lerpf(1.0, 0.6, ads)
	kick = 1.0


func _process_hit(hit: Dictionary, from: Vector3, d: Dictionary) -> void:
	var c = hit.collider
	var pos: Vector3 = hit.position
	var n: Vector3 = hit.normal
	if c != null and c.is_in_group("enemy") and c.has_method("take_damage"):
		var headshot: bool = pos.y - c.global_position.y > 1.5
		var dmg: float = d.head if headshot else d.damage
		if from.distance_to(pos) > 60.0 and not d.get("scope", false):
			dmg *= 0.8
		var killed: bool = c.take_damage(dmg, global_position, headshot, "bullet")
		stats.hits += 1
		if killed:
			stats.kills += 1
			if headshot:
				stats.headshots += 1
		hit_confirmed.emit(killed, headshot)
		Fx.impact(pos, n, true)
		Sfx.play("kill_confirm" if killed else "hitmarker", -10.0, 0.0)
	elif c != null and c.has_method("take_damage"):
		c.take_damage(d.damage, global_position, false, "bullet")
		Fx.impact(pos, n, false)
	else:
		Fx.impact(pos, n, false)
		Fx.bullet_hole(pos, n)


func _melee() -> void:
	var d := wdef()
	fire_cd = d.rate
	melee_t = 0.35
	Sfx.play("knife_swing", -6.0)
	var from := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.create(from, from + fwd * d.range, 1 | 4, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		# forgiving sweep for enemies just off-centre
		for e in get_tree().get_nodes_in_group("enemy"):
			var to: Vector3 = (e.global_position + Vector3.UP * 1.2) - from
			if to.length() < d.range + 0.3 and fwd.dot(to.normalized()) > 0.75:
				hit = {"collider": e, "position": e.global_position + Vector3.UP * 1.2, "normal": -fwd}
				break
	if hit.is_empty():
		return
	var c = hit.collider
	if c != null and c.is_in_group("enemy"):
		var silent: bool = c.has_method("is_unaware") and c.is_unaware()
		var killed: bool = c.take_damage(999.0 if silent else 65.0, global_position, false, "knife")
		Sfx.play("knife_hit", -4.0)
		Fx.impact(hit.position, hit.normal, true)
		hit_confirmed.emit(killed, false)
		if killed:
			stats.kills += 1
			if silent:
				stats.stealth_kills += 1
	elif c != null and c.has_method("take_damage"):
		c.take_damage(30.0, global_position, false, "knife")


func _footsteps(delta: float) -> void:
	if not is_on_floor():
		return
	step_dist += Vector2(velocity.x, velocity.z).length() * delta
	var stride := 2.6 if sprinting else 2.0
	if step_dist > stride:
		step_dist = 0.0
		if not crouching:
			Sfx.play("step%d" % randi_range(1, 3), -11.0 if sprinting else -17.0, 0.1)


# ---------------------------------------------------------------- third-person body (skydive / parachute)

var body: Node3D
var body_ap: AnimationPlayer
var tp_cam: Camera3D


func _ensure_body() -> void:
	if body != null:
		return
	body = Models.character("kade")
	body.rotation.y = PI
	add_child(body)
	body_ap = AnimationPlayer.new()
	body.add_child(body_ap)
	body_ap.add_animation_library("", Models.anim_library("kade"))
	tp_cam = Camera3D.new()
	tp_cam.far = 6000.0
	tp_cam.fov = 70.0
	add_child(tp_cam)
	body.visible = false


func third_person(on: bool, pose := "freefall") -> void:
	_ensure_body()
	body.visible = on
	if on:
		body_ap.play(pose, 0.3)
		tp_cam.current = true
	else:
		cam.current = true


func _tp_update(delta: float) -> void:
	if body == null or not body.visible:
		return
	var target_rot := Vector3(-1.35, PI, 0) if mode == Mode.FREEFALL else Vector3(0, PI, 0)
	body.rotation = body.rotation.lerp(target_rot, 1.0 - exp(-4.0 * delta))
	body.position = Vector3(0, 0.9, 0) if mode == Mode.FREEFALL else Vector3(0, 0, 0)
	var off := Vector3(0, 3.2, 7.5) if mode == Mode.FREEFALL else Vector3(0, 4.5, 10.5)
	tp_cam.position = tp_cam.position.lerp(off, 1.0 - exp(-3.0 * delta))
	var look := Vector3(0, -2.5, -6.0) if mode == Mode.FREEFALL else Vector3(0, 2.5, -4.0)
	tp_cam.look_at(global_transform * look, Vector3.UP)


# ---------------------------------------------------------------- parachute

func start_freefall(from_pos: Vector3, heading: float) -> void:
	mode = Mode.FREEFALL
	global_position = from_pos
	set_yaw(heading)
	pitch = -0.9
	velocity = Basis(Vector3.UP, heading) * Vector3(0, 0, -20)
	vm.visible = false
	third_person(true, "freefall")
	tp_cam.position = Vector3(0, 3.2, 7.5)
	wind_player.volume_db = -4.0
	wind_player.play()
	if not wind_player.finished.is_connected(wind_player.play):
		wind_player.finished.connect(wind_player.play)


func altitude() -> float:
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + Vector3.DOWN * 3000.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return global_position.y - hit.position.y if not hit.is_empty() else global_position.y


func _freefall(delta: float) -> void:
	var input_dir := Vector2.ZERO
	if controls_enabled:
		input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var wish := Basis(Vector3.UP, yaw) * Vector3(input_dir.x, 0.0, input_dir.y) * 14.0
	velocity.x = lerpf(velocity.x, wish.x, 1.0 - exp(-1.2 * delta))
	velocity.z = lerpf(velocity.z, wish.z, 1.0 - exp(-1.2 * delta))
	velocity.y = move_toward(velocity.y, -52.0, 9.8 * delta)
	rotation.y = yaw
	shake = maxf(shake, 0.12)
	move_and_slide()
	var alt := altitude()
	if (controls_enabled and Input.is_action_just_pressed("jump") and alt < 650.0) or alt < 160.0:
		open_chute()
	if is_on_floor():
		_land(true)


func open_chute() -> void:
	mode = Mode.CANOPY
	Sfx.play("chute_open", 0.0, 0.0)
	wind_player.volume_db = -16.0
	add_shake(0.6)
	if Models.has("parachute"):
		chute = Models.make("parachute", false)
		add_child(chute)
		chute.position = Vector3(0, 7.0, 0.0)
		chute.scale = Vector3.ONE * 0.2
		var tw := chute.create_tween()
		tw.tween_property(chute, "scale", Vector3.ONE, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	third_person(true, "idle")
	chute_speed = 9.0


func _canopy(delta: float) -> void:
	var steer := 0.0
	var brake := 0.0
	if controls_enabled:
		steer = Input.get_axis("move_right", "move_left")
		brake = Input.get_axis("move_forward", "move_back")
	yaw += steer * 0.7 * delta
	chute_speed = move_toward(chute_speed, 9.0 - brake * 5.0, delta * 4.0)
	var fwd := Basis(Vector3.UP, yaw) * Vector3(0, 0, -1)
	velocity.x = fwd.x * chute_speed
	velocity.z = fwd.z * chute_speed
	velocity.y = move_toward(velocity.y, -4.5 - brake * 1.5, 30.0 * delta)
	rotation.y = yaw
	if chute != null:
		chute.rotation.z = lerpf(chute.rotation.z, steer * 0.25, delta * 3.0)
	move_and_slide()
	if is_on_floor() or altitude() < 0.4:
		_land(false)


func _land(hard: bool) -> void:
	mode = Mode.WALK
	velocity = Vector3.ZERO
	wind_player.stop()
	Sfx.play("land", -2.0)
	add_shake(0.5)
	if hard and not god:
		take_damage(200.0, global_position, false, "fall")
	if chute != null:
		var c := chute
		chute = null
		var p := c.global_transform
		remove_child(c)
		Fx.root().add_child(c)
		c.global_transform = p
		var tw := c.create_tween()
		tw.tween_property(c, "global_position", p.origin + Vector3(2.5, -5.5, 2.0), 2.2)
		tw.parallel().tween_property(c, "scale", Vector3(1.0, 0.15, 1.0), 2.2)
		tw.tween_interval(20.0)
		tw.tween_callback(c.queue_free)
	vm.visible = true
	pitch = 0.0
	if body != null:
		third_person(false)
	landed.emit()


# ---------------------------------------------------------------- riding (helicopter / cutscenes)

var ride_yaw := 0.0


## Ride along with `target` (a helicopter). With `show_body` the player's character is drawn
## at the spot (the mission supplies the cinematic camera).
func ride(target: Node3D, local_offset: Vector3, show_body := false, yaw := 0.0) -> void:
	mode = Mode.RIDE
	ride_target = target
	ride_offset = local_offset
	ride_yaw = yaw
	if show_body:
		_ensure_body()
		body.visible = true
		body_ap.play("idle", 0.3)
	controls_enabled = false
	vm.visible = false
	binocs = false
	col.disabled = true


func stop_ride(at: Vector3) -> void:
	mode = Mode.WALK
	ride_target = null
	global_position = at
	controls_enabled = true
	vm.visible = true
	if body != null:
		body.visible = false
	cam.current = true
	col.disabled = false
	velocity = Vector3.ZERO


# ---------------------------------------------------------------- visuals

func _process(delta: float) -> void:
	_tp_update(delta)
	if flash_t > 0.0:
		flash_t -= delta
		if flash_t <= 0.0:
			flash_mesh.visible = false
			flash_light.light_energy = 0.0
	recoil = lerpf(recoil, 0.0, 1.0 - exp(-9.0 * delta))
	kick = lerpf(kick, 0.0, 1.0 - exp(-16.0 * delta))
	if dead:
		return
	head.rotation.x = pitch + recoil
	shake = move_toward(shake, 0.0, delta * 1.6)
	var hs := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and hs > 0.5 and mode == Mode.WALK:
		bob_t += delta * hs * 1.7
	var bob_amt := clampf(hs / 6.0, 0.0, 1.0) * (1.0 - ads * 0.85) * (1.0 if mode == Mode.WALK else 0.0)
	var bob := Vector3(cos(bob_t) * 0.03, absf(sin(bob_t)) * 0.04, 0.0) * bob_amt
	cam.position = Vector3(0.0, bob.y * 0.6, 0.0) + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0.0) * shake * 0.06
	cam.rotation.z = randf_range(-1, 1) * shake * 0.02
	var d := wdef()
	var target_fov := 75.0
	if binocs:
		target_fov = 14.0
	elif ads > 0.0:
		target_fov = lerpf(75.0, d.get("ads_fov", 55.0), ads)
	cam.fov = lerpf(cam.fov, target_fov + sprint_blend * 6.0, 1.0 - exp(-14.0 * delta))
	var scoped: bool = d.get("scope", false) and ads > 0.85
	vm.visible = mode == Mode.WALK and not binocs and not scoped
	if current == "":
		return
	sway = sway.lerp(Vector2.ZERO, 1.0 - exp(-8.0 * delta))
	var rl := 0.0
	if reloading:
		rl = sin((1.0 - reload_t / maxf(d.get("reload", 2.0), 0.1)) * PI)
	var sw := 0.0
	if switching > 0.0:
		sw = clampf(switching / 0.45, 0.0, 1.0)
	var hip: Vector3 = fp_hip.get(current, d.get("hip_pos", Vector3(0.2, -0.22, -0.5)))
	var adsp: Vector3 = fp_ads.get(current, d.get("ads_pos", Vector3(0.0, -0.11, -0.36)))
	var p := hip.lerp(adsp, ads)
	p += Vector3(bob.x, -bob.y, 0.0) * (1.0 - ads)
	p += Vector3(-sway.x, sway.y, 0.0) * 0.6 * (1.0 - ads * 0.8)
	p.z += kick * 0.05
	p += Vector3(-0.04, -0.12, 0.05) * rl
	p += Vector3(-0.06, -0.07, 0.03) * sprint_blend
	p += Vector3(0.0, -0.3, 0.1) * sw
	var stab := sin(clampf(melee_t / 0.35, 0.0, 1.0) * PI)
	p += Vector3(-0.08, 0.04, -0.18) * stab
	gun_holder.position = p
	gun_holder.rotation = Vector3(kick * 0.06 - rl * 0.5 - sprint_blend * 0.25 - stab * 0.4, sprint_blend * 0.8 + rl * 0.3, rl * 0.5 + sway.x * 0.5)


# ---------------------------------------------------------------- actions / API

func start_reload() -> void:
	if current == "" or reloading or dead:
		return
	var d := wdef()
	if d.get("melee", false):
		return
	var st: Dictionary = inv[current]
	if st.mag >= d.mag or st.reserve <= 0:
		return
	reloading = true
	reload_t = d.reload
	Sfx.play(d.get("reload_sound", "reload"), -2.0, 0.0)


func throw_grenade() -> void:
	if grenades <= 0 or grenade_cd > 0.0 or dead or reloading:
		return
	grenades -= 1
	grenade_cd = 1.0
	Sfx.play("pin_pull", -4.0)
	var g := GrenadeScript.new()
	Fx.root().add_child(g)
	var fwd := -cam.global_transform.basis.z
	g.global_position = cam.global_position + fwd * 0.6 + Vector3.DOWN * 0.15
	g.linear_velocity = fwd * 16.0 + Vector3.UP * 3.5 + velocity * 0.5
	g.angular_velocity = Vector3(randf(), randf(), randf()) * 8.0


func use_medkit() -> void:
	if medkits <= 0 or hp >= max_hp or dead:
		return
	medkits -= 1
	hp = minf(max_hp, hp + 55.0)
	Sfx.play("medkit", -4.0)


func take_damage(amount: float, from_pos: Vector3, _headshot := false, kind := "bullet") -> bool:
	if dead or god or invuln > 0.0:
		return false
	if kind == "bullet":
		amount *= Game.enemy_damage_mult()
	hp -= amount
	last_hurt = clock
	shake = minf(shake + (0.12 if kind == "bullet" else 0.6), 1.0)
	damaged.emit(from_pos)
	Sfx.play("hurt", -8.0)
	if hp <= 0.0:
		_die()
	return dead


func _die() -> void:
	hp = 0.0
	dead = true
	controls_enabled = false
	reloading = false
	binocs = false
	ads = 0.0
	vm.visible = false
	mode = Mode.WALK
	var tw := create_tween()
	tw.tween_property(head, "position:y", 0.35, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(cam, "rotation:z", 0.9, 0.7)
	died.emit()


func respawn(cp: Dictionary) -> void:
	dead = false
	controls_enabled = true
	mode = Mode.WALK
	hp = maxf(cp.get("hp", max_hp), 60.0)
	invuln = 3.0
	velocity = Vector3.ZERO
	global_position = cp.pos
	set_yaw(cp.yaw)
	pitch = 0.0
	inv = cp.inv.duplicate(true)
	medkits = maxi(cp.medkits, 1)
	grenades = cp.grenades
	crouching = false
	reloading = false
	head.position.y = EYE_STAND
	cam.rotation = Vector3.ZERO
	vm.visible = true
	col.disabled = false
	if body != null:
		third_person(false)
	var cur: String = cp.current
	current = ""
	equip(cur, true)


func checkpoint_data() -> Dictionary:
	return {"pos": global_position + Vector3.UP * 0.1, "yaw": yaw, "inv": inv.duplicate(true),
		"medkits": medkits, "grenades": grenades, "current": current, "hp": hp}


func set_yaw(y: float) -> void:
	yaw = y
	rotation.y = y


func look_at_point(p: Vector3) -> void:
	var d := p - head.global_position
	set_yaw(atan2(-d.x, -d.z))
	pitch = atan2(d.y, Vector2(d.x, d.z).length())
	head.rotation.x = pitch


func add_ammo_for(id: String, amount: int) -> bool:
	if not inv.has(id):
		return false
	var d: Dictionary = Weapons.get_def(id)
	var before: int = inv[id].reserve
	inv[id].reserve = mini(inv[id].reserve + amount, d.get("max_reserve", 999))
	return inv[id].reserve > before


func add_shake(a: float) -> void:
	shake = minf(shake + a, 1.0)


func get_eye_position() -> Vector3:
	return head.global_position


func get_aim_point() -> Vector3:
	return global_position + Vector3.UP * (0.8 if crouching else 1.25)


func ammo_text() -> String:
	if current == "" or wdef().get("melee", false):
		return ""
	return "%d / %d" % [inv[current].mag, inv[current].reserve]
