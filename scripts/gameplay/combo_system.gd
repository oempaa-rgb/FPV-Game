class_name ComboSystem
extends Node
## Combo-teller in Tony Hawk-stijl.
##
## - Elke trick tijdens een combo telt op bij de basispunten en verhoogt de multiplier.
## - Dezelfde trick herhalen in één combo levert steeds minder op (50% per herhaling).
## - Doorlopende tricks (proximity, inverted) houden de combo levend.
## - Combo eindigt na COMBO_WINDOW seconden zonder nieuwe trick -> punten = basis × multiplier.
## - Crash tijdens een combo = alles kwijt.

signal combo_changed(entries: PackedStringArray, base: int, multiplier: int, time_left: float)
signal combo_landed(points: int, entries: PackedStringArray)
signal combo_bailed(lost_points: int)
signal trick_performed(trick_name: String, points: int)

const COMBO_WINDOW := 2.5
const REPEAT_FACTOR := 0.5
const MIN_REPEAT_VALUE := 0.1

var score: int = 0
var best_combo: int = 0
var active: bool = false
var base: float = 0.0
var multiplier: int = 0
var entries: PackedStringArray = []
var counts: Dictionary = {}
var timer: float = 0.0
## Puntenvermenigvuldiger (bijv. 2× tijdens een trip).
var point_mult: float = 1.0


func add_trick(trick_name: String, points: int) -> void:
	var n: int = counts.get(trick_name, 0)
	var value := maxf(points * pow(REPEAT_FACTOR, n), points * MIN_REPEAT_VALUE) * point_mult
	counts[trick_name] = n + 1
	base += value
	multiplier += 1
	entries.append(trick_name)
	active = true
	timer = COMBO_WINDOW
	trick_performed.emit(trick_name, int(value))
	_emit_changed()


## Voor tricks die punten per seconde opleveren. Telt één keer mee voor de multiplier.
func add_continuous(label: String, points: float) -> void:
	if not counts.has(label):
		counts[label] = 1
		multiplier += 1
		entries.append(label)
	base += points * point_mult
	active = true
	timer = COMBO_WINDOW
	_emit_changed()


func combo_value() -> int:
	return int(base) * maxi(multiplier, 1)


func bail() -> void:
	if not active:
		return
	var lost := combo_value()
	_clear()
	combo_bailed.emit(lost)


## Combo direct verzilveren (bijv. bij de finish).
func land() -> void:
	if not active:
		return
	var pts := combo_value()
	var done := entries.duplicate()
	score += pts
	best_combo = maxi(best_combo, pts)
	_clear()
	combo_landed.emit(pts, done)


func add_bonus(points: int) -> void:
	score += points


func _process(delta: float) -> void:
	if not active:
		return
	timer -= delta
	if timer <= 0.0:
		land()
	else:
		_emit_changed()


func _clear() -> void:
	active = false
	base = 0.0
	multiplier = 0
	entries = PackedStringArray()
	counts = {}
	timer = 0.0
	_emit_changed()


func _emit_changed() -> void:
	combo_changed.emit(entries, int(base), multiplier, timer)
