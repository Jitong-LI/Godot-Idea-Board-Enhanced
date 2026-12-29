@tool
extends Control

# Edit either level's grid in the Inspector. Each move adds a tile to the
# route. Undoing the move also restores every lantern and bridge it changed.
const PIER := "res://examples/lantern_run/glow_pier.tscn"
const CANAL := "res://examples/lantern_run/glass_canal.tscn"
const FRAME := Vector2(960, 540)
const STEP := 64.0
const INK := Color("0c1c2d")
const WATER := Color("10304a")
const MINT := Color("77f7cf")
const GOLD := Color("ffbf58")
const PAPER := Color("fff4d6")

@export var second_stage := false
## S start, G gate, L lantern, X fragile glass, # stone, . water
@export_multiline var layout: String:
	set(value):
		layout = value
		if is_node_ready():
			_reset()

var tiles := {}
var lamps: Array[Vector2i] = []
var route: Array[Vector2i] = []
var origin: Vector2
var hero: Vector2
var time := 0.0
var won := false
var chinese := OS.get_locale_language() == "zh"


func _ready() -> void:
	set_process(not Engine.is_editor_hint())
	set_process_unhandled_key_input(not Engine.is_editor_hint())
	_reset()


func _reset() -> void:
	tiles.clear()
	lamps.clear()
	route.clear()
	won = false
	var rows := layout.split("\n", false)
	var width := 0
	for y in rows.size():
		width = maxi(width, rows[y].length())
		for x in rows[y].length():
			var tile := rows[y][x]
			var cell := Vector2i(x, y)
			if tile in ["S", "L", "G", "#", "X"]:
				tiles[cell] = tile
			if tile == "S":
				route.assign([cell])
			if tile == "L":
				lamps.append(cell)
	origin = FRAME / 2 - Vector2(width - 1, rows.size() - 1) * STEP / 2
	if not route.is_empty():
		hero = _center(route[0])
	queue_redraw()


func _lit() -> int:
	var count := 0
	for lamp in lamps:
		if lamp in route:
			count += 1
	return count


func _move(direction: Vector2i) -> void:
	var target := route[-1] + direction
	var tile: String = tiles.get(target, ".")
	if tile == "." or (tile == "X" and target in route):
		return
	if tile == "G":
		if _lit() < lamps.size():
			return
		if not second_stage:
			get_tree().change_scene_to_file(CANAL)
			return
		won = true
	route.append(target)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or route.is_empty():
		return
	if won:
		if event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			get_tree().change_scene_to_file(PIER)
		return
	match event.keycode:
		KEY_UP, KEY_W: _move(Vector2i.UP)
		KEY_LEFT, KEY_A: _move(Vector2i.LEFT)
		KEY_DOWN, KEY_S: _move(Vector2i.DOWN)
		KEY_RIGHT, KEY_D: _move(Vector2i.RIGHT)
		KEY_R: _reset()
		KEY_Z:
			if route.size() > 1:
				route.pop_back()


func _process(delta: float) -> void:
	time += delta
	if not route.is_empty():
		hero = hero.move_toward(_center(route[-1]), delta * 620)
	queue_redraw()


func _center(cell: Vector2i) -> Vector2:
	return origin + Vector2(cell) * STEP


func _say(en: String, zh: String) -> String:
	return zh if chinese else en


func _text(at: Vector2, message: String, px: int, ink: Color = PAPER) -> void:
	draw_string(ThemeDB.fallback_font, at, message, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)


func _box(at: Vector2, dimensions: Vector2, color: Color) -> void:
	draw_rect(Rect2(at, dimensions), color)


func _draw() -> void:
	_box(Vector2.ZERO, size, INK)
	var zoom := minf(size.x / FRAME.x, size.y / FRAME.y)
	draw_set_transform((size - FRAME * zoom) / 2, 0, Vector2.ONE * zoom)
	_draw_water()
	if route.is_empty():
		_text(Vector2(320, 270), _say("Place a start tile (S)", "请放置起点 S"), 24)
		return
	var lit := _lit()
	for cell in tiles:
		var kind: String = tiles[cell]
		var at := _center(cell)
		if kind == "X" and cell in route and cell != route[-1]:
			continue
		_draw_tile(at, kind == "X")
		if kind == "G":
			_draw_gate(at, lit == lamps.size())
		if kind == "L":
			_draw_lamp(at, cell in route)
	_draw_hero(hero)
	_draw_hud(lit)
	if won:
		_box(Vector2(0, 90), Vector2(960, 372), Color(INK, 0.91))
		_text(Vector2(320, 265), _say("The canal is alight!", "琉璃水道亮起来了！"), 34, GOLD)
		_text(Vector2(320, 309), _say("Press Enter to play again", "按 Enter 再玩一次"), 21)


