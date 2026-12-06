class_name FilmingAnger
extends RefCounted

const Tier := FilmingAngerRules.Tier

var role: FilmingAngerRules.Role
var patience: float
var temperament := FilmingAngerRules.Temperament.EVEN
var weapon := FilmingAngerRules.Weapon.NONE
var anger := 0.0
var provocation := 0.0
var camera_time := 0.0
var last_event := -INF
var last_impact := -INF
var last_warning := -INF
var last_reaction := -INF
var last_report_attempt := -INF
var attempted := Tier.CALM
var last_cause := ""
var subject := "dex"
var position := Vector3.ZERO
var witnessed := false
var heard := false
var direct := false
var reported := Tier.CALM
var expressed := Tier.CALM
var expressed_cause := ""
var _repeats := 0
var _authored := 0.0


func _init(job: FilmingAngerRules.Role, how_patient: float) -> void:
	role = job
	patience = maxf(how_patient, 0.1)


func incident(
	rules: FilmingAngerRules,
	now: float,
	amount: float,
	cause: String,
	culprit: String,
	at: Vector3,
	contact: bool,
	authored: bool
) -> void:
	if contact:
		_repeats = _repeats + 1 if now - last_impact <= rules.repeat_window else 0
		amount *= 1.0 + minf(_repeats * rules.repeat_bonus, rules.repeat_limit)
		if now - last_warning <= rules.warning_memory:
			amount *= rules.warned_multiplier
		last_impact = now
		provocation += amount
	if authored:
		amount = minf(amount, rules.authored_max - _authored)
		_authored += amount
	if amount <= 0.0:
		return
	anger += amount
	var focused := direct and now - last_event < rules.reaction_cooldown
	last_event = now
	if focused and not (contact or cause == "filming"):
		return
	if cause == "filming" and now - last_impact < rules.reaction_cooldown:
		return
	last_cause = cause
	subject = culprit
	position = at
	direct = contact or cause == "filming"


func advance(rules: FilmingAngerRules, delta: float, now: float) -> void:
	if now - last_event > rules.decay_delay:
		anger = move_toward(anger, 0.0, delta * rules.decay_per_second)
		_authored = minf(_authored, anger)
		if anger < 5.0:
			expressed = Tier.CALM
			expressed_cause = ""
	if now - last_impact > rules.decay_delay:
		provocation = move_toward(provocation, 0.0, delta * rules.decay_per_second)


func hear_shove_report(reporter: FilmingAnger, now: float) -> void:
	anger = maxf(anger, reporter.anger)
	last_event = now
	last_cause = "bump_report"
	subject = "camera"
	position = reporter.position
	heard = true
	witnessed = false
	direct = false


func tier(rules: FilmingAngerRules, local_tension: float) -> FilmingAngerRules.Tier:
	var points := (anger + minf(anger * 0.15, local_tension)) / patience
	var thresholds := rules.thresholds(role)
	for i in range(mini(thresholds.size(), Tier.CALL_POLICE) - 1, -1, -1):
		if points >= thresholds[i]:
			return (i + 1) as FilmingAngerRules.Tier
	return Tier.CALM
