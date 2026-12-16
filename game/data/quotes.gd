class_name Quotes
## The quotes of the first Madcrawl (its nest/data/quotes.lua), shown on the way down to each
## floor. FIRST is its pick for the start of a game.

const FIRST := [
	["There is no point in driving yourself mad trying to stop yourself going mad. You might just as well give in and save your sanity for later.", "DOUGLAS ADAMS"],
	["You shall know the truth, and the truth shall make you mad.", "Aldous Huxley"],
	["Imperfection is beauty, madness is genius and it's better to be absolutely ridiculous than absolutely boring.", "Marilyn Monroe"],
	["Love is merely madness.", "Shakespeare"],
	["A little Madness in the Spring Is wholesome even for the King.", "Emily Dickinson"],
	["Sanity calms, but madness is more interesting.", "John Russell"],
	["Anybody remotely interesting is mad, in some way or another.", "Doctor Who"],
	["You're only given a little spark of madness. You mustn't lose it.", "Robin Williams"],
	["There is no great genius without a mixture of madness.", "Aristotle"],
	["Everyone is more or less mad on one point.", "Rudyard Kipling"],
	["In a mad world it always seems simpler to obey.", "Graham Greene"],
	["Madness, in a higher sense, is the beginning of all wisdom", "Hermann Hesse"],
	["It is sometimes an appropriate response to reality to go insane.", "Philip K. Dick"],
	["No great mind has ever existed without a touch of madness.", "Aristotle"],
]

const ALL := [
	["Men went mad and were rewarded with medals.", "Joseph Heller"],
	["Though this be madness, yet there is a method in't.", "WILLIAM SHAKESPEARE"],
	["Madness tracked him like a homeless dog, needed only a kind word or gesture to throw its lot with him forever.", "WILLIAM GAY"],
	["Too much sanity may be madness. And maddest of all, to see life as it is and not as it should be!", "MIGUEL DE CERVANTES"],
	["There is no point in driving yourself mad trying to stop yourself going mad. You might just as well give in and save your sanity for later.", "DOUGLAS ADAMS"],
	["You shall know the truth, and the truth shall make you mad.", "Aldous Huxley"],
	["Optimism is the madness of insisting that all is well when we are miserable", "Voltaire"],
	["Anger and madness are brothers.", "African wisdom quote"],
	["Imperfection is beauty, madness is genius and it's better to be absolutely ridiculous than absolutely boring.", "Marilyn Monroe"],
	["Love is merely madness.", "Shakespeare"],
	["A little Madness in the Spring Is wholesome even for the King.", "Emily Dickinson"],
	["Sanity calms, but madness is more interesting.", "John Russell"],
	["Anybody remotely interesting is mad, in some way or another.", "Doctor Who"],
	["You're only given a little spark of madness. You mustn't lose it.", "Robin Williams"],
	["There is no great genius without a mixture of madness.", "Aristotle"],
	["If a man who thinks he is a king is mad, a king who thinks he is a king is no less so.", "Jacques Lacan"],
	["Madness is to think of too many things in succession too fast, or of one thing too exclusively.", "Voltaire"],
	["To be sane in a world of madman is in itself madness.", "Jean Jacques Rousseau"],
	["Only those things are beautiful which are inspired by madness and written by reason.", "Andre Gide"],
	["Show me a sane man and I will cure him for you.", "Karl Jung"],
	["Men are so necessarily mad, that not to be mad would amount to another form of madness.", "Blaise Pascal"],
	["Any man who wants to be president is either an egomaniac or crazy.", "Dwight Eisenhower"],
	["If he was indeed mad, his delusions were beautifully organized", "Arthur Clarke"],
	["Is our species crazy? Plenty of evidence.", "Saul Bellow"],
	["Generations may be swept away by the madness of kings in the space of a single hour.", "Edward Gibbon"],
	["The final test of fame is to have a crazy person imagine he is you.", "Anonymous"],
	["We are all born mad. Some remain so.", "Samuel Beckett"],
	["Better mad with the rest of the world than wise alone.", "Baltasar Gracian"],
	["One of the symptoms of an approaching nervous breakdown is the belief that one's work is terribly important.", "Bertrand Russell"],
	["The folly of an old man has the illusion of being wisdom; of an adult, experience; and of a young man, genius.", "Nicolas Gomez Davila"],
	["There are certain people to whom one must advise craziness.", "Joseph Joubert"],
	["Stupidity often saves a man from going mad.", "Oliver W. Holmes Sr."],
	["Insanity is often the logic of an accurate mind overtasked.", "Oliver W. Holmes Sr."],
	["Beware of being too rational. In the country of the insane, the integrated man doesn’t become king. He gets lynched.", "Aldous Huxley"],
	["Everyone is more or less mad on one point.", "Rudyard Kipling"],
	["In a mad world it always seems simpler to obey.", "Graham Greene"],
	["The duke had a mind that ticked like a clock and, like a clock, it regularly went cuckoo.", "Terry Pratchett"],
	["Madness, in a higher sense, is the beginning of all wisdom", "Hermann Hesse"],
	["It is sometimes an appropriate response to reality to go insane.", "Philip K. Dick"],
	["Some people never go crazy. What truly horrible lives they must live.", "Charles Bukowski"],
	["I put my heart and soul into my work, and have lost my mind in the process.", "Vincent Van Gogh"],
	["Pardon My Sanity In A World Insane.", "Emily Dickinson"],
	["I told my psychiatrist that everyone hates me. He said I was being ridiculous, everyone hasn’t met me yet.", ""],
	["No great mind has ever existed without a touch of madness.", "Aristotle"],
	["A time is coming when men will go mad, and when they see someone who is not mad, they will attack him, saying, 'You are mad; you are not like us.'", "Anthony the Great"],
	["Madness in great ones must not go unwatched.", "William Shakespeare"],
	["In a mad world only the mad are sane.", "Akira Kurosawa"],
	["Two things are necessary for success in life; one is a sense of purpose and the other, a touch of madness.", ""],
	["I can calculate the motion of heavenly bodies, but not the madness of people.", "Isaac Newton"],
	["Too much sanity may be madness!", "Miguel de Cervantes"],
]


static var _last := ""


## [words, who said it], never the same words twice running.
static func pick(starting: bool) -> Array:
	var pool: Array = FIRST if starting else ALL
	var q: Array = pool.pick_random()
	while q[0] == _last:
		q = pool.pick_random()
	_last = q[0]
	return q