func _draw_hud(lit: int) -> void:
	_text(Vector2(38, 34), _say("LANTERN RUN", "灯火接力"), 17, GOLD)
	var stage := _say("02   Glass Canal", "02   琉璃水道") if second_stage else _say("01   Glow Pier", "01   萤火码头")
	_text(Vector2(38, 69), stage, 26)
	var tip := _say("Light both lanterns to unlock the gate.", "走到两盏灯上点亮它们，打开大门。")
	if second_stage:
		tip = _say("Light all three. Cracked tiles fall behind you.", "点亮三盏灯。离开有裂纹的桥面后，它会塌落。")
	if lit == lamps.size():
		tip = _say("The gate is open. Head for the arch!", "大门已开，前往右侧的出口！")
	_text(Vector2(303, 58), tip, 18, MINT)
	_draw_lamp(Vector2(816, 55), true)
	_text(Vector2(849, 55), "%d / %d" % [lit, lamps.size()], 23)
	if won:
		return
	_text(Vector2(38, 509), _say("Arrows or WASD   Move", "方向键 或 WASD   移动"), 18)
	_text(Vector2(359, 509), _say("Z   Undo", "Z   撤步"), 18)
	_text(Vector2(535, 509), _say("R   Retry", "R   重试"), 18)
	_text(Vector2(771, 509), _say("Moves   ", "步数   ") + str(route.size() - 1), 18, MINT)


func _draw_water() -> void:
	_box(Vector2(0, 90), Vector2(960, 372), WATER)
	for i in 92:
		var at := Vector2(20 + i * 107 % 895, 102 + i * 57 % 349)
		at.x += 5 * sin(time * 0.9 + i)
		_box(at, Vector2(7 + i % 27, 2), Color("1c5067"))
		if i % 3 == 0:
			_box(at + Vector2(12, 6), Vector2(8, 2), Color("28758a"))
		if i % 8 == 0:
			draw_circle(at + Vector2(7, 1), 2, MINT)


func _draw_tile(at: Vector2, glass: bool) -> void:
	_box(at + Vector2(-30, -20), Vector2(60, 59), Color("09233a"))
	_box(at + Vector2(-30, -27), Vector2(60, 60), Color("246579" if glass else "253954"))
	_box(at + Vector2(-30, -31), Vector2(60, 57), Color("63c6cf" if glass else "7286a2"))
	_box(at + Vector2(-30, -28), Vector2(60, 54), Color("398698" if glass else "526a87"))
	if glass:
		var cracks := PackedVector2Array([at + Vector2(-16, -30), at + Vector2(4, -10),
			at + Vector2(-6, 6), at + Vector2(13, 25)])
		draw_polyline(cracks, INK, 3)
		draw_line(cracks[1], at + Vector2(24, -12), INK, 3)
	else:
		_box(at + Vector2(-21, -21), Vector2(12, 3), Color("657f99"))
		_box(at + Vector2(-25, -16), Vector2(6, 3), Color("657f99"))


func _draw_lamp(at: Vector2, on: bool) -> void:
	var light := GOLD if on else Color("a9cde7")
	if on:
		for ring in 4:
			draw_circle(at + Vector2(0, -9), 21 + ring * 5 + sin(time * 4), Color(GOLD, 0.08))
	_box(at + Vector2(-3, -1), Vector2(6, 15), INK)
	_box(at + Vector2(-13, 13), Vector2(26, 4), INK)
	_box(at + Vector2(-14, -24), Vector2(28, 28), INK)
	_box(at + Vector2(-11, -22), Vector2(22, 22), light)
	_box(at + Vector2(-7, -22), Vector2(14, 22), PAPER if on else WATER)
	_box(at + Vector2(-18, -28), Vector2(36, 6), INK)
	_box(at + Vector2(-6, -33), Vector2(12, 5), light)


func _draw_gate(at: Vector2, opened: bool) -> void:
	var trim := MINT if opened else Color("fb8664")
	for x in [-23, 15]:
		_box(at + Vector2(x, -26), Vector2(8, 45), INK)
		_box(at + Vector2(x, -10), Vector2(8, 17), trim)
	_box(at + Vector2(-30, -34), Vector2(60, 10), INK)
	_box(at + Vector2(-26, -38), Vector2(52, 5), trim)
	if opened:
		for i in 3:
			_box(at + Vector2(i * 4 - 6, i * 4 - 10), Vector2(5, 20 - i * 8), MINT)
	else:
		_box(at + Vector2(-20, -20), Vector2(40, 32), INK)
		draw_rect(Rect2(at + Vector2(-5, -13), Vector2(10, 11)), trim, false, 3)
		_box(at + Vector2(-9, -7), Vector2(18, 13), trim)


func _draw_hero(at: Vector2) -> void:
	_box(at + Vector2(-16, 15), Vector2(32, 6), Color(INK, 0.65))
	at.y += sin(time * 4) * 1.5
	_box(at + Vector2(-11, 5), Vector2(22, 12), INK)
	_box(at + Vector2(-13, -7), Vector2(26, 19), Color("f46842"))
	draw_circle(at + Vector2(0, -12), 18, GOLD)
	_box(at + Vector2(-14, -17), Vector2(28, 16), INK)
	for x in [-7, 4]:
		_box(at + Vector2(x, -13), Vector2(4, 7), PAPER)
	_box(at + Vector2(-15, 0), Vector2(30, 6), GOLD)
	_box(at + Vector2(-24, 3), Vector2(14, 6), GOLD)
