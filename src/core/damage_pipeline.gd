class_name DamagePipeline
extends RefCounted
## 6-Phase Ordered Modifier Pipeline (v0.4 Legends — includes CORRODE Negative Armor down to -35!).
## Phase 1: Base -> Phase 2: Flat -> Phase 3: Additive % -> Phase 4: Mult -> Phase 5: Overclock -> Phase 6: Armor/Clamp

const MIN_NEGATIVE_ARMOR: float = -35.0


static func calculate_damage(
	base_dmg: float,
	source_tag: String,
	flat_bonus: float,
	conduit_dmg_pct: float,
	bonus_vs_slow_pct: float,
	overclock_mult: float,
	armor_pierce: float,
	enemy: Dictionary,
	is_chain_hit: bool = false,
	is_true_damage: bool = false
) -> Dictionary:
	# Phase 1: Base
	var val := base_dmg
	# Phase 2: Flat Add
	val += flat_bonus

	# Phase 3: Additive %
	var add_pct := conduit_dmg_pct
	var is_slowed := float(enemy.get("slow_timer", 0.0)) > 0.0 or float(enemy.get("freeze_timer", 0.0)) > 0.0
	var is_oiled := float(enemy.get("oil_timer", 0.0)) > 0.0
	var is_shocked := float(enemy.get("shock_timer", 0.0)) > 0.0
	var is_disoriented := float(enemy.get("disorient_timer", 0.0)) > 0.0

	if is_slowed:
		add_pct += bonus_vs_slow_pct
		if source_tag == "VOLT":
			add_pct += 0.20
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

	# Phase 6: Armor mitigation (OR Negative CORRODE Armor Amplification down to -35!)
	var k_armor := 1.0
	if not is_true_damage:
		var base_arm := maxf(MIN_NEGATIVE_ARMOR, float(enemy.get("armor", 0.0)))
		var aura_arm := maxf(0.0, float(enemy.get("aura_armor", 0.0)))
		var raw_armor := maxf(MIN_NEGATIVE_ARMOR, base_arm + aura_arm)
		if raw_armor < 0.0:
			# Negative corroded armor amplifies incoming damage (up to +52.5% at -35 Armor!)
			k_armor = 1.0 + (-raw_armor) * 0.015
		else:
			var eff_armor := maxf(0.0, raw_armor * (1.0 - clampf(armor_pierce, 0.0, 1.0)))
			k_armor = 100.0 / (100.0 + eff_armor * 2.5)

	var final_dmg := maxf(1.0, floorf(val * k_armor))

	return {
		"damage": final_dmg,
		"is_overclock": is_overclocked,
		"k_armor": k_armor,
	}
