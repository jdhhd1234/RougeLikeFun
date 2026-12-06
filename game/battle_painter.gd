extends Node2D

const Catalog = preload("res://game/catalog.gd")
const Battlefield = preload("res://game/battlefield.gd")
const Arsenal = preload("res://game/arsenal.gd")

var game
var hero_texture: Texture2D
var enemies_textures: Array[Texture2D] = []


func setup(arena) -> void:
	game = arena
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hero_texture = Catalog.sprite("characters", Catalog.HEROES[game.hero][3] + "_sheet")
	for file in ["zombie_peasant", "zombie_monk", "boss_butcher", "boss_archbishop"]:
		enemies_textures.append(Catalog.sprite("enemies", file + "_sheet"))


func _draw() -> void:
	var visible: Rect2 = game.view_rect().grow(90.0)
	draw_set_transform(-game.view_origin.round())
	var floor_tint := Color("#a8a0a8")
	if game.stage == 0:
		floor_tint = Color("#86858e")
	for chunk: Dictionary in game.field.chunks.values():
		if visible.intersects(chunk.bounds):
			draw_texture_rect(chunk.floor, chunk.bounds, false, floor_tint)
	var outer := Vector2.ONE * Battlefield.CELL
	for cell: Vector2i in game.field.blocks:
		var pos := Vector2(cell) * Battlefield.CELL
		if visible.has_point(pos):
			draw_rect(Rect2(pos + Vector2(5, 9), outer), Color(0.02, 0.02, 0.035, 0.56))
			var tile: int = game.field.blocks[cell]
			if tile >= 8:
				draw_field_prop(pos, tile)
			else:
				draw_texture_rect_region(game.field.atlas, Rect2(pos, outer), Catalog.tile(tile, 4))
	for feature: Dictionary in game.field.features:
		if visible.has_point(feature.pos):
			draw_feature(feature)
	for corpse: Vector2 in game.corpses:
		if visible.has_point(corpse):
			draw_circle(corpse, 8.0, Color("#51323980"))
	if game.arsenal.levels.has(7):
		glow(game.player, game.arsenal.aura_radius(), Arsenal.POISON, 0.16)
	for zone: Dictionary in game.arsenal.zones:
		if visible.grow(zone.radius).has_point(zone.pos):
			draw_zone(zone)
	for item: Dictionary in game.loot:
		if visible.has_point(item.pos):
			draw_loot(item)
	for warning: Dictionary in game.warnings:
		draw_warning(warning)
	var actors: Array[Dictionary] = [{"pos": game.player, "kind": -1}]
	for e: Dictionary in game.enemies:
		if visible.has_point(e.pos) and e.hp > 0.0:
			actors.append(e)
	var compare_y := func(a: Dictionary, b: Dictionary) -> bool:
		return a.pos.y < b.pos.y
	actors.sort_custom(compare_y)
	for actor in actors:
		draw_actor(actor)
	for axe: Vector2 in game.arsenal.axes:
		draw_set_transform(axe - game.view_origin.round(), (axe - game.player).angle() + PI * 0.5)
		draw_texture_rect_region(Catalog.ATLAS, Rect2(-17, -17, 34, 34), Catalog.tile(3, 5))
	draw_set_transform(-game.view_origin.round())
	for bolt: Dictionary in game.arsenal.bolts:
		if visible.has_point(bolt.pos):
			draw_bolt(bolt)
	for fx: Dictionary in game.arsenal.effects:
		if visible.grow(minf(700.0, fx.radius)).has_point(fx.pos):
			draw_effect(fx)
	draw_set_transform(Vector2.ZERO)
	draw_weather()


func draw_field_prop(pos: Vector2, tile: int) -> void:
	if tile == 8:
		var center := pos + Vector2(24, 24)
		draw_circle(center + Vector2(0, 5), 24, Color("#211a24"))
		draw_circle(center, 23, Color("#6d6470"))
		draw_circle(center, 15, Color("#191521"))
		for i in 9:
			var axis := Vector2.from_angle(TAU * i / 9.0)
			draw_line(center + axis * 16.0, center + axis * 23.0, Color("#433c46"), 2.0)
		return
	draw_rect(Rect2(pos + Vector2(5, 7), Vector2(35, 30)), Color("#35232a"))
	for i in 4:
		var plank_color := Color("#5a3d38")
		if i % 2 == 0:
			plank_color = Color("#765044")
		draw_rect(Rect2(pos + Vector2(7, 8 + i * 7), Vector2(31, 5)), plank_color)
	draw_line(pos + Vector2(35, 16), pos + Vector2(49, 4), Color("#9a6d52"), 3.0)
	for offset in [Vector2(10, 37), Vector2(35, 34)]:
		draw_circle(pos + offset, 8, Color("#271d24"))
		draw_arc(pos + offset, 6, 0.0, TAU, 12, Color("#a47d61"), 2.0)


