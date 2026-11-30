class_name StoryBeats
extends RefCounted
## Increment 35: Act 1's story along the way (The Last Order, from the
## approved proofs). Thirteen pieces: Sgt. Vance's log pages, the mine's
## ledger, things raiders carry, what Tomas, Maya and Old Jeb know, the view
## from Halden's water tower and Command on Northwatch's radio. Each goes
## into the Journal (a page of the Field Manual) as you find it.
##
## Each entry: id, chapter (an Orders chapter id), title (its Journal name),
## kind (note, item, line, moment, radio), and for showing it: header (the
## paper's top line), heading, text, sign, after (a line under it in the
## Journal), who (for a line), found (where it was found).
## "{name}" in a text is your name.

const ENTRIES := [
	{"id": &"day1", "chapter": &"prologue", "kind": &"note", "title": "Vance's log: Day 1",
		"header": "Outpost 17 · Duty log", "heading": "Day 1", "found": "On Sgt. Vance's desk",
		"text": "0540. Sky went brown, then black. Ash coming down like snow that doesn't melt.\n0700. Command on the net: all posts hold and wait for Reclamation teams. ETA days.\nSix of us left at 17. I've told them days.",
		"sign": "— Sgt. A. Vance, Unit 17"},
	{"id": &"day40", "chapter": &"prologue", "kind": &"note", "title": "Vance's log: Day 40",
		"header": "Outpost 17 · Duty log", "heading": "Day 40", "found": "In the radio room",
		"text": "Forty days. No teams.\nThe net went quiet on day 12 and came back on day 31: the same message on a loop. Hold and wait.\nRuiz and Okafor walked to Halden's for food on day 38. Not back.\nOne can a day each. Beans before bullets.",
		"sign": "— A.V."},
	{"id": &"day212", "chapter": &"prologue", "kind": &"note", "title": "Vance's log: Day 212",
		"header": "Outpost 17 · Duty log", "heading": "Day 212", "found": "In Sgt. Vance's footlocker",
		"text": "The loop stopped this morning. A new voice on Command's channel read out grid references, ours among them.\nTonight raiders came over the north wall and went straight to the armory, like they had the plan. They did.\nI'm going north. Northwatch's mast still blinks, so someone's keeping it lit.\nThe book's yours. Keep it dry.",
		"sign": "— A.V."},
	{"id": &"dog_tag", "chapter": &"first_light", "kind": &"item", "title": "Okafor's dog tag",
		"header": "Carried by a raider", "heading": "Okafor's dog tag", "found": "On the first raider you killed",
		"text": "OKAFOR  J.\nUNIT 17 · OUTPOST 17\nO POS",
		"after": "A raider was wearing it. Okafor walked to Halden's on day 38 and never came back."},
	{"id": &"tower", "chapter": &"crossing_over", "kind": &"moment", "title": "From the water tower",
		"who": "From Halden's water tower", "found": "Halden's water tower",
		"text": "Smoke to the south-west, over Ash Creek Farms. To the north, a red light blinking on Northwatch's radio mast."},
	{"id": &"tomas", "chapter": &"crossing_over", "kind": &"line", "title": "Tomas",
		"who": "Tomas · Halden's diner", "found": "Halden's diner",
		"text": "\"A soldier came through, years back. Red pen behind her ear, asking which road went to Northwatch. I told her. Didn't tell her the raiders had started using it.\"",
		"more": "\"She left this with me, in case anyone from 17 came looking.\" · You take Vance's log: Day 215"},
	{"id": &"day215", "chapter": &"crossing_over", "kind": &"note", "title": "Vance's log: Day 215",
		"header": "Outpost 17 · Duty log", "heading": "Day 215", "found": "Tomas kept it for you",
		"text": "Halden's is picked clean. A man called Tomas fed me and asked for nothing.\nSaw raiders on the north road hauling our crates. Outpost 17 stencils. Somebody gave them our manifest.\nWhoever's on Command's channel now isn't who I took orders from.",
		"sign": "— A.V."},
	{"id": &"maya", "chapter": &"roots", "kind": &"line", "title": "Maya",
		"who": "Maya · Saint Mercy Clinic", "found": "Saint Mercy Clinic",
		"text": "\"Your sergeant? She came in with burnt hands. A radio set caught fire when she tried to answer on Command's channel. I dressed them. She said, 'They don't want to hear from us.'\""},
	{"id": &"orders", "chapter": &"roots", "kind": &"item", "title": "Written orders",
		"header": "Carried by a raider", "heading": "Written orders", "found": "On the leader of Ash Creek's raid",
		"text": "TO: FIELD UNITS, ASH CREEK SECTOR\nTAKE THE FARM AND ITS WATER. HOLD FOR COLLECTION.\nBY ORDER OF COMMAND",
		"after": "Command again. Not \"hold and wait\" any more."},
	{"id": &"jeb", "chapter": &"deep_work", "kind": &"line", "title": "Old Jeb",
		"who": "Old Jeb · Black Ridge bunkhouse", "found": "Black Ridge Mine's bunkhouse",
		"text": "\"Ore kept going out long after the ash. A truck a month to Northwatch, then on east. Papers said Command, same as before. Men who asked where it went stopped coming back up.\"",
		"more": "\"There's a ledger in the office safe, if it's still there.\""},
	{"id": &"ledger", "chapter": &"deep_work", "kind": &"note", "title": "The mine's shipping ledger",
		"header": "Black Ridge Mine · Shipping ledger", "heading": "Shipping ledger", "found": "In the mine office's safe",
		"text": "Yr 3 · 40 t ore to Northwatch, onward to SCORCH. Consignee: COMMAND.\nYr 5 · 38 t ore. Paid: 12 rifles, 2,000 rds, to the bearer.\nYr 7 · 41 t ore. Paid: 6 rifles. \"Hold the mine for collection.\"",
		"after": "Command has been paying raiders in guns for the mine's ore."},
	{"id": &"day230", "chapter": &"northwatch", "kind": &"note", "title": "Vance's log: Day 230",
		"header": "Northwatch · on Command's message pad", "heading": "Day 230", "found": "On the map table in Northwatch's command post",
		"text": "Made it. Northwatch is held by men in Command's armbands and raider paint.\nThe radio here isn't hearing Command. It's relaying it: orders east, reports back. Our manifests went down this wire.\nI'm going east to see who's on the other end.\nIf Unit 17 is still a unit, follow.",
		"sign": "— A.V."},
	{"id": &"radio", "chapter": &"northwatch", "kind": &"radio", "title": "Command answers",
		"found": "The radio in Northwatch's command post",
		"text": "[ static ]\nUnit 17, this is Command. {name}, is that you?\nSergeant Vance reported on this channel. She is at Scorch.\nYou are cleared to proceed east. Report to Scorch.\n[ the line goes dead ]"},
]

