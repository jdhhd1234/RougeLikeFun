extends RefCounted

const Catalog = preload("res://game/catalog.gd")
const GOLD := Color("#f4ca78")
const FIRE := Color("#ee7148")
const BLUE := Color("#7dcafa")
const POISON := Color("#94c276")
const BLOOD := Color("#c35466")

var game
var levels: Dictionary = {}
var cooldowns: Dictionary = {}
var bolts: Array[Dictionary] = []
var zones: Array[Dictionary] = []
var events: Array[Dictionary] = []
var effects: Array[Dictionary] = []
var axes: Array[Vector2] = []
var orbit_until := 0.0
var orbit_angle := 0.0


func _init(arena) -> void:
	game = arena


func upgrade(id: int) -> void:
	levels[id] = mini(5, levels.get(id, 0) + 1)
	cooldowns[id] = minf(cooldowns.get(id, 0.12), 0.35)


func update(delta: float) -> void:
	for id in levels:
		cooldowns[id] -= delta
		if cooldowns[id] <= 0.0 and cast(id, levels[id]):
			cooldowns[id] = Catalog.SKILLS[id][4] - Catalog.SKILLS[id][5] * (levels[id] - 1)
	for i in range(events.size() - 1, -1, -1):
		var event := events[i]
		if event.time <= game.elapsed:
			events.remove_at(i)
			resolve(event)
	update_axes(delta)
	update_zones(delta)
	update_bolts(delta)
	for i in range(effects.size() - 1, -1, -1):
		effects[i].life -= delta
		if effects[i].life <= 0.0:
			effects.remove_at(i)


func cast(id: int, level: int) -> bool:
	var rank := level - 1
	var awake := level == 5
	var p: Vector2 = game.player
	var forward: Vector2 = game.facing
	match id:
		0:
			var reach: float = 110.0 * (1.0 + 0.15 * rank) * game.holy_range()
			if not game.moving:
				forward = game.aim(reach)
			flash("arc", p, reach, GOLD, 0.28, forward)
			game.hit_area(p, reach, 35.0 * (1.0 + 0.2 * rank), "physical", forward, 0.5, 45.0)
			if awake:
				var center := p + forward * reach * 0.55
				flash("cross", center, 76.0, GOLD, 2.0)
				schedule("cross", 2.0, center)
		1:
			if game.nearest(p, 450.0).is_empty() and game.nearest_brazier(450.0).is_empty():
				return false
			volley(rank)
			if awake:
				schedule("volley", 0.13, p, rank)
				schedule("volley", 0.26, p, rank)
		2:
			var targets: Array[Vector2] = game.clusters(1 + rank + int(game.hero == 2), true)
			if targets.is_empty():
				return false
			for target in targets:
				var speed := 585.0
				if game.hero == 2:
					speed = 760.0
				var tint := FIRE
				if awake:
					tint = BLUE
				var travel := p.distance_to(target) / speed
				flash("flask", p, 12.0, tint, travel, target - p)
				schedule("fire", travel, target, rank)
		3:
			if awake:
				orbit_until = INF
			else:
				orbit_until = game.elapsed + 3.1 + rank * 0.42
		4:
			var targets: Array[Vector2] = game.clusters(3 + rank)
			if targets.is_empty():
				return false
			for i in targets.size():
				var delay := 0.32 + i * 0.13
				flash("marker", targets[i], 75.0 * game.holy_range(), BLUE, delay)
				schedule("water", delay, targets[i], rank)
		5:
			var charges := 1
			if awake:
				charges = 3
			for i in range(3 + rank * 2):
				var t := float(i) / (2 + rank * 2)
				var point: Vector2 = game.trail_position(t) + forward.orthogonal() * randf_range(-44.0, 44.0)
				if not game.field.blocked(point):
					add_zone("caltrop", point, 19.0, 6.0, rank, charges)
		6:
			var width := 23.0 * (1.0 + rank * 0.25)
			var directions := [Vector2.LEFT, Vector2.RIGHT]
			if awake:
				directions.append_array([Vector2.UP, Vector2.DOWN])
			for direction: Vector2 in directions:
				flash("chain", p, width, FIRE, 0.28, direction * 220.0)
				for feature: Dictionary in game.field.features:
					var offset: Vector2 = feature.pos - p
					if feature.kind == "brazier" and feature.hp > 0.0 and offset.dot(direction) > 0.0 and offset.dot(direction) <= 220.0 and absf(offset.cross(direction)) <= width + 11.0 and game.field.clear_line(p, feature.pos):
						game.damage_brazier(feature, 32.0 * (1.0 + 0.2 * rank))
				for e: Dictionary in game.enemies:
					var offset: Vector2 = e.pos - p
					var along := offset.dot(direction)
					if along > 0.0 and along <= 220.0 and absf(offset.cross(direction)) <= width and game.field.clear_line(p, e.pos):
						if randf() < 0.25 + rank * 0.13:
							game.dot(e, "burn", 9.0, 2.0)
						if awake and along >= 154.0:
							game.status(e, "stun", 1.5)
						game.hit(e, 32.0 * (1.0 + 0.2 * rank), "physical", -direction * 38.0)
		7:
			var reach := aura_radius()
			for e: Dictionary in game.enemies:
				if e.pos.distance_to(p) <= reach and game.field.clear_line(p, e.pos):
					game.dot(e, "poison", (7.0 + 4.0 * rank) * 2.0, 0.65)
					if rank > 0:
						game.status(e, "weak", 0.75)
					if awake:
						game.slow(e, 0.25, 0.75)
		8:
			var width := 32.0 * (1.0 + rank * 0.25)
			add_bolt(p, forward * 880.0, 280.0, 50.0 * (1.0 + 0.25 * rank), 999, "shield", false, width)
			if awake:
				game.shield = game.max_hp * 0.15
				game.shield_until = game.elapsed + 2.0
		9:
			ring_bell(p, rank)
			if awake:
				schedule("bell", 0.65, p, rank)
	return true


