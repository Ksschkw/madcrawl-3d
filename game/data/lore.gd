class_name LoreData
## 40 core lore fragments & Archivist/Sunshard meta-progression unlocks (docs/plan/08-story-hub-meta.md §6-7).

const FRAGMENTS := {
	&"fr_eng_01": {"cat": &"engine", "title": "What Moves", "text": "Three hundred fathoms beneath the Foundry, something turns. It was not built for us. We were built to oil it."},
	&"fr_eng_02": {"cat": &"engine", "title": "The First Heat", "text": "Before the Guild fell, the steam ran so hot the stone sweated glass. The furnaces below Act III have not stopped since."},
	&"fr_eng_03": {"cat": &"engine", "title": "Maintenance", "text": "Every third century the Guild sent one Knight down to check the bearings. On the seventh century, nobody answered the bell."},
	&"fr_eng_04": {"cat": &"engine", "title": "Fuel", "text": "Coal ran out in year forty. The Guild started burning old wishes and leftover clay. The Engine did not seem to care."},
	&"fr_eng_05": {"cat": &"engine", "title": "The Accord", "text": "The Sun-Engine does not want worship. It wants continuity: a hand on the valve and boots on the stair."},
	&"fr_eng_06": {"cat": &"engine", "title": "Sunshards", "text": "Slivers of cooled brass-glass thrown off by the flywheels. The Lucid trade them like salt because memory sticks to them."},
	&"fr_vat_01": {"cat": &"vats", "title": "Warm Clay", "text": "The vats smell of iron and wet rye. When a clone wakes, the first thing it remembers is how to swing."},
	&"fr_vat_02": {"cat": &"vats", "title": "Numbers", "text": "Each collar had a copper stamped number once. Mother Brass pried hers off when she decided to keep her name."},
	&"fr_vat_03": {"cat": &"vats", "title": "Spoiled Batches", "text": "Not every vat poured clean. What crawled out without a voice went straight down the sluice toward the Flooded Works."},
	&"fr_vat_04": {"cat": &"vats", "title": "Imprint", "text": "You do not learn the sword. You remember someone else's wrist."},
	&"fr_vat_05": {"cat": &"vats", "title": "Mother's Kettle", "text": "It boils rainwater over a tallow lamp. Mother Brass says the Engine sounds just like it when it is cross."},
	&"fr_knt_01": {"cat": &"knight", "title": "Sir Alaric", "text": "He was broad-shouldered, bad with names, and fond of broadswords. Every tenth clone still reaches left for a scabbard he does not wear."},
	&"fr_knt_02": {"cat": &"knight", "title": "The Oath", "text": "Keep the stairs clear. Keep the vats full. Do not ask what the flywheel drives."},
	&"fr_knt_03": {"cat": &"knight", "title": "His Coat", "text": "The Knight's old surcoat had three oil stains shaped like northern islands. Even the Hollows still stitch three patches over the rib."},
	&"fr_knt_04": {"cat": &"knight", "title": "Why He Left", "text": "He walked past floor 5 alone in a copper breastplate and never sent up the bucket."},
	&"fr_hol_01": {"cat": &"hollows", "title": "Hollowing", "text": "A clone that forgets why it is fighting still remembers how. It keeps walking the hall long after its name falls off."},
	&"fr_hol_02": {"cat": &"hollows", "title": "Your Own Boot", "text": "When you meet a Hollow in the dark, look at its off-hand grip. It is always yours."},
	&"fr_hol_03": {"cat": &"hollows", "title": "The First Hollow", "text": "Before the vats multiplied him cleanly, the Knight left a shadow at the Engine door. It wears every habit you ever leaned on."},
	&"fr_luc_01": {"cat": &"lucid", "title": "Waking", "text": "The Lucid wake each clone gently. They remember being woken badly."},
	&"fr_luc_02": {"cat": &"lucid", "title": "Pods", "text": "Some Lucid sleep in pods down in the works, waiting. Most are waiting for nothing. Not this one."},
	&"fr_luc_03": {"cat": &"lucid", "title": "The Kettle", "text": "The kettle is older than the vats. It is the only thing down here nobody made twice."},
	&"fr_luc_04": {"cat": &"lucid", "title": "Notes", "text": "The Archivist writes everything down so that when they forget, the paper won't."},
	&"fr_luc_05": {"cat": &"lucid", "title": "Faith", "text": "Wick believes the Engine is a god. It does answer prayers. That is the problem."},
	&"fr_cre_01": {"cat": &"creatures", "title": "Ogres", "text": "Ogres came for the goblins. Then the goblins came for the ogres. Nobody won. Everyone ate well."},
	&"fr_cre_02": {"cat": &"creatures", "title": "Mimics", "text": "A chest that bites. The Guild made them to guard treasure. They ate the treasure."},
	&"fr_cre_03": {"cat": &"creatures", "title": "Bloats", "text": "They drift toward warmth. You are warm. You are about to be warmer."},
	&"fr_cre_04": {"cat": &"creatures", "title": "Monkeys", "text": "Nobody brought monkeys down here. They brought themselves. With your things."},
	&"fr_cre_05": {"cat": &"creatures", "title": "The Boiler", "text": "The War-Boiler started as an ore stove. Someone strapped legs on it and taught a goblin to shout numbers at the gauge."},
	&"fr_cre_06": {"cat": &"creatures", "title": "The Great Cube", "text": "Cleaners for the vat hall. One drank too much spilled reagent and ate its supervisors."},
	&"fr_cre_07": {"cat": &"creatures", "title": "The Lich", "text": "She asked the Engine for forever and it said no. So she wrote her own, in a jar, and hid it where the water is coldest."},
	&"fr_cre_08": {"cat": &"creatures", "title": "Drowned Horror", "text": "Half-submerged sluice guardian. The Guild locked the weir and threw the key down behind it."},
	&"fr_cre_09": {"cat": &"creatures", "title": "Constructs", "text": "Brass sentries still chime the shift bell every hour, though the shifts ended three generations ago."},
	&"fr_cre_10": {"cat": &"creatures", "title": "Chickens", "text": "There are chickens down here. Nobody can explain the chickens. The chickens will not explain themselves."},
	&"fr_dth_01": {"cat": &"death", "title": "Ash", "text": "Fire is honest. It tells you exactly what it wants."},
	&"fr_dth_02": {"cat": &"death", "title": "Down", "text": "There is always a floor eventually."},
	&"fr_dth_03": {"cat": &"death", "title": "Known", "text": "It knew your name. It knew your number, too."},
	&"fr_itm_01": {"cat": &"items", "title": "Commitment", "text": "Enchanting is a promise to one object. Choose a good one. They remember."},
	&"fr_itm_02": {"cat": &"items", "title": "Pocket Gods", "text": "Charms are small luck with large opinions."},
	&"fr_itm_03": {"cat": &"items", "title": "Words in Steel", "text": "The smiths wrote on blades so the blades would remember what they were for."},
	&"fr_itm_04": {"cat": &"items", "title": "Broken", "text": "The Guild called it 'unintended interaction'. Then they called it a career."},
}

