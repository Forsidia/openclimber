extends Area3D

# A spinning coin. Collecting it counts on the HUD and heals a little.

const SPIN_SPEED := 2.5

@onready var model: Node3D = $Model
@onready var pickup_sound: AudioStreamPlayer = $PickupSound

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _process(delta: float) -> void:
	model.rotate_y(SPIN_SPEED * delta)

func _on_body_entered(body: Node3D) -> void:
	if not model.visible or not body.has_method("collect_coin"):
		return

	body.collect_coin()
	model.visible = false
	pickup_sound.play()
	await pickup_sound.finished
	queue_free()
