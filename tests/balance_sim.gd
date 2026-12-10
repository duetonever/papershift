extends SceneTree

const RUNS_PER_ARCHETYPE: int = 200
const MIN_CLEAR_RATE_PCT: float = 35.0
const MAX_CLEAR_RATE_PCT: float = 70.0
const ARCHETYPES: Array[String] = [
	"AUDIT",
	"COMPLY_TAME",
	"SEC",
	"PANTRY",
	"ARCHIVE"
]


func _initialize() -> void:
	var data: DataLoader = DataLoader.new()
	if not data.load_all("res://data"):
		printerr("Failed to load data")
		quit(1)
		return

	print("=== Paper Shift: Impostor Desk — 1,000-Run Monte Carlo Balance Report ===")
	print("Runs per archetype: %d | Total runs: %d | Max days: 8" % [
		RUNS_PER_ARCHETYPE, RUNS_PER_ARCHETYPE * ARCHETYPES.size()
	])
	print("")

	var assert_balance: bool = OS.get_cmdline_user_args().has("--assert-balance")
	var grand_wins: int = 0
	var grand_runs: int = 0
	var balance_failures: Array[String] = []

	for arch: String in ARCHETYPES:
		var stats: Dictionary = _simulate_archetype(arch, data, RUNS_PER_ARCHETYPE)
		grand_wins += int(stats["wins"])
		grand_runs += RUNS_PER_ARCHETYPE
		_print_archetype_report(arch, stats, data)
		var wr: float = 100.0 * float(int(stats["wins"])) / float(int(stats["runs"]))
		if wr < MIN_CLEAR_RATE_PCT or wr > MAX_CLEAR_RATE_PCT:
			balance_failures.append("%s clear rate %.1f%% outside [%.0f%%, %.0f%%]" % [
				arch, wr, MIN_CLEAR_RATE_PCT, MAX_CLEAR_RATE_PCT
			])

	print("=== OVERALL CLEAR RATE: %.1f%% (%d / %d) ===" % [
		100.0 * float(grand_wins) / float(maxi(1, grand_runs)),
		grand_wins,
		grand_runs
	])
	if assert_balance:
		if balance_failures.is_empty():
			print("[PASS] Balance Band Gate: all 5 archetypes within [%.0f%%, %.0f%%]" % [
				MIN_CLEAR_RATE_PCT, MAX_CLEAR_RATE_PCT
			])
			quit(0)
		else:
			for bf: String in balance_failures:
				printerr("[FAIL] Balance Band Gate: " + bf)
			quit(1)
		return
	quit(0)


func _simulate_archetype(arch: String, data: DataLoader, num_runs: int) -> Dictionary:
	var wins: int = 0
	var total_rep_on_win: int = 0
	var total_budget_end: int = 0
	var day_attempts: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0]
	var day_passes: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0]
	var day_score_sum: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0]
	var day_reached: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0]

	var bot_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	bot_rng.seed = arch.hash() + 20261209

	for run_i: int in range(num_runs):
		var gs: GameState = GameState.new()
		gs.start_new_run(data, (arch.hash() & 0xFFFF) * 1000 + run_i + 1, 8)
		var max_day_seen: int = 0
		var safety_turns: int = 0

		while gs.phase != GameState.Phase.VICTORY and gs.phase != GameState.Phase.GAME_OVER and safety_turns < 20:
			safety_turns += 1
			var d_idx: int = clampi(gs.day - 1, 0, 7)
			if gs.day > max_day_seen:
				max_day_seen = gs.day
				day_reached[d_idx] += 1

			_bot_play_shop_phase(gs, arch, data, bot_rng)
			if gs.phase != GameState.Phase.SHOP_AND_ARRANGE:
				break

			var res: Dictionary = gs.start_battle_simulation()
			day_attempts[d_idx] += 1
			day_score_sum[d_idx] += int(res.get("final_score", 0))
			if bool(res.get("victory", false)):
				day_passes[d_idx] += 1

			gs.finish_battle_playback()
			if gs.phase == GameState.Phase.DAY_SUMMARY:
				gs.advance_to_next_day()

		total_budget_end += gs.budget
		if gs.phase == GameState.Phase.VICTORY:
			wins += 1
			total_rep_on_win += gs.reputation

	return {
		"wins": wins,
		"runs": num_runs,
		"avg_rep_on_win": float(total_rep_on_win) / float(maxi(1, wins)),
		"avg_budget_end": float(total_budget_end) / float(maxi(1, num_runs)),
		"day_attempts": day_attempts,
		"day_passes": day_passes,
		"day_score_sum": day_score_sum,
		"day_reached": day_reached
	}


