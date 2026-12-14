class_name PartsCatalog
extends RefCounted
## Alle onderdelen in het spel. Pas hier waardes aan om de balans te tunen.
##
## Tiers: 1 = 65mm whoop (1S), 2 = 75mm whoop (2S), 3 = 3" toothpick (4S), 4 = 5" freestyle (6S)

const STARTER_PARTS: Array[String] = ["frame_65", "mot_0702", "prop_31_3b", "bat_1s_250", "cam_nano"]

static var _parts: Dictionary = {}


static func all() -> Dictionary:
	if _parts.is_empty():
		_build()
	return _parts


static func get_part(id: String) -> DronePart:
	return all().get(id)


static func for_slot(slot: String) -> Array[DronePart]:
	var out: Array[DronePart] = []
	for p: DronePart in all().values():
		if p.slot == slot:
			out.append(p)
	out.sort_custom(func(a: DronePart, b: DronePart) -> bool:
		return a.tier < b.tier or (a.tier == b.tier and a.price < b.price))
	return out


static func _add(data: Dictionary) -> void:
	var p := DronePart.make(data)
	_parts[p.id] = p


static func _build() -> void:
	# ---------- Tier 1: 65mm tinywhoop (1S) ----------
	_add({id = "frame_65", display_name = "Whoop 65", slot = "frame", tier = 1, price = 0,
		mass_g = 9.0, size_class = "65", drag = 0.006, crash_speed = 7.0, size_m = 0.085, ducted = true,
		description = "Je eerste tinywhoop. Kan tegen een stootje."})
	_add({id = "frame_65_lite", display_name = "Whoop 65 Lite", slot = "frame", tier = 1, price = 600,
		mass_g = 7.0, size_class = "65", drag = 0.0055, crash_speed = 6.0, size_m = 0.085, ducted = true,
		description = "Lichter en wendbaarder, maar iets brozer."})
	_add({id = "mot_0702", display_name = "0702 26000KV", slot = "motors", tier = 1, price = 0,
		mass_g = 8.0, size_class = "65", thrust_g = 25.0, rated_cells = 1, max_cells = 1,
		response = 14.0, amps = 2.5})
	_add({id = "mot_0802", display_name = "0802 19000KV", slot = "motors", tier = 1, price = 800,
		mass_g = 10.0, size_class = "65", thrust_g = 32.0, rated_cells = 1, max_cells = 1,
		response = 16.0, amps = 3.2, description = "Meer punch voor power loops."})
	_add({id = "prop_31_3b", display_name = "31mm 3-blade", slot = "props", tier = 1, price = 0,
		mass_g = 1.0, size_class = "65", thrust_mult = 1.0, response_mult = 1.0, grip = 1.0})
	_add({id = "prop_31_4b", display_name = "31mm 4-blade", slot = "props", tier = 1, price = 300,
		mass_g = 1.3, size_class = "65", thrust_mult = 1.08, response_mult = 0.95, grip = 1.12,
		description = "Meer grip in bochten, iets meer stroomverbruik."})
	_add({id = "bat_1s_250", display_name = "1S 250mAh", slot = "battery", tier = 1, price = 0,
		mass_g = 7.0, cells = 1, mah = 250.0})
	_add({id = "bat_1s_300", display_name = "1S 300mAh", slot = "battery", tier = 1, price = 250,
		mass_g = 8.5, cells = 1, mah = 300.0})
	_add({id = "bat_1s_450", display_name = "1S 450mAh", slot = "battery", tier = 1, price = 500,
		mass_g = 12.5, cells = 1, mah = 450.0, description = "Lang vliegen, maar zwaar."})
	_add({id = "cam_nano", display_name = "Nano Cam", slot = "camera", tier = 1, price = 0,
		mass_g = 1.5, fov = 115.0, tilt = 12.0})
	_add({id = "cam_wide", display_name = "Wide Nano Cam", slot = "camera", tier = 1, price = 400,
		mass_g = 2.0, fov = 140.0, tilt = 18.0, description = "Breder beeld, meer tilt."})

	# ---------- Tier 2: 75mm whoop (2S) ----------
	_add({id = "frame_75", display_name = "Whoop 75 2S", slot = "frame", tier = 2, price = 2000,
		mass_g = 12.0, size_class = "75", drag = 0.008, crash_speed = 8.0, size_m = 0.1, ducted = true})
	_add({id = "mot_1002", display_name = "1002 15000KV", slot = "motors", tier = 2, price = 1500,
		mass_g = 14.0, size_class = "75", thrust_g = 56.0, rated_cells = 2, max_cells = 2,
		response = 17.0, amps = 4.0})
	_add({id = "mot_1103", display_name = "1103 11000KV", slot = "motors", tier = 2, price = 2600,
		mass_g = 18.0, size_class = "75", thrust_g = 74.0, rated_cells = 2, max_cells = 2,
		response = 18.0, amps = 5.5})
	_add({id = "prop_40_3b", display_name = "40mm 3-blade", slot = "props", tier = 2, price = 400,
		mass_g = 1.6, size_class = "75", thrust_mult = 1.0, response_mult = 1.0, grip = 1.0})
	_add({id = "prop_40_4b", display_name = "40mm 4-blade", slot = "props", tier = 2, price = 700,
		mass_g = 2.0, size_class = "75", thrust_mult = 1.08, response_mult = 0.95, grip = 1.1})
	_add({id = "bat_2s_300", display_name = "2S 300mAh", slot = "battery", tier = 2, price = 600,
		mass_g = 17.0, cells = 2, mah = 300.0})
	_add({id = "bat_2s_450", display_name = "2S 450mAh", slot = "battery", tier = 2, price = 1000,
		mass_g = 25.0, cells = 2, mah = 450.0})
	_add({id = "cam_micro", display_name = "Micro HD Cam", slot = "camera", tier = 2, price = 1500,
		mass_g = 6.0, fov = 130.0, tilt = 22.0})

	# ---------- Tier 3: 3" toothpick (4S) ----------
	_add({id = "frame_3in", display_name = "Toothpick 3\"", slot = "frame", tier = 3, price = 5000,
		mass_g = 35.0, size_class = "3in", drag = 0.014, crash_speed = 11.0, size_m = 0.14})
	_add({id = "mot_1404", display_name = "1404 4500KV", slot = "motors", tier = 3, price = 3500,
		mass_g = 40.0, size_class = "3in", thrust_g = 290.0, rated_cells = 4, max_cells = 4,
		response = 22.0, amps = 12.0})
	_add({id = "mot_1505", display_name = "1505 4000KV", slot = "motors", tier = 3, price = 5500,
		mass_g = 48.0, size_class = "3in", thrust_g = 370.0, rated_cells = 4, max_cells = 4,
		response = 23.0, amps = 15.0})
	_add({id = "prop_3in_3b", display_name = "3\" tri-blade", slot = "props", tier = 3, price = 500,
		mass_g = 4.0, size_class = "3in", thrust_mult = 1.0, response_mult = 1.0, grip = 1.0})
	_add({id = "prop_3in_bi", display_name = "3\" bi-blade", slot = "props", tier = 3, price = 400,
		mass_g = 3.0, size_class = "3in", thrust_mult = 0.9, response_mult = 1.15, grip = 0.95,
		description = "Licht en snel, minder grip."})
	_add({id = "bat_4s_450", display_name = "4S 450mAh", slot = "battery", tier = 3, price = 1200,
		mass_g = 55.0, cells = 4, mah = 450.0})
	_add({id = "bat_4s_650", display_name = "4S 650mAh", slot = "battery", tier = 3, price = 1800,
		mass_g = 75.0, cells = 4, mah = 650.0})
	_add({id = "cam_hd", display_name = "HD Cam", slot = "camera", tier = 3, price = 3000,
		mass_g = 14.0, fov = 140.0, tilt = 30.0})

	# ---------- Tier 4: 5" freestyle (6S) ----------
	_add({id = "frame_5in", display_name = "Freestyle 5\"", slot = "frame", tier = 4, price = 12000,
		mass_g = 220.0, size_class = "5in", drag = 0.035, crash_speed = 15.0, size_m = 0.22})
	_add({id = "mot_2306", display_name = "2306 1750KV", slot = "motors", tier = 4, price = 7000,
		mass_g = 128.0, size_class = "5in", thrust_g = 1650.0, rated_cells = 6, max_cells = 6,
		response = 30.0, amps = 36.0})
	_add({id = "mot_2207", display_name = "2207 1950KV", slot = "motors", tier = 4, price = 8000,
		mass_g = 136.0, size_class = "5in", thrust_g = 1800.0, rated_cells = 6, max_cells = 6,
		response = 28.0, amps = 40.0})
	_add({id = "prop_5in_tri", display_name = "5\" tri-blade", slot = "props", tier = 4, price = 800,
		mass_g = 18.0, size_class = "5in", thrust_mult = 1.0, response_mult = 1.0, grip = 1.0})
	_add({id = "prop_5in_hp", display_name = "5\" high pitch", slot = "props", tier = 4, price = 1200,
		mass_g = 20.0, size_class = "5in", thrust_mult = 1.1, response_mult = 0.9, grip = 1.05})
	_add({id = "bat_6s_1100", display_name = "6S 1100mAh", slot = "battery", tier = 4, price = 2500,
		mass_g = 190.0, cells = 6, mah = 1100.0})
	_add({id = "bat_6s_1300", display_name = "6S 1300mAh", slot = "battery", tier = 4, price = 3200,
		mass_g = 220.0, cells = 6, mah = 1300.0})