func aura_radius() -> float:
	if not levels.has(7):
		return 0.0
	return 95.0 * (1.0 + 0.2 * (levels[7] - 1))


func schedule(kind: String, delay: float, pos: Vector2, rank: int = 0) -> void:
	events.append({"kind": kind, "time": game.elapsed + delay, "pos": pos, "rank": rank})


func resolve(event: Dictionary) -> void:
	var p: Vector2 = event.pos
	var rank: int = event.rank
	match event.kind:
		"cross":
			flash("cross", p, 92.0, GOLD, 0.33)
			game.hit_area(p, 90.0, 95.0, "holy")
		"volley":
			volley(rank)
		"fire":
			var reach := 90.0 * (1.0 + rank * 0.2)
			var tint := FIRE
			if rank == 4:
				tint = BLUE
			flash("ring", p, reach, tint, 0.45)
			game.hit_area(p, reach, 20.0, "fire")
			add_zone("fire", p, reach, 3.5 + rank * 0.8, rank)
			for feature: Dictionary in game.field.features:
				if feature.kind == "oil" and feature.pos.distance_to(p) < reach + 25.0 and feature.until <= game.elapsed:
					feature.until = game.elapsed + 6.0
					add_zone("oil", feature.pos, 61.0, 6.0)
		"water":
			var reach: float = 75.0 * game.holy_range()
			flash("pillar", p, reach, BLUE, 0.44)
			game.hit_area(p, reach, 45.0 * (1.0 + rank * 0.25) * 1.2, "holy")
			if rank == 4:
				add_zone("blessing", p, 37.0, 4.2)
		"bell":
			ring_bell(p, rank)


func ring_bell(pos: Vector2, rank: int) -> void:
	flash("ring", pos, 710.0, GOLD, 0.83)
	var visible: Rect2 = game.view_rect()
	for enemy: Dictionary in game.enemies:
		if not visible.has_point(enemy.pos):
			continue
		game.status(enemy, "fear", 1.5)
		if rank > 0:
			game.status(enemy, "exposed", 1.5)
		game.hit(enemy, 70.0 * (1.0 + rank * 0.3), "holy")
		if rank == 4 and enemy.kind < 8 and enemy.hp <= enemy.max_hp * 0.15:
			game.hit(enemy, enemy.max_hp * 2.0, "holy")


