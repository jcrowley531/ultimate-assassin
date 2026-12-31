class_name Person
extends Node3D
## One player as the others see them: walking legs, aiming arms, blaster, name and footsteps.

var body: MeshInstance3D
var arms := Node3D.new()
var hold := Node3D.new()
var legs: Array[MeshInstance3D] = []
var knees: Array[MeshInstance3D] = []
var tag := Label3D.new()
var steps := AudioStreamPlayer3D.new()
var team := 0
var look := 0
var gun := -1
var stride := 0.0
var swing := 0.0
var last_ammo := 1
var last_out := false
var _arm_mesh: MeshInstance3D


func _init(i: int, t: int) -> void:
	team = t
	look = i % 5
	body = Art.part("body%d%d" % [team, look], false, self)
	for x in [-0.095, 0.095]:
		var l := Art.part("thigh", false, self, Vector3(x, 0.86, 0))
		legs.append(l)
		knees.append(Art.part("shin%d" % team, false, l, Vector3(0, -0.41, -0.01)))
	arms.position.y = 1.38
	add_child(arms)
	hold.position = Vector3(0.05, -0.09, -0.3)
	arms.add_child(hold)
	tag.font = load("res://assets/fonts/bold.woff2")
	tag.font_size = 40
	tag.outline_size = 14
	tag.pixel_size = 0.005
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.modulate = Art.TEAM_COLOR[team].lerp(Color.WHITE, 0.65)
	tag.position.y = 2.12
	add_child(tag)
	steps.stream = load("res://assets/sounds/step.wav")
	steps.max_distance = 16.0
	steps.unit_size = 3.0
	steps.volume_db = -4.0
	add_child(steps)


func set_gun(g: int) -> void:
	if g == gun:
		return
	gun = g
	for c in hold.get_children():
		c.queue_free()
	Art.part("gun%d" % g, true, hold)
	if _arm_mesh:
		_arm_mesh.queue_free()
	_arm_mesh = Art.part("arm%d%d%d" % [team, look, 1 if g == 2 else 0], false, arms)


## Moves the model to where the player is now and animates the difference.
func show_body(b: Sim.Body, dt: float) -> void:
	set_gun(b.gun)
	var at := Vector3(b.pos.x, 0, b.pos.y)
	var d := at - Vector3(position.x, 0, position.z)
	var far := d.length()
	var back := -1.0 if d.dot(Vector3(-sin(b.yaw), 0, -cos(b.yaw))) < -0.001 else 1.0
	position = at + Vector3.UP * b.lift
	rotation.y = b.yaw
	arms.rotation.x = b.pitch
	var moving := far > 0.3 * dt and far < 1.0
	swing += ((1.0 if moving else 0.0) - swing) * minf(1.0, dt * 9.0)
	if far < 1.0:
		var was := floori(stride / PI)
		stride += far * 3.6 * back
		if floori(stride / PI) != was and visible and b.lift == 0.0 and b.duck < 0.5: # crouching is silent
			steps.volume_db = 1.0 if b.sprinting else -4.0
			steps.pitch_scale = randf_range(0.85, 1.15)
			steps.play()
	var tuck := minf(1.0, b.lift / 0.3)
	for k in 2:
		var a := stride + k * PI
		var reach := 0.85 if b.sprinting else 0.62
		legs[k].position.y = 0.86 - 0.45 * b.duck
		legs[k].rotation.x = lerpf(lerpf(sin(a) * reach * swing, 1.05 + sin(a) * 0.25 * swing, b.duck), 1.45, tuck)
		knees[k].rotation.x = lerpf(lerpf(-maxf(0.0, cos(a)) * 1.05 * swing - 0.04, -2.05 + sin(a) * 0.2 * swing, b.duck), -2.5, tuck)
	var up := absf(sin(stride)) * 0.035 * swing + sin(Time.get_ticks_msec() / 700.0 + look) * 0.004
	body.position.y = up - 0.012 * swing - 0.45 * b.duck
	arms.position.y = 1.38 + up - 0.45 * b.duck
	tag.position.y = 2.12 - 0.45 * b.duck
	body.rotation = Vector3((-0.16 if b.sprinting else -0.07) * swing, sin(stride) * 0.07 * swing, 0)