func _bot_play_shop_phase(gs: GameState, arch: String, data: DataLoader, rng: RandomNumberGenerator) -> void:
	# 1. Fire revealed impostors unless we are running COMPLY_TAME with >= 3 Comply
	var syn: Dictionary = gs.get_active_synergies()
	var keep_impostor_for_tame: bool = (arch == "COMPLY_TAME" and int(syn.get("COMPLY", 0)) >= 3)
	var kept_one_impostor: bool = false
	for i: int in range(GameState.SLOT_COUNT):
		if not gs.slots[i].is_empty() and bool(gs.slots[i].get("revealed_impostor", false)):
			if keep_impostor_for_tame and not kept_one_impostor:
				kept_one_impostor = true
			else:
				gs.fire_unit(i)

	# 2. Shop loop (inspect -> reject impostors -> hire target units -> smart reroll)
	var max_rolls: int = 3 if gs.day <= 3 else 5
	for roll_step: int in range(max_rolls):
		if gs.phase != GameState.Phase.SHOP_AND_ARRANGE:
			return
		_bot_process_current_offers(gs, arch, data, rng)
		if gs.phase != GameState.Phase.SHOP_AND_ARRANGE:
			return

		# Decide whether to reroll
		var reserve: int = 0
		if arch == "AUDIT" and gs.day >= 3 and _count_filled_slots(gs) >= 4:
			reserve = 10 # Keep surplus budget for AUDIT multiplier!
		elif _count_filled_slots(gs) >= 5 and gs.day >= 5:
			reserve = 4

		var wants_more: bool = _bot_needs_upgrade(gs, arch)
		if wants_more and gs.budget >= (reserve + GameState.REROLL_COST + 2) and roll_step < max_rolls - 1:
			gs.reroll_shop()
		else:
			break

	# 3. Optimize slot ordering for this archetype
	_bot_arrange_slots(gs, arch)


func _bot_process_current_offers(gs: GameState, arch: String, data: DataLoader, rng: RandomNumberGenerator) -> void:
	var syn: Dictionary = gs.get_active_synergies()
	var has_archive_clue: bool = int(syn.get("ARCHIVE", 0)) >= 2

	for i: int in range(gs.shop_offers.size()):
		if gs.phase != GameState.Phase.SHOP_AND_ARRANGE:
			return
		var offer: Dictionary = gs.shop_offers[i]
		if bool(offer.get("processed", false)):
			continue

		var val_res: Dictionary = ForgeryValidator.validate_dossier(offer, gs.active_rules, data.forgery_pools)
		var truly_fake: bool = not bool(val_res.get("is_valid", true))
		var clue_marked: bool = String(offer.get("clue_field", "")) != ""

		# Realistic human inspection accuracy: 90% base, 99% if Archive clue marked!
		var detect_prob: float = 0.99 if clue_marked else 0.90
		var bot_thinks_fake: bool = false
		if truly_fake:
			bot_thinks_fake = (rng.randf() < detect_prob)
		else:
			# 2% false positive human slip-up
			bot_thinks_fake = (rng.randf() < 0.02)

		# Special case: COMPLY_TAME intentionally hires 1 high-power fake when it has >=3 Comply!
		var already_has_imp: bool = _count_impostors_on_board(gs) >= 1
		if arch == "COMPLY_TAME" and bot_thinks_fake and not already_has_imp and int(gs.get_active_synergies().get("COMPLY", 0)) >= 3:
			if int(offer.get("power", 0)) >= 5 or int(offer.get("betrayal_value", 0)) >= 4:
				_try_hire_with_replacement(gs, i, arch, true)
				continue

		if bot_thinks_fake:
			if gs.reject_stamps_left > 0:
				gs.reject_candidate(i)
			continue

		# Candidate looks valid: check if it fits our archetype
		var desirability: int = _score_offer_for_archetype(offer, gs, arch)
		var reserve: int = 10 if (arch == "AUDIT" and gs.day >= 3 and _count_filled_slots(gs) >= 4) else 0
		if desirability > 0 and gs.budget >= int(offer.get("cost", 3)) + (reserve if _count_filled_slots(gs) >= 4 else 0):
			_try_hire_with_replacement(gs, i, arch, false)


