extends PanelContainer

func display(actor: Dictionary) -> void:
	%ActorName.text = I18n.msg(actor.name_key)
	%ActorRole.text = I18n.msg("personality." + actor.personality) if not actor.personality.is_empty() else I18n.msg("ui.player")
	%ActorStats.text = GameText.actor_summary(actor)
	%ActorStatus.text = GameText.actor_status(actor)
	%Health.value = actor.health
	modulate = Color(0.65, 0.7, 0.75) if actor.is_evacuated or actor.is_dead else Color.WHITE