func volley(rank: int) -> void:
	var pos: Vector2 = game.player
	var aim: Vector2 = game.aim(480.0)
	var count := 1 + rank + int(game.hero == 2)
	for i in count:
		var angle := (i - (count - 1) * 0.5) * 0.14
		var speed := 700.0
		if game.hero == 2:
			speed = 910.0
		var velocity := aim.rotated(angle) * speed
		add_bolt(pos, velocity, 450.0, 24.0 * (1.0 + rank * 0.15), 2 + rank, "steel", rank == 4)


func add_bolt(pos: Vector2, velocity: Vector2, distance: float, damage: float, pierce: int, kind: String, awake: bool = false, width: float = 4.0) -> void:
	bolts.append({"pos": pos, "vel": velocity, "range": distance, "damage": damage, "pierce": pierce, "kind": kind, "awake": awake, "width": width, "hit": {}})


func update_bolts(delta: float) -> void:
	# Iterate over the starting count. Critical shards can append new projectiles.
	for i in range(bolts.size() - 1, -1, -1):
		var bolt := bolts[i]
		var from: Vector2 = bolt.pos
		var step: Vector2 = bolt.vel.limit_length(bolt.range / delta) * delta
		var to := from + step
		if not game.field.clear_line(from, to):
			bolts.remove_at(i)
			continue
		bolt.pos = to
		bolt.range -= step.length()
		if bolt.kind in ["bone", "hook"]:
			if hostile_bolt(bolt, from, to):
				bolt.pierce = 0
		else:
			friendly_bolt(bolt, from, to)
		if bolt.range <= 0.01 or bolt.pierce <= 0:
			bolts.remove_at(i)


func hostile_bolt(bolt: Dictionary, from: Vector2, to: Vector2) -> bool:
	for axe in axes:
		if segment_distance(axe, from, to) <= 19.0:
			flash("ring", axe, 22.0, GOLD, 0.22)
			return true
	if segment_distance(game.player, from, to) > 16.0 + bolt.width:
		return false
	if game.hurt(bolt.damage) and bolt.kind == "hook":
		game.pull_player(-bolt.vel.normalized() * 155.0)
	return true


func friendly_bolt(bolt: Dictionary, from: Vector2, to: Vector2) -> void:
	for feature: Dictionary in game.field.features:
		if feature.kind == "brazier" and feature.hp > 0.0 and not bolt.hit.has(feature.pos) and segment_distance(feature.pos, from, to) <= bolt.width + 15.0:
			bolt.hit[feature.pos] = true
			game.damage_brazier(feature, bolt.damage)
	var hits: Array[Dictionary] = []
	for e: Dictionary in game.enemies:
		if not bolt.hit.has(e.id) and e.hp > 0.0 and segment_distance(e.pos, from, to) <= bolt.width + e.radius:
			hits.append(e)
	var nearer_to_origin := func(a: Dictionary, b: Dictionary) -> bool:
		return a.pos.distance_squared_to(from) < b.pos.distance_squared_to(from)
	hits.sort_custom(nearer_to_origin)
	for e in hits:
		bolt.hit[e.id] = true
		bolt.pierce -= 1
		if bolt.kind != "shield" and e.guard and bolt.vel.dot(e.heading) < 0.0:
			e.guard = false
			flash("ring", e.pos, 22.0, GOLD, 0.24)
		elif bolt.kind == "shield":
			game.status(e, "stun", 1.2)
			game.hit(e, bolt.damage, "holy", bolt.vel.normalized() * 56.0)
		else:
			var critical: bool = game.hit(e, bolt.damage, "physical")
			if critical and bolt.awake:
				for direction in [-0.73, 0.73]:
					add_bolt(e.pos, bolt.vel.rotated(direction), 122.0, bolt.damage * 0.48, 1, "shard")
					bolts.back().hit[e.id] = true
		if bolt.pierce <= 0:
			return


