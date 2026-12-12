class_name RiderLook
extends Resource
## What one rider looks like: which parts, and what colours. A colour with alpha 0
## means "as painted".

const AS_PAINTED := Color(0, 0, 0, 0)

const SKINS: Array[Color] = [
	AS_PAINTED, Color("c49478"), Color("b07c5a"), Color("976240"), Color("7a4b2f"),
	Color("593725"), Color("3b241a"),
]
## Dyes are kept dusty and earthy, to sit with the beasts and the land.
const HAIRS: Array[Color] = [
	AS_PAINTED, Color("121014"), Color("31241d"), Color("533a2b"), Color("62372e"),
	Color("7a5036"), Color("846f4a"), Color("b9ac90"), Color("485561"), Color("2e403e"),
	Color("4a533a"), Color("493d51"), Color("68464e"), Color("aeaba6"),
]
const CLOTHS: Array[Color] = [
	AS_PAINTED, Color("622f28"), Color("72462c"), Color("7c6435"), Color("474f33"),
	Color("2a3d40"), Color("3b4b59"), Color("413547"), Color("4d392c"), Color("73644d"),
	Color("b2a68c"), Color("2c2e33"),
]
const LEATHERS: Array[Color] = [
	AS_PAINTED, Color("5e3c26"), Color("80603f"), Color("a08562"), Color("40261d"),
	Color("5e2a26"), Color("302e32"),
]
const FURS: Array[Color] = [
	AS_PAINTED, Color("b9ad94"), Color("9c8664"), Color("77614a"), Color("4b3b2e"),
	Color("353136"), Color("8f8c88"), Color("7d4a36"),
]

const SADDLE_STYLES := ["WAR BLANKET", "RACER", "BARE LEATHER"]
const SADDLE_CLOTHS: Array[Color] = [
	Color("692c26"), Color("7b482d"), Color("846a35"), Color("475334"), Color("2a4043"),
	Color("3c4e60"), Color("42354c"), Color("643b46"), Color("ada086"), Color("242227"),
]
const SADDLE_TRIMS: Array[Color] = [
	Color("b08d4c"), Color("c9c1ac"), Color("858d94"), Color("96603a"), Color("843a30"),
	Color("4f8178"), Color("242024"),
]
const SADDLE_LEATHERS: Array[Color] = [
	Color("5e3c26"), Color("80603f"), Color("a08562"), Color("40261d"), Color("5e2a26"),
	Color("302e32"),
]

## Colour sets that go together: outfit and saddle at once. Any one colour can still be
## changed after. Name, then one hex per PALETTE_KEYS ("" = as painted).
const PALETTE_KEYS: Array[StringName] = [&"cloth_color", &"leather_color", &"fur_color",
	&"saddle_cloth", &"saddle_trim", &"saddle_leather"]
const PALETTES := [
	["CRIMSON", "622f28", "5e3c26", "", "692c26", "b08d4c", "5e3c26"],
	["EMBER", "72462c", "40261d", "9c8664", "7b482d", "b08d4c", "40261d"],
	["MOSS", "474f33", "40261d", "77614a", "475334", "c9c1ac", "40261d"],
	["TIDE", "3b4b59", "302e32", "8f8c88", "3c4e60", "858d94", "302e32"],
	["PLUM", "413547", "40261d", "4b3b2e", "42354c", "b08d4c", "40261d"],
	["NIGHT", "2c2e33", "302e32", "353136", "242227", "843a30", "302e32"],
	["BONE", "b2a68c", "80603f", "b9ad94", "ada086", "96603a", "80603f"],
]

## the body's shape, each -1 .. 1 with 0 as modelled (see RiderAvatar and BodyShaper)
const SHAPE_KEYS: Array[StringName] = [&"height", &"build", &"muscle", &"belly", &"arm_shape", &"arm_length", &"leg_shape", &"leg_length", &"head_size"]
## the face's changes, each -1 .. 1 with 0 as modelled (see FaceShaper)
const FACE_KEYS: Array[StringName] = [&"jaw", &"chin", &"brow", &"eyes", &"nose", &"mouth", &"ears"]

