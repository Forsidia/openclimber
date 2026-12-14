extends Control

# Pauses the whole game while shown. Its process mode is Always, so it still
# gets input then.

@onready var player = get_parent().get_parent()
@onready var resume_button: Button = $Center/Box/ResumeButton

func _ready() -> void:
	hide()
	resume_button.pressed.connect(_set_paused.bind(false))
	$Center/Box/RestartButton.pressed.connect(_restart)
	$Center/Box/QuitButton.pressed.connect(get_tree().quit)

func _input(event: InputEvent) -> void:
	# The game over screen has its own menu.
	if event.is_action_pressed("pause") and not player.is_dead:
		_set_paused(not visible)
		get_viewport().set_input_as_handled()

func _set_paused(paused: bool) -> void:
	get_tree().paused = paused
	visible = paused
	if paused:
		resume_button.grab_focus()

func _restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()
