extends CharacterBody3D
## A friendly character: follows the player (or waits when ordered), can be shot, and if `armed`
## fights back against guards who are hunting or shooting. Used for Nadia (escort) and Rauf (rescued).

signal died(ally)

const RUN := 4.6
const WALKSPD := 1.8
const GRAVITY := 14.0
const ALLY_LAYER := 16

@export var char_id := "kade"
@export var display_name := "ALLY"
@export var tint := Color(1, 1, 1)
@export var armed := false
@export var max_hp := 100.0

var hp := 100.0
var following := true
var dead := false
var player = null
var agent: NavigationAgent3D
var model: Node3D
var ap: AnimationPlayer
var skel: Skeleton3D
var gun: Node3D
var cur_anim := ""
var shot_cd := 0.0
var target = null
var think_t := 0.0
var hurt_said_t := 0.0
var name_tag: Label3D
var cower_t := 0.0          # unarmed allies duck and stay put while there is shooting close by


func _ready() -> void:
	hp = max_hp
	add_to_group("ally")
	collision_layer = ALLY_LAYER
	collision_mask = 1
	var cs := CollisionShape3D.new()
	var sh := CapsuleShape3D.new()
	sh.radius = 0.32
	sh.height = 1.8
	cs.shape = sh
	cs.position.y = 0.9
	add_child(cs)
	agent = NavigationAgent3D.new()
	agent.path_desired_distance = 0.8
	agent.target_desired_distance = 1.2
	agent.radius = 0.45
	agent.height = 1.8
	add_child(agent)
	model = Models.character(char_id)
	model.rotation.y = PI   # Mixamo characters face +Z; ours face -Z
	add_child(model)
	if tint != Color(1, 1, 1):
		_tint(model, tint)
	skel = model.find_children("*", "Skeleton3D", true, false)[0] if model.find_children("*", "Skeleton3D", true, false).size() > 0 else null
	ap = AnimationPlayer.new()
	model.add_child(ap)
	ap.add_animation_library("", Models.anim_library(char_id))
	_anim("idle" if armed else "idle_free")
	if armed:
		_attach_gun()
	name_tag = Label3D.new()
	name_tag.text = display_name
	name_tag.font_size = 40
	name_tag.pixel_size = 0.004
	name_tag.outline_size = 10
	name_tag.modulate = Color(0.55, 0.9, 1.0)
	name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_tag.no_depth_test = true
	name_tag.position = Vector3(0, 2.15, 0)
	add_child(name_tag)


func _tint(n: Node, c: Color) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var src = mi.get_active_material(i)
			if src is BaseMaterial3D:
				var m: BaseMaterial3D = src.duplicate()
				m.albedo_color = m.albedo_color * c
				mi.set_surface_override_material(i, m)


func _attach_gun() -> void:
	if skel == null:
		return
	var rh := skel.find_bone("mixamorig_RightHand")
	var lh := skel.find_bone("mixamorig_LeftHand")
	if rh < 0 or lh < 0:
		return
	ap.seek(0.4, true)
	var rt: Transform3D = skel.global_transform * skel.get_bone_global_pose(rh)
	var lt: Transform3D = skel.global_transform * skel.get_bone_global_pose(lh)
	var ba := BoneAttachment3D.new()
	ba.bone_name = "mixamorig_RightHand"
	skel.add_child(ba)
	gun = Node3D.new()
	ba.add_child(gun)
	var dir := (lt.origin - rt.origin).normalized()
	gun.transform = rt.affine_inverse() * Transform3D(Basis.looking_at(dir, Vector3.UP), rt.origin)
	var m := Models.weapon("ak", true)
	m.position = Vector3(0, 0.04, -0.2)
	gun.add_child(m)


func _anim(n: String, spd := 1.0, blend := 0.25) -> void:
	if cur_anim == n:
		ap.speed_scale = spd
		return
	if not ap.has_animation(n):
		n = n.trim_suffix("_free")
		if not ap.has_animation(n):
			return
	cur_anim = n
	ap.speed_scale = spd
	ap.play(n, blend)


## Hand the ally a rifle (a freed prisoner picks one up).
func arm() -> void:
	if armed:
		return
	armed = true
	_attach_gun()
	cur_anim = ""
	_anim("idle")


func get_aim_point() -> Vector3:
	return global_position + Vector3.UP * 1.3


func order_toggle() -> void:
	following = not following


func take_damage(amount: float, _from_pos: Vector3, _headshot := false, _kind := "bullet") -> bool:
	if dead:
		return false
	if not armed and cower_t > 0.0:
		amount *= 0.35       # crouched behind cover
	hp -= amount * Game.ally_damage_mult()
	if hp <= 0.0:
		_die()
		return true
	return false