func draw_feature(f: Dictionary) -> void:
	var size := Vector2.ONE * Battlefield.CELL
	var index := 0
	match f.kind:
		"oil":
			index = 3
			if f.until > game.elapsed:
				index = 4
		"brazier":
			if f.hp <= 0.0:
				if f.until > game.elapsed:
					glow(f.pos, 118.0, Arsenal.GOLD, 0.28 * (f.until - game.elapsed) / 5.0)
				draw_circle(f.pos, 12.0, Color("#1c151886"))
				return
			index = 5
			glow(f.pos, 64.0 + sin(game.elapsed * 7.0 + f.pos.x) * 6.0, Arsenal.FIRE, 0.27)
		"spikes":
			var cycle := fmod(game.elapsed, 10.0)
			index = 4
			if game.spike_cycle > 0 and cycle < 0.54:
				index = 5
			if cycle >= 8.5:
				glow(f.pos, 38.0, Arsenal.BLOOD, 0.27 + 0.17 * sin(game.elapsed * 16.0))
		"shrine":
			index = 6
			if game.shrine == f:
				glow(f.pos, 89.0, Arsenal.GOLD, 0.24)
				draw_arc(f.pos, 89.0, -PI * 0.5, -PI * 0.5 + maxf(0.015, TAU * game.shrine_progress / 10.0), 45, Arsenal.GOLD, 3.0, true)
	draw_texture_rect_region(game.field.atlas, Rect2(f.pos - size * 0.5, size), Catalog.tile(index, 4))


func glow(pos: Vector2, radius: float, color: Color, opacity: float) -> void:
	for i in range(4, 0, -1):
		draw_circle(pos, radius * i / 4.0, Color(color, opacity * 0.30), true, -1.0, true)
	draw_arc(pos, radius, 0.0, TAU, 48, Color(color, opacity * 0.7), 1.4, true)


func draw_zone(z: Dictionary) -> void:
	match z.kind:
		"fire", "oil":
			var tint := Arsenal.FIRE
			if z.rank == 4:
				tint = Arsenal.BLUE
			glow(z.pos, z.radius, tint, 0.38)
			for i in 8:
				var angle: float = i * 2.399 + z.pos.x
				var pos: Vector2 = z.pos + Vector2.from_angle(angle) * z.radius * (0.2 + (i % 5) * 0.16)
				var height := 8.0 + 5.0 * sin(i * 1.4 + game.elapsed * 12.0)
				draw_line(pos, pos + Vector2(1.5, -height), Color(tint, 0.74), 2.6)
		"rot":
			glow(z.pos, z.radius, Color("#b69249"), 0.48)
		"blessing":
			glow(z.pos, z.radius, Arsenal.BLUE, 0.42)
			draw_line(z.pos, z.pos - Vector2(0, 57), Color(Arsenal.BLUE, 0.6), 9.0)
		"caltrop":
			draw_texture_rect_region(Catalog.ATLAS, Rect2(z.pos - Vector2.ONE * 10.0, Vector2.ONE * 20.0), Catalog.tile(5, 5))


func draw_loot(item: Dictionary) -> void:
	var p: Vector2 = item.pos + Vector2(0, sin(game.elapsed * 5.0 + item.pos.x) * 2.1)
	match item.kind:
		"xp":
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -7), p + Vector2(5, 0), p + Vector2(0, 6), p + Vector2(-5, 0)]), Arsenal.BLUE)
			draw_line(p + Vector2(0, -5), p + Vector2(-3, 0), Color("#e4f6ff"), 1.5)
		"gold":
			draw_circle(p, 4.0, Arsenal.GOLD)
			draw_circle(p, 2.0, Color("#926044"))
		"relic":
			draw_texture_rect_region(game.field.atlas, Rect2(p - Vector2.ONE * 16.0, Vector2.ONE * 32.0), Catalog.tile(7, 4))
		_:
			var color := Arsenal.BLOOD
			if item.kind == "herb":
				color = Arsenal.POISON
			draw_rect(Rect2(p - Vector2.ONE * 5.0, Vector2.ONE * 10.0), color)
			draw_line(p - Vector2(0, 4), p + Vector2(0, 4), Color.WHITE, 2.0)
			draw_line(p - Vector2(4, 0), p + Vector2(4, 0), Color.WHITE, 2.0)


