class_name SBStory
extends RefCounted
## STARBREAKER: het verhaal, de personages, de oefenparcoursen en de missies.
##
## Thomas is een jonge dronepiloot van de Ember-vloot. Met een interceptor-drone zo groot als
## een hand valt hij het Sterrenfort van de Dominion aan. Eerst traint hij in de simulator bij
## sergeant Brannock, daarna volgen zes missies met commandant Reyes en zijn boord-AI KIT.

## Personages: naam in beeld, kleur, stemhoogte, spreeksnelheid, welke TTS-stem (index).
const CAST := {
	"thomas": {name = "THOMAS", col = Color("5ad1ff"), pitch = 0.95, rate = 1.05, voice = 0, initials = "T"},
	"reyes": {name = "CMDR. REYES", col = Color("ffb347"), pitch = 1.18, rate = 1.0, voice = 1, initials = "R"},
	"brannock": {name = "SGT. BRANNOCK", col = Color("7dff7a"), pitch = 0.78, rate = 0.98, voice = 2, initials = "B"},
	"kit": {name = "KIT", col = Color("b48cff"), pitch = 1.45, rate = 1.12, voice = 3, initials = "K"},
	"vorn": {name = "ADMIRAL VORN", col = Color("ff4a3d"), pitch = 0.6, rate = 0.9, voice = 0, initials = "V"},
}

const INTRO := [
	["reyes", "Thomas. The Dominion has parked the Star Fortress above Calder's World. Twelve colonies are inside its range."],
	["reyes", "Our fleet can't get close. But a drone the size of your hand can."],
	["thomas", "So you want me to fly one of those little interceptors. Into that."],
	["reyes", "First, Sergeant Brannock wants you in the simulator. Pass his course, and the fight is yours."],
	["brannock", "Four modules, Thomas. Two hundred and fifty meters in each one unlocks the next. Let's see what you've got."],
]

# ------------------------------------------------------------------ simulator

## assist: welke hulpstand van de drone (zie Drone.assist). auto: de simulator vliegt je vooruit.
## chase: een "purge wall" jaagt je op; zelf vooruit vliegen.
const COURSES := [
	{id = "throttle", name = "THROTTLE CONTROL", short = "Throttle", col = Color("3fd7ff"), assist = "throttle", auto = true, chase = false,
		kinds = ["slot_h", "slot_h", "low", "high", "stairs", "slot_hm"],
		sticks = {throttle = true},
		desc = "The sim flies you forward. You can't steer left or right: only climb and dive with the THROTTLE to thread the gaps. Hover is around 40% throttle.",
		intro = [["brannock", "Morning, Thomas. Welcome to the simulator. Today you only get the throttle."],
			["brannock", "The sim flies you forward. You climb and you dive, that's it. Find your hover point: about forty percent."],
			["brannock", "Throttle all the way down to arm. Then we go."]]},
	{id = "yaw", name = "YAW & ROLL", short = "Yaw & Roll", col = Color("ffd23f"), assist = "yaw", auto = true, chase = false,
		kinds = ["slot_v", "slot_v", "pillars", "side", "slalom", "slot_vm"],
		sticks = {yaw = true, roll = true},
		desc = "Height is locked and the sim flies you forward. YAW turns your nose. ROLL is ACRO: it tilts the drone and it STAYS tilted, sliding you sideways, until you roll back level yourself.",
		intro = [["brannock", "Height is locked this time. You get yaw and roll. And roll is acro, Thomas: no self-leveling."],
			["brannock", "Roll right and you stay tilted, sliding right, until you roll back. Small inputs. Always bring it back level."],
			["brannock", "Turn with yaw, slide with roll. Don't over-steer."]]},
	{id = "combined", name = "FULL ACRO", short = "Acro", col = Color("7dff7a"), assist = "", auto = false, chase = true,
		kinds = ["slot_h", "slot_v", "window", "window", "pillars", "low", "high", "side", "stairs"],
		sticks = {throttle = true, yaw = true, pitch = true, roll = true},
		desc = "Now you combine them in real ACRO: all four sticks, nothing levels itself. Pitch forward to fly, throttle to hold your height, roll and yaw to dodge. A slow purge wall chases you: keep moving!",
		intro = [["brannock", "Now you put it all together. Full acro, all four sticks. Nothing levels itself anymore."],
			["brannock", "Tilt forward a little with pitch, then hold your height with the throttle. The more you tilt, the more throttle you need."],
			["kit", "Purge wall active, at reduced speed. I would still not let it touch us."]]},
	{id = "ace", name = "ACE EXAM", short = "Ace", col = Color("ff5a8a"), assist = "", auto = false, chase = true,
		kinds = ["slot_h", "slot_v", "window", "window", "pillars", "low", "high", "side", "stairs", "slot_hm", "slot_vm", "window_m"],
		sticks = {throttle = true, yaw = true, pitch = true, roll = true},
		desc = "The exam, exactly like the real interceptor: full acro, moving obstacles and a fast purge wall. No safety net.",
		intro = [["brannock", "The ace exam. Moving obstacles, a fast wall, no safety net."],
			["brannock", "This is how the real interceptors fly. Show me."]]},
]

