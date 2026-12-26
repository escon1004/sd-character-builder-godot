class_name SDMergedCharacter
extends Node3D
## A finished character made by SDMerger. Its parts can no longer be changed; motions and expressions work.

var skeleton: Skeleton3D
var body: MeshInstance3D       ## Body, face, hair and clothes. Items in the hands, on the back and at the waist are extra.
var gear := {}                 ## slot -> BoneAttachment3D with the item, so it can be put away or thrown.
var swing := SDHairSwing.new()      ## Call swing.settle() after putting the character somewhere else.
## Hair, animal ears and tails swing after the movements of the body.
var hair_swing := true:
	set(v):
		hair_swing = v
		if skeleton and not v: swing.rest(); swing.settle()

var _player := SDMotionPlayer.new()
var _poses: Array[Transform3D] = []      # the standing pose


## One of SDCharacter.EXPRESSIONS; an empty name is the default face.
func set_expression(shape: String) -> void:
	for x in SDCharacter.EXPRESSIONS:
		var i := body.find_blend_shape_by_name(x) if x != "" else -1
		if i >= 0:
			body.set_blend_shape_value(i, 1.0 if x == shape else 0.0)


## Moves the irises like SDCharacter.look(): x to the left of the character, y up, both from -1 to 1.
func look(to: Vector2) -> void:
	SDIris.look(body, to)


## The motion played now, "" while the character stands still.
func get_motion() -> String:
	return _player.current()


## Plays a motion of the catalog again and again; "" stops it.
func play_motion(id: String) -> void:
	for b in _poses.size():
		skeleton.set_bone_pose(b, _poses[b])
	_player.play(id)


## Shows one moment of the motion played now, in seconds.
func show_motion_at(seconds: float) -> void:
	_player.show_at(seconds)


## Draw calls this character takes.
func draw_count() -> int:
	return SDMerger.draw_count(skeleton)


func _process(delta: float) -> void:
	_player.step(delta)
	if hair_swing:
		swing.step(delta)
