extends RefCounted

const Catalog = preload("res://game/catalog.gd")
const WORLD := &"AshenWorld"
const CELL := 48
const CHUNK_CELLS := 24
const CHUNK_PIXELS := CELL * CHUNK_CELLS
const STREAM_RADIUS := 1
const START := Vector2(CHUNK_PIXELS, CHUNK_PIXELS) * 0.5
const FEATURE_KINDS := ["", "oil", "brazier", "spikes", "shrine"]

var stage: int
var world_seed: int
var atlas: Texture2D
var atlas_image: Image
var chunks: Dictionary = {}
var blocks: Dictionary = {}
var features: Array[Dictionary] = []
var grid := AStarGrid2D.new()
var center_chunk := Vector2i.ZERO


func _init(stage_index: int, seed_value: int = -1) -> void:
	stage = stage_index
	world_seed = seed_value
	if seed_value == -1:
		world_seed = randi()
	atlas = Catalog.sprite("maps", Catalog.STAGES[stage][3])
	atlas_image = atlas.get_image()
	grid.cell_size = Vector2.ONE * CELL
	grid.offset = Vector2.ONE * CELL * 0.5
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	update_stream(START)


func update_stream(pos: Vector2) -> void:
	var next_chunk := chunk_at(pos)
	if next_chunk == center_chunk and not chunks.is_empty():
		return
	center_chunk = next_chunk
	var radius := Vector2i.ONE * STREAM_RADIUS
	var area := Rect2i(center_chunk - radius, radius * 2 + Vector2i.ONE)
	var next_chunks := {}
	blocks.clear()
	features.clear()
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var key := Vector2i(x, y)
			var chunk: Dictionary
			if chunks.has(key):
				chunk = chunks[key]
			else:
				chunk = build_chunk(key)
			next_chunks[key] = chunk
			blocks.merge(chunk.blocks)
			features.append_array(chunk.features)
	chunks = next_chunks
	grid.region = Rect2i(area.position * CHUNK_CELLS, area.size * CHUNK_CELLS)
	grid.update()
	for cell: Vector2i in blocks:
		grid.set_point_solid(cell)


func build_chunk(key: Vector2i) -> Dictionary:
	var first_cell := key * CHUNK_CELLS
	var canvas := Image.create_empty(CHUNK_CELLS * 16, CHUNK_CELLS * 16, false, atlas_image.get_format())
	var chunk_blocks := {}
	var chunk_features: Array[Dictionary] = []
	for y in CHUNK_CELLS:
		for x in CHUNK_CELLS:
			var local := Vector2i(x, y)
			var cell := first_cell + local
			var data := int(ClassDB.class_call_static(WORLD, &"cell_data", world_seed, stage, cell.x, cell.y))
			canvas.blit_rect(atlas_image, Rect2i(Catalog.tile(data & 3, 4)), local * 16)
			var tile := ((data >> 2) & 15) - 1
			if tile >= 0:
				chunk_blocks[cell] = tile
			var feature := data >> 6
			if feature > 0:
				chunk_features.append({"kind": FEATURE_KINDS[feature], "pos": cell_center(cell), "hp": 28.0, "until": 0.0})
	return {
		"floor": ImageTexture.create_from_image(canvas),
		"bounds": Rect2(Vector2(key) * CHUNK_PIXELS, Vector2.ONE * CHUNK_PIXELS),
		"blocks": chunk_blocks,
		"features": chunk_features,
	}


func chunk_at(pos: Vector2) -> Vector2i:
	return Vector2i((pos / CHUNK_PIXELS).floor())


func cell_at(pos: Vector2) -> Vector2i:
	return Vector2i((pos / CELL).floor())


func cell_center(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2.ONE * 0.5) * CELL


func loaded(pos: Vector2) -> bool:
	return chunks.has(chunk_at(pos))


func break_pillar(pos: Vector2) -> void:
	var cell := cell_at(pos)
	if blocks.get(cell, -1) == 3:
		blocks.erase(cell)
		chunks[chunk_at(pos)].blocks.erase(cell)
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
	if not loaded(from) or not loaded(to):
		return false
	var count := maxi(1, ceili(from.distance_to(to) / (CELL * 0.32)))
	for i in range(1, count + 1):
		if blocked(from.lerp(to, float(i) / count), radius):
			return false
	return true


func waypoint(from: Vector2, to: Vector2, radius: float) -> Vector2:
	if clear_line(from, to, radius):
		return to
	if not loaded(from) or not loaded(to):
		return from
	var route := grid.get_point_path(cell_at(from), cell_at(to), true)
	if route.size() > 1:
		return route[1]
	return to