const CRASH_QUIPS := [
	["brannock", "Again, Thomas."],
	["brannock", "The walls don't move, pilot. You do."],
	["brannock", "Shake it off. Reset."],
	["kit", "That looked painful. Luckily it was not real."],
	["brannock", "Smooth hands. Breathe."],
]

const MILESTONES := {
	100: ["brannock", "Nice and smooth. Keep it up."],
	250: ["brannock", "That's a pass, Thomas! The next module is open."],
	500: ["brannock", "Five hundred. Now you're showing off."],
	1000: ["kit", "One thousand meters. Sergeant Brannock is pretending not to be impressed."],
}

# ------------------------------------------------------------------ missies

## Fasen: targets (doelen op de romp kapotschieten), boss (een baas), convoy (vrachtschepen),
## capital (het vlaggenschip), escape (wegvliegen voor de ontploffing).
## fail_timer: tijd voordat de missie mislukt (vrachtschepen docken, kanon vuurt…).
const MISSIONS := [
	{id = "m1", title = "FIRST STRIKE", sub = "Blind the fortress", col = Color("3fd7ff"), level = 1,
		goal = "Destroy the 3 sensor relays on the hull.",
		phases = [{type = "targets", kind = "relay", count = 3, label = "SENSOR RELAYS"}],
		briefing = [["reyes", "This is it, Thomas. Your first live sortie."],
			["reyes", "The fortress sees everything through three sensor relays on its hull. Big dishes. You can't miss them."],
			["reyes", "Knock them out and our fleet goes invisible. Expect turrets popping out of the hull, and fighters."],
			["kit", "Interceptor online. Weapons fire on their own. Keep targets inside the aiming square."],
			["thomas", "Copy. Ember Six, launching."]],
		start = [["reyes", "The relays are marked on your display. Throttle down to arm, and go."]],
		done = [["reyes", "That's all three! They're blind. Come home, Thomas."]],
		debrief = [["reyes", "Outstanding work. For the first time in a month, our fleet can move without being seen."],
			["thomas", "They'll know someone's coming now."],
			["reyes", "Let them wonder."]]},
	{id = "m2", title = "SHIELD BREAKERS", sub = "Bring down the shield", col = Color("7dff7a"), level = 2,
		goal = "Destroy the 4 shield generators. Their bubbles only drop when you fly in close.",
		phases = [{type = "targets", kind = "shieldgen", count = 4, label = "SHIELD GENERATORS"},
			{type = "boss", kind = "ace", label = "SHADOW ACE",
				lines = [["reyes", "The shield is collapsing! Wait... something's coming in fast."],
					["vorn", "A toy. They send a toy against my fortress. Ace, swat it."]]}],
		briefing = [["reyes", "The fortress is wrapped in a shield. Four generators on the hull keep it running."],
			["reyes", "Each generator has its own bubble. Our scans say it drops when something small gets close. Very close."],
			["kit", "Recommendation: fly low and fast. Very low. Very fast."],
			["thomas", "Low and fast. My favorite."],
			["reyes", "And Thomas... pilots keep talking about a black fighter with a red glow. The Shadow Ace. Be careful."]],
		start = [["reyes", "Generators are marked. Get close to drop their bubbles."]],
		done = [["thomas", "Shadow Ace is down!"], ["reyes", "Unbelievable. Get out of there, Thomas."]],
		debrief = [["reyes", "The shield is down and their best pilot is space dust."],
			["reyes", "Admiral Vorn will not be happy."]]},
	{id = "m3", title = "SUPPLY LINE", sub = "Stop the fuel convoy", col = Color("ffd23f"), level = 3,
		goal = "Destroy 3 heavy freighters before they dock. Hit the 2 engines on each freighter.",
		phases = [{type = "convoy", count = 3, label = "FREIGHTERS", fail_timer = 165.0, fail_label = "FREIGHTERS DOCK IN"}],
		briefing = [["reyes", "Three heavy freighters are bringing reactor fuel to the fortress. If they dock, it's back at full power."],
			["reyes", "They follow a fixed route around the station. Hit their engines. Two on each freighter."],
			["kit", "Estimated docking time: under three minutes."],
			["thomas", "Then I'd better not waste any of it."]],
		start = [["kit", "Freighters marked. Engines glow blue. Aim for the glow."]],
		done = [["reyes", "All three freighters gone. Now that's a fireworks show."]],
		fail = [["reyes", "A freighter docked. We'll stop the next convoy, Thomas."]],
		debrief = [["vorn", "Whoever you are, little pilot... you will not see the next sunrise."],
			["thomas", "There are no sunrises in space, Admiral."]]},
	{id = "m4", title = "THE BIG GUN", sub = "Silence the superlaser", col = Color("ff7a2a"), level = 4,
		goal = "The crater is a superlaser. Destroy the 4 capacitor pylons on the rim, then the core, before it fires.",
		phases = [{type = "targets", kind = "pylon", count = 4, label = "CAPACITOR PYLONS", fail_timer = 210.0, fail_label = "SUPERLASER CHARGE"},
			{type = "targets", kind = "core", count = 1, label = "SUPERLASER CORE",
				lines = [["reyes", "Core exposed! Dive into the crater!"]]}],
		briefing = [["reyes", "Bad news. The crater on the fortress isn't a crater. It's a gun."],
			["reyes", "It's charging, and it's aimed at our fleet. Four capacitor pylons around the rim feed it."],
			["reyes", "Take out the pylons, then hit the core in the middle of the crater. Before the charge hits one hundred percent."],
			["kit", "Every pylon destroyed slows the charge."],
			["thomas", "No pressure, then."]],
		start = [["kit", "Charge building. Pylons marked on the crater rim."]],
		done = [["reyes", "The gun is dead! You just saved the whole fleet, Thomas."]],
		fail = [["reyes", "It fired... We lost the Valiant. Thomas, we need you to go again."]],
		debrief = [["thomas", "That was way too close."], ["reyes", "Close is our specialty now."]]},
	{id = "m5", title = "IRON ADMIRAL", sub = "Sink the flagship", col = Color("ff4a3d"), level = 5,
		goal = "Destroy the dreadnought Iron Verdict: first its 4 gun batteries and 2 engines, then the bridge.",
		phases = [{type = "capital", label = "IRON VERDICT"}],
		briefing = [["reyes", "Admiral Vorn has had enough. He's bringing his flagship, the dreadnought Iron Verdict, around the fortress."],
			["reyes", "That ship is too big to break from the outside. Take out its gun batteries and engines first."],
			["reyes", "Then the bridge is exposed. End this, Thomas."],
			["vorn", "I have read your file, Thomas. A simulator pilot. How quaint."],
			["thomas", "I learned from the best, Admiral. Mostly by crashing."]],
		start = [["kit", "Dreadnought on approach. Batteries and engines marked."]],
		done = [["vorn", "Impossible..."], ["reyes", "The Iron Verdict is going down!"]],
		debrief = [["reyes", "Without its flagship, the fortress is alone."], ["reyes", "One mission left, Thomas. The big one."]]},
	{id = "m6", title = "STARBREAKER", sub = "Destroy the fortress", col = Color("ff5aff"), level = 6,
		goal = "Destroy the 3 cooling vents in the trench, then the reactor in the crater. Then climb to 70 m before the station blows.",
		phases = [{type = "targets", kind = "vent", count = 3, label = "COOLING VENTS"},
			{type = "targets", kind = "reactor", count = 1, label = "REACTOR",
				lines = [["reyes", "The reactor is open! Go, go, go!"]]},
			{type = "escape", alt = 70.0, time = 40.0, label = "ESCAPE ALTITUDE",
				lines = [["reyes", "It's going critical! CLIMB, THOMAS! CLIMB!"]]}],
		briefing = [["reyes", "This is the one we've been training for. The fortress reactor."],
			["reyes", "Three cooling vents run along the trench. Destroy them and the reactor overheats and opens up in the crater."],
			["reyes", "Hit the reactor, then climb. As fast and as high as you can. That station is going to blow."],
			["kit", "Escape altitude: seventy meters. You will have forty seconds."],
			["thomas", "Ember Six... let's break a star."]],
		start = [["kit", "Vents marked in the trench. Watch the walls."]],
		done = [["reyes", "You made it! Look at that... the Star Fortress is gone!"]],
		fail = [["reyes", "Thomas? Thomas, respond!"]],
		debrief = [["reyes", "Twelve colonies are safe tonight because of you."],
			["thomas", "Because of a tiny drone and a very patient sergeant."],
			["brannock", "Never been prouder, son. Now go get some sleep."]]},
]