func draw_warning(warning: Dictionary) -> void:
	var strength := clampf(inverse_lerp(warning.start, warning.time, game.elapsed), 0.0, 1.0)
	var color := Color("#ff7066")
	var pos: Vector2 = warning.pos
	if warning.kind in ["charge", "hook"]:
		var distance := 540.0
		if warning.kind == "charge":
			distance = 278.0
		var end: Vector2 = pos + warning.dir * distance
		draw_line(pos, end, Color(color, 0.28), warning.radius, true)
		draw_line(pos, pos.lerp(end, strength), color, 2.0, true)
	else:
		draw_circle(pos, warning.radius, Color(color, 0.13 + 0.11 * strength), true, -1.0, true)
		draw_arc(pos, warning.radius, 0.0, TAU, 54, Color(color, 0.83), 2.0, true)
		draw_arc(pos, warning.radius * strength, 0.0, TAU, 54, Color(color, 0.5), 1.0, true)


func draw_actor(e: Dictionary) -> void:
	var pos: Vector2 = e.pos
	var kind: int = e.kind
	var boss := kind >= 8
	var is_player := kind == -1
	var texture := hero_texture
	var size := 24
	var width := 65.0
	var animation_speed := 2.8
	if game.moving:
		animation_speed = 7.0
	var frame := floori(game.elapsed * animation_speed) % 2
	var direction: Vector2 = game.facing
	var tint := Color.WHITE
	if not is_player:
		if boss:
			texture = enemies_textures[kind - 6]
			size = 32
			width = 125.0
		else:
			texture = enemies_textures[floori(kind / 4.0)]
			width = 42.0 + e.radius * 1.27
		frame = floori(game.elapsed * 4.0 + e.id * 0.37) % 2
		direction = e.heading
		tint = Catalog.ENEMIES[kind][6]
		if e.flash > game.elapsed:
			tint = Color("#ffe2c3")
	elif game.elapsed < game.invulnerable_until and floori(game.elapsed * 20.0) % 2 == 0:
		tint = Color("#ffb4a5")
	if is_player:
		glow(pos, 54.0, Arsenal.GOLD, 0.21)
		draw_arc(pos, 21.0, 0.0, TAU, 24, Color("#e7c080a7"), 1.2, true)
		if game.shield > 0.0:
			glow(pos, 34.0, Arsenal.BLUE, 0.49)
	else:
		if kind == 6 and e.attack - game.elapsed > 1.45:
			glow(pos, 153.0, Arsenal.BLOOD, 0.13)
		if kind == 5 and e.guard:
			draw_arc(pos, 20.0, direction.angle() - 0.9, direction.angle() + 0.9, 12, Arsenal.BLUE, 2.0, true)
	draw_set_transform(pos - game.view_origin.round() + Vector2(0, 6), 0.0, Vector2(width * 0.38, width * 0.13))
	draw_circle(Vector2.ZERO, 1.0, Color("#0b0813a0"), true, -1.0, true)
	var scale_x := 1.0
	if direction.x < -0.1:
		scale_x = -1.0
	draw_set_transform(pos - game.view_origin.round(), 0.0, Vector2(scale_x, 1.0))
	if kind == 1:
		draw_hound(frame, e.flash > game.elapsed)
	else:
		if kind == 3:
			draw_circle(Vector2(0, -16), 15.0, Color("#6d7550"))
		draw_texture_rect_region(texture, Rect2(-width * 0.5, -width * 0.79, width, width), Rect2(frame * size, 0, size, size), tint)
		draw_enemy_gear(kind)
	draw_set_transform(-game.view_origin.round())
	if not is_player and not boss and (e.hp < e.max_hp or kind == 7):
		var bar := Rect2(pos + Vector2(-14, -width * 0.60), Vector2(28, 2))
		draw_rect(bar, Color("#231b22"))
		bar.size.x *= clampf(e.hp / e.max_hp, 0.0, 1.0)
		draw_rect(bar, Arsenal.BLOOD)


func draw_hound(frame: int, flashed: bool) -> void:
	var fur := Color("#6a423d")
	if flashed:
		fur = Color("#d49e89")
	draw_rect(Rect2(-16, -15, 27, 12), Color("#231b23"))
	draw_rect(Rect2(-14, -13, 23, 8), fur)
	draw_rect(Rect2(7, -19, 11, 12), fur)
	draw_rect(Rect2(15, -14, 8, 6), Color("#412932"))
	draw_rect(Rect2(8, -23, 4, 6), fur)
	draw_rect(Rect2(15, -16, 3, 2), Color("#f98b67"))
	draw_line(Vector2(-14, -11), Vector2(-22, -16), fur, 3.0)
	draw_rect(Rect2(-11 + frame * 5, -6, 4, 10), fur)
	draw_rect(Rect2(8 - frame * 5, -7, 4, 10), fur)


