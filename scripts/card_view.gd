class_name CardView
extends Control
## One playing card on screen. It draws itself (face or back) and knows its animations:
## flying in from the deck, flipping over, lifting when selected, clearing away.
## The animation functions can be awaited: `await view.flip(true)`.
## Placeholder look (white card, big rank and suit) until Paolo's card art arrives.

signal clicked(view: CardView)

const CARD_SIZE := Vector2(64, 88)
const SELECT_LIFT := 18.0   # pixels a selected card rises
const HOVER_LIFT := 6.0     # pixels a clickable card rises under the mouse
const LIFT_TIME := 0.25
const GLOW_COLOURS := [Color("#ff8f00"), Color("#ffa000"), Color("#ffb300"), Color("#ffca28"),
	Color("#ffd54f"), Color("#ffca28"), Color("#ffb300"), Color("#ffa000")]
const GLOW_SPEED := 0.24    # seconds per glow colour

var card = null             # Vector2i(rank, suit) or null when the slot is empty
var ghost = null            # a card still to come, shown faintly (the Lens of Truth)
var face_up := false
var selected := false
var glow := false           # part of your best-scoring hand: pulsing gold border
var clickable := false
var mark := Color(0, 0, 0, 0)  # an outline in the poker winner's colour (transparent: none)
var hover := false
var lift := 0.0:            # how far the card is drawn above its spot (animated)
	set(value):
		lift = value
		queue_redraw()

var face_style := StyleBoxFlat.new()
var back_style := StyleBoxFlat.new()
var shadow_style := StyleBoxFlat.new()
var lift_tween: Tween
var font := ThemeDB.fallback_font


func _init() -> void:
	custom_minimum_size = CARD_SIZE
	size = CARD_SIZE
	pivot_offset = CARD_SIZE / 2  # flips and tilts turn around the middle
	mouse_filter = Control.MOUSE_FILTER_STOP
	for style in [face_style, back_style, shadow_style]:
		style.set_corner_radius_all(7)
	face_style.bg_color = Color.WHITE
	face_style.set_border_width_all(1)
	face_style.border_color = Color("#9e9e9e")
	back_style.bg_color = Color("#283593")
	back_style.set_border_width_all(4)
	back_style.border_color = Color("#e8eaf6")
	shadow_style.bg_color = Color(0, 0, 0, 0.35)
	hide()


func _ready() -> void:
	mouse_entered.connect(func(): set_hover(true))
	mouse_exited.connect(func(): set_hover(false))


func _process(_delta: float) -> void:
	if glow and visible:
		queue_redraw()  # keep the gold border pulsing


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit(self)


# ---------- Drawing ----------

func _draw() -> void:
	var rect := Rect2(Vector2(0, -lift), CARD_SIZE)
	if card == null and ghost != null:
		draw_ghost(rect)
		return
	# The shadow stays on the table, so a lifted card looks like it floats
	draw_style_box(shadow_style, Rect2(Vector2(3, 4), CARD_SIZE))
	if face_up and card != null:
		face_style.bg_color = Color("#fff3c4") if selected else Color.WHITE
		draw_style_box(face_style, rect)
		draw_face(rect)
	else:
		draw_style_box(back_style, rect)
		draw_back(rect)
	if selected and face_up:
		draw_rect(rect.grow(1), Color.GOLD, false, 3.0)
	elif glow and face_up:
		var step := int(Time.get_ticks_msec() / 1000.0 / GLOW_SPEED) % GLOW_COLOURS.size()
		draw_rect(rect.grow(2), GLOW_COLOURS[step], false, 4.0)
	if mark.a > 0 and face_up and card != null:
		draw_rect(rect.grow(5), mark, false, 3.0)


func draw_ghost(rect: Rect2) -> void:
	# A see-through card with a dashed cyan edge: what the Lens of Truth says is coming.
	var faint := StyleBoxFlat.new()
	faint.bg_color = Color(1, 1, 1, 0.35)
	faint.set_corner_radius_all(7)
	draw_style_box(faint, rect)
	draw_face(rect, ghost, 0.55)
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end,
		Vector2(rect.position.x, rect.end.y)]
	for i in 4:
		draw_dashed_line(corners[i], corners[(i + 1) % 4], Color("#18ffff"), 2.0, 6.0)