func update_axes(delta: float) -> void:
	axes.clear()
	if not levels.has(3) or game.elapsed >= orbit_until:
		return
	var rank: int = levels[3] - 1
	orbit_angle += delta * 2.5 * (1.0 + rank * 0.25)
	var count := mini(5, 2 + rank)
	var rings := 1
	if rank == 4:
		rings = 2
	for ring in rings:
		var rotation_scale := 1.0
		var radius := 100.0
		if ring == 1:
			rotation_scale = -0.82
			radius = 147.0
		for i in count:
			var angle := orbit_angle * rotation_scale + TAU * i / count
			var pos: Vector2 = game.player + Vector2.from_angle(angle) * radius
			axes.append(pos)
			for e: Dictionary in game.enemies:
				if e.hp > 0.0 and e.axe_until <= game.elapsed and pos.distance_to(e.pos) <= 16.0 + e.radius and game.field.clear_line(game.player, e.pos):
					e.axe_until = game.elapsed + 0.42
					game.hit(e, 18.0, "physical")
			for feature: Dictionary in game.field.features:
				if feature.kind == "brazier" and feature.hp > 0.0 and feature.until <= game.elapsed and feature.pos.distance_to(pos) < 27.0:
					feature.until = game.elapsed + 0.42
					game.damage_brazier(feature, 18.0)


func add_zone(kind: String, pos: Vector2, radius: float, duration: float, rank: int = 0, charges: int = 0) -> void:
	zones.append({"kind": kind, "pos": pos, "radius": radius, "life": duration, "tick": 0.0, "rank": rank, "charges": charges, "hit": {}})


func update_zones(delta: float) -> void:
	for i in range(zones.size() - 1, -1, -1):
		var z := zones[i]
		z.life -= delta
		if z.life <= 0.0:
			zones.remove_at(i)
			continue
		z.tick -= delta
		if z.tick > 0.0:
			continue
		match z.kind:
			"blessing":
				if game.player.distance_to(z.pos) < z.radius:
					game.heal(3.0)
					game.haste_until = game.elapsed + 2.6
					z.life = 0.0
			"rot":
				z.tick = 0.4
				if game.player.distance_to(z.pos) < z.radius:
					game.hurt(15.0)
			"fire", "oil":
				z.tick = 0.25
				for e: Dictionary in game.enemies:
					if e.hp > 0.0 and e.pos.distance_to(z.pos) < z.radius and game.field.clear_line(z.pos, e.pos):
						game.dot(e, "burn", 15.0, 0.8)
						if z.rank == 4:
							e.ash_until = game.elapsed + 0.35
				for feature: Dictionary in game.field.features:
					if feature.kind == "brazier" and feature.hp > 0.0 and feature.pos.distance_to(z.pos) < z.radius:
						game.damage_brazier(feature, 4.0)
			"caltrop":
				for e: Dictionary in game.enemies:
					if e.hp <= 0.0 or z.hit.has(e.id) or e.pos.distance_to(z.pos) > z.radius:
						continue
					z.hit[e.id] = true
					game.dot(e, "bleed", 8.0 + z.rank * 3.0, 3.0)
					game.slow(e, 0.4 + z.rank * 0.1, 3.0)
					if z.rank == 4:
						game.status(e, "exposed", 3.0)
					game.hit(e, 15.0, "physical")
					z.charges -= 1
					if z.charges <= 0:
						z.life = 0.0
						break


func flash(kind: String, pos: Vector2, radius: float, color: Color, life: float, vector: Vector2 = Vector2.ZERO) -> void:
	effects.append({"kind": kind, "pos": pos, "radius": radius, "color": color, "life": life, "max_life": life, "vector": vector})


static func segment_distance(point: Vector2, from: Vector2, to: Vector2) -> float:
	return point.distance_to(Geometry2D.get_closest_point_to_segment(point, from, to))