func _try_hire_with_replacement(gs: GameState, shop_idx: int, arch: String, force_tame_slot: bool) -> void:
	var offer: Dictionary = gs.shop_offers[shop_idx]
	if _count_filled_slots(gs) < GameState.SLOT_COUNT:
		gs.hire_candidate(shop_idx)
		return
	# Board full: replace weakest non-core unit if new offer is meaningfully stronger
	var new_val: int = _score_offer_for_archetype(offer, gs, arch)
	var worst_idx: int = -1
	var worst_val: int = 999
	for s: int in range(GameState.SLOT_COUNT):
		var u: Dictionary = gs.slots[s]
		if u.is_empty():
			continue
		if force_tame_slot and String(u.get("dept", "")) == "COMPLY":
			continue
		# Never fire a unit with big permanent coffee stacks!
		if int(u.get("coffee_bonus", 0)) >= 4:
			continue
		var cur_val: int = _score_board_unit_for_archetype(u, arch)
		if cur_val < worst_val:
			worst_val = cur_val
			worst_idx = s
	if worst_idx >= 0 and (force_tame_slot or new_val >= worst_val + 4):
		gs.fire_unit(worst_idx)
		gs.hire_candidate(shop_idx)


func _score_offer_for_archetype(offer: Dictionary, gs: GameState, arch: String) -> int:
	var dept: String = String(offer.get("dept", ""))
	var pwr: int = int(offer.get("power", 0))
	var cost: int = int(offer.get("cost", 3))
	var filled: int = _count_filled_slots(gs)
	var syn: Dictionary = gs.get_active_synergies()

	match arch:
		"AUDIT":
			if dept == "AUDIT":
				return 14 + pwr
			if filled < 3 and dept != "PANTRY":
				return 5 + pwr
			if dept == "COMPLY" and int(syn.get("COMPLY", 0)) < 1 and filled < 5:
				return 6 + pwr
			return 0
		"COMPLY_TAME":
			if dept == "COMPLY" and int(syn.get("COMPLY", 0)) < 4:
				return 16 + pwr
			if filled < 4 and dept != "PANTRY":
				return 5 + pwr
			return 0
		"SEC":
			if dept == "SEC":
				return 15 + pwr
			if filled < 3 and dept != "PANTRY":
				return 6 + pwr
			return 0
		"PANTRY":
			var pan_cnt: int = int(syn.get("PANTRY", 0))
			if dept == "PANTRY" and pan_cnt < 3 and (filled >= 1 or gs.day >= 1):
				# Need at least 1 scoring carry alongside PANTRY!
				if filled == 0 and gs.budget < cost + 2:
					return 0
				return 15 + int(offer.get("skill_value", 2))
			if dept != "PANTRY" and _count_non_pantry(gs) < 2:
				return 14 + pwr + (3 if dept == "SEC" else 0)
			if filled < 4 and dept != "PANTRY":
				return 6 + pwr
			return 0
		"ARCHIVE":
			var arc_cnt: int = int(syn.get("ARCHIVE", 0))
			if dept == "ARCHIVE" and arc_cnt < 4:
				return 15 + pwr
			if dept == "SEC" and filled < 5:
				return 11 + pwr
			if filled < 3 and dept != "PANTRY":
				return 6 + pwr
			return 0
	return 0


func _score_board_unit_for_archetype(u: Dictionary, arch: String) -> int:
	var dept: String = String(u.get("dept", ""))
	var pwr: int = int(u.get("power", 0))
	var base: int = pwr
	match arch:
		"AUDIT":
			if dept == "AUDIT":
				base += 14
		"COMPLY_TAME":
			if dept == "COMPLY":
				base += 16
			elif bool(u.get("is_impostor", false)):
				base += 20
		"SEC":
			if dept == "SEC":
				base += 15
		"PANTRY":
			if dept == "PANTRY":
				base += 15
			elif int(u.get("coffee_bonus", 0)) > 0:
				base += 18
		"ARCHIVE":
			if dept == "ARCHIVE":
				base += 15
			elif dept == "SEC":
				base += 11
	return base