const FAIL_DEFAULT := [["reyes", "We lost your signal, Thomas. Regroup and try again."]]
const LOW_HP := [["kit", "Hull integrity critical. Grab energy and keep moving!"], ["reyes", "You're taking too much fire, Thomas!"]]

## Teksten bij het kapotschieten van een doelwit ("%d" = hoeveel er nog over zijn).
const TARGET_LINES := {
	"relay": "Relay down. %d to go.",
	"shieldgen": "Generator destroyed. %d remaining.",
	"pylon": "Pylon down. Charge slowing. %d left.",
	"vent": "Vent destroyed. %d remaining.",
	"freighter": "Freighter destroyed! %d left.",
}


static func course(id: String) -> Dictionary:
	for c: Dictionary in COURSES:
		if c.id == id:
			return c
	return COURSES[0]


static func course_index(id: String) -> int:
	for i in COURSES.size():
		if COURSES[i].id == id:
			return i
	return 0


static func mission(id: String) -> Dictionary:
	for m: Dictionary in MISSIONS:
		if m.id == id:
			return m
	return MISSIONS[0]


static func mission_index(id: String) -> int:
	for i in MISSIONS.size():
		if MISSIONS[i].id == id:
			return i
	return 0


## Vaste drone voor Starbreaker: een opgevoerde whoop ("interceptor"), los van de garage.
static func interceptor() -> DroneBuild:
	var b := DroneBuild.from_ids({frame = "frame_65", motors = "mot_0802", props = "prop_31_4b",
		battery = "bat_1s_450", camera = "cam_wide"})
	if not b.is_valid():
		b = DroneBuild.from_ids({frame = "frame_65", motors = "mot_0702", props = "prop_31_3b",
			battery = "bat_1s_250", camera = "cam_nano"})
	return b


static func level_def(kind: String, id: String) -> Dictionary:
	var d := {id = "sb_" + id, name = "Starbreaker", tier = 1, seed = 37, segments = 0, scale = 1.0,
		indoor = false, theme = "park", goal = 999999, par = 0.0, open = true, fog_density = 0.0,
		moon = 0.6, bonus = true, free = true, time_of_day = "space", link_range = 100000.0,
		sb = kind, sb_id = id}
	if kind == "training":
		d.map = "sim"
	else:
		d.map = "station"
		d.survival = true
		d.space = true
	return d
