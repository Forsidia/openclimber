extends CanvasLayer

# Health bar, coin count, screen-edge overlays for damage and healing, and the
# game over screen. Lives under the player and follows its signals.

const DAMAGE_TINT := Color(0.8, 0.03, 0.03)
const HEAL_TINT := Color(0.2, 0.9, 0.4)
const HEAL_FLASH := 0.35
# A light hit still shows clearly; heavier ones fill more of the screen edge.
const MIN_DAMAGE_FLASH := 0.45
const FLASH_FADE_SPEED := 1.4
# Below this share of full health the edges keep pulsing red.
const LOW_HEALTH := 0.35
const LOW_HEALTH_GLOW := 0.4
const PULSE_SPEED := 5.0
# The pale bar behind the health bar shows what was just lost, then catches up.
const TRAIL_DELAY := 0.4
const TRAIL_TIME := 0.5
const POPUP_RISE := 70.0
const POPUP_TIME := 0.9
const GAME_OVER_DELAY := 0.9
const GAME_OVER_FADE_TIME := 0.5

var _health := 0.0
var _max_health := 1.0
var _coin_total := 0
var _flash := 0.0
var _flash_tint := DAMAGE_TINT
var _time := 0.0
var _trail_tween: Tween
var _popup_tween: Tween
var _game_over_tween: Tween
var _popup_home := Vector2.ZERO

@onready var player = get_parent()
@onready var vignette: ShaderMaterial = ($Vignette as ColorRect).material
@onready var health_bar: ProgressBar = $HealthBar
@onready var health_trail: ProgressBar = $HealthTrail
@onready var coin_label: Label = $CoinLabel
@onready var damage_popup: Label = $DamagePopup
@onready var rope_hint: Label = $RopeHint
@onready var game_over: Control = $GameOver
@onready var continue_button: Button = $GameOver/Center/Box/ContinueButton
@onready var restart_button: Button = $GameOver/Center/Box/RestartButton

func _ready() -> void:
	_max_health = player.MAX_HEALTH
	_health = player.health
	for bar: ProgressBar in [health_bar, health_trail]:
		bar.max_value = _max_health
		bar.value = _health
	_coin_total = get_tree().get_nodes_in_group("coin").size()
	_on_coins_changed(0)
	_popup_home = damage_popup.position
	damage_popup.modulate.a = 0.0
	game_over.visible = false
	rope_hint.visible = false

	player.health_changed.connect(_on_health_changed)
	player.coins_changed.connect(_on_coins_changed)
	player.rope_changed.connect(rope_hint.set_visible)
	player.died.connect(_show_game_over)
	player.respawned.connect(_hide_game_over)
	continue_button.pressed.connect(player.respawn)
	restart_button.pressed.connect(_restart)

func _process(delta: float) -> void:
	_time += delta
	_flash = move_toward(_flash, 0.0, FLASH_FADE_SPEED * delta)

	var glow := 0.0
	if _health < _max_health * LOW_HEALTH:
		glow = LOW_HEALTH_GLOW * (0.75 + 0.25 * sin(_time * PULSE_SPEED))
	vignette.set_shader_parameter("tint", _flash_tint if _flash > glow else DAMAGE_TINT)
	vignette.set_shader_parameter("intensity", maxf(_flash, glow))

func _on_health_changed(health: float) -> void:
	var change := health - _health
	_health = health
	health_bar.value = health

	if _trail_tween != null:
		_trail_tween.kill()
	if change < 0.0:
		_flash_tint = DAMAGE_TINT
		_flash = lerpf(MIN_DAMAGE_FLASH, 1.0, -change / _max_health)
		_show_popup(-change)
		_trail_tween = create_tween()
		_trail_tween.tween_property(health_trail, "value", health, TRAIL_TIME).set_delay(TRAIL_DELAY)
	else:
		health_trail.value = health
		if change > 0.0:
			_flash_tint = HEAL_TINT
			_flash = HEAL_FLASH

func _show_popup(amount: float) -> void:
	if _popup_tween != null:
		_popup_tween.kill()
	damage_popup.text = "-%d" % ceili(amount)
	damage_popup.position = _popup_home
	damage_popup.modulate.a = 1.0
	_popup_tween = create_tween().set_parallel()
	_popup_tween.tween_property(damage_popup, "position:y", _popup_home.y - POPUP_RISE, POPUP_TIME).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_popup_tween.tween_property(damage_popup, "modulate:a", 0.0, POPUP_TIME).set_ease(Tween.EASE_IN)

func _on_coins_changed(count: int) -> void:
	coin_label.text = "Coins  %d / %d" % [count, _coin_total]

# Waits a moment so the fall is seen, and so a jump pressed on the way down
# does not choose a button.
func _show_game_over() -> void:
	game_over.modulate.a = 0.0
	_game_over_tween = create_tween()
	_game_over_tween.tween_interval(GAME_OVER_DELAY)
	_game_over_tween.tween_callback(game_over.show)
	_game_over_tween.tween_property(game_over, "modulate:a", 1.0, GAME_OVER_FADE_TIME)
	_game_over_tween.tween_callback(continue_button.grab_focus)

func _hide_game_over() -> void:
	if _game_over_tween != null:
		_game_over_tween.kill()
	game_over.hide()

func _restart() -> void:
	get_tree().reload_current_scene()