func draw_enemy_gear(kind: int) -> void:
	match kind:
		2, 5:
			var metal := Color("#b8b0a9")
			if kind == 2:
				metal = Color("#818395")
			draw_rect(Rect2(-10, -42, 19, 13), metal)
			draw_rect(Rect2(-7, -35, 13, 3), Color("#28242e"))
			draw_rect(Rect2(7, -25, 12, 17), Color("#4e5365"))
			draw_rect(Rect2(11, -23, 4, 12), metal)
		6:
			draw_rect(Rect2(16, -39, 3, 43), Color("#88676b"))
			draw_circle(Vector2(17, -40), 5, Color("#be524e"))
		7:
			draw_line(Vector2(-21, -25), Vector2(18, -3), Color("#525764"), 5.0)
			for i in 7:
				draw_arc(Vector2(-21 + i * 6, -25 + i * 3), 3.0, 0.0, TAU, 8, Color("#a19b9b"), 1.0)


func draw_bolt(bolt: Dictionary) -> void:
	var dir: Vector2 = bolt.vel.normalized()
	var pos: Vector2 = bolt.pos
	if bolt.kind == "shield":
		draw_set_transform(pos - game.view_origin.round(), dir.angle())
		draw_texture_rect_region(Catalog.ATLAS, Rect2(-bolt.width, -bolt.width, bolt.width * 2.0, bolt.width * 2.0), Catalog.tile(8, 5), Color("#fbdba7d9"))
		draw_set_transform(-game.view_origin.round())
	else:
		var color := Color("#dfc2ae")
		if bolt.kind in ["steel", "shard"]:
			color = Arsenal.GOLD
		var distance := 17.0
		if bolt.kind == "hook":
			distance = 31.0
		draw_line(pos - dir * distance, pos, Color(color, 0.8), 3.0, true)
		draw_circle(pos, 2.4, color)


func draw_effect(fx: Dictionary) -> void:
	var fade: float = fx.life / fx.max_life
	var p: Vector2 = fx.pos
	var r: float = fx.radius
	var v: Vector2 = fx.vector
	var color := Color(fx.color, fade * 0.86)
	match fx.kind:
		"arc":
			var start := v.angle() - PI / 3.0
			var end := start + TAU / 3.0
			draw_arc(p, r * (1.0 - fade * 0.22), start, end, 29, color, 5.0, true)
			draw_arc(p, r * 0.78, start + 0.22, end - 0.22, 20, Color(color, color.a * 0.39), 2.0, true)
		"flask":
			var point := p + v * (1.0 - fade) - Vector2(0, sin(fade * PI) * 48.0)
			draw_texture_rect_region(Catalog.ATLAS, Rect2(point - Vector2.ONE * 12.0, Vector2.ONE * 24.0), Catalog.tile(2, 5))
		"ring":
			draw_arc(p, maxf(1.0, r * (1.0 - fade * 0.72)), 0.0, TAU, 54, color, 3.0, true)
		"marker":
			draw_arc(p, r * (0.74 + 0.26 * fade), 0.0, TAU, 36, Color(color, 0.5), 2.0, true)
		"cross":
			draw_line(p - Vector2(r, 0), p + Vector2(r, 0), color, 3.0, true)
			draw_line(p - Vector2(0, r), p + Vector2(0, r), color, 3.0, true)
		"pillar":
			glow(p, r, Arsenal.BLUE, fade * 0.46)
			draw_line(p, p - Vector2(0, 130.0 * fade), color, 7.0, true)
		"chain":
			draw_line(p, p + v, Color(color, fade * 0.29), r * 1.35, true)
			for i in 13:
				var point := p + v * i / 12.0 + v.normalized().orthogonal() * sin(i * 1.65 + fade * 4.0) * 6.0
				draw_circle(point, 3.0, color)
		"spark":
			for i in 7:
				var ray := Vector2.from_angle(i * TAU / 7.0 + p.x)
				draw_line(p + ray * r * (1.0 - fade), p + ray * r * (1.32 - fade), color, 2.0, true)


func draw_weather() -> void:
	var view: Vector2 = game.VIEW
	var light := Color("#bc8c64")
	var particles := 30
	var speed := 16.0
	if game.stage == 0:
		light = Color("#7594b1")
		particles = 70
		speed = 310.0
	for i in particles:
		var x := fposmod(i * 167.3 + game.elapsed * speed * 0.16, view.x)
		var y := fposmod(i * 133.1 + game.elapsed * speed, view.y)
		if game.stage == 0:
			draw_line(Vector2(x, y), Vector2(x - 4, y - 18), Color(light, 0.17), 1.1)
		else:
			draw_circle(Vector2(x, y), 1.4, Color(light, 0.28))
	for i in 8:
		var dimension := Vector2(0, 8)
		var shade := Color(0.034, 0.026, 0.045, 0.08 * (8 - i) / 8.0)
		draw_rect(Rect2(Vector2(0, i * 8), Vector2(view.x, dimension.y)), shade)
		draw_rect(Rect2(Vector2(0, view.y - (i + 1) * 8), Vector2(view.x, dimension.y)), shade)
