class_name Story
## The owner's story ("Madcrawl Story.txt"): what the intro tells, and what comes back to you
## after a death. The web page's copy of INTRO is written into web/shell.html by
## tools/make_intro.gd, so run that again after changing it.

## One section per tap. The last one hands over to the title, where the name lands.
const INTRO := [
	"In a once sane realm there came the blight of madness, which brought monsters, death and afflictions upon the world. This blight took down kingdoms and ended entire empires.",
	"The world came together, united in a front to defeat the Lich of Chaos, the one responsible for the terror brought upon it.",
	"The situation was looking hopeless for humanity and all the good of the world, until the best minds came together to defeat the blight. Their formula showed that chaos crosses out chaos, and this led to the project Madcrawler.",
	"A warrior born of madness, able to withstand the horrors and strangeness rained down upon him. His DNA was kept in an alchemist's lab, and let a new version of the same warrior grow, learning past the level of a human in ever shorter time.",
	"After years an army of Madcrawlers drove back the blight, but could not defeat the Lich, instead driving him back to his ever shifting lair.",
	"With resources running out, the Madcrawlers were taken to the dungeon to make an attempt to take out the Lich once and for all.",
	"This event is known as...",
]

## What was not said, one piece for each death, in this order: [kind, words].
const MEMORIES := [
	[&"memory", "Green light. Glass. Someone outside writes down a number, and does not write down a name."],
	[&"memory", "You knew how to hold a blade before anyone showed you. They looked pleased. Then they looked afraid."],
	[&"note", "The subject comes out of each growth with nothing it learned before. Keep it that way. Strip all of it, every time."],
	[&"memory", "A captain tells you this crawl will end the war. He is looking at the door behind you."],
	[&"note", "Three squads no longer answer the horn. We are losing our hold on them."],
	[&"note", "The Madcrawlers were made to drive the Lich back. Nobody in this room was ever asked to make them able to kill him."],
	[&"note", "The Lich is immortal. We have known it for years. Do not tell the ranks."],
	[&"order", "Send them all below. Let the lair of the Lich hold what we cannot."],
	[&"note", "His lair is already sealed with order magic. What goes down cannot come back up. The Madcrawl only needs to be believed."],
	[&"note", "The seal lives on the chaos the Lich gives off. No Lich, no chaos. No chaos, no seal, and the madness walks out. Pray none of them ever wins."],
	[&"letter", "A hundred years ago the old King asked us to bring back his son. Chaos can defy death. We tried to make him stronger than he had been."],
	[&"letter", "The boy woke and did not know us. He is not sane, and he is too dangerous. The Kingdom has decided: a warrior, purely to defeat madness."],
	[&"memory", "You have seen your face on every one of the capsules. Once, it was a prince's."],
]


static func memory(i: int) -> Array:
	return MEMORIES[i % MEMORIES.size()]
