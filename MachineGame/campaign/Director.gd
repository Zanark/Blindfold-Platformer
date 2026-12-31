extends RefCounted

const Campaign = preload("res://campaign/Campaign.gd")
const Mix = preload("res://campaign/Mix.gd")
const Dance = preload("res://campaign/Dance.gd")
const Rhythm = preload("res://campaign/RoomRhythm.gd")
const Rehearsal = preload("res://simulation/Rehearsal.gd")
const MIX_TRIES := 7
# Dispatch is observed one tick after the command. Even on a 32-tick beat,
# allow 32 ticks of lead, up to 31 to the beat, and the entire 9-tick window.
const MIN_REPLY_TICKS := 74
enum Test { WALK, OMIT, LINKED }

var finished := false
var room: Dictionary = {}
var inputs: Array = []
var blueprint: Dictionary = {}
var summary: Dictionary = {}
var tries := 0
var rejected := 0
var short_replies := 0
var last_rejection := ""

var _number: int
var _phone: bool
var _endless: bool
var _seed: int
var _fixed: bool
var _dance: Dance
var _rhythm: Rhythm
var _proposal: Dictionary
var _paths: Array = []
var _variant := 0
var _take := 0
var _part: Dictionary
var _check: Rehearsal
var _test := Test.WALK


func _init(number: int, portrait: bool, endless: bool, geometry_seed: int,
		dance_seed: int, repeat: Dictionary = {}) -> void:
	_number = number
	_phone = portrait
	_endless = endless
	_seed = geometry_seed
	_fixed = not repeat.is_empty()
	_dance = Dance.new(dance_seed)
	blueprint = repeat
	if number < 1 or (not endless and number > 30):
		finished = true
		last_rejection = "invalid stage"
		return
	_choose()


func _choose() -> void:
	if not _fixed:
		if _endless:
			blueprint = Mix.candidate(_seed, _number, _phone, _variant)
		else:
			blueprint = {"room": Campaign.room(_number - 1, _phone),
				"inputs": Campaign.witness(_number - 1, _phone)}
			Rhythm.stage_story(blueprint, _phone)
	if blueprint.is_empty() or blueprint.room.is_empty() or blueprint.room.floors.is_empty() \
			or blueprint.room.floors.size() != blueprint.inputs.size():
		_next_layout("empty proposal")
		return
	_proposal = blueprint.room.duplicate()
	_proposal.act = blueprint.room.get("act", "")
	_rhythm = Rhythm.new(_proposal.id, _phone, _proposal.act)
	_proposal.trick = _rhythm.trick
	_proposal.floors = []
	_paths = []
	_take = 0
	_roll()


func _roll() -> void:
	var i := _paths.size()
	var landing: Dictionary = blueprint.room.floors[i]
	_part = _dance.arrange(landing, blueprint.inputs[i], _take, _rhythm.leads[i], _rhythm.margin)
	_take += 1
	tries += 1
	_test = Test.WALK
	_check = Rehearsal.new(_isolated(), [_part.inputs])


func _isolated() -> Dictionary:
	return {"floors": [_part.floor], "pitch": 0, "run": 0}


func _next_layout(reason: String) -> void:
	last_rejection = reason
	_variant += 1
	if _fixed or not _endless or _variant >= MIX_TRIES:
		finished = true
		return
	_choose()


# Run on the menu/transition clock, never on a live attempt's clock. The
# private witnesses prove existence; only the untouched initial layout ships
# to the player. No demonstrated input is ever fed into their attempt.
func advance(budget_usec := 4000) -> void:
	var start := Time.get_ticks_usec()
	while not finished:
		_check.advance(12)
		if _check.done:
			_resolve()
		if budget_usec > 0 and Time.get_ticks_usec() - start >= budget_usec:
			return


func _resolve() -> void:
	var short: bool = _test == Test.WALK and _check.passed \
		and _check.ticks - _part.inputs.back()[0] < MIN_REPLY_TICKS
	if not _check.passed or short:
		rejected += 1
		short_replies += int(short)
		last_rejection = "short reply" if short else _check.reason
		if _test == Test.LINKED or _take == Dance.TAKES:
			_next_layout(last_rejection)
		else:
			_roll()
		return
	match _test:
		Test.WALK:
			# Local reference for the band only. Never use a fall or a ride as the finish.
			_part.floor.finish_tick = _check.ticks
			_test = Test.OMIT
			_check = Rehearsal.new(_isolated(), [_part.inputs], true)
		Test.OMIT:
			_proposal.floors.append(_part.floor)
			_paths.append(_part.inputs)
			if _paths.size() < blueprint.inputs.size():
				_take = 0
				_roll()
			else:
				_test = Test.LINKED
				_check = Rehearsal.new(_proposal, _paths)
		Test.LINKED:
			room = _proposal
			inputs = _paths
			summary = {"seed": _seed, "number": _number, "variant": _variant,
				"ticks": _check.ticks, "jumps": _check.jumps, "doors": _check.doors,
				"rescues": _paths.size()}
			finished = true