func set_ghost(new_ghost) -> void:
	if new_ghost == ghost:
		return
	ghost = new_ghost
	if card == null:
		visible = ghost != null
	queue_redraw()


func draw_face(rect: Rect2, shown = null, alpha := 1.0) -> void:
	var face = card if shown == null else shown
	var colour := Color("#d32f2f") if Rules.is_red(face) else Color("#212121")
	colour.a = alpha
	var rank: String = Rules.RANK_NAMES.get(face.x, str(face.x))
	var suit: String = Rules.SUIT_SYMBOLS[face.y]
	# Rank in the corners, one big suit in the middle
	draw_string(font, rect.position + Vector2(6, 20), rank, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, colour)
	draw_string(font, rect.position + Vector2(0, 66), suit, HORIZONTAL_ALIGNMENT_CENTER,
			CARD_SIZE.x, 34, colour)
	draw_string(font, rect.position + Vector2(-6, CARD_SIZE.y - 6), rank, HORIZONTAL_ALIGNMENT_RIGHT,
			CARD_SIZE.x, 13, colour)


func draw_back(rect: Rect2) -> void:
	var middle := rect.get_center()
	var diamond := PackedVector2Array([middle + Vector2(0, -22), middle + Vector2(16, 0),
			middle + Vector2(0, 22), middle + Vector2(-16, 0)])
	draw_colored_polygon(diamond, Color("#c5cae9"))
	draw_string(font, middle + Vector2(-20, 7), "MP", HORIZONTAL_ALIGNMENT_CENTER, 40, 16,
			Color("#283593"))


# ---------- Animations ----------

func show_card(new_card, is_face_up: bool) -> void:
	# Puts a card in place at once, without animating.
	card = new_card
	face_up = is_face_up
	position = Vector2.ZERO
	visible = card != null
	queue_redraw()


func fly_in(from_global: Vector2, time: float) -> void:
	# Slides the card (face down) from the deck to its spot, turning slightly on the way.
	face_up = false
	ghost = null  # the real card arrives
	position = from_global - get_parent().global_position
	rotation = -0.35
	z_index = 20  # above everything else while flying
	show()
	queue_redraw()
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "position", Vector2.ZERO, time)
	tween.tween_property(self, "rotation", 0.0, time)
	await tween.finished
	z_index = 0


func flip(to_face_up: bool, time: float) -> void:
	# Turns the card over: squeezes it to nothing, swaps the side, widens it again.
	z_index = 10
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(self, "scale", Vector2(0.0, 1.08), time / 2).set_ease(Tween.EASE_IN)
	tween.tween_callback(func():
		face_up = to_face_up
		queue_redraw())
	tween.tween_property(self, "scale", Vector2.ONE, time / 2).set_ease(Tween.EASE_OUT)
	await tween.finished
	z_index = 0


func clear_away(time: float) -> void:
	# Fades the card out while it drifts up, then empties the slot.
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "modulate:a", 0.0, time)
	tween.tween_property(self, "position:y", -24.0, time)
	await tween.finished
	hide()
	modulate.a = 1.0
	position = Vector2.ZERO
	card = null
	ghost = null
	selected = false
	glow = false
	lift = 0.0


func set_selected(on: bool) -> void:
	if on != selected:
		selected = on
		update_lift()


func set_clickable(on: bool) -> void:
	if on != clickable:
		clickable = on
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if on else Control.CURSOR_ARROW
		update_lift()


func set_hover(on: bool) -> void:
	hover = on
	update_lift()


func update_lift() -> void:
	# Selected cards rise high; clickable cards rise a little under the mouse.
	var target := 0.0
	if selected:
		target = SELECT_LIFT
	elif hover and clickable:
		target = HOVER_LIFT
	if lift_tween:
		lift_tween.kill()
	lift_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	lift_tween.tween_property(self, "lift", target, LIFT_TIME)
	queue_redraw()
