class_name Palette
extends RefCounted
## One shared warm golden-hour palette for Momo Express (from the old web game).

const INK := Color("#2a1b24")
const INK_SOFT := Color("#472c35")

# Sky and atmosphere
const SKY_ZENITH := Color("#4e7fb4")
const SKY_MID := Color("#e9a57a")
const SKY_HORIZON := Color("#ffd8a4")
const HAZE := Color("#f3bd92")
const SUN := Color("#fff2cf")
const SUN_LIGHT := Color("#ffd1a0")

# Stone and earth
const STONE := Color("#c7a582")
const STONE_LIGHT := Color("#e3c59f")
const STONE_DARK := Color("#9a7a61")
const EARTH := Color("#9d6e4c")
const GRASS := Color("#86994f")
const SOIL := Color("#b98b5e")

# Masonry
const BRICK := Color("#b9553c")
const BRICK_DARK := Color("#8f3e31")
const BRICK_WARM := Color("#c56f4d")
const PLASTER_CREAM := Color("#f0d7a8")
const PLASTER_OCHRE := Color("#dfa35b")
const PLASTER_ROSE := Color("#d98e76")
const PLASTER_TEAL := Color("#5f9d96")
const PLASTER_BLUE := Color("#93a9bd")
const PLASTER_MINT := Color("#a9c3a0")

# Wood, roofs and metal
const WOOD := Color("#60382a")
const WOOD_DARK := Color("#3b231e")
const WOOD_WARM := Color("#8a5236")
const WOOD_LIGHT := Color("#b17a4d")
const ROOF_TILE := Color("#8e3f33")
const ROOF_TILE_DARK := Color("#71302b")
const ROOF_TILE_WARM := Color("#a64c39")
const PATINA := Color("#4e8a82")
const GOLD := Color("#f2b84a")
const GOLD_BRIGHT := Color("#ffd56b")
const BRASS := Color("#c88e3d")
const WHITE := Color("#f4ebd8")
const GLASS := Color("#31465c")
const GLASS_WARM := Color("#ffd27a")

# Road and paving
const ASPHALT := Color("#4c474f")
const ASPHALT_LIGHT := Color("#5b555d")
const ROAD_LINE := Color("#f0d7a4")
const PAVER := Color("#c09770")
const PAVER_DARK := Color("#a67e5c")
const PAVER_LIGHT := Color("#d8b38a")

# Cloth and flowers
const CLOTH_BLUE := Color("#3f80c2")
const CLOTH_WHITE := Color("#f6f0e2")
const CLOTH_RED := Color("#d0453c")
const CLOTH_GREEN := Color("#4c9a58")
const CLOTH_YELLOW := Color("#f3c24f")
const CLOTH_ORANGE := Color("#e98b3b")
const MARIGOLD := Color("#f28c28")
const MARIGOLD_LIGHT := Color("#ffc247")
const LEAF := Color("#4f8a54")
const LEAF_DARK := Color("#3b6846")
const LEAF_WARM := Color("#8a9a45")

# Vehicles
const BODY_RED := Color("#d94f3d")
const BODY_TEAL := Color("#178f8b")
const BODY_YELLOW := Color("#e9a52c")
const SEAT := Color("#3b2d26")
const METAL := Color("#9aa1a8")
const TIRE := Color("#24262b")
const HUB := Color("#b8bec6")
const STACK_BASKET := Color("#d9aa5e")
const STACK_LID := Color("#b57f3c")
const STEAMER_LIGHT := Color("#f1d7a2")

# UI
const UI_INK := Color("#1b1230")
const UI_CHILI := Color("#e8432e")
const UI_MARIGOLD := Color("#ffb000")
const UI_TEAL := Color("#0fa3a3")
const UI_CREAM := Color("#fff4dc")
const UI_CREAM_DIM := Color("#d8c7b4")


static func vary(color: Color, amount: float, salt: int) -> Color:
	# Deterministic gentle variation so the city feels hand-painted.
	var h := float((salt * 7919 + 17) % 1000) / 1000.0
	var delta := (h - 0.5) * 2.0 * amount
	return Color(
		clampf(color.r + delta, 0.0, 1.0),
		clampf(color.g + delta * 0.9, 0.0, 1.0),
		clampf(color.b + delta * 0.8, 0.0, 1.0),
		color.a
	)
