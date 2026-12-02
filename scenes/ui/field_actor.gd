extends VBoxContainer

var previous_health: int = -1
var motion: Tween
var popup: Tween

func display(actor: Dictionary, variant: int, enemy: bool, bubble: String, acting: bool) -> void:
	PixelArt.dress($Body/Figure, variant, enemy)
	$Name.text = I18n.msg("hud.player") if actor.id == "player" else I18n.msg(actor.name_key)
	$Health.visible = not enemy
	$EnemyHealth.visible = enemy
	var bar: ProgressBar = $EnemyHealth if enemy else $Health
	if previous_health < 0:
		bar.max_value = [48, 40, 35][variant] if enemy else 80
	bar.value = actor.health
	var inactive: bool = not ActorRules.active(actor)
	$Body.modulate = Color(0.52, 0.52, 0.52, 0.65) if inactive else Color.WHITE
	$Bubble.text = GameText.actor_status(actor) if inactive else bubble
	if actor.is_down and enemy: $Bubble.text = I18n.msg("hud.out")
	if previous_health >= 0 and (actor.health != previous_health or acting):
		if motion: motion.kill()
		var resting: Vector2 = $Body/Figure.position
		var hit: bool = actor.health < previous_health
		var direction: int = -1 if enemy else 1
		$Body/Figure.position += Vector2(direction * (-13 if hit else 16), -6)
		motion = create_tween()
		motion.tween_property($Body/Figure, "position", resting, 0.24).set_trans(Tween.TRANS_QUAD)
		if actor.health != previous_health:
			if popup: popup.kill()
			$Body/Change.text = "%+d" % (int(actor.health) - previous_health)
			$Body/Change.modulate = Color(1, 0.56, 0.42) if hit else Color(0.59, 1, 0.59)
			$Body/Change.show()
			popup = create_tween()
			popup.tween_property($Body/Change, "modulate:a", 0.0, 0.47).set_delay(0.14)
			popup.tween_callback($Body/Change.hide)
	previous_health = actor.health
