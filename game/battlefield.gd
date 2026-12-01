extends RefCounted

const Catalog = preload("res://game/catalog.gd")
const CELL := 48
const SIZE := Vector2i(44, 32)
const BOUNDS := Rect2(Vector2.ZERO, Vector2(SIZE * CELL))

var stage: int
var floor_texture: ImageTexture
var atlas: Texture2D
var blocks: Dictionary = {}
var features: Array[Dictionary] = []
var grid := AStarGrid2D.new()


func _init(stage_index: int) -> void:
	stage = stage_index
	atlas = Catalog.sprite("maps", Catalog.STAGES[stage][3])
	grid.region = Rect2i(Vector2i.ZERO, SIZE)
	grid.cell_size = Vector2.ONE * CELL
	grid.offset = Vector2.ONE * CELL * 0.5
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for x in range(SIZE.x):
		set_block(Vector2i(x, 0), 2 if stage else 6)
		set_block(Vector2i(x, SIZE.y - 1), 2 if stage else 6)
	for y in range(1, SIZE.y - 1):
		set_block(Vector2i(0, y), 2 if stage else 6)
		set_block(Vector2i(SIZE.x - 1, y), 2 if stage else 6)
	if stage == 0:
		for cell in [Vector2i(8, 7), Vector2i(9, 7), Vector2i(10, 7), Vector2i(28, 9), Vector2i(29, 9), Vector2i(34, 22), Vector2i(35, 22), Vector2i(12, 23)]:
			set_block(cell, 6)
		set_block(Vector2i(18, 10), 8)
		set_block(Vector2i(28, 24), 8)
		set_block(Vector2i(13, 19), 9)
		set_block(Vector2i(33, 16), 9)
		add_features("oil", [Vector2i(15, 9), Vector2i(25, 13), Vector2i(30, 23), Vector2i(9, 17), Vector2i(21, 24), Vector2i(36, 13)])
		add_features("brazier", [Vector2i(16, 16), Vector2i(27, 16), Vector2i(8, 12), Vector2i(12, 25), Vector2i(33, 7), Vector2i(36, 24), Vector2i(22, 5), Vector2i(25, 26)])
	else:
		for x in [12, 31]:
			for y in range(3, 29):
				if y not in [7, 8, 9, 15, 16, 17, 23, 24, 25]:
					set_block(Vector2i(x, y), 2)
		for y in [11, 21]:
			for x in range(16, 28):
				if x not in [20, 21, 22, 23]:
					set_block(Vector2i(x, y), 2)
		for cell in [Vector2i(17, 14), Vector2i(26, 14), Vector2i(17, 18), Vector2i(26, 18), Vector2i(7, 8), Vector2i(7, 23), Vector2i(36, 8), Vector2i(36, 23)]:
			set_block(cell, 3)
		add_features("spikes", [Vector2i(12, 8), Vector2i(12, 16), Vector2i(31, 16), Vector2i(31, 24), Vector2i(21, 11), Vector2i(22, 21), Vector2i(7, 16), Vector2i(36, 16)])
		add_features("shrine", [Vector2i(21, 7), Vector2i(22, 26), Vector2i(7, 19), Vector2i(36, 12)])
	bake_floor()


func add_features(kind: String, cells: Array) -> void:
	for cell in cells:
		features.append({"kind": kind, "pos": grid.get_point_position(cell), "hp": 28.0, "until": 0.0})


func bake_floor() -> void:
	var source := atlas.get_image()
	var canvas := Image.create_empty(SIZE.x * 16, SIZE.y * 16, false, source.get_format())
	var rng := RandomNumberGenerator.new()
	rng.seed = 163 + stage
	for y in range(SIZE.y):
		for x in range(SIZE.x):
			var index := 0
			if stage == 0:
				if absi(y - 16) <= 1 or absi(x - 21) <= 1:
					index = 2
				elif rng.randf() < 0.46:
					index = 1
			elif (x in [7, 21, 22, 36] or y in [8, 16, 24]) and rng.randf() < 0.7:
				index = 1
			canvas.blit_rect(source, Rect2i(Catalog.tile(index, 4)), Vector2i(x, y) * 16)
	floor_texture = ImageTexture.create_from_image(canvas)


func cell_at(pos: Vector2) -> Vector2i:
	return Vector2i((pos / CELL).floor())


func set_block(cell: Vector2i, tile: int) -> void:
	blocks[cell] = tile
	grid.set_point_solid(cell)


func break_pillar(pos: Vector2) -> void:
	var cell := cell_at(pos)
	if blocks.get(cell, -1) == 3:
		blocks.erase(cell)
		grid.set_point_solid(cell, false)


func blocked(pos: Vector2, radius: float = 0.0) -> bool:
	var start := cell_at(pos - Vector2.ONE * radius)
	var end := cell_at(pos + Vector2.ONE * radius)
	if not grid.is_in_boundsv(start) or not grid.is_in_boundsv(end):
		return true
	for y in range(start.y, end.y + 1):
		for x in range(start.x, end.x + 1):
			if blocks.has(Vector2i(x, y)):
				return true
	return false


func slide(pos: Vector2, step: Vector2, radius: float) -> Vector2:
	var next := pos + Vector2(step.x, 0)
	if not blocked(next, radius):
		pos.x = next.x
	next = pos + Vector2(0, step.y)
	if not blocked(next, radius):
		pos.y = next.y
	return pos


func clear_line(from: Vector2, to: Vector2, radius: float = 0.0) -> bool:
	var count := maxi(1, ceili(from.distance_to(to) / (CELL * 0.32)))
	for i in range(1, count + 1):
		if blocked(from.lerp(to, float(i) / count), radius):
			return false
	return true


func waypoint(from: Vector2, to: Vector2, radius: float) -> Vector2:
	if clear_line(from, to, radius):
		return to
	var route := grid.get_point_path(cell_at(from), cell_at(to), true)
	return route[1] if route.size() > 1 else to
