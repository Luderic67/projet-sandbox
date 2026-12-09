class_name SimTuning
extends RefCounted
## The fine settings of the adventurers' behaviour (ADR-0017 §4, constraints of the plan).

const WALK_SPEED := 36.0 ## units per real second
const RUN_SPEED := 72.0
const THINK_EVERY := 1.0 ## game minutes
const MAX_THINKS_PER_STEP := 4

## Natural trails (ADR-0020 §6): game minutes for the wear to fall to 1/e, wear left per unit walked, and the
## value under which a cell is forgotten.
const WEAR_TAU := 4320.0
const WEAR_PER_UNIT := 0.0088
## Walking without single file (ADR-0020 §6).
const LANE_FREE := 6.0 ## half corridor off the paths, in units
const LANE_ON_PATH := 0.7 ## share of the half width of the path under the walker
const SEPARATION := 14.0 ## two walkers closer than this push each other aside
const SEPARATION_CELL := 32.0
const WEAR_FORGET := 0.01

const MOOD_START := 70.0
const MOOD_CARACTERE := 8.0 ## + cheerful, − grumpy
const MOOD_DISCOVERY := 3.0
const MOOD_DISCOVERY_CAP := 15.0 ## per session
const MOOD_GOOD_TALK := 4.0
const MOOD_FRIEND := 5.0
const MOOD_NICE_SPOT := 2.0
const MOOD_RENOUNCE := -8.0
const MOOD_BOREDOM := -4.0
const MOOD_BAD_MEETING := -5.0
const MOOD_EMPTY_SPOT := -1.0
const MOOD_EARLY_LOGOFF := 25.0
const MOOD_OFFLINE_RECOVERY := 2.0 ## per game hour offline
const MOOD_OFFLINE_CAP := 70.0
const MOOD_BAD_SESSION := 40.0

const PATIENCE_BASE := 30.0 ## game minutes
const RETURNED_PATIENCE := 0.6

const RETURN_MIN_DAYS := 3
const RETURN_MAX := 2
const RETURN_CAP := 0.6

const FRIEND := 0.45
const FROISSE := -0.2

const PLACE_CELL := 256.0
const MEET_DISTANCE := 48.0
const GREET_DISTANCE := 40.0
const TALK_LINE_EVERY := 3.0 ## game minutes
const COMPLAINT_EVERY := 8.0 ## game minutes


## How long an adventurer searches before giving up, in game minutes.
static func patience_minutes(patience: float, settings: SimSettings, returned: bool) -> float:
	var m := PATIENCE_BASE * (0.5 + patience) * settings.patience_factor()
	return m * RETURNED_PATIENCE if returned else m


static func thought_chance(bavardage: float) -> float:
	return 0.04 + 0.08 * bavardage
