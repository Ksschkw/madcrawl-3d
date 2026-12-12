class_name MoodData
## Screen-wide art-style moods (docs/plan/13-art-direction.md §6).
## Each mood sets target values for a subset of post-process shader knobs.
## 0.0 means no change on every float knob.

const FLOAT_KNOBS: Array[StringName] = [
	&"desat",
	&"ink",
	&"hatch",
	&"edge_ink",
	&"tint_amount",
	&"posterize",
	&"halftone",
	&"speed_lines",
	&"wobble",
	&"hue_shift",
	&"frost",
	&"heat",
	&"paper",
	&"vignette",
	&"comic_border",
]

const DEFAULTS := {
	"desat": 0.0,
	"ink": 0.0,
	"hatch": 0.0,
	"edge_ink": 0.0,
	"tint": Color(1.0, 1.0, 1.0, 1.0),
	"tint_amount": 0.0,
	"posterize": 0.0,
	"halftone": 0.0,
	"speed_lines": 0.0,
	"wobble": 0.0,
	"hue_shift": 0.0,
	"frost": 0.0,
	"heat": 0.0,
	"paper": 0.0,
	"vignette": 0.0,
	"comic_border": 0.0,
}

const ALL := {
	&"low_health": {
		"priority": 60,
		"in_s": 0.6,
		"out_s": 1.0,
		"ignore_scale": false,
		"knobs": {
			"desat": 0.6,
			"ink": 0.5,
			"hatch": 0.6,
			"edge_ink": 0.35,
			"paper": 0.3,
		},
	},
	&"berserk": {
		"priority": 55,
		"in_s": 0.2,
		"out_s": 0.6,
		"ignore_scale": false,
		"knobs": {
			"tint": Color("d23a2b"),
			"tint_amount": 0.35,
			"posterize": 6.0,
			"speed_lines": 0.4,
		},
	},
	&"darkness_coming": {
		"priority": 70,
		"in_s": 2.0,
		"out_s": 1.5,
		"ignore_scale": false,
		"knobs": {
			"edge_ink": 0.6,
			"desat": 0.4,
			"tint": Color(0.18, 0.10, 0.28),
			"tint_amount": 0.25,
			"hatch": 0.3,
		},
	},
	&"darkened": {
		"priority": 40,
		"in_s": 0.5,
		"out_s": 0.5,
		"ignore_scale": false,
		"knobs": {
			"desat": 0.3,
			"tint": Color("5a4a88"),
			"tint_amount": 0.2,
			"vignette": 0.5,
		},
	},
	&"hasted": {
		"priority": 30,
		"in_s": 0.15,
		"out_s": 0.4,
		"ignore_scale": false,
		"knobs": {
			"speed_lines": 0.35,
			"tint": Color("9fd8ff"),
			"tint_amount": 0.1,
		},
	},
	&"poisoned": {
		"priority": 35,
		"in_s": 0.4,
		"out_s": 0.8,
		"ignore_scale": false,
		"knobs": {
			"tint": Color("8fc23c"),
			"tint_amount": 0.2,
			"halftone": 0.4,
			"wobble": 0.15,
		},
	},
	&"hallucinating": {
		"priority": 50,
		"in_s": 1.0,
		"out_s": 1.0,
		"ignore_scale": false,
		"knobs": {
			"hue_shift": 1.0,
			"wobble": 0.35,
			"posterize": 5.0,
		},
	},
	&"burning": {
		"priority": 45,
		"in_s": 0.2,
		"out_s": 0.5,
		"ignore_scale": false,
		"knobs": {
			"heat": 0.6,
			"tint": Color("ff7a2a"),
			"tint_amount": 0.12,
		},
	},
	&"frozen": {
		"priority": 46,
		"in_s": 0.2,
		"out_s": 0.8,
		"ignore_scale": false,
		"knobs": {
			"frost": 0.7,
			"tint": Color("bfe8ff"),
			"tint_amount": 0.15,
		},
	},
	&"telepathic": {
		"priority": 25,
		"in_s": 0.5,
		"out_s": 0.5,
		"ignore_scale": false,
		"knobs": {
			"desat": 0.5,
		},
	},
	&"spell_open": {
		"priority": 75,
		"in_s": 0.3,
		"out_s": 0.2,
		"ignore_scale": true,
		"knobs": {
			"desat": 0.12,
			"vignette": 0.3,
			"wobble": 0.05,
		},
	},
	&"comic_beat": {
		"priority": 85,
		"in_s": 0.03,
		"out_s": 0.18,
		"ignore_scale": true,
		"knobs": {
			"posterize": 4.0,
			"halftone": 0.6,
			"ink": 0.3,
			"comic_border": 1.0,
		},
	},
	&"death": {
		"priority": 100,
		"in_s": 0.8,
		"out_s": 0.8,
		"ignore_scale": true,
		"knobs": {
			"ink": 1.0,
			"hatch": 0.8,
			"paper": 0.8,
			"desat": 1.0,
		},
	},
	&"act_arrival": {
		"priority": 20,
		"in_s": 0.0,
		"out_s": 2.0,
		"ignore_scale": false,
		"knobs": {
			"paper": 0.4,
			"comic_border": 0.35,
		},
	},
}
