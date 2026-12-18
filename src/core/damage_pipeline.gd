class_name DamagePipeline
extends RefCounted
## 6-Phase Ordered Modifier Pipeline (06_SYSTEMS_ARCHITECTURE.md)
## Phase 1: Base -> Phase 2: Flat -> Phase 3: Additive % -> Phase 4: Mult -> Phase 5: Overclock -> Phase 6: Armor/Clamp

static func calculate_damage(
	base_dmg: float,
	source_tag: String,
	flat_bonus: float,
	conduit_dmg_pct: float,
	bonus_vs_slow_pct: float,
	overclock_mult: float,
	armor_pierce: float,
	enemy: Dictionary,
	is_chain_hit: bool = false
) -> Dictionary:
	# Phase 1: Base
	var val := base_dmg
	# Phase 2: Flat Add
	val += flat_bonus

	# Phase 3: Additive %
	var add_pct := conduit_dmg_pct
	var is_slowed := float(enemy.get("slow_timer", 0.0)) > 0.0
	var is_oiled := float(enemy.get("oil_timer", 0.0)) > 0.0
	var is_shocked := float(enemy.get("shock_timer", 0.0)) > 0.0
	var is_disoriented := float(enemy.get("disorient_timer", 0.0)) > 0.0

	if is_slowed:
		add_pct += bonus_vs_slow_pct
		if source_tag == "VOLT":
			add_pct += 0.20 # Arc Pylon synergy vs Slowed!
	if is_oiled and source_tag == "PYRO":
		add_pct += 0.35
	if is_shocked and (is_chain_hit or overclock_mult > 1.0):
		add_pct += 0.20
	if is_disoriented:
		add_pct += 0.15

	val *= (1.0 + add_pct)

	# Phase 4: Multiplicative
	if is_chain_hit:
		val *= 0.55

	# Phase 5: Overclock
	var is_overclocked := overclock_mult > 1.01
	if is_overclocked:
		val *= overclock_mult

	# Phase 6: Armor mitigation & clamp
	var raw_armor := float(enemy.get("armor", 0.0))
	var eff_armor := maxf(0.0, raw_armor * (1.0 - clampf(armor_pierce, 0.0, 1.0)))
	# Diminishing returns armor formula: K = 100 / (100 + armor * 2.5)
	var k_armor := 100.0 / (100.0 + eff_armor * 2.5)
	var final_dmg := maxf(1.0, floor(val * k_armor))

	return {
		"damage": final_dmg,
		"is_overclock": is_overclocked,
	}
