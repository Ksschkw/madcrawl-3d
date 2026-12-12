class_name Scrawl
## Lettering in the hand of the first Madcrawl: thin capitals scratched with one pen, redrawn a
## little differently each time so the line shivers. Drawn from strokes, so it costs no download
## and is sharp at any size.

# each letter: its width (in letter heights), then its strokes as x,y pairs, y running down
const GLYPHS := {
	"A": [0.66, [0.02, 1, 0.32, 0, 0.64, 1], [0.13, 0.63, 0.52, 0.6]],
	"B": [0.56, [0.08, 1, 0.07, 0, 0.45, 0.07, 0.47, 0.34, 0.1, 0.48, 0.52, 0.6, 0.53, 0.88, 0.06, 1]],
	"C": [0.6, [0.58, 0.12, 0.34, 0, 0.1, 0.18, 0.03, 0.55, 0.14, 0.9, 0.38, 1, 0.6, 0.86]],
	"D": [0.62, [0.07, 0, 0.09, 1], [0.04, 0.03, 0.34, 0.03, 0.58, 0.26, 0.6, 0.66, 0.4, 0.93, 0.07, 1]],
	"E": [0.5, [0.5, 0.02, 0.07, 0, 0.09, 1, 0.52, 0.97], [0.09, 0.5, 0.4, 0.48]],
	"F": [0.5, [0.5, 0.02, 0.07, 0, 0.09, 1], [0.09, 0.5, 0.4, 0.48]],
	"G": [0.64, [0.6, 0.12, 0.36, 0, 0.1, 0.18, 0.03, 0.55, 0.15, 0.92, 0.42, 1, 0.6, 0.86, 0.6, 0.56, 0.38, 0.57]],
	"H": [0.6, [0.07, 0, 0.09, 1], [0.54, 0, 0.53, 1], [0.08, 0.52, 0.54, 0.47]],
	"I": [0.14, [0.07, 0, 0.08, 1]],
	"J": [0.46, [0.4, 0, 0.42, 0.76, 0.28, 0.98, 0.06, 0.84]],
	"K": [0.56, [0.07, 0, 0.09, 1], [0.54, 0, 0.1, 0.56, 0.56, 1]],
	"L": [0.5, [0.08, 0, 0.07, 0.98, 0.52, 0.95]],
	"M": [0.78, [0.03, 1, 0.12, 0, 0.39, 0.66, 0.66, 0, 0.75, 1]],
	"N": [0.62, [0.06, 1, 0.08, 0, 0.55, 1, 0.56, 0]],
	"O": [0.68, [0.34, 0, 0.1, 0.17, 0.03, 0.54, 0.14, 0.88, 0.36, 1, 0.58, 0.86, 0.66, 0.48, 0.55, 0.12, 0.3, 0.01]],
	"P": [0.54, [0.08, 1, 0.07, 0, 0.42, 0.04, 0.53, 0.24, 0.42, 0.48, 0.09, 0.54]],
	"Q": [0.68, [0.34, 0, 0.1, 0.17, 0.03, 0.54, 0.14, 0.88, 0.36, 1, 0.58, 0.86, 0.66, 0.48, 0.55, 0.12, 0.3, 0.01], [0.4, 0.7, 0.68, 1.06]],
	"R": [0.56, [0.08, 1, 0.07, 0, 0.42, 0.04, 0.52, 0.24, 0.4, 0.46, 0.09, 0.52], [0.24, 0.52, 0.57, 1.08]],
	"S": [0.52, [0.49, 0.1, 0.28, 0, 0.07, 0.14, 0.12, 0.38, 0.42, 0.56, 0.49, 0.8, 0.32, 0.99, 0.03, 0.9]],
	"T": [0.56, [0.01, 0.04, 0.56, 0], [0.29, 0.02, 0.28, 1]],
	"U": [0.6, [0.07, 0, 0.07, 0.72, 0.2, 0.97, 0.42, 0.99, 0.54, 0.76, 0.55, 0]],
	"V": [0.62, [0.02, 0, 0.31, 1, 0.61, 0]],
	"W": [0.86, [0.02, 0, 0.21, 1, 0.43, 0.3, 0.65, 1, 0.84, 0]],
	"X": [0.58, [0.04, 0, 0.56, 1], [0.54, 0, 0.03, 1]],
	"Y": [0.6, [0.02, 0, 0.3, 0.5, 0.59, 0], [0.3, 0.5, 0.29, 1]],
	"Z": [0.56, [0.04, 0.02, 0.53, 0, 0.03, 0.98, 0.56, 0.96]],
	"0": [0.54, [0.27, 0, 0.07, 0.2, 0.04, 0.7, 0.24, 1, 0.45, 0.82, 0.5, 0.3, 0.27, 0]],
	"1": [0.3, [0.02, 0.22, 0.2, 0, 0.2, 1]],
	"2": [0.54, [0.06, 0.18, 0.28, 0, 0.48, 0.18, 0.43, 0.45, 0.04, 0.98, 0.52, 0.96]],
	"3": [0.52, [0.06, 0.08, 0.34, 0, 0.47, 0.2, 0.22, 0.47, 0.48, 0.68, 0.38, 0.96, 0.04, 0.93]],
	"4": [0.58, [0.4, 1, 0.4, 0, 0.03, 0.68, 0.56, 0.66]],
	"5": [0.52, [0.46, 0.01, 0.1, 0.02, 0.07, 0.44, 0.34, 0.41, 0.5, 0.64, 0.4, 0.95, 0.04, 0.94]],
	"6": [0.54, [0.44, 0.03, 0.16, 0.3, 0.05, 0.7, 0.24, 1, 0.46, 0.86, 0.47, 0.6, 0.26, 0.52, 0.08, 0.66]],
	"7": [0.54, [0.03, 0.04, 0.52, 0, 0.2, 1]],
	"8": [0.52, [0.26, 0.47, 0.09, 0.24, 0.27, 0, 0.45, 0.22, 0.26, 0.47, 0.05, 0.74, 0.25, 1, 0.48, 0.76, 0.26, 0.47]],
	"9": [0.54, [0.46, 0.34, 0.26, 0.48, 0.06, 0.36, 0.09, 0.1, 0.3, 0, 0.47, 0.16, 0.46, 0.5, 0.36, 1]],
	".": [0.14, [0.06, 0.95, 0.08, 1.0]],
	",": [0.14, [0.09, 0.93, 0.02, 1.14]],
	"'": [0.12, [0.08, 0, 0.04, 0.22]],
	"-": [0.34, [0.04, 0.56, 0.3, 0.53]],
	"!": [0.14, [0.07, 0, 0.08, 0.7], [0.07, 0.95, 0.08, 1.0]],
}
const SPACE := 0.36
const GAP := 0.13
const FEATHER := 0.6     ## half the width of the soft edge, in pixels
const CAP_STEPS := 6