func heal(amount: float) -> void:
	hp = minf(max_hp, hp + amount)


func _die() -> void:
	dead = true
	remove_from_group("ally")
	collision_layer = 0
	velocity = Vector3.ZERO
	name_tag.visible = false
	_anim("death", 1.0, 0.1)
	died.emit(self)


func _physics_process(delta: float) -> void:
	if dead:
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
			move_and_slide()
		return
	if player == null:
		player = get_tree().get_first_node_in_group("player")
		if player == null:
			return
	hurt_said_t -= delta
	think_t -= delta
	if armed and think_t <= 0.0:
		think_t = 0.35
		target = _pick_target()
	if not armed:
		cower_t -= delta
		if think_t <= 0.0:
			think_t = 0.4
			for e in get_tree().get_nodes_in_group("enemy"):
				if e.state == e.State.ATTACK and e.global_position.distance_to(global_position) < 32.0:
					cower_t = 4.0
					break
	var want := Vector3.ZERO
	var to_p: Vector3 = player.global_position - global_position
	to_p.y = 0.0
	var d := to_p.length()
	if following and d > 3.2 and not (not armed and cower_t > 0.0 and d < 25.0):
		var dest: Vector3 = player.global_position + (global_position - player.global_position).normalized() * 2.2
		want = _nav_dir(dest) * (RUN if d > 7.0 else WALKSPD * 1.5)
	if armed and target != null and is_instance_valid(target):
		var tp: Vector3 = target.global_position
		_face((tp - global_position), delta, 10.0)
		if want.length() < 0.1 or d < 6.0:
			want = Vector3.ZERO
		shot_cd -= delta
		if shot_cd <= 0.0:
			_shoot_at(target)
			shot_cd = randf_range(0.35, 0.7)
	elif want.length() > 0.1:
		_face(want, delta, 8.0)
	elif d > 0.5:
		_face(to_p, delta, 3.0)
	velocity.x = want.x
	velocity.z = want.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
	move_and_slide()
	_animate()


func _pick_target():
	var best = null
	var best_d := 38.0
	for e in get_tree().get_nodes_in_group("enemy"):
		var dist: float = e.global_position.distance_to(global_position)
		if dist > best_d:
			continue
		# shoot guards who are hunting or shooting, or any guard very close
		if e.state in [e.State.ATTACK, e.State.ALERT, e.State.ALARM_RUN] or dist < 12.0:
			if _can_see(e.global_position + Vector3.UP * 1.4):
				best = e
				best_d = dist
	return best


func _can_see(p: Vector3) -> bool:
	var from := global_position + Vector3.UP * 1.5
	var q := PhysicsRayQueryParameters3D.create(from, p, 1, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _shoot_at(e) -> void:
	var from := global_position + Vector3.UP * 1.4 - global_transform.basis.z * 0.6
	if gun != null:
		from = gun.global_transform * Vector3(0, 0.06, -0.75)
	var aim: Vector3 = e.global_position + Vector3.UP * randf_range(1.0, 1.6)
	Sfx.play3d("rifle_shot", from, -4.0, 160.0)
	Fx.muzzle_flash(from)
	if randf() < 0.42:
		e.take_damage(randf_range(30.0, 45.0), global_position, false, "bullet")
		Fx.tracer(from, aim)
	else:
		Fx.tracer(from, aim + Vector3(randf_range(-1, 1), randf_range(-0.5, 0.8), randf_range(-1, 1)))
	_anim("fire")


func _nav_dir(dest: Vector3) -> Vector3:
	if agent.target_position.distance_to(dest) > 0.75:
		agent.target_position = dest
	var next := agent.get_next_path_position()
	var dir := next - global_position
	dir.y = 0.0
	if dir.length() < 0.05:
		dir = dest - global_position
		dir.y = 0.0
	return dir.normalized() if dir.length() > 0.01 else Vector3.ZERO


func _face(dir: Vector3, delta: float, spd: float) -> void:
	dir.y = 0.0
	if dir.length() < 0.01:
		return
	var target_yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * spd, 0.0, 1.0))


func _animate() -> void:
	var hs := Vector2(velocity.x, velocity.z).length()
	if not armed and cower_t > 0.0 and hs < 0.5:
		_anim("knife_idle")      # low crouch
		return
	if armed and target != null and is_instance_valid(target) and hs < 0.5:
		_anim("fire")
	elif hs > 3.0:
		_anim("run" if armed else "run_free", clampf(hs / 4.6, 0.7, 1.2))
	elif hs > 0.4:
		_anim("walk" if armed else "run_free", clampf(hs / 1.8, 0.6, 1.2) if armed else 0.55)
	else:
		_anim("idle" if armed else "idle_free")
