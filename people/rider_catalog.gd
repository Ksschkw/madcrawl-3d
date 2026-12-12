class_name RiderCatalog
## Every RiderPart in res://riders/parts, by id (the file name).

const FOLDER := "res://people/parts/"

static var _parts := {}
static var _read := false


static func all() -> Dictionary:
	if not _read:
		_read = true
		# ResourceLoader's listing also works in an exported build, where files are remapped
		var files := ResourceLoader.list_directory(FOLDER)
		files.sort()
		for file in files:
			if not file.ends_with(".tres"):
				continue
			var part := load(FOLDER + file) as RiderPart
			if part == null or part.model == null:
				push_warning("rider part %s has no model" % file)
				continue
			_parts[StringName(file.get_basename())] = part
	return _parts


static func find(id: StringName) -> RiderPart:
	return all().get(id) as RiderPart


static func ids(slot: RiderPart.Slot, sex: RiderPart.Sex) -> Array[StringName]:
	var out: Array[StringName] = []
	var parts := all()
	for id: StringName in parts:
		var part := parts[id] as RiderPart
		if part.slot == slot and part.fits_sex(sex):
			out.append(id)
	return out