static var _cache := {}


## How wide `text` comes out at this letter height.
static func width(text: String, height: float) -> float:
	var w := 0.0
	for i in text.length():
		var g: Variant = GLYPHS.get(text[i].to_upper())
		w += (SPACE if g == null else float(g[0]) + GAP) * height
	return maxf(0.0, w - GAP * height)


## Writes `text` centred on `centre`. `frame` picks one of the redrawings; `lively` is how much
## the letters differ in size and footing. Each line of writing is built into one mesh the first
## time and kept: drawn stroke by stroke every frame it cost more than the whole 3D picture.
static func draw(on: CanvasItem, text: String, centre: Vector2, height: float, col: Color, frame := 0, pen := 0.085, lively := 1.0) -> void:
	var key := "%s|%.1f|%d|%.3f|%.2f" % [text, height, frame, pen, lively]
	var made: Array = _cache.get(key, [])
	if made.is_empty():
		if _cache.size() > 500:
			_cache.clear()
		made = _build(text, height, frame, pen, lively)
		_cache[key] = made
	var points: PackedVector2Array = made[0]
	if points.is_empty():
		return
	var tints: Dictionary = made[4]
	var colours: PackedColorArray = tints.get(col, PackedColorArray())
	if colours.is_empty():
		# the black under-stroke comes first in the mesh, the letters after it
		var black: PackedFloat32Array = made[2]
		var fill: PackedFloat32Array = made[3]
		colours.resize(points.size())
		for i in black.size():
			colours[i] = Color(0, 0, 0, 0.85 * col.a * black[i])
		for i in fill.size():
			colours[black.size() + i] = Color(col, col.a * fill[i])
		if tints.size() > 8:
			tints.clear()
		tints[col] = colours
	RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), made[1], Transform2D(0.0, centre) * points, colours)


