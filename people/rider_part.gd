class_name RiderPart
extends Resource
## One thing a rider can wear or be: a body (everything below the neck), a head, a hair
## style, a beard, a piece of headgear, or gear worn on the body. Each lives in
## res://people/parts/<id>.tres; drop a new file there and the catalog and the rider lab
## pick it up.

## SHOULDERS to FEET are gear: skinned to the body's skeleton, so its model is made for
## one body and its mask reads red = leather, green = fur, blue = cloth
enum Slot { BODY, HEAD, HAIR, HEADGEAR, SHOULDERS, WAIST, ARMS, FEET, BEARD }
enum Sex { ANY, MALE, FEMALE }
## what a part with no mask is made of, for tinting
enum Zone { NONE, SKIN, HAIR, CLOTH }

@export var title := ""
@export var slot := Slot.BODY
@export var sex := Sex.ANY
## faces -Z, +Y up, metres. A body stands on its origin and carries the skeleton and
## clips; gear carries a copy of that skeleton; the rest sit with their origin on the
## Head bone.
@export var model: PackedScene

@export_group("Fit on the head")
@export var offset := Vector3.ZERO
@export var turn := Vector3.ZERO       ## degrees
@export var size := 1.0
## head id -> {offset, turn, size}, for a hair or hat that sits differently on one head
## (the rider lab's "Save fit" writes these)
@export var fits := {}

@export_group("Head")
## a head only: the head it was built over, whose hat and hair fits it borrows
@export var fit_as := &""
## a head only: how a beard (made on a man's face) sits here, {offset, turn, size}
@export var beard_fit := {}
## a head only: where its features are, in metres from the Head bone (+x side), for
## FaceShaper: eye, brow, nose, mouth, chin, jaw, ear, and "floor", under which nothing moves
@export var marks := {}

@export_group("Colours")
## red = skin, green = hair, blue = cloth that takes the dye
@export var mask: Texture2D
## when there is no mask, the whole model counts as this
@export var whole := Zone.NONE
## average linear brightness of the skin, hair and cloth zones, so a tint keeps the
## painted shading
@export var zone_light := Vector3(0.35, 0.12, 0.2)

@export_group("Headgear")
@export var hides_hair := false


## Worn on the body and skinned to it (the rest of the slots hang on a bone or are it).
func is_gear() -> bool:
	return slot >= Slot.SHOULDERS and slot <= Slot.FEET


func fits_sex(wanted: Sex) -> bool:
	return sex == Sex.ANY or sex == wanted


## {offset, turn, size} on the given head.
func fit_for(head: StringName) -> Dictionary:
	if fits.has(head):
		return fits[head]
	var on := RiderCatalog.find(head)
	if on and on.fit_as != &"":
		return fit_for(on.fit_as)
	if slot == Slot.BEARD and on and not on.beard_fit.is_empty():
		return on.beard_fit
	return {"offset": offset, "turn": turn, "size": size}
