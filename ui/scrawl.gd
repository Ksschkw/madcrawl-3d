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


## How wide `text` comes out at this letter height.
static func width(text: String, height: float) -> float:
	var w := 0.0
	for i in text.length():
		var g: Variant = GLYPHS.get(text[i].to_upper())
		w += (SPACE if g == null else float(g[0]) + GAP) * height
	return maxf(0.0, w - GAP * height)


## Writes `text` centred on `centre`. `frame` picks one of the redrawings; `lively` is how much
## the letters differ in size and footing.
static func draw(on: CanvasItem, text: String, centre: Vector2, height: float, col: Color, frame := 0, pen := 0.085, lively := 1.0) -> void:
	var x := centre.x - width(text, height) * 0.5
	var thick := maxf(1.5, height * pen)
	var lines: Array[PackedVector2Array] = []
	for i in text.length():
		var ch := text[i].to_upper()
		var g: Variant = GLYPHS.get(ch)
		if g == null:
			x += SPACE * height
			continue
		var size := height * (1.0 + _noise(i, 0, 7) * 0.09 * lively)
		var foot := centre.y + height * 0.5 + _noise(i, 1, 7) * 0.06 * height * lively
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
	# all the black first, so no letter's edge cuts into its neighbour
	for pts in lines:
		_stroke(on, pts, Color(0, 0, 0, 0.85 * col.a), thick * 2.4)
	for pts in lines:
		_stroke(on, pts, col, thick)


static func _stroke(on: CanvasItem, pts: PackedVector2Array, col: Color, thick: float) -> void:
	on.draw_polyline(pts, col, thick, true)
	on.draw_circle(pts[0], thick * 0.5, col, true, -1.0, true)
	on.draw_circle(pts[pts.size() - 1], thick * 0.5, col, true, -1.0, true)


static func _noise(a: int, b: int, c: int) -> float:
	return fposmod(sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453, 1.0) * 2.0 - 1.0
