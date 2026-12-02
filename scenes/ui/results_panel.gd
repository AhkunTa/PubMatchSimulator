extends Control

signal restart_requested
signal retry_requested

func _ready() -> void:
	%RestartButton.pressed.connect(func(): restart_requested.emit())
	%RestartButton.text = I18n.msg("ui.restart")
	%RetryButton.text = I18n.msg("ui.retry")
	%RetryButton.pressed.connect(func(): retry_requested.emit())

func display() -> void:
	var result: Dictionary = RunState.results
	var title_key: String = "result.defeat"
	if result.outcome == "evac_success":
		title_key = "result.delivered" if result.contract_met else "result.short"
	elif not RunState.squad_members[0].is_dead:
		title_key = "result.missed_exit"
	%ResultsTitle.text = I18n.msg(title_key)
	%ContractLabel.text = I18n.msgf("ui.delivery.final", [result.player_loot, GameContent.DELIVERY_QUOTA, RunState.best_delivery])
	var lines: Array[String] = []
	for actor in result.actors.slice(1):
		var status: String = "status.evacuated" if actor.evacuated else ("status.dead" if actor.dead else "status.stranded")
		lines.append("%s · %s" % [I18n.msg(actor.name_key), I18n.msg(status)])
	%ResultsActors.text = "     ".join(lines)
	show()
	%RestartButton.grab_focus()