const META_UNLOCKS := {
	&"kit_brute": {"name": "Kit: The Brute", "cost": 4, "note": "Start with Goblin Axe, Leather Vest, and Potion of Strength."},
	&"kit_sneak": {"name": "Kit: The Sneak", "cost": 4, "note": "Start with Rusty Dagger, Darkness Potion, and Charm of Stealth."},
	&"kit_wizard": {"name": "Kit: The Hedge-Wizard", "cost": 6, "note": "Start with Wand of Firebolt and 2 unknown potions."},
	&"kit_gardener": {"name": "Kit: The Gardener", "cost": 6, "note": "Start with 3 seeds and a Scroll of Vegetation."},
	&"kit_packrat": {"name": "Kit: The Pack Rat", "cost": 8, "note": "+3 pack slots, a small key, fists only."},
	&"archivist_notes": {"name": "Archivist's Notes", "cost": 5, "note": "Unknown potions hint 'either X or Y'."},
	&"seed_pouch": {"name": "Seed Pouch", "cost": 3, "note": "More seeds appear in the dungeon bags."},
	&"chaplain_blessing": {"name": "Chaplain's Blessing", "cost": 6, "note": "Choose a weak boon on floor 1."},
	&"decay_ladder": {"name": "The Decay Ladder", "cost": 0, "note": "Unlocked after first win: extra risk for Sunshards."},
}


static func unlock_fragment(id: StringName) -> bool:
	if not FRAGMENTS.has(id):
		return false
	var lore_dict: Dictionary = Profile.data.get("lore", {})
	var k := String(id)
	if bool(lore_dict.get(k, false)):
		return false
	lore_dict[k] = true
	Profile.data["lore"] = lore_dict
	Profile.data["sunshards"] = int(Profile.data.get("sunshards", 0)) + 1
	Profile.save()
	return true
