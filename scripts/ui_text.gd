class_name GameText
extends RefCounted

static func contract_progress() -> String:
	return I18n.msgf("ui.delivery", [RunState.squad_members[0].inventory_value, GameContent.DELIVERY_QUOTA])

static func actor_status(actor: Dictionary) -> String:
	if actor.is_evacuated: return I18n.msg("status.evacuated")
	if actor.is_dead: return I18n.msg("status.dead")
	if actor.is_down: return I18n.msg("status.down")
	if actor.get("left_node", false): return I18n.msg("status.left")
	return I18n.msg("position." + actor.position)

static func actor_summary(actor: Dictionary) -> String:
	return I18n.msgf("ui.actor.stats", [actor.health, actor.stress, actor.inventory_value, actor.inventory_weight, actor.trust, actor.escape_progress])

static func log_line(entry: Dictionary) -> String:
	var values: Array = []
	for value in entry.args:
		values.append(I18n.msg(value) if value is String else value)
	return I18n.msgf(entry.key, values)

static func intent(intent_data: Dictionary) -> String:
	var reasons: Array[String] = []
	for factor in intent_data.factors:
		reasons.append("%s %s%d" % [I18n.msg("factor." + factor.source), "+" if factor.value > 0 else "", factor.value])
	return "%s%s\n%s" % [I18n.msg("action." + intent_data.action), I18n.msg("ui.uncertain") if intent_data.get("uncertain", false) else "", " / ".join(reasons)]
