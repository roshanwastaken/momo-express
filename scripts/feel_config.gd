class_name FeelConfig
extends RefCounted
## Single home for the new player-feel numbers added in this pass:
## hit feedback, tip warning, first-delivery tutorial, comeback / golden VIP
## order and fair AI. Existing driving / combat tuning stays on Game,
## Scooter, AiDriver and MapData.

# --- Drift (Space + steer; improves the existing handbrake) -----------------
const DRIFT_MIN_SPEED := 3.5
const DRIFT_EXIT_SPEED := 2.2
const DRIFT_STEER_DEADZONE := 0.15
## Extra steering authority while sliding.
const DRIFT_STEER_MULT := 1.15
## Speed lost per second while drifting (m/s²), and how much throttle offsets it.
const DRIFT_DRAG := 2.6
const DRIFT_THROTTLE_HOLD := 1.8
## How fast travel direction catches back up to the scooter heading (per second).
const DRIFT_GRIP := 4.5
const DRIFT_EXIT_GRIP := 12.0
const DRIFT_MAX_SLIP_DEG := 38.0
## Hold a drift this long, then release, to earn the mini-boost.
const DRIFT_BOOST_MIN_TIME := 0.8
const DRIFT_BOOST_MIN_EXIT_SPEED := 4.0
const DRIFT_BOOST_DURATION := 0.9
const DRIFT_BOOST_EXTRA_SPEED := 2.2
const DRIFT_BOOST_IMPULSE := 1.8
## Lateral speed (m/s) at which smoke/sound intensity reaches full.
const DRIFT_FX_SLIP_REF := 4.5

const DRIFT_SMOKE_AMOUNT := 18
const DRIFT_SMOKE_LIFE := 0.7
const DRIFT_SMOKE_VELOCITY := 1.8
const DRIFT_SMOKE_SPREAD := 65.0
const DRIFT_SMOKE_SCALE_MIN := 0.35
const DRIFT_SMOKE_SCALE_MAX := 0.85
const DRIFT_SMOKE_SIZE := 0.55
const DRIFT_SMOKE_COLOR := Color(0.88, 0.84, 0.78, 0.42)

const SKID_POOL_SIZE := 192
const SKID_LIFE := 7.0
const SKID_FADE := 2.5
const SKID_STEP := 0.22
const SKID_MAX_JUMP := 2.5
const SKID_WIDTH := 0.13
const SKID_ALPHA := 0.55
const SKID_COLOR := Color(0.09, 0.08, 0.075)
const SKID_Y_OFFSET := 0.025

const DRIFT_SOUND_DB_MIN := -20.0
const DRIFT_SOUND_DB_MAX := -9.0
const DRIFT_SOUND_PITCH_MIN := 0.85
const DRIFT_SOUND_PITCH_MAX := 1.18
const DRIFT_BOOST_VOLUME_DB := -4.0

# --- Nitro canisters & boost meter ------------------------------------------
## Gas canisters on the map refill this meter; holding Shift spends it.
## The drift mini-boost stays separate and stacks on top of a nitro boost.
const BOOST_MAX := 100.0
const BOOST_DRAIN_PER_SECOND := 32.0
const BOOST_EXTRA_SPEED := 4.2
const BOOST_ACCEL_MULT := 1.4
const BOOST_IMPULSE := 1.6
const BOOST_MIN_SPEED := 1.2
## Meter refilled by one canister (3 canisters fill an empty meter).
const CANISTER_REFILL := 45.0
const CANISTER_RADIUS := 1.45
const CANISTER_Y_TOLERANCE := 1.6
const CANISTER_RESPAWN_SECONDS := 18.0
const CANISTER_BODY_COLOR := Color("#d8432e")
const CANISTER_BAND_COLOR := Color("#f4ead4")
const CANISTER_CAP_COLOR := Color("#ffcf3f")
const CANISTER_RING_COLOR := Color("#ffb000")
const BOOST_SOUND_VOLUME_DB := -3.0
const CANISTER_SOUND_VOLUME_DB := -4.0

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
