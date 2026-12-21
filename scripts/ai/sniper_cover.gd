extends Node3D
## A friendly sniper on a ridge (Rauf). Every few seconds he picks off a guard who is hunting or
## shooting at the player, if he can see him from his position. His character is drawn at the spot.

signal killed(enemy)

@export var range_m := 420.0
@export var only_hostile := true     # only guards who are alerted / attacking
@export var min_gap := 3.5
@export var max_gap := 6.0
@export var callouts := ["m7_rauf_kill_1", "m7_rauf_kill_2", "m7_rauf_kill_3"]

var active := true
var kills := 0
var cd := 4.0
var said_t := 0.0
var body: Node3D


func _ready() -> void:
	body = Models.character("rauf")
	body.rotation.y = PI
	add_child(body)
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var src = mi.get_active_material(i)
			if src is BaseMaterial3D:
				var m: BaseMaterial3D = src.duplicate()
				m.albedo_color = m.albedo_color * Color(0.72, 0.78, 0.66)
				mi.set_surface_override_material(i, m)
	var ap := AnimationPlayer.new()
	body.add_child(ap)
	ap.add_animation_library("", Models.anim_library("rauf"))
	ap.play("fire")
	ap.seek(0.1, true)
	ap.pause()


func eye() -> Vector3:
	return global_position + Vector3.UP * 1.5


func _process(delta: float) -> void:
	said_t -= delta
	if not active:
		return
	cd -= delta
	if cd > 0.0:
		return
	cd = randf_range(min_gap, max_gap)
	var pl = get_tree().get_first_node_in_group("player")
	var best = null
	var best_score := INF
	for e in get_tree().get_nodes_in_group("enemy"):
		var d: float = e.global_position.distance_to(global_position)
		if d > range_m:
			continue
		var hostile: bool = e.state in [e.State.ATTACK, e.State.ALERT, e.State.ALARM_RUN]
		if only_hostile and not hostile:
			continue
		var head: Vector3 = e.global_position + Vector3.UP * 1.6
		var q := PhysicsRayQueryParameters3D.create(eye(), head, 1)
		if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			continue
		# the guard closest to the player goes first
		var score: float = e.global_position.distance_to(pl.global_position) if pl != null else d
		if score < best_score:
			best_score = score
			best = e
	if best == null:
		return
	var head2: Vector3 = best.global_position + Vector3.UP * 1.6
	Fx.tracer(eye(), head2)
	Sfx.play3d("sniper_shot", eye(), 6.0, 900.0)
	best.take_damage(500.0, global_position, true, "bullet")
	kills += 1
	killed.emit(best)
	if said_t <= 0.0 and callouts.size() > 0:
		said_t = 9.0
		Sfx.voice(callouts[kills % callouts.size()])
