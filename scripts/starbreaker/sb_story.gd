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
	# Campagne 2: de Night Owls (je squad) en onderschepte Dominion-radio
	"spark": {name = "SPARK", col = Color("ff8a3d"), pitch = 1.32, rate = 1.18, voice = 1, initials = "S"},
	"bolt": {name = "BOLT", col = Color("4de0c8"), pitch = 0.88, rate = 0.9, voice = 3, initials = "B"},
	"dom": {name = "DOMINION RADIO", col = Color("ff5a4a"), pitch = 0.7, rate = 1.0, voice = 2, initials = "D"},
	# De drie Dominion-azen van First Contact (praten over de intercom)
	"hask": {name = "MAJOR HASK", col = Color("ff3d3d"), pitch = 0.62, rate = 0.92, voice = 0, initials = "H"},
	"vey": {name = "CAPT. VEY", col = Color("ff7a5a"), pitch = 1.08, rate = 1.1, voice = 1, initials = "V"},
	"krull": {name = "LT. KRULL", col = Color("d94a8c"), pitch = 0.82, rate = 1.15, voice = 2, initials = "K"},
	# Air Superiority en Iron Root
	"draven": {name = "COL. DRAVEN", col = Color("ff2d55"), pitch = 0.7, rate = 0.95, voice = 0, initials = "D"},
	"ash": {name = "LT. ASH", col = Color("c0c0c0"), pitch = 1.0, rate = 1.05, voice = 1, initials = "A"},
	"rook": {name = "LT. ROOK", col = Color("8a6a5a"), pitch = 0.85, rate = 1.1, voice = 2, initials = "R"},
	"kade": {name = "MARSHAL KADE", col = Color("ff1a1a"), pitch = 0.55, rate = 0.85, voice = 0, initials = "K"},
}

## Wat de azen zeggen als ze half kapot zijn en als ze neergaan.
const ACE_LINES := {
	"hask": {half = "You scratched my paint, insect. Nobody scratches my paint.",
		die = "No... not to a toy... Kade will hear of this..."},
	"vey": {half = "Lucky shot, rebel. Your luck runs out today.",
		die = "Ejecting! This isn't over, little drone!"},
	"krull": {half = "Hah! Finally, a fight! Burn, Owls, burn!",
		die = "Aaargh! Burning... burning!"},
	"draven": {half = "Good. You're worth my time after all.",
		die = "Kade... the sky is... theirs..."},
	"ash": {half = "Colonel, I'm hit! Still in the fight!", die = "Ash is going down!"},
	"rook": {half = "These owls bite!", die = "Rook out! Ejecting!"},
}

const INTRO := [
	["reyes", "Thomas. The Dominion has parked the Star Fortress above Calder's World. Twelve colonies are inside its range."],
	["reyes", "Our fleet can't get close. But a drone the size of your hand can."],
	["thomas", "So you want me to fly one of those little interceptors. Into that."],
	["reyes", "First, Sergeant Brannock wants you in the simulator. Pass his course, and the fight is yours."],
	["brannock", "Six modules, Thomas. Two hundred and fifty meters in each one unlocks the next. Let's see what you've got."],
]

# ------------------------------------------------------------------ simulator

## assist: welke hulpstand van de drone (zie Drone.assist). auto: de simulator vliegt je vooruit.
## chase: een "purge wall" jaagt je op; zelf vooruit vliegen.
const COURSES := [
	{id = "throttle", name = "THROTTLE CONTROL", short = "Throttle", col = Color("3fd7ff"), assist = "throttle", auto = true, chase = false,
		kinds = ["slot_h", "slot_h", "low", "high", "stairs", "slot_hm"],
		sticks = {throttle = true},
		tag = "Only the throttle: climb and dive through the gaps.",
		desc = "The sim flies you forward. You can't steer left or right: only climb and dive with the THROTTLE to thread the gaps. Hover is around 40% throttle.",
		intro = [["brannock", "Morning, Thomas. Welcome to the simulator. Today you only get the throttle."],
			["brannock", "The sim flies you forward. You climb and you dive, that's it. Find your hover point: about forty percent."],
			["brannock", "Throttle all the way down to arm. Then we go."]]},
	{id = "tilt", name = "TILT & DOORS", short = "Tilt", col = Color("b77dff"), assist = "pitch", auto = false, chase = true,
		kinds = ["door", "door", "door_lift", "door", "airlock", "door_lift"],
		sticks = {pitch = true},
		tag = "Pitch forward to speed up, back to brake. Time the doors.",
		desc = "Height and direction are locked. PITCH is ACRO: tilt forward and you keep accelerating, tilt back to brake. Time your speed so you slip through the doors while they are open. A slow purge wall keeps you moving.",
		intro = [["brannock", "Module two, Thomas. You get the pitch stick. Nothing else."],
			["brannock", "Tilt forward and you speed up. Keep it tilted and you keep speeding up. Tilt back to brake."],
			["kit", "The doors open and close on a timer. I suggest arriving while they are open."]]},
	{id = "exam", name = "FLIGHT EXAM", short = "Exam", col = Color("ff9a3d"), assist = "pitch_throttle", auto = false, chase = true,
		kinds = ["slot_h", "door", "door_lift", "low", "high", "stairs", "door_win", "airlock", "slot_hm"],
		sticks = {throttle = true, pitch = true},
		tag = "Throttle + pitch together. The first real exam.",
		desc = "The exam: throttle AND pitch, no steering. Real physics: the more you tilt, the more throttle you need to hold your height. Climb, dive, speed up and brake through slots and timed doors.",
		intro = [["brannock", "Exam time. Throttle and pitch together, real physics."],
			["brannock", "Tilt forward and you lose lift, so add throttle. Tilt back, take some off. Feel it."],
			["kit", "Sergeant Brannock's exam pass rate is thirty-one percent. No pressure."]]},
	{id = "yaw", name = "YAW & ROLL", short = "Yaw & Roll", col = Color("ffd23f"), assist = "yaw", auto = true, chase = false,
		kinds = ["slot_v", "slot_v", "pillars", "side", "slalom", "slot_vm"],
		sticks = {yaw = true, roll = true},
		tag = "Sideways: yaw to turn, roll to slide.",
		desc = "Height is locked and the sim flies you forward. YAW turns your nose. ROLL is ACRO: it tilts the drone and it STAYS tilted, sliding you sideways, until you roll back level yourself.",
		intro = [["brannock", "Height is locked this time. You get yaw and roll. And roll is acro, Thomas: no self-leveling."],
			["brannock", "Roll right and you stay tilted, sliding right, until you roll back. Small inputs. Always bring it back level."],
			["brannock", "Turn with yaw, slide with roll. Don't over-steer."]]},
	{id = "combined", name = "FULL ACRO", short = "Acro", col = Color("7dff7a"), assist = "", auto = false, chase = true,
		kinds = ["slot_h", "slot_v", "window", "window", "pillars", "low", "high", "side", "stairs"],
		sticks = {throttle = true, yaw = true, pitch = true, roll = true},
		tag = "All four sticks, real acro.",
		desc = "Now you combine them in real ACRO: all four sticks, nothing levels itself. Pitch forward to fly, throttle to hold your height, roll and yaw to dodge. A slow purge wall chases you: keep moving!",
		intro = [["brannock", "Now you put it all together. Full acro, all four sticks. Nothing levels itself anymore."],
			["brannock", "Tilt forward a little with pitch, then hold your height with the throttle. The more you tilt, the more throttle you need."],
			["kit", "Purge wall active, at reduced speed. I would still not let it touch us."]]},
	{id = "ace", name = "ACE EXAM", short = "Ace", col = Color("ff5a8a"), assist = "", auto = false, chase = true,
		kinds = ["slot_h", "slot_v", "window", "window", "pillars", "low", "high", "side", "stairs", "slot_hm", "slot_vm", "window_m"],
		sticks = {throttle = true, yaw = true, pitch = true, roll = true},
		tag = "Moving obstacles, fast wall. No safety net.",
		desc = "The exam, exactly like the real interceptor: full acro, moving obstacles and a fast purge wall. No safety net.",
		intro = [["brannock", "The ace exam. Moving obstacles, a fast wall, no safety net."],
			["brannock", "This is how the real interceptors fly. Show me."]]},
]