## Which survivor says which line.
const LINES := {"Tomas": &"tomas", "Maya": &"maya", "Old Jeb": &"jeb"}
## Pages left on desks: [the place, where in it (on the furniture's top),
## turn in degrees]. Laid there when a zone loads (no scene is changed).
const ON_DESKS := {
	&"day1": ["Outpost17", Vector3(-15.15, 0.785, -18.3), 8.0],
	&"day40": ["Outpost17", Vector3(-12.55, 0.785, -18.7), -12.0],
	&"day230": ["NorthwatchOutpost", Vector3(8.45, 0.855, -10.95), 15.0],
}
## Containers that hold a piece (their path in the zone).
const IN_CONTAINERS := {
	"Outpost17/SalvageContainers/VanceFootlocker": &"day212",
	"BlackRidgeMine/SalvageContainers/MineSafe": &"ledger",
}


static func entry(id: StringName) -> Dictionary:
	for e: Dictionary in ENTRIES:
		if e["id"] == id:
			return e
	return {}


static func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for e: Dictionary in ENTRIES:
		out.append(e["id"])
	return out


static func count() -> int:
	return ENTRIES.size()


## The chapter's place in the act (0 = the Prologue).
static func chapter_index(chapter_id: StringName) -> int:
	for i in Orders.CHAPTERS.size():
		if Orders.CHAPTERS[i]["id"] == chapter_id:
			return i
	return -1


## An entry's text with your name in it.
static func text_for(e: Dictionary, your_name: String) -> String:
	return String(e.get("text", "")).replace("{name}", your_name)
