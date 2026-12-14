class_name DronePart
extends Resource
## Eén onderdeel van een drone. Welke velden er toe doen hangt af van het slot.

const SLOTS: Array[String] = ["frame", "motors", "props", "battery", "camera"]
const SLOT_LABELS := {
	"frame": "Frame",
	"motors": "Motoren",
	"props": "Props",
	"battery": "Batterij",
	"camera": "Camera",
}
const SIZE_LABELS := {
	"65": "65mm whoop",
	"75": "75mm whoop",
	"3in": "3 inch",
	"5in": "5 inch",
}

@export var id: String = ""
@export var display_name: String = ""
@export var slot: String = "frame"
@export var tier: int = 1
@export var price: int = 0
@export var mass_g: float = 1.0
## Formaatklasse (frame, motoren en props moeten gelijk zijn). Leeg = past overal.
@export var size_class: String = ""
@export var description: String = ""

@export_group("Uiterlijk")
## Hoofdkleur (bell van de motor, wrap van de batterij, canopy/TPU van het frame, propkleur…).
@export var color: Color = Color(0.1, 0.1, 0.12)
## Tweede kleur (accenten, standoffs, LEDs).
@export var accent: Color = Color(1.0, 0.45, 0.12)
## Frame: whoop, toothpick, freestyle, race. Camera: fpv, hd.
@export var style: String = ""
## Props: aantal bladen.
@export var blades: int = 3

@export_group("Frame")
## Luchtweerstand-coëfficiënt (N per (m/s)^2).
@export var drag: float = 0.01
## Botsingssnelheid (m/s) waarboven je crasht.
@export var crash_speed: float = 7.0
## Diagonale maat van de drone in meters (voor botsingsvorm en visual).
@export var size_m: float = 0.085
@export var ducted: bool = false

@export_group("Motoren")
## Stuwkracht per motor in gram, op het nominale aantal cellen.
@export var thrust_g: float = 20.0
@export var rated_cells: int = 1
@export var max_cells: int = 1
## Hoe snel de motoren reageren (1/s).
@export var response: float = 14.0
## Stroom per motor bij vol gas (A).
@export var amps: float = 2.5

@export_group("Props")
@export var thrust_mult: float = 1.0
@export var response_mult: float = 1.0
## Hoe strak de drone draait (vermenigvuldiger op draai-respons).
@export var grip: float = 1.0

@export_group("Batterij")
@export var cells: int = 1
@export var mah: float = 250.0

@export_group("Camera")
## Horizontale FOV in graden.
@export var fov: float = 120.0
## Camera-tilt in graden omhoog.
@export var tilt: float = 15.0


static func make(data: Dictionary) -> DronePart:
	var p := DronePart.new()
	for key in data:
		p.set(key, data[key])
	return p


func slot_label() -> String:
	return SLOT_LABELS.get(slot, slot)


func size_label() -> String:
	return SIZE_LABELS.get(size_class, "universeel")


## Korte stat-regel voor in de garage/shop.
func stat_line() -> String:
	match slot:
		"frame":
			return "%s · %.0f g · crash > %.0f m/s" % [size_label(), mass_g, crash_speed]
		"motors":
			return "%s · %.0f g thrust/motor · %dS · %.0f g (set)" % [size_label(), thrust_g, rated_cells, mass_g]
		"props":
			return "%s · thrust ×%.2f · grip ×%.2f · %.1f g" % [size_label(), thrust_mult, grip, mass_g]
		"battery":
			return "%dS %d mAh · %.0f g" % [cells, int(mah), mass_g]
		"camera":
			return "FOV %d° · tilt %d° · %.1f g" % [int(fov), int(tilt), mass_g]
	return ""
