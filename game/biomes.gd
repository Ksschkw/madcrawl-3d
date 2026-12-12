class_name Biomes
## What a stretch of the dungeon is made of. Each act has three; a run sees one of each, so
## two runs do not look alike and nobody sees all nine in one go.

const ALL := {
	1: [
		{"name": "THE WARRENS", "rock": Color(0.54, 0.43, 0.28), "tunnel": Color(0.38, 0.30, 0.22),
			"palette": [], "ambient": Color(0.34, 0.40, 0.72), "fog": Color(0.05, 0.055, 0.11)},
		{"name": "THE ROOT CELLARS", "rock": Color(0.28, 0.40, 0.22), "tunnel": Color(0.19, 0.27, 0.16),
			"palette": [Color(0.55, 1.0, 0.20), Color(0.10, 0.90, 0.60), Color(1.0, 0.58, 0.15)],
			"ambient": Color(0.34, 0.52, 0.42), "fog": Color(0.03, 0.08, 0.05)},
		{"name": "THE OSSUARY", "rock": Color(0.52, 0.49, 0.44), "tunnel": Color(0.34, 0.32, 0.30),
			"palette": [Color(0.72, 0.85, 1.0), Color(0.25, 0.45, 1.0), Color(1.0, 0.28, 0.55)],
			"ambient": Color(0.46, 0.46, 0.60), "fog": Color(0.07, 0.07, 0.09)},
	],
	2: [
		{"name": "THE FLOODED WEIRS", "rock": Color(0.22, 0.36, 0.43), "tunnel": Color(0.19, 0.27, 0.34),
			"palette": [], "ambient": Color(0.30, 0.42, 0.74), "fog": Color(0.03, 0.06, 0.12)},
		{"name": "THE FUNGAL DEEP", "rock": Color(0.34, 0.20, 0.42), "tunnel": Color(0.24, 0.15, 0.31),
			"palette": [Color(0.62, 0.25, 1.0), Color(1.0, 0.28, 0.55), Color(0.10, 0.90, 0.60)],
			"ambient": Color(0.46, 0.32, 0.70), "fog": Color(0.08, 0.03, 0.11)},
		{"name": "THE COLD SEAMS", "rock": Color(0.48, 0.60, 0.68), "tunnel": Color(0.30, 0.40, 0.50),
			"palette": [Color(0.75, 0.95, 1.0), Color(0.15, 0.85, 0.95), Color(0.25, 0.45, 1.0)],
			"ambient": Color(0.50, 0.62, 0.86), "fog": Color(0.08, 0.12, 0.17)},
	],
	3: [
		{"name": "THE ENGINE HALLS", "rock": Color(0.20, 0.18, 0.21), "tunnel": Color(0.17, 0.15, 0.18),
			"palette": [], "ambient": Color(0.38, 0.36, 0.62), "fog": Color(0.05, 0.04, 0.08)},
		{"name": "THE EMBER PITS", "rock": Color(0.36, 0.14, 0.10), "tunnel": Color(0.26, 0.10, 0.08),
			"palette": [Color(1.0, 0.45, 0.10), Color(1.0, 0.20, 0.12), Color(1.0, 0.72, 0.18)],
			"ambient": Color(0.66, 0.32, 0.30), "fog": Color(0.12, 0.03, 0.02)},
		{"name": "THE PALE COURT", "rock": Color(0.58, 0.54, 0.46), "tunnel": Color(0.40, 0.37, 0.33),
			"palette": [Color(1.0, 0.82, 0.35), Color(0.95, 0.95, 1.0), Color(1.0, 0.58, 0.15)],
			"ambient": Color(0.62, 0.56, 0.50), "fog": Color(0.11, 0.10, 0.08)},
	],
}


static func of(depth: int) -> Dictionary:
	var act := DungeonMap.act_of(depth)
	# the first run of a new player starts where the game has always started
	var pick := absi(hash(Vector2i(Run.run_seed, act * 7919))) % 3
	return ALL[act][pick]