func _bot_needs_upgrade(gs: GameState, arch: String) -> bool:
	if _count_filled_slots(gs) < 5:
		return true
	var syn: Dictionary = gs.get_active_synergies()
	match arch:
		"AUDIT":
			return int(syn.get("AUDIT", 0)) < 4
		"COMPLY_TAME":
			return int(syn.get("COMPLY", 0)) < 4 or _count_impostors_on_board(gs) == 0
		"SEC":
			return int(syn.get("SEC", 0)) < 4
		"PANTRY":
			return int(syn.get("PANTRY", 0)) < 2 or _count_non_pantry(gs) < 2
		"ARCHIVE":
			return int(syn.get("ARCHIVE", 0)) < 4
	return false


func _bot_arrange_slots(gs: GameState, arch: String) -> void:
	var units: Array[Dictionary] = []
	for u: Dictionary in gs.slots:
		if not u.is_empty():
			units.append(u)
	if units.size() <= 1:
		return

	# Sort units according to archetype synergy positioning rules
	units.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return _slot_priority(a, arch) < _slot_priority(b, arch)
	)
	for i: int in range(GameState.SLOT_COUNT):
		gs.slots[i] = units[i] if i < units.size() else {}


func _slot_priority(u: Dictionary, arch: String) -> int:
	var dept: String = String(u.get("dept", ""))
	var skill: String = String(u.get("skill_type", ""))
	var pwr: int = int(u.get("power", 0))
	match arch:
		"PANTRY":
			# Put PANTRY on the left, highest-power carry directly to the right!
			if dept == "PANTRY":
				return 10
			if dept == "SEC":
				return 25 - pwr
			return 20 - pwr
		"ARCHIVE":
			# Put ARCHIVE on the left to handoff into SEC/highest power on the right!
			if dept == "ARCHIVE":
				return 10 + (1 if skill == "HANDOFF_RIGHT" else 0)
			if dept == "SEC":
				return 30 - pwr
			return 20 - pwr
		"COMPLY_TAME":
			# Put COMPLY units wrapping around the impostor in slot 2/3/4
			if bool(u.get("is_impostor", false)):
				return 25
			if dept == "COMPLY":
				return 10 if skill != "TAME_AMPLIFY" else 20
			return 35
		"SEC":
			if skill == "FRONT_BONUS":
				return 1
			if dept == "SEC":
				return 20 - pwr
			return 10
		"AUDIT":
			if skill == "GAIN_BUDGET":
				return 10
			if skill == "BUDGET_BONUS_SCORE":
				return 25
			return 15
	return 20


func _count_filled_slots(gs: GameState) -> int:
	var c: int = 0
	for u: Dictionary in gs.slots:
		if not u.is_empty():
			c += 1
	return c


func _count_non_pantry(gs: GameState) -> int:
	var c: int = 0
	for u: Dictionary in gs.slots:
		if not u.is_empty() and String(u.get("dept", "")) != "PANTRY":
			c += 1
	return c


func _count_impostors_on_board(gs: GameState) -> int:
	var c: int = 0
	for u: Dictionary in gs.slots:
		if not u.is_empty() and bool(u.get("is_impostor", false)):
			c += 1
	return c


func _print_archetype_report(arch: String, s: Dictionary, data: DataLoader) -> void:
	var win_rate: float = 100.0 * float(int(s["wins"])) / float(int(s["runs"]))
	print("----------------------------------------------------------------------")
	print("[%s] 8-Day Clear Rate: %.1f%% (%d/%d) | Avg Rep on Win: %.2f | Avg End Budget: $%.1f" % [
		arch, win_rate, int(s["wins"]), int(s["runs"]), float(s["avg_rep_on_win"]), float(s["avg_budget_end"])
	])
	var att: Array = s["day_attempts"]
	var pas: Array = s["day_passes"]
	var scr: Array = s["day_score_sum"]
	var rch: Array = s["day_reached"]
	for d: int in range(8):
		var a: int = int(att[d])
		var p: int = int(pas[d])
		var avg_s: float = float(int(scr[d])) / float(maxi(1, a))
		var pr: float = 100.0 * float(p) / float(maxi(1, a))
		var target: int = int(data.get_encounter_for_day(d + 1).get("target_score", 0))
		print("  Day %d (Target %2d): Reached %3d | Pass %5.1f%% (%3d/%3d) | Avg Score: %5.1f" % [
			d + 1, target, int(rch[d]), pr, p, a, avg_s
		])
	print("")