@export var sex := RiderPart.Sex.MALE
@export var height := 0.0
@export var build := 0.0              ## wiry .. heavy
@export var muscle := 0.0
@export var belly := 0.0
@export var arm_shape := 0.0
@export var arm_length := 0.0
@export var leg_shape := 0.0
@export var leg_length := 0.0
@export var head_size := 0.0
@export var jaw := 0.0                ## narrow .. wide
@export var chin := 0.0               ## short .. long
@export var brow := 0.0               ## low .. high
@export var eyes := 0.0
@export var nose := 0.0
@export var mouth := 0.0              ## narrow .. wide
@export var ears := 0.0
@export var body := &""
@export var head := &""
@export var hair := &""               ## empty = bald
@export var beard := &""              ## empty = clean shaven
@export var headgear := &""           ## empty = bare headed
@export var shoulders := &""          ## gear; empty = none
@export var waist := &""
@export var arms := &""
@export var feet := &""
@export var skin := AS_PAINTED
@export var hair_color := AS_PAINTED
@export var beard_color := AS_PAINTED ## here AS_PAINTED means: the same as the hair
@export var cloth_color := AS_PAINTED
@export var leather_color := AS_PAINTED
@export var fur_color := AS_PAINTED
@export var saddle_style := 0         ## index into SADDLE_STYLES
@export var saddle_cloth := Color("692c26")
@export var saddle_trim := Color("b08d4c")
@export var saddle_leather := Color("5e3c26")


## Any colour, taken down to the dusty range the dyes live in (for team colours).
static func muted(c: Color) -> Color:
	return Color.from_hsv(c.h, c.s * 0.62, c.v * 0.7)


## Colour `key` of palette `i`.
static func palette_colour(i: int, key: StringName) -> Color:
	var hex: String = PALETTES[i][PALETTE_KEYS.find(key) + 1]
	return Color(hex) if hex != "" else AS_PAINTED


func apply_palette(i: int) -> void:
	for key in PALETTE_KEYS:
		set(key, palette_colour(i, key))


## The palette being worn unchanged, or -1.
func palette_index() -> int:
	for i in PALETTES.size():
		var same := true
		for key in PALETTE_KEYS:
			same = same and (get(key) as Color).is_equal_approx(palette_colour(i, key))
		if same:
			return i
	return -1


## The property that holds the part for a slot.
static func key(slot: RiderPart.Slot) -> StringName:
	return [&"body", &"head", &"hair", &"headgear", &"shoulders", &"waist", &"arms", &"feet", &"beard"][slot]


func part(slot: RiderPart.Slot) -> StringName:
	return get(key(slot))


func set_part(slot: RiderPart.Slot, id: StringName) -> void:
	set(key(slot), id)


## Swaps any part that this sex cannot wear (or that no longer exists) for one it can.
## Body and head are always filled when there is one to give.
func settle() -> void:
	for key in SHAPE_KEYS + FACE_KEYS:
		set(key, clampf(get(key), -1.0, 1.0))
	for slot: RiderPart.Slot in RiderPart.Slot.values():
		var ids := RiderCatalog.ids(slot, sex)
		var now := part(slot)
		var needed := slot == RiderPart.Slot.BODY or slot == RiderPart.Slot.HEAD
		if now in ids or (now == &"" and not needed):
			continue
		set_part(slot, ids[0] if not ids.is_empty() else &"")


## A random rider in one colour set. Hair, beard and headgear may come up empty; gear mostly
## does not.
static func random(rng: RandomNumberGenerator, of_sex: RiderPart.Sex) -> RiderLook:
	var look := RiderLook.new()
	look.sex = of_sex
	# only the cheap differences: reshaping a body costs time at load and its far-off detail
	look.height = rng.randf_range(-0.6, 0.6)
	for slot: RiderPart.Slot in RiderPart.Slot.values():
		var ids := RiderCatalog.ids(slot, of_sex)
		# women can wear a beard by choice; a random one does not
		if slot == RiderPart.Slot.BEARD and of_sex == RiderPart.Sex.FEMALE:
			continue
		if slot == RiderPart.Slot.HEADGEAR or slot == RiderPart.Slot.BEARD:
			ids.append(&"")
		elif slot >= RiderPart.Slot.SHOULDERS and rng.randf() < 0.15:
			ids.clear()
		if not ids.is_empty():
			look.set_part(slot, ids[rng.randi() % ids.size()])
	look.skin = SKINS[rng.randi() % SKINS.size()]
	look.hair_color = HAIRS[rng.randi() % HAIRS.size()]
	look.apply_palette(rng.randi() % PALETTES.size())
	look.settle()
	return look
