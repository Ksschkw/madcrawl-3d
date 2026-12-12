class_name HubLines
## 60+ reactive hub dialogue lines for Mother Brass, The Archivist, and Chaplain Wick (08-story-hub-meta.md).

const MOTHER_BRASS := [
	"Warm broth? No, oil and barley. Sit before your joints lock.",
	"You look like batch forty-two, except your nose is straighter.",
	"The kettle has boiled through seven dynasties of goblins. It will boil through you.",
	"Don't bring soot onto my clean flagstones.",
	"Every clone asks who Sir Alaric was. Ask the floor below; it keeps his boots.",
	"Sunshards rattle when you walk too fast. Spend them or stow them.",
	"The vats hissing means another batch dried thin. Stay out of the sluice.",
	"Goblins cook with rock-grease and old boots. Never trust an ogre kitchen.",
	"If you find a good cleaver down there, wipe it before coming back.",
	"They left thirty bells in the shaft. Only three still have tongues.",
	"A dagger picks locks cheaper than brass keys, remember that.",
	"Fire solves grass, webs, and crowded hallways. Fire also solves you if you stand still.",
	"Do not kick an ogre unless you enjoy flying backward.",
	"We Lucid keep our wits because we stopped counting how many tries it took.",
	"Come back with a story and I'll pour the strong tea.",
	"Half the knights swore by heavy steel. The clever ones carried two wands and good boots.",
	"You brought cold air up from the flooded rooms. Shut the grate.",
	"I patched that kettle with copper wire fifty winters ago. Still doesn't leak.",
	"If a chest blinks at you, swing first.",
	"Go carefully. Even brass wears thin if you drop it down enough shafts.",
]

const ARCHIVIST := [
	"Hold still. Yes, scar pattern seven-B matches the journal from winter.",
	"I record every clone's weapon and end. Paper remembers what clay washes out.",
	"Potions are scrambled each descent—same colours, different bile. Read or pour carefully.",
	"The Guild carved runes into blades so smiths wouldn't forget the trade. Some runes hold grudges.",
	"If two potions smell alike, my field notes narrow them down to a pair.",
	"Beware named beasts. A monster that finishes a Knight remembers the taste and keeps the prize.",
	"Scrolls burn with a second spell when held to flame. Almost nobody reads the margins.",
	"Every shard you bring buys back a piece of old craft from our shelves.",
	"I counted nineteen varieties of fungus in Act II before the spores stained my sleeves.",
	"Do not stand in shallow water when lightning speaks.",
	"Chasms are shortcuts if you can stand the bruise at the bottom.",
	"Notice the stone changing color as you go deeper: ochre above, wet slate beneath, cinder at the root.",
	"A charmed monkey steals faster than an arrow flies.",
	"Wands drink ambient spark; give them thirty seconds and an empty shaft breathes again.",
	"Shrines take charms in sacrifice. A small luck traded often buys a larger blessing.",
	"The Lich hid her pulse in glass where the water doesn't freeze. Break the jar first.",
	"Read the constellation in your head—Press K when the air goes quiet.",
	"My inkpot dried twice on floor 4. Bring back anything legible.",
	"Even the First Hollow keeps habits from your own past hands.",
	"When the Archive is full, perhaps we will remember why the Engine started.",
]

const CHAPLAIN_WICK := [
	"The Sun-Engine hums, child. Listen: four beats to a bar, steady as blood.",
	"We do not pray to stone. We pray to heat that refuses to go out.",
	"Light your torch at the step. The dark below isn't merely empty—it's patient.",
	"Offer your burdens at a Shrine; the old metal still answers a steady hand.",
	"Some goblins bow to totems carved from boiler plate. Even beasts feel the flywheel turn.",
	"Mercy is a knife too—spare a broken foe and watch what rumours reach the halls.",
	"Do not mock the constructs; they keep their watch three hundred years past sunset.",
	"Water calms fire, frost stills poison gas, and gold cools a greedy captain.",
	"When a clone falls unremembered, the Hollow lingers near his bones.",
	"Drink before the red mists close your eyes. Valor is useless stiff.",
	"Blessings do not make a Knight stronger; they teach him another way to endure.",
	"The Foundry furnaces never went cold because someone still stokes them in the dark.",
	"Carry salt—no, carry light. Light makes shadows confess.",
	"I blessed the seventh batch and watched six return as ashes. The seventh learned to parry.",
	"Hold your breath through caustic haze; strike only when the yellow flash fades.",
	"Even a Rat Tide flees true fire.",
	"The First Hollow waits where brass meets bedrock. Give him peace if you can.",
	"Take my blessing when you are ready, and keep your shield up.",
	"He who watches the gauges rules the floor.",
	"Go down in warmth, Knight. Come up whole.",
]


static func line_for(npc: StringName, clones_count: int, depth: int) -> String:
	var pool: Array = MOTHER_BRASS if npc == &"mother" else (ARCHIVIST if npc == &"archivist" else CHAPLAIN_WICK)
	var idx := absi(clones_count * 7 + depth * 3 + randi() % pool.size()) % pool.size()
	return String(pool[idx])
