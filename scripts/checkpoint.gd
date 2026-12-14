extends Area3D

# A pad that becomes the player's respawn point and restores full health. The
# player respawns facing along the pad's -Z. Only the latest one is lit.

const RESPAWN_LIFT := 0.1

@onready var lit: Node3D = $Lit
@onready var chime_sound: AudioStreamPlayer = $ChimeSound

func _ready() -> void:
	lit.visible = false
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node3D) -> void:
	if not body.has_method("reach_checkpoint"):
		return

	body.reach_checkpoint(global_transform.translated(Vector3.UP * RESPAWN_LIFT))
	if lit.visible:
		return
	get_tree().call_group("checkpoint", "set_lit", false)
	set_lit(true)
	chime_sound.play()

func set_lit(value: bool) -> void:
	lit.visible = value