## [points around the origin, triangle indices, alpha of each black point, alpha of each letter
## point, colour arrays already made]
static func _build(text: String, height: float, frame: int, pen: float, lively: float) -> Array:
	var x := -width(text, height) * 0.5
	var thick := maxf(1.5, height * pen)
	var lines: Array[PackedVector2Array] = []
	for i in text.length():
		var ch := text[i].to_upper()
		var g: Variant = GLYPHS.get(ch)
		if g == null:
			x += SPACE * height
			continue
		var size := height * (1.0 + _noise(i, 0, 7) * 0.09 * lively)
		var foot := height * 0.5 + _noise(i, 1, 7) * 0.06 * height * lively
		for s in range(1, g.size()):
			var stroke: Array = g[s]
			var pts := PackedVector2Array()
			for k in stroke.size() / 2:
				var p := Vector2(x + float(stroke[k * 2]) * size, foot - (1.0 - float(stroke[k * 2 + 1])) * size)
				p += Vector2(_noise(i, s * 16 + k, frame), _noise(i, s * 16 + k + 8, frame)) * height * 0.022
				if k > 0:
					# the pen never runs quite straight between two points
					var a := pts[pts.size() - 1]
					var side := (p - a).orthogonal().normalized()
					pts.append(a.lerp(p, 0.5) + side * _noise(i, s * 16 + k + 40, frame) * height * 0.028)
				pts.append(p)
			lines.append(pts)
		x += (float(g[0]) + GAP) * height
	var points := PackedVector2Array()
	var indices := PackedInt32Array()
	var black := PackedFloat32Array()
	var fill := PackedFloat32Array()
	# all the black first, so no letter's edge cuts into its neighbour
	for pts in lines:
		_stroke(points, indices, black, pts, thick * 1.2)
	for pts in lines:
		_stroke(points, indices, fill, pts, thick * 0.5)
	return [points, indices, black, fill, {}]


## One pen stroke of half-width `half`: a band with a soft one-pixel edge and round ends.
static func _stroke(points: PackedVector2Array, indices: PackedInt32Array, alpha: PackedFloat32Array, pts: PackedVector2Array, half: float) -> void:
	var n := pts.size()
	var first := points.size()
	for k in n:
		var into := (pts[k] - pts[maxi(k - 1, 0)]).normalized().orthogonal()
		var away := (pts[mini(k + 1, n - 1)] - pts[k]).normalized().orthogonal()
		if k == 0:
			into = away
		elif k == n - 1:
			away = into
		var mid := (into + away).normalized()
		if mid == Vector2.ZERO:
			mid = into
		var reach := 1.0 / maxf(mid.dot(into), 0.5)
		for off: Array in [[half + FEATHER, 0.0], [half - FEATHER, 1.0], [-half + FEATHER, 1.0], [-half - FEATHER, 0.0]]:
			points.append(pts[k] + mid * float(off[0]) * reach)
			alpha.append(off[1])
	for k in n - 1:
		for lane in 3:
			var a := first + k * 4 + lane
			indices.append_array(PackedInt32Array([a, a + 1, a + 4, a + 1, a + 5, a + 4]))
	_cap(points, indices, alpha, pts[0], (pts[0] - pts[1]).angle(), half)
	_cap(points, indices, alpha, pts[n - 1], (pts[n - 1] - pts[n - 2]).angle(), half)


## The half circle where the pen touched down or lifted, facing `towards`.
static func _cap(points: PackedVector2Array, indices: PackedInt32Array, alpha: PackedFloat32Array, at: Vector2, towards: float, half: float) -> void:
	var centre := points.size()
	points.append(at)
	alpha.append(1.0)
	for i in CAP_STEPS + 1:
		var dir := Vector2.from_angle(towards - PI * 0.5 + PI * i / CAP_STEPS)
		points.append(at + dir * (half - FEATHER))
		alpha.append(1.0)
		points.append(at + dir * (half + FEATHER))
		alpha.append(0.0)
	for i in CAP_STEPS:
		var a := centre + 1 + i * 2
		indices.append_array(PackedInt32Array([centre, a, a + 2, a, a + 1, a + 2, a + 1, a + 3, a + 2]))


static func _noise(a: int, b: int, c: int) -> float:
	return fposmod(sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453, 1.0) * 2.0 - 1.0
