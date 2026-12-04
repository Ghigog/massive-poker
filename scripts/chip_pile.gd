class_name ChipPile
extends Control
## The boss's bet this betting round, drawn as a pile of chips next to its cards (Godot only):
## a small, medium or large pile, so you can read the bet size at a glance.

const SIZES := {  # bet size -> [stacks, chips per stack, label colour]
	"small": [1, 3, Color("#d4e157")],
	"medium": [3, 4, Color("#ffa726")],
	"large": [5, 7, Color("#ff5252")],
}
const CHIP_COLOURS := [Color("#c62828"), Color("#1565c0"), Color("#f9a825"), Color("#eeeeee")]

var bet_size := ""   # "small", "medium", "large" or "" for no bet
var amount := 0


func _init() -> void:
	custom_minimum_size = Vector2(170, 88)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_bet(new_size: String, new_amount: int) -> void:
	if new_size == bet_size and new_amount == amount:
		return
	bet_size = new_size
	amount = new_amount
	queue_redraw()


func _draw() -> void:
	if bet_size == "":
		return
	var stacks: int = SIZES[bet_size][0]
	var per_stack: int = SIZES[bet_size][1]
	var base := Vector2(size.x / 2 - (stacks - 1) * 13, 56)
	for s in stacks:
		var height := per_stack - (s % 2)  # uneven stacks look like a real pile
		for c in height:
			var at := base + Vector2(s * 26, -c * 5)
			var colour: Color = CHIP_COLOURS[(s + c) % CHIP_COLOURS.size()]
			draw_colored_polygon(UnitArt.ellipse(at + Vector2(0, 2), 12, 5, 14), colour.darkened(0.4))
			draw_colored_polygon(UnitArt.ellipse(at, 12, 5, 14), colour)
	var font := ThemeDB.fallback_font
	var text := "%s bet: %d" % [bet_size.capitalize(), amount]
	draw_string_outline(font, Vector2(0, 82), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, 4, Color.BLACK)
	draw_string(font, Vector2(0, 82), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, SIZES[bet_size][2])