## Rivalen op het leaderboard van elk simulator-module: (naam, afstand bij module-factor 1).
## De afstand wordt per module met "f" vermenigvuldigd (zie RIVAL_F).
const RIVALS := [
	["SGT. BRANNOCK", 1600.0], ["KIT (SIM AI)", 1250.0], ["ACE VEGA", 950.0], ["OKAFOR", 720.0],
	["LINDQVIST", 540.0], ["MOREAU", 400.0], ["TANAKA", 300.0], ["RUIZ", 210.0], ["CADET PIP", 120.0],
]
const RIVAL_F := {throttle = 1.0, tilt = 0.8, exam = 0.75, yaw = 0.9, combined = 0.7, ace = 0.6}

## Medailles per module (afstand in meters): brons = geslaagd.
const MEDALS := [[250.0, "BRONZE", Color("d08a4a")], [500.0, "SILVER", Color("cfd8e6")], [1000.0, "GOLD", Color("ffd23f")]]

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
	{id = "m1", title = "FIRST STRIKE", sub = "Blind the fortress", col = Color("3fd7ff"), level = 1, sats = 3, spawn = false,
		goal = "Take out the 3 sensor satellites around the fortress, one at a time. Hold off the fighters in between. Then escape through the stargate.",
		phases = [
			{type = "sat", index = 0, label = "SATELLITE 1"},
			{type = "levelup", label = "UPGRADE",
				lines = [["kit", "Satellite down! The interceptor learns from every kill. Pick an upgrade."]]},
			{type = "wave", fighters = 3, label = "WAVE 1",
				lines = [["reyes", "They know we're here. Fighters incoming, Thomas!"]]},
			{type = "wave", fighters = 4, label = "WAVE 2",
				lines = [["kit", "Second wave inbound. Keep moving, keep them in the square."]]},
			{type = "boss", kind = "cruiser", hp = 0.45, label = "GUNSHIP",
				lines = [["reyes", "Big contact! A gunship. It's slow, so stay out of its guns and chip away."]]},
			{type = "sat", index = 1, label = "SATELLITE 2",
				lines = [["reyes", "Sky's clear. Now, satellite two. Its shield just dropped!"]]},
			{type = "levelup", label = "UPGRADE"},
			{type = "wave", fighters = 4, bombers = 1, label = "WAVE 3",
				lines = [["kit", "More fighters. And a bomber: watch the slow plasma balls."]]},
			{type = "wave", fighters = 5, bombers = 1, label = "WAVE 4"},
			{type = "boss", kind = "ace", hp = 0.6, label = "BLACK FIGHTER",
				lines = [["kit", "Unknown fighter, very fast. Red glow."], ["vorn", "Who let a toy into my sky? Ace, swat it."]]},
			{type = "sat", index = 2, label = "SATELLITE 3",
				lines = [["reyes", "He's gone! Last satellite, Thomas. Make it count."]]},
			{type = "levelup", label = "UPGRADE"},
			{type = "gate", chasers = 3, label = "STARGATE",
				lines = [["reyes", "All three are down. They're blind! Now get out of there."],
					["kit", "Stargate open. Fly through the ring to jump home."]]},
		],
		briefing = [["reyes", "This is it, Thomas. Your first live sortie. You launch from the deck of the Resolute, just outside the fortress."],
			["reyes", "Three sensor satellites watch the space around it. Take out the first one by surprise, before they know we're here."],
			["reyes", "Then they'll send fighters. Hold them off, and hit the next satellite. One at a time."],
			["kit", "Weapons fire on their own. Keep the target inside the aiming square. Every kill makes the interceptor stronger."],
			["reyes", "When all three are down, a stargate opens. Fly through it and you're home."],
			["thomas", "Copy. Ember Six, launching."]],
		start = [["kit", "Satellite one is marked. They haven't seen us yet. Throttle up and go."]],
		done = [["reyes", "Jump confirmed! Welcome home, Ember Six. They're blind."]],
		debrief = [["reyes", "Outstanding work. For the first time in a month, our fleet can move without being seen."],
			["thomas", "That black fighter will be back."],
			["reyes", "Let him come."]]},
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
			["reyes", "And Thomas... that black fighter from your first sortie has a name. The Shadow Ace. He'll be back."]],
		start = [["reyes", "Generators are marked. Get close to drop their bubbles."]],
		done = [["thomas", "Shadow Ace is down!"], ["reyes", "Unbelievable. Get out of there, Thomas."]],
		debrief = [["reyes", "The shield is down and their best pilot is space dust."],
			["reyes", "Admiral Vorn will not be happy."]]},
	{id = "m3", title = "SUPPLY LINE", sub = "Stop the fuel convoy", col = Color("ffd23f"), level = 3,
		goal = "Destroy 3 heavy freighters before they dock. Hit the 2 engines on each freighter. Survive their fighter waves, then deal with the escort carrier.",
		phases = [{type = "convoy", count = 3, label = "FREIGHTERS", fail_timer = 150.0, fail_label = "FREIGHTERS DOCK IN", fight_pause = true},
			{type = "levelup", label = "UPGRADE",
				lines = [["reyes", "Convoy's gone. Their escort is scrambling everything it has. Hold on, Thomas."]]},
			{type = "wave", fighters = 4, label = "WAVE 1"},
			{type = "wave", fighters = 4, bombers = 1, label = "WAVE 2"},
			{type = "levelup", label = "UPGRADE"},
			{type = "wave", fighters = 5, bombers = 2, label = "WAVE 3",
				lines = [["kit", "Last wave of escorts. Something big is behind them."]]},
			{type = "boss", kind = "carrier", hp = 0.75, dist = 150.0, name = "ESCORT CARRIER", label = "ESCORT CARRIER",
				lines = [["kit", "Large contact! The convoy's escort carrier is turning toward us."],
					["vorn", "You burned my fuel. Now you burn with it."]]}],
		briefing = [["reyes", "Three heavy freighters are bringing reactor fuel to the fortress. If they dock, it's back at full power."],
			["reyes", "They follow a fixed route around the station. Hit their engines. Two on each freighter."],
			["kit", "They cannot dock while there is fighting around them. Keep the fight going."],
			["thomas", "Then I'd better not waste any of it."]],
		start = [["kit", "Freighters marked. Engines glow blue. Aim for the glow."]],
		done = [["reyes", "All three freighters gone. Now that's a fireworks show."]],
		fail = [["reyes", "A freighter docked. We'll stop the next convoy, Thomas."]],
		debrief = [["vorn", "Whoever you are, little pilot... you will not see the next sunrise."],
			["thomas", "There are no sunrises in space, Admiral."]]},
	{id = "m4", title = "THE BIG GUN", sub = "Silence the superlaser", col = Color("ff7a2a"), level = 4,
		goal = "The crater is a superlaser. Destroy the 4 capacitor pylons on the rim, then the core, before it fires. Then survive the Crater Warden.",
		phases = [{type = "targets", kind = "pylon", count = 4, label = "CAPACITOR PYLONS", fail_timer = 210.0, fail_label = "SUPERLASER CHARGE"},
			{type = "targets", kind = "core", count = 1, label = "SUPERLASER CORE",
				lines = [["reyes", "Core exposed! Dive into the crater!"]]},
			{type = "boss", kind = "ace", hp = 0.9, name = "CRATER WARDEN", label = "CRATER WARDEN",
				lines = [["kit", "The gun is dead, but something just launched from the crater. Fast."],
					["vorn", "Warden. Tear that toy apart."]]}],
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
		goal = "Destroy the 3 cooling vents in the trench, beat Vorn's last ace, then the reactor in the crater. Then climb to 70 m before the station blows.",
		phases = [{type = "targets", kind = "vent", count = 3, label = "COOLING VENTS"},
			{type = "boss", kind = "ace", hp = 1.3, name = "VORN'S LAST ACE", label = "VORN'S LAST ACE",
				lines = [["vorn", "Enough! My personal guard will finish this."],
					["reyes", "That's his best pilot. Take him down and the reactor is yours!"]]},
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

# ------------------------------------------------------------------ campagne 2: Ground War

## Campagne 2 speelt op Calder's World (SBPlanetMap). Nieuwe fasen (zie SBGround):
## reach (vlieg naar een punt), listen (afluisteren bij een antenne), recon (verkenningspunten
## scannen), dogfight (elementen van 2 tot 4 interceptors) en extract (terug naar de landingsplaats).
## squad = true: de Night Owls vliegen mee. spy = true: ongewapende spionagedrone.
## lights = true: zoeklichten met een alarmmeter. alarm_fail: bij vol alarm mislukt de missie.
const MISSIONS2 := [
	{id = "g1", campaign = 2, title = "WHISPER", sub = "Spy on the listening post", col = Color("8a9bff"), level = 1,
		tod = "planet_night", spy = true, lights = true, alarm_fail = true, squad = false,
		silent = true, max_alt = 10.0, quiet_speed = 9.0, fragile = true,
		goal = "Fly the unarmed SILENT spy drone to the Dominion listening post. It can't fly higher than 10 m (below the searchlight towers), and flying fast makes noise. The drone is FRAGILE: every bump costs a lot of hull, and touching the ground breaks the props, so don't land until you're back on the LZ. Stay out of the searchlights and hover near the antenna until the download is complete. Then fly back to the LZ.",
		phases = [
			{type = "reach", point = "forest_edge", radius = 14.0, label = "FOREST EDGE",
				lines = [["kit", "Stay low over the trees. The searchlights cannot see through the forest."]]},
			{type = "listen", point = "antenna", radius = 24.0, time = 40.0, label = "EAVESDROP",
				lines = [["reyes", "That's the antenna. Get within twenty meters and hold there. Stay out of the light."]],
				chatter = [[0.2, "dom", "...Depot Kessel reports full tanks. The convoy leaves at dawn, through the canyon..."],
					[0.45, "dom", "...Radar station Halo, sweep sector four. The rebels have nothing that flies down here..."],
					[0.7, "dom", "...Talon wing, report to Iron Root. Marshal Kade wants this sky closed..."],
					[0.9, "kit", "Download almost complete. Do not move."]]},
			{type = "extract", label = "RETURN TO LZ",
				lines = [["kit", "Download complete! Now get home without being seen."]]},
		],
		lore = [["kit", "We're clear of the searchlights. I'm decoding the download while you fly. Want the short version?"],
			["thomas", "Go ahead. It's a long way home."],
			["reyes", "The Dominion started as a mining company. The Kessel Combine. They dug up half the outer colonies."],
			["reyes", "When the colonies voted to stop selling them ore, the Combine bought warships instead. They called it 'restoring order'."],
			["kit", "These crews are what is left of Vorn's fleet. The file calls them the Iron Root Command. Their leader is Marshal Kade."],
			["brannock", "Kade. I flew against him twenty years ago. He burned a whole moon's crops to starve out one rebel cell."],
			["kit", "There's more. Fuel orders from Depot Kessel. A radar net called Halo. And something they pump out of the ground. They call it 'black milk'."],
			["reyes", "Whatever they're digging for, they want it badly enough to stay on a planet full of angry colonists."],
			["reyes", "Get that drone home in one piece, Thomas. This data is worth more than the fortress was."]],
		briefing = [["reyes", "Thomas. The fortress is gone, but the war isn't over. Some Dominion crews got away before it blew."],
			["reyes", "They landed here, on Calder's World. And they didn't come empty-handed: they have been building secret bases."],
			["brannock", "Which is why you're getting a squad soon. But not tonight. Tonight you fly alone, and you fly quiet."],
			["reyes", "There's a listening post in the northern woods. Get close to its antenna and let the spy drone copy their radio traffic."],
			["kit", "The spy drone has no weapons. If a searchlight holds you for too long, the alarm goes off. Break the beam: trees and hills block it."],
			["kit", "It's a silent drone: whisper rotors. They don't lift it higher than ten meters, and if you push it fast, they can hear you coming."],
			["kit", "And it's fragile. Paper-thin frame. Every bump hurts, and if you set it down anywhere but the LZ, the props break."],
			["thomas", "Low, slow and in the shadows. Got it."]],
		start = [["kit", "Silent drone online. Weapons offline. Keep it slow and low. The forest edge is marked."]],
		done = [["reyes", "Download complete, and you're home. Nicely done, ghost."]],
		fail = [["reyes", "They spotted you! Abort, Thomas. We'll try again before they move the post."]],
		debrief = [["reyes", "The intercepts are gold. Their main base is called Iron Root. And they have interceptors down here."],
			["brannock", "Then it's time you met the Night Owls."]]},
	{id = "g2", campaign = 2, title = "FIRST CONTACT", sub = "Sabotage run with the Night Owls", col = Color("ffb347"), level = 2,
		tod = "planet", squad = true,
		goal = "Lead the Night Owls to three Dominion sites and sabotage them: the radar relays at Halo, the power pylons north of it, and the pump hidden in a cave. Fight off the interceptors. When you come out of the cave, three Dominion aces are waiting. Shoot them down and return to the LZ.",
		phases = [
			{type = "recon", points = ["ridge"], radius = 18.0, label = "RIDGE",
				lines = [["brannock", "Owls, form up on Thomas. Nice and easy to the ridge, then we look at Halo."]]},
			{type = "sabotage", point = "halo_w", kind = "relay", count = 2, spread = 10.0, hp = 0.8, label = "RADAR RELAYS", name = "RADAR RELAY",
				lines = [["kit", "Two radar relays feed Halo from the west. Blow them and the station goes half blind."],
					["spark", "Finally, something that explodes!"]]},
			{type = "dogfight", elements = [2, 2], label = "BANDITS",
				lines = [["bolt", "That woke them up. Four contacts, two elements."],
					["brannock", "Night Owls, weapons free! Thomas, call it."]]},
			{type = "levelup", label = "UPGRADE"},
			{type = "sabotage", point = "halo_n", kind = "pylon", count = 3, spread = 12.0, hp = 0.7, label = "POWER PYLONS", name = "POWER PYLON",
				lines = [["kit", "Three power pylons north of Halo. Take them down and the radar loses power."]]},
			{type = "dogfight", elements = [3, 3], label = "TALON WING",
				lines = [["kit", "Six more interceptors. Two elements of three."],
					["dom", "Talon wing, engage. They are only drones."]]},
			{type = "levelup", label = "UPGRADE"},
			{type = "recon", points = ["cave_mouth"], radius = 22.0, label = "CAVE",
				lines = [["bolt", "Thomas, look west of Halo. Pipes. Running from those tanks straight into the rock."],
					["kit", "There's a cave. Something inside is pumping. That must be the 'black milk' from the intercepts."]]},
			{type = "sabotage", point = "cave_core", kind = "core", count = 1, hp = 0.45, label = "THE PUMP", name = "PUMP CORE",
				lines = [["brannock", "Too tight for the Owls in there, son. You go in alone. We hold the entrance."],
					["kit", "The pump is in the chamber at the end of the tunnel. Fly careful."]]},
			{type = "aces", label = "DOMINION ACES", exit = "cave_mouth", escort = [2],
				aces = [["hask", "MAJOR HASK", 7.0], ["vey", "CAPT. VEY", 5.0], ["krull", "LT. KRULL", 5.0]],
				lines = [["kit", "Pump destroyed! Get out of there, Thomas. Something big is on the radar."]],
				taunts = [["hask", "So you're the little thing that killed Vorn. I'm Major Hask. I'll be the one who kills you."],
					["vey", "Captain Vey. I've shot down forty rebel pilots. You'll be forty-one."],
					["krull", "Krull here! Hask, leave the small one for me. I want to hear it crunch!"],
					["brannock", "Aces. Owls, stay on Thomas! Don't let them split us up!"]]},
			{type = "levelup", label = "UPGRADE"},
			{type = "extract", label = "RETURN TO LZ",
				lines = [["reyes", "Three aces down and their pump is scrap! Bring the Owls home, Thomas."]]},
		],
		briefing = [["reyes", "Thomas, meet the Night Owls. Your squad from now on."],
			["brannock", "You know me. I fly heavy and I fly careful. I'll keep the bandits off your back."],
			["spark", "Spark! I'm the fast one. Try to keep up, rookie. Oh wait, you blew up a star fortress. Never mind."],
			["bolt", "Bolt. Long range. If it flies, I can hit it. Eventually."],
			["reyes", "Your intercepts gave us three targets around radar station Halo. Scout them, then wreck them."],
			["reyes", "And keep your eyes open. The Dominion is pumping something out of the ground here. Find out where."],
			["kit", "Give orders with the order button: ATTACK, COVER ME or REGROUP. If an interceptor locks on, break hard. Missiles cannot turn as tight as you."],
			["thomas", "Night Owls, form up on me."]],
		start = [["brannock", "Owls in formation. Your lead, Thomas."]],
		done = [["reyes", "Clean sweep! Halo is blind and the pump is gone."]],
		debrief = [["brannock", "Hask, Vey and Krull. Kade's best pilots, and you sent them home in pieces."],
			["spark", "Next time I'm getting more kills than you."],
			["kit", "The pipes ran to Depot Kessel. That's where they store the black milk."],
			["reyes", "Then that is where we hit them next."]]},
	{id = "g3", campaign = 2, title = "DEMOLITION", sub = "Plant bombs on Depot Kessel", col = Color("ff6a3d"), level = 3,
		tod = "planet", squad = true,
		goal = "Depot Kessel stores the black milk. Knock out its three gun batteries, then hover over each fuel tank to plant a charge. When all three are armed, get at least 60 m away before they blow. Then deal with the interceptors and return to the LZ.",
		phases = [
			{type = "sabotage", point = "kessel", at = "kessel_guns", kind = "battery", hp = 0.9, label = "GUN BATTERIES", name = "FLAK BATTERY",
				lines = [["brannock", "Three flak guns guard the depot. Owls, hit them first."], ["spark", "I call the big one!"]]},
			{type = "plant", at = "kessel_tanks", time = 3.0, radius = 7.0, label = "CHARGE", mark = "TANK",
				lines = [["kit", "Guns are down. Hover over each tank. Three seconds and the charge sticks."]],
				each = [["kit", "One armed."], ["kit", "Two armed. One more."], ["kit", "All three armed!"]]},
			{type = "detonate", time = 12.0, radius = 60.0, label = "BLAST",
				lines = [["reyes", "Charges armed! Twelve seconds, Thomas. Get clear!"]]},
			{type = "dogfight", elements = [3, 2], label = "BANDITS",
				lines = [["bolt", "Nice fire. Now they're angry. Five interceptors."], ["dom", "Kessel is burning! All units, find those drones!"]]},
			{type = "levelup", label = "UPGRADE"},
			{type = "extract", label = "RETURN TO LZ",
				lines = [["reyes", "Kessel is a bonfire. Come home, Owls."]]},
		],
		briefing = [["reyes", "Depot Kessel. The pipes from the cave run there, and so does every drop of their black milk."],
			["kit", "The tanks are too thick to shoot through. You'll have to put charges on top of them."],
			["brannock", "Three flak guns around the depot. We clear those first, then Thomas plays postman."],
			["reyes", "When the charges are armed, you have twelve seconds. Don't be close when it goes up."],
			["thomas", "Plant, fly, boom. Got it."]],
		start = [["brannock", "Owls in formation. Depot Kessel is east. Lead the way, Thomas."]],
		done = [["reyes", "Kessel is gone. That will slow them down."]],
		debrief = [["kit", "Strange. The tanks were almost empty. They moved the black milk somewhere else."],
			["bolt", "Seismic readings under the depot. There's a mine down there. A deep one."],
			["reyes", "Then that's where it comes from. Thomas, I need you to go underground."]]},
	{id = "g4", campaign = 2, title = "DEEP SEAM", sub = "Destroy the drill in the Kessel mine", col = Color("d9a441"), level = 4,
		tod = "planet_night", squad = false, start_in = "tunnel", tunnels = "mine",
		goal = "You start at the bottom of the lift shaft of the Kessel mine. Fly down the tunnels to the drill chamber, past the gun turrets, and destroy the DEEP DRILL. The whole mine goes up in a chain reaction: race the blast back to the lift. If the fire catches you, you burn.",
		phases = [
			{type = "sabotage", point = "mine_core", at = "mine_core", kind = "core", hp = 0.55, label = "THE DRILL", name = "DEEP DRILL", turrets = "mine_turrets",
				lines = [["kit", "You're in. The tunnels wind down to a big chamber. That's where the drill is."],
					["brannock", "Too tight for us, son. We wait at the top of the lift. Mind the beams."]]},
			{type = "outrun", label = "OUTRUN THE BLAST",
				lines = [["kit", "Drill destroyed! The gas pockets are igniting. The whole mine is going up!"], ["reyes", "Thomas, RUN! Back to the lift, now!"]]},
		],
		briefing = [["reyes", "Under Kessel is a mine. That's where the black milk comes from. A deep drill pumps it up from the rock."],
			["kit", "The tunnels are narrow, with support beams and mine carts. And they put gun turrets inside."],
			["kit", "And there's gas down there. Once the drill breaks, the gas pockets go up one after the other."],
			["thomas", "So I fly in, break it and fly out faster than an explosion."],
			["brannock", "Faster than an explosion. Through a mine. At night. I love this kid."]],
		start = [["kit", "Lift is down. Tunnels ahead. Follow the beams."]],
		done = [["reyes", "You made it out! The whole hill just caved in behind you."]],
		fail = [["reyes", "Thomas! We lost you in the fire! Pull back and try again."]],
		debrief = [["kit", "No more drill, no more black milk from Kessel. What's left is on a convoy."],
			["reyes", "Fuel trucks, heading through the canyon to Iron Root. Stop them."]]},
	{id = "g5", campaign = 2, title = "CANYON RUN", sub = "Ambush the fuel convoy", col = Color("ffcf3d"), level = 5,
		tod = "planet", squad = true,
		goal = "A convoy of fuel trucks drives through the canyon to the west, guarded by interceptors. Destroy every truck before the convoy gets out of the canyon. Fly low between the walls: up high the escorts see you coming.",
		phases = [
			{type = "trucks", count = 6, hp = 0.9, speed = 4.5, label = "FUEL TRUCKS", escort = [2, 2], snipers = 4, turret_trucks = [1, 4], raid_every = 22.0,
				lines = [["bolt", "Six tankers in the canyon. Two elements riding shotgun."],
					["kit", "Two of the trucks carry gun turrets. And snipers on the canyon rim: if you hear the lock tone, get behind the rock!"],
					["brannock", "Owls, keep the escorts busy. Thomas, the trucks are yours."]]},
			{type = "dogfight", elements = [3, 3], label = "TALON WING",
				lines = [["kit", "That was their whole fuel supply. Kade sends the Talon wing after you!"]]},
			{type = "levelup", label = "UPGRADE"},
			{type = "extract", label = "RETURN TO LZ",
				lines = [["reyes", "Convoy destroyed! Iron Root is running on fumes now."]]},
		],
		briefing = [["reyes", "Whatever black milk they saved is on its way to Iron Root, in fuel trucks through the canyon."],
			["kit", "The trucks follow the canyon floor to the west. Once they're out, they're under Iron Root's guns."],
			["spark", "Trucks don't shoot back! Easy day."],
			["bolt", "Their escorts do."],
			["thomas", "Owls, keep the fighters off me. I'll take the trucks."]],
		start = [["brannock", "Canyon is north of us. Convoy's moving. Let's go."]],
		done = [["reyes", "Not one truck got through. Good hunting."]],
		debrief = [["kit", "Iron Root still has eyes: radar station Halo is back up. They patched it."],
			["reyes", "Then we take its eyes out for good. Tonight."]]},
	{id = "g6", campaign = 2, title = "BLACKOUT", sub = "Take out Halo's power core at night", col = Color("6a8cff"), level = 6,
		tod = "planet_night", squad = true,
		goal = "Night attack on radar station Halo. First find Owl Four's wreck and her black box. Then destroy Halo's power core, survive what comes next and return to the LZ.",
		phases = [
			{type = "recon", points = ["halo_w"], radius = 14.0, label = "OWL FOUR'S WRECK", prop = "owl_wreck",
				lines = [["kit", "Before we hit Halo: Owl Four went down on that ridge last week. Her black box is still pinging. See the blue beacon?"],
					["brannock", "She was scouting Halo when they got her."]],
				reached = [["kit", "Black box found... downloading. Her last log: 'Halo is too quiet. No patrols. Something is wrong.'"],
					["brannock", "Noted. Eyes open, Owls."]]},
			{type = "levelup", label = "UPGRADE"},
			{type = "sabotage", point = "halo", kind = "reactor", count = 1, hp = 0.3, label = "POWER CORE", name = "HALO POWER CORE",
				lines = [["kit", "The power core is in the middle of the station. No guards, no fighters... Halo looks empty."],
					["brannock", "Too easy. Hit it fast and get out."]]},
			{type = "dogfight", trap = true, elements = [3, 3, 3, 3, 3, 3, 3], label = "IT'S A TRAP!",
				lines = [["dom", "Ha! Did you really think we'd leave Halo unguarded? Every squadron: NOW!"],
					["kit", "Contacts everywhere! It was bait, Owl Four was right!"],
					["brannock", "Owls, stay on Thomas! Break them, one by one!"]]},
			{type = "levelup", label = "UPGRADE"},
			{type = "nightjar", point = "halo", hp = 1.0, label = "THE NIGHTJAR",
				lines = [["kit", "Something huge on radar... coming in low over the hills!"],
					["dom", "You broke my squadrons. Now let's see you break the Nightjar."]]},
			{type = "extract", label = "RETURN TO LZ",
				lines = [["reyes", "That was their trap and you broke it. Come home, Owls."]]},
		],
		briefing = [["reyes", "Halo's radar is the last thing protecting Iron Root. We hit it at night."],
			["kit", "Owl Four was scouting Halo last week when she went down. Her black box may tell us what we're flying into."],
			["brannock", "Find her first. Then the power core."],
			["thomas", "For Owl Four. Understood."]],
		start = [["kit", "First stop: the blue beacon on the ridge. Then Halo, to the north-east."]],
		done = [["reyes", "Halo is dark and their best squadrons are scrap. That one was for Owl Four."]],
		debrief = [["kit", "Intercepted radio: Kade is sending his best squadron after the Owls. Colonel Draven."],
			["brannock", "Draven. Then we fight him in the open sky, on our terms."]]},
	{id = "g7", campaign = 2, title = "AIR SUPERIORITY", sub = "The Dominion ace and his wingmen", col = Color("ff3d6a"), level = 7,
		tod = "planet", squad = true, barrage = 16.0,
		goal = "Kade's best squadron wants the sky back. Fight off the waves of interceptors with the Night Owls, then take on Colonel Draven and his two wingmen. Then return to the LZ.",
		phases = [
			{type = "dogfight", elements = [3, 3], label = "WAVE 1",
				lines = [["kit", "Artillery! They're shelling the LZ! Get in the air, get in the air!"],
					["brannock", "Stay low and keep moving, they're firing blind. Owls, on me!"],
					["bolt", "And here come their fighters. Six."], ["brannock", "Owls, weapons free!"]]},
			{type = "dogfight", elements = [3, 3, 2], lead = true, label = "WAVE 2",
				lines = [["kit", "Second wave, with a Talon leader. Take the leader first and the rest gets sloppy."]]},
			{type = "levelup", label = "UPGRADE"},
			{type = "aces", label = "DRAVEN'S SQUADRON", exit = "", escort = [3],
				aces = [["draven", "COL. DRAVEN", 9.0], ["ash", "LT. ASH", 4.0], ["rook", "LT. ROOK", 4.0]],
				taunts = [["draven", "Colonel Draven. You killed Hask. He was a fool, but he was my fool."],
					["ash", "Ash, on the Colonel's wing. Ready."], ["rook", "Rook here. Let's pluck some owls."],
					["spark", "Oh, they have names too. Cute."]]},
			{type = "levelup", label = "UPGRADE"},
			{type = "extract", label = "RETURN TO LZ",
				lines = [["reyes", "Draven is down! The sky over Calder's World is ours."]]},
		],
		briefing = [["reyes", "Kade is out of fuel and blind. So he does the only thing left: he throws his best pilots at us."],
			["brannock", "Colonel Draven. He trained Hask. He is better than Hask."],
			["kit", "Two big waves first, then Draven and his wingmen. Upgrades in between."],
			["spark", "Finally, a fair fight!"],
			["thomas", "Owls, stay together. Nobody fights Draven alone."]],
		start = [["brannock", "Owls in formation. Let them come to us."]],
		done = [["reyes", "The sky is ours, Owls!"]],
		debrief = [["kit", "With their fighters gone, the colonists' camp is unguarded. Only watchtowers left."],
			["reyes", "Then we bring those people home."]]},
	{id = "g8", campaign = 2, title = "LIFELINE", sub = "Free the colonists", col = Color("7dff9a"), level = 8,
		tod = "planet", squad = true,
		goal = "The Dominion keeps colonists locked up in a camp in the west. Destroy the gun nests on the four watchtowers, then hover at the doors of three domes to open them. Hold the camp until the rescue shuttles have everyone, and return to the LZ.",
		phases = [
			{type = "sabotage", point = "camp", at = "camp_towers", kind = "battery", hp = 0.8, label = "WATCHTOWERS", name = "TOWER GUN",
				lines = [["kit", "Four watchtowers with guns. Careful: the domes are full of people. Don't miss."]]},
			{type = "plant", at = "camp_domes", time = 3.0, radius = 7.0, bomb = false, label = "DOOR", mark = "DOOR", done_msg = "DOOR OPEN", msg = "OPEN THE DOME DOORS",
				lines = [["reyes", "Towers down. Hover at each dome door, Kit will hack the locks."]],
				each = [["kit", "First door open! People are coming out."], ["kit", "Second door!"], ["kit", "All doors open! Shuttles are on the way."]]},
			{type = "hold", point = "camp", time = 50.0, radius = 50.0, every = 13.0, elements = [2, 3], label = "HOLD THE CAMP",
				lines = [["dom", "The prisoners are escaping! Stop those shuttles!"], ["brannock", "Owls, hold the camp! Nobody touches those shuttles!"]]},
			{type = "levelup", label = "UPGRADE"},
			{type = "extract", label = "RETURN TO LZ",
				lines = [["reyes", "Last shuttle is up! Everyone is safe. Come home, Thomas."]]},
		],
		briefing = [["reyes", "In the west is a camp of colonists. Miners and their families, working for the Dominion at gunpoint."],
			["kit", "Four watchtowers with guns. When they're down, I can hack the dome doors, but you have to be close."],
			["brannock", "Then shuttles come in, and we hold the camp until everyone's on board."],
			["thomas", "Nobody stays behind."]],
		start = [["brannock", "Camp is west. Owls, on Thomas."]],
		done = [["reyes", "Three hundred people. Free. Thank you, Owls."]],
		debrief = [["kit", "One of the colonists worked inside Iron Root. There's a reactor under the base, deep in the rock."],
			["reyes", "Kade is the last one left. Iron Root is the last base. Let's finish this."]]},
	{id = "g9", campaign = 2, title = "IRON ROOT", sub = "Assault the main base", col = Color("ff3d3d"), level = 9,
		tod = "planet", squad = true, tunnels = "depths",
		goal = "The final assault on Iron Root. Destroy the flak guns, beat the defenders and shoot down Marshal Kade himself. Then fly into the hangar, down into the depths under the base, destroy the reactor and race the explosion back out.",
		phases = [
			{type = "sabotage", point = "iron_root", at = "root_aa", kind = "battery", hp = 1.0, label = "FLAK GUNS", name = "IRON ROOT FLAK",
				lines = [["brannock", "Flak everywhere. Owls, hit the guns. Thomas, lead."]]},
			{type = "dogfight", elements = [3, 3, 3], lead = true, label = "DEFENDERS",
				lines = [["bolt", "Nine interceptors. Everything they have left."]]},
			{type = "levelup", label = "UPGRADE"},
			{type = "boss", kind = "ace", name = "MARSHAL KADE", hp = 3.2, dist = 120.0,
				lines = [["kade", "So. The toy that killed Vorn, Hask and Draven. I'll do this myself."],
					["brannock", "Kade. Twenty years I waited for this. Owls, all of you, on him!"]]},
			{type = "reach", point = "root_hangar", radius = 14.0, label = "THE HANGAR",
				lines = [["kit", "Kade is down! The base is starting its self-destruct. The reactor is below the hangar."],
					["reyes", "If that reactor blows on its own, it takes half the valley. Get in there and kill it first!"]]},
			{type = "warp", spot = "tunnel_start"},
			{type = "sabotage", point = "depth_core", at = "depth_core", kind = "reactor", hp = 0.7, label = "THE REACTOR", name = "IRON ROOT REACTOR", turrets = "depth_turrets",
				lines = [["kit", "You're in the depths. Steel corridors, turrets. The reactor is at the bottom."],
					["brannock", "We hold the hangar door, son. Come back to us."]]},
			{type = "outrun", label = "ESCAPE", speed = 1.1,
				lines = [["kit", "Reactor breached! Everything is going up! GO GO GO!"], ["thomas", "Not today!"]]},
		],
		briefing = [["reyes", "This is it. Iron Root, the last Dominion base on Calder's World. Marshal Kade is inside."],
			["kit", "Flak guns all over the base, and every fighter they have left."],
			["brannock", "Kade flies himself. If he comes up, he's mine. Well, ours."],
			["kit", "And under the base is a reactor. If it goes, Iron Root goes. But somebody has to fly down there."],
			["thomas", "I know. Fly in, break it, outrun the fire. I've done it before."],
			["reyes", "Then let's end this war. Good luck, Night Owls."]],
		start = [["brannock", "Owls, last flight. Iron Root is due north. Stay on Thomas."]],
		done = [["reyes", "You're out! Iron Root is gone. Calder's World is free!"]],
		fail = [["reyes", "We lost you, Thomas! Pull back, we'll try again!"]],
		debrief = [["brannock", "Twenty years. And a little drone finished it. I'm proud of you, son."],
			["spark", "Okay, okay. You got more kills than me. This time."],
			["bolt", "Calder's World is quiet. First time in years."],
			["reyes", "The colonists are going home. Thank you, Thomas. Thank you, Owls. Night Owls, stand down."]]},
]

## Nog te maken missies (leeg: alles is speelbaar).
const SOON2: Array = []

## Vroeger stonden missie 6 t/m 9 hier; ze zijn getest en staan nu in MISSIONS2.
const MISSIONS2_LATER: Array = []

## Wat de squad zegt (willekeurig een van de regels per gebeurtenis).
const SQUAD_LINES := {
	"six": {"brannock": ["Bandit on your six, Thomas!", "Check six! Break, break!"],
		"spark": ["Thomas, one's on your tail!", "Bandit behind you! Shake him!"],
		"bolt": ["Bandit on your six.", "You have a tail, Thomas."]},
	"missile": {"brannock": ["Missile launch! Break hard!"], "spark": ["Missile! Missile! Turn!"], "bolt": ["Missile inbound on you. Break."]},
	"kill": {"brannock": ["Splash one.", "Got him."], "spark": ["Woo! Splash one!", "Did you see that?!"], "bolt": ["Target down.", "Splash."]},
	"hit": {"brannock": ["I'm taking hits!"], "spark": ["Ow! I'm hit, I'm hit!"], "bolt": ["Damage. Still flying."]},
	"out": {"brannock": ["I'm hit bad... Owl One is out. Sorry, son."], "spark": ["I'm going down! Spark is out!"], "bolt": ["Losing power. Bolt is out."]},
	"attack": {"brannock": ["Copy, engaging."], "spark": ["Finally! Attacking!"], "bolt": ["Weapons free."]},
	"cover": {"brannock": ["On your wing, Thomas."], "spark": ["Covering you!"], "bolt": ["I've got your back."]},
	"regroup": {"brannock": ["Forming up."], "spark": ["Coming back!"], "bolt": ["Regrouping."]},
}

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
	# Ook de nog niet vrijgegeven missies (MISSIONS2_LATER), zodat je ze kunt testen
	for m: Dictionary in MISSIONS + MISSIONS2 + MISSIONS2_LATER:
		if m.id == id:
			return m
	return MISSIONS[0]


## Missies van een campagne (1 = Sterrenfort, 2 = Ground War).
static func list(campaign: int) -> Array:
	return MISSIONS2 if campaign == 2 else MISSIONS


static func campaign_of(id: String) -> int:
	return 2 if id.begins_with("g") else 1


## Plek in de eigen campagne (0, 1, 2…).
static func mission_index(id: String) -> int:
	var l := list(campaign_of(id))
	for i in l.size():
		if l[i].id == id:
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
	elif campaign_of(id) == 2:
		# Campagne 2: het oppervlak van Calder's World
		d.map = "planet"
		d.survival = true
		d.space = true
		d.time_of_day = String(mission(id).get("tod", "planet"))
	else:
		d.map = "station"
		d.survival = true
		d.space = true
	return d
