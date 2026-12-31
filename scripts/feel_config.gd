class_name FeelConfig
extends RefCounted
## Single home for the new player-feel numbers added in this pass:
## hit feedback, tip warning, first-delivery tutorial, comeback / golden VIP
## order and fair AI. Existing driving / combat tuning stays on Game,
## Scooter, AiDriver and MapData.

# --- Hit feedback -----------------------------------------------------------
const HIT_STOP_BIG_SCALE := 1.15
const HIT_STOP_SMALL_SCALE := 0.85
const HIT_SHAKE_BIG_SCALE := 1.15
const HIT_SHAKE_SMALL_SCALE := 0.70
const HIT_WOBBLE_BIG := 0.90
const HIT_WOBBLE_SMALL := 0.65

const DUST_POOL_SIZE := 20
const DUST_PER_HIT := 5
const DUST_LIFE := 0.46
const DUST_RADIUS := 0.13
const DUST_SPREAD := 0.42
const DUST_RISE_SPEED := 1.35
const DUST_DRIFT_SPEED := 2.5
const DUST_GROW := 2.4
const DUST_DRAG := 2.4
const DUST_COLOR := Color(0.84, 0.75, 0.61, 0.62)

const MOMO_FX_POOL_SIZE := 12
const MOMO_FX_LIFE := 1.5
const MOMO_FX_GRAVITY := 12.5
const MOMO_FX_UP_SPEED := 4.8
const MOMO_FX_SIDE_SPEED := 2.5
const MOMO_FX_RANDOM_SPEED := 1.5
const MOMO_FX_INHERIT := 0.45
const MOMO_FX_BOUNCE := 0.32
const MOMO_FX_GROUND_Y := 0.24
const MOMO_FX_SPIN := 5.5
const MOMO_FX_FRICTION := 0.7
const MOMO_FX_MIN_SCALE := 0.78
const MOMO_FX_MAX_SCALE := 1.08

const FLOAT_TEXT_POOL_SIZE := 8
const FLOAT_TEXT_LIFE := 1.15
## Screen pixels the floating HUD text rises over its life.
const FLOAT_TEXT_RISE := 54.0
const FLOAT_TEXT_DRIFT := 16.0
const FLOAT_TEXT_FONT_SIZE := 30
const FLOAT_TEXT_OUTLINE_OUTER := 10
const FLOAT_TEXT_OUTLINE_INNER := 4
const FLOAT_TEXT_POP_SCALE := 1.35
const FLOAT_TEXT_POP_TIME := 0.16

# --- Tip warning ------------------------------------------------------------
const TIP_WARN_SECONDS := 0.42
const TIP_FLASH_SPEED := 21.0
const TIP_FLASH_MIN_ALPHA := 0.16
const TIP_FLASH_MAX_ALPHA := 0.52
const TIP_LEAN_RADIANS := 0.24
const TIP_LEAN_BLEND := 10.0
const TIP_SHELL_RADIUS := 0.36
const TIP_SHELL_HEIGHT := 1.15
const TIP_SHELL_COLOR := Color("#ff8d3d")
const TIP_EDGE_PULSE_SPEED := 8.0
const CREAK_PITCH := 1.0
const CREAK_RIVAL_PITCH := 0.88
const CREAK_RIVAL_VOLUME_DB := -5.0

# --- First-delivery tutorial ------------------------------------------------
const TUTORIAL_STEP_IDS := ["drive", "restock", "deliver", "kick", "throw"]
const TUTORIAL_STEP_KEYS := [
	"tutorial.drive",
	"tutorial.restock",
	"tutorial.deliver",
	"tutorial.kick",
	"tutorial.throw",
]
const TUTORIAL_STEP_SECONDS := 6.0
const TUTORIAL_MIN_STEP_SECONDS := 2.5
const TUTORIAL_TOTAL_SECONDS := 30.0
const TUTORIAL_DRIVE_SPEED := 2.5
const TUTORIAL_DRIVE_HOLD := 0.5
const TUTORIAL_APRON_HOLD := 0.6
const TUTORIAL_PREFS_PATH := "user://momo_prefs.cfg"
const TUTORIAL_PREFS_SECTION := "tutorial"
const TUTORIAL_PREFS_KEY := "seen"
const TUTORIAL_SKIP_KEY := KEY_X

# --- Comeback & golden VIP order --------------------------------------------
const COMEBACK_BONUS_POINTS := 2
const VIP_WINDOW_SECONDS := 30.0
const VIP_BONUS_POINTS := 5
const VIP_COLOR := Color("#ffcf3f")
const VIP_BEACON_SCALE := 1.28
const VIP_BEACON_PULSE_SPEED := 4.2

# --- Fair AI ----------------------------------------------------------------
const AI_MISTAKE_INTERVAL := {
	"easy": Vector2(2.4, 4.8),
	"normal": Vector2(3.8, 7.2),
	"hard": Vector2(5.8, 10.0),
}
const AI_MISTAKE_DURATION := {
	"easy": Vector2(0.5, 0.85),
	"normal": Vector2(0.35, 0.65),
	"hard": Vector2(0.25, 0.5),
}
const AI_MISTAKE_STEER_BIAS := {
	"easy": 0.34,
	"normal": 0.24,
	"hard": 0.16,
}
const AI_MISTAKE_THROTTLE_CUT := 0.18
const AI_MISTAKE_WHIFF_CHANCE := {
	"easy": 0.35,
	"normal": 0.25,
	"hard": 0.15,
}
const AI_RECOVER_RETRY_TIME := 1.0
const AI_RECOVER_RETRY_GROWTH := 0.35
const AI_RECOVER_RETRY_MAX := 2.2
const AI_TELEPORT_HIDDEN_RADIUS := 26.0
const AI_TELEPORT_SCREEN_MARGIN := 64.0
