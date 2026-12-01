extends Node2D

signal choices_offered(ids: Array)
signal finished(victory: bool)

const Catalog = preload("res://game/catalog.gd")
const Battlefield = preload("res://game/battlefield.gd")
const Arsenal = preload("res://game/arsenal.gd")
const Painter = preload("res://game/battle_painter.gd")
const BOSS_TIME := 600.0
const VIEW := Vector2(1152, 720)

var hero: int
var stage: int
var perks: Array[int]
var field: Battlefield
var arsenal: Arsenal
var painter
var paused := false
var ended := false
var boss_spawned := false
var boss: Dictionary = {}
var elapsed := 0.0
var player := Battlefield.BOUNDS.get_center()
var facing := Vector2.DOWN
var view_origin := Vector2.ZERO
var moving := false
var max_hp: float
var hp: float
var shield := 0.0
var shield_until := 0.0
var haste_until := 0.0
var invulnerable_until := 0.0
var passive_until := 0.0
var buff_until := 0.0
var trail: Array[Vector2] = []
var trail_clock := 0.0
var gold := 0
var kills := 0
var level := 1
var xp := 0
var pending_reward := 0
var enemies: Array[Dictionary] = []
var deaths: Array[Dictionary] = []
var corpses: Array[Vector2] = []
var loot: Array[Dictionary] = []
var warnings: Array[Dictionary] = []
var next_id := 0
var wave_clock := 0.35
var current_wave := 0
var notice := ""
var notice_until := 0.0
var shrine: Dictionary = {}
var shrine_clock := 22.0
var shrine_progress := 0.0
var spike_cycle := 0


func configure(hero_index: int, stage_index: int, upgrades: Array[int]) -> void:
	hero = hero_index
	stage = stage_index
	perks = upgrades
	field = Battlefield.new(stage)
	arsenal = Arsenal.new(self)
	arsenal.upgrade(Catalog.HEROES[hero][7])
	max_hp = Catalog.HEROES[hero][4] + perks[0] * 10.0
	hp = max_hp
	view_origin = camera_origin()
	painter = Painter.new()
	painter.setup(self)
	add_child(painter)
	announce("출정 · " + Catalog.STAGES[stage][0], 4.0)


func _physics_process(delta: float) -> void:
	if paused or ended:
		return
	elapsed += delta
	update_player(delta)
	update_waves(delta)
	update_features(delta)
	update_enemies(delta)
	resolve_warnings()
	if ended:
		return
	arsenal.update(delta)
	process_deaths()
	if ended:
		return
	update_loot(delta)
	painter.queue_redraw()
	if pending_reward > 0 or xp >= xp_goal():
		offer_reward()


func update_player(delta: float) -> void:
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	moving = direction.length_squared() > 0.01
	if moving:
		facing = direction.normalized()
	var speed: float = Catalog.HEROES[hero][5] * (1.0 + perks[1] * 0.03)
	if elapsed < haste_until:
		speed *= 1.28
	player = field.slide(player, direction * speed * delta, 13.0)
	view_origin = view_origin.lerp(camera_origin(), minf(1.0, delta * 8.0))
	trail_clock -= delta
	if trail_clock <= 0.0:
		trail_clock = 0.075
		trail.push_front(player)
		if trail.size() > 13:
			trail.pop_back()
	if elapsed >= shield_until:
		shield = 0.0


func camera_origin() -> Vector2:
	return (player - VIEW * 0.5).clamp(Vector2.ZERO, Battlefield.BOUNDS.size - VIEW)


func view_rect() -> Rect2:
	return Rect2(view_origin, VIEW)


func trail_position(ratio: float) -> Vector2:
	var back := player - facing * lerpf(32.0, 148.0, ratio)
	if trail.size() > 1:
		var sample := trail[roundi(ratio * (trail.size() - 1))]
		if sample.distance_to(player) > 28.0:
			return sample
	return back


func holy_range() -> float:
	return 1.25 if hero == 0 else 1.0


func heal(amount: float) -> void:
	hp = minf(max_hp, hp + amount)


func hurt(amount: float) -> bool:
	if ended or elapsed < invulnerable_until:
		return false
	invulnerable_until = elapsed + 0.68
	amount *= 100.0 / (100.0 + Catalog.HEROES[hero][6])
	if hero == 0:
		amount *= 0.85
		if elapsed >= passive_until:
			passive_until = elapsed + 5.0
			arsenal.flash("ring", player, 150.0, Arsenal.GOLD, 0.48)
			for enemy: Dictionary in enemies:
				if enemy.pos.distance_to(player) <= 150.0 and field.clear_line(player, enemy.pos):
					push(enemy, player.direction_to(enemy.pos) * 76.0)
					slow(enemy, 0.30, 2.0)
	var absorbed := minf(shield, amount)
	shield -= absorbed
	hp = maxf(0.0, hp - (amount - absorbed))
	arsenal.flash("ring", player, 36.0, Arsenal.BLOOD, 0.31)
	if hp <= 0.0:
		end_run(false)
	return true


func pull_player(offset: Vector2) -> void:
	for step in 10:
		player = field.slide(player, offset / 10.0, 13.0)


func nearest(pos: Vector2, distance: float, exclude: int = -1) -> Dictionary:
	var answer: Dictionary = {}
	var threshold := distance * distance
	for enemy in enemies:
		var gap: float = enemy.pos.distance_squared_to(pos)
		if enemy.hp > 0.0 and enemy.id != exclude and gap < threshold and field.clear_line(pos, enemy.pos):
			answer = enemy
			threshold = gap
	return answer


func aim(distance: float) -> Vector2:
	var target := nearest(player, distance)
	if target.is_empty():
		target = nearest_brazier(distance)
	return player.direction_to(target.pos) if not target.is_empty() else facing


func nearest_brazier(distance: float) -> Dictionary:
	var target: Dictionary = {}
	for feature: Dictionary in field.features:
		if feature.kind != "brazier" or feature.hp <= 0.0:
			continue
		var gap: float = feature.pos.distance_to(player)
		if gap < distance and field.clear_line(player, feature.pos):
			target = feature
			distance = gap
	return target


func clusters(count: int, dense: bool = false) -> Array[Vector2]:
	var candidates: Array[Vector2] = []
	for enemy in enemies:
		if enemy.hp > 0.0 and enemy.pos.distance_squared_to(player) < 490.0 * 490.0:
			candidates.append(enemy.pos)
	if candidates.is_empty():
		var brazier := nearest_brazier(360.0)
		if brazier.is_empty():
			return []
		candidates.append(brazier.pos)
	candidates.shuffle()
	var result: Array[Vector2] = []
	if dense:
		var best := candidates[0]
		var highest := -INF
		for i in mini(22, candidates.size()):
			var center := candidates[i]
			var score := -center.distance_to(player) / 300.0
			for sample in candidates:
				if center.distance_squared_to(sample) < 110.0 * 110.0:
					score += 1.0
			if score > highest:
				highest = score
				best = center
		result.append(best)
		candidates.erase(best)
	while result.size() < count:
		if candidates.is_empty():
			var offset := Vector2.from_angle(randf() * TAU) * randf_range(0.0, 52.0)
			var point := result[0] + offset
			result.append(point if not field.blocked(point) else result[0])
		else:
			result.append(candidates.pop_back())
	return result


func status(enemy: Dictionary, key: String, length: float) -> void:
	enemy.effects[key] = maxf(enemy.effects.get(key, 0.0), elapsed + length * (1.35 if hero == 1 else 1.0))


func affected(enemy: Dictionary, key: String) -> bool:
	return enemy.effects.get(key, 0.0) > elapsed


func slow(enemy: Dictionary, rate: float, length: float) -> void:
	if not affected(enemy, "slow"):
		enemy.slow = rate
	else:
		enemy.slow = maxf(enemy.slow, rate)
	status(enemy, "slow", length)


func dot(enemy: Dictionary, kind: String, dps: float, duration: float) -> void:
	var until := elapsed + duration * (1.35 if hero == 1 else 1.0)
	var old: Dictionary = enemy.dots.get(kind, {})
	enemy.dots[kind] = {"dps": maxf(old.get("dps", 0.0), dps), "until": maxf(old.get("until", 0.0), until)}


func push(enemy: Dictionary, offset: Vector2) -> void:
	var resistance := 0.44 if enemy.kind == 2 else (0.22 if enemy.kind >= 7 else 1.0)
	enemy.impulse += offset * 9.0 * resistance


func hit(enemy: Dictionary, amount: float, type: String, impulse: Vector2 = Vector2.ZERO) -> bool:
	if enemy.hp <= 0.0:
		return false
	var critical := hero == 2 and type not in ["dot", "hazard"] and randf() < 0.20 + (0.15 * Input.get_vector("move_left", "move_right", "move_up", "move_down").length() if moving else 0.0)
	if type != "hazard":
		amount *= (1.0 + perks[2] * 0.05) * (1.5 if elapsed < buff_until else 1.0)
	if enemy.kind == 2 and type == "physical":
		amount *= 0.65
	if affected(enemy, "exposed"):
		amount *= 1.3
	if critical:
		amount *= 1.8
		arsenal.flash("spark", enemy.pos, 16.0, Arsenal.GOLD, 0.24)
	enemy.hp -= amount
	if type != "dot":
		enemy.flash = elapsed + 0.10
	if impulse != Vector2.ZERO:
		push(enemy, impulse)
	if enemy.hp <= 0.0:
		deaths.append(enemy)
	return critical


func hit_area(pos: Vector2, radius: float, damage: float, type: String, direction: Vector2 = Vector2.ZERO, cone: float = -1.0, knockback: float = 0.0) -> void:
	for enemy in enemies:
		var offset: Vector2 = enemy.pos - pos
		if offset.length() <= radius + enemy.radius and (direction == Vector2.ZERO or offset.normalized().dot(direction) >= cone) and field.clear_line(pos, enemy.pos):
			hit(enemy, damage, type, offset.normalized() * knockback)
	for feature: Dictionary in field.features:
		var offset: Vector2 = feature.pos - pos
		if feature.kind == "brazier" and feature.hp > 0.0 and offset.length() <= radius + 10.0 and (direction == Vector2.ZERO or offset.normalized().dot(direction) >= cone):
			if field.clear_line(pos, feature.pos):
				damage_brazier(feature, damage)


func damage_brazier(feature: Dictionary, damage: float) -> void:
	feature.hp -= damage
	if feature.hp <= 0.0:
		feature.until = elapsed + 5.0
		arsenal.flash("ring", feature.pos, 118.0, Arsenal.GOLD, 0.8)
		if randf() < 0.54:
			drop(feature.pos, "heal", 30)
		else:
			drop(feature.pos, "gold", randi_range(24, 30))


func update_features(delta: float) -> void:
	if stage == 0:
		for feature: Dictionary in field.features:
			if feature.kind == "brazier" and feature.hp <= 0.0 and feature.until > elapsed:
				for enemy in enemies:
					if enemy.pos.distance_squared_to(feature.pos) <= 118.0 * 118.0:
						slow(enemy, 0.31, 0.3)
		return
	var cycle := floori(elapsed / 10.0)
	if cycle > spike_cycle:
		spike_cycle = cycle
		for feature: Dictionary in field.features:
			if feature.kind == "spikes":
				arsenal.flash("ring", feature.pos, 36.0, Arsenal.BLOOD, 0.48)
	if cycle > 0 and fmod(elapsed, 10.0) < 0.54:
		for feature: Dictionary in field.features:
			if feature.kind != "spikes":
				continue
			if feature.pos.distance_to(player) < 35.0:
				hurt(32.0)
			for enemy in enemies:
				if enemy.spike_cycle != cycle and feature.pos.distance_to(enemy.pos) < 38.0:
					enemy.spike_cycle = cycle
					hit(enemy, 83.0, "hazard")
	if shrine.is_empty() and elapsed >= shrine_clock:
		var shrines := field.features.filter(func(feature: Dictionary) -> bool: return feature.kind == "shrine")
		shrine = shrines.pick_random()
		shrine_progress = 0.0
		announce("성유물의 성소 활성화", 3.0)
	if not shrine.is_empty():
		if player.distance_to(shrine.pos) <= 89.0:
			shrine_progress += delta
			if shrine_progress >= 10.0:
				if randf() < 0.55:
					drop(shrine.pos, "relic", 1)
				else:
					buff_until = elapsed + 30.0
					announce("성유물의 축복 · 공격력 +50%", 4.0)
				shrine = {}
				shrine_clock = elapsed + 56.0
		else:
			shrine_progress = 0.0


func update_waves(delta: float) -> void:
	if elapsed >= BOSS_TIME and not boss_spawned:
		boss_spawned = true
		boss = spawn(8 + stage, spawn_pos(370.0))
		announce(Catalog.STAGES[stage][4] + " 등장", 5.0)
	var wave := mini(10, floori(elapsed / 60.0))
	if wave > current_wave:
		current_wave = wave
		if not boss_spawned:
			announce("제%d 웨이브 · %s" % [wave + 1, ["역병의 기습", "망자의 행군", "붉은 부패"][wave % 3]], 4.0)
			for i in range(3 + wave):
				spawn(stage * 4 + (1 + wave % 3), spawn_pos())
	wave_clock -= delta
	if wave_clock > 0.0 or enemies.size() >= 150:
		return
	wave_clock = maxf(0.38, (1.42 if stage == 0 else 1.18) - wave * 0.09)
	for i in range(1 + mini(3, floori(wave * 0.5)) + int(elapsed < 28.0 and randf() < 0.52)):
		var roll := randf()
		var kind := 0
		if elapsed > 40.0 and roll < 0.37:
			kind = 1
		if elapsed > 115.0 and roll < 0.22:
			kind = 2
		if elapsed > 175.0 and roll < 0.10:
			kind = 3
		spawn(stage * 4 + kind, spawn_pos())


func spawn_pos(distance: float = 0.0) -> Vector2:
	var visible := view_rect()
	for i in 35:
		var angle := randf() * TAU
		var radius := distance if distance > 0.0 else randf_range(385.0, 675.0)
		var point := (player + Vector2.from_angle(angle) * radius).clamp(Vector2.ONE * 83.0, Battlefield.BOUNDS.size - Vector2.ONE * 83.0)
		if point.distance_to(player) > 235.0 and not field.blocked(point, 29.0) and (i >= 12 or distance > 0.0 or not visible.has_point(point)):
			return point
	for y in range(2, Battlefield.SIZE.y - 2):
		for x in range(2, Battlefield.SIZE.x - 2):
			var pos := field.grid.get_point_position(Vector2i(x, y))
			if player.distance_to(pos) > 285.0 and not field.blocked(pos, 29.0):
				return pos
	return player


func spawn(kind: int, pos: Vector2) -> Dictionary:
	if field.blocked(pos, Catalog.ENEMIES[kind][5]):
		pos = spawn_pos(310.0)
	var data: Array = Catalog.ENEMIES[kind]
	var health: float = data[0] * (1.0 + minf(10.0, elapsed / 60.0) * 0.077 if kind < 8 else 1.0)
	next_id += 1
	var enemy := {
		"id": next_id, "kind": kind, "pos": pos, "hp": health, "max_hp": health, "speed": data[1],
		"damage": data[2], "radius": data[5], "impulse": Vector2.ZERO, "heading": Vector2.DOWN,
		"guard": kind == 5, "slow": 0.0, "effects": {}, "dots": {}, "flash": 0.0, "axe_until": 0.0,
		"ash_until": 0.0, "spike_cycle": 0, "path_at": elapsed + randf() * 0.18, "waypoint": pos,
		"attack": elapsed + randf_range(1.1, 2.8), "pattern": 0, "charge_to": Vector2.ZERO,
		"charge_end": 0.0, "dash_hit": false, "hurry": 0.0
	}
	enemies.append(enemy)
	return enemy


func update_enemies(delta: float) -> void:
	var neighbors: Dictionary = {}
	for e in enemies:
		var cell := field.cell_at(e.pos)
		if not neighbors.has(cell):
			neighbors[cell] = []
		neighbors[cell].append(e)
	for e in enemies.duplicate():
		if ended:
			return
		for kind in e.dots.keys():
			var item: Dictionary = e.dots[kind]
			if item.until <= elapsed:
				e.dots.erase(kind)
			else:
				hit(e, item.dps * delta, "dot")
		if e.hp <= 0.0:
			continue
		var direct: Vector2 = e.pos.direction_to(player)
		var distance: float = e.pos.distance_to(player)
		var can_ranged: bool = (e.kind == 4 or e.kind == 6) and distance < 310.0 and distance > 135.0 and field.clear_line(e.pos, player)
		var movement := Vector2.ZERO
		if not affected(e, "stun"):
			if e.charge_end > elapsed:
				movement = e.charge_to * 330.0
				field.break_pillar(e.pos + e.charge_to * 37.0)
			elif affected(e, "fear") and e.kind < 8:
				movement = -direct * e.speed
			elif not can_ranged and not affected(e, "casting"):
				if elapsed >= e.path_at:
					e.waypoint = field.waypoint(e.pos, player, e.radius)
					e.path_at = elapsed + randf_range(0.19, 0.39)
				movement = e.pos.direction_to(e.waypoint) * e.speed
		var cell := field.cell_at(e.pos)
		if e.charge_end <= elapsed:
			for offset in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN, Vector2i(-1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1)]:
				for other: Dictionary in neighbors.get(cell + offset, []):
					var gap: Vector2 = e.pos - other.pos
					var limit: float = 0.78 * (e.radius + other.radius)
					var length := gap.length()
					if length > 0.01 and length < limit:
						movement += gap / length * (limit - length) * 4.7
		if affected(e, "slow"):
			movement *= 1.0 - e.slow
		if e.hurry > elapsed:
			movement *= 1.32
		if movement.length_squared() > 50.0:
			e.heading = movement.normalized()
		e.pos = field.slide(e.pos, (movement + e.impulse) * delta, e.radius)
		e.impulse = e.impulse.move_toward(Vector2.ZERO, 1480.0 * delta)
		if e.pos.distance_to(player) <= e.radius + 13.0:
			if e.charge_end <= elapsed or not e.dash_hit:
				var damage: float = e.damage * (0.75 if affected(e, "weak") else 1.0)
				if hurt(damage * (1.45 if e.charge_end > elapsed else 1.0)):
					e.dash_hit = true
		if elapsed >= e.attack and not affected(e, "stun") and not affected(e, "fear"):
			enemy_attack(e, distance, direct)


func enemy_attack(e: Dictionary, distance: float, direct: Vector2) -> void:
	match e.kind:
		4:
			if distance < 360.0 and field.clear_line(e.pos, player):
				arsenal.add_bolt(e.pos, direct * 265.0, 380.0, 16.0, 1, "bone", false, 7.0)
				e.attack = elapsed + randf_range(2.5, 3.6)
		5, 7:
			if distance > 80.0 and distance < 420.0:
				e.attack = elapsed + (5.1 if e.kind == 7 else 6.6)
				warn("charge", e.pos, 36.0, 0.78, e, direct)
				status(e, "casting", 0.78)
		6:
			e.attack = elapsed + 5.4
			arsenal.flash("ring", e.pos, 153.0, Arsenal.BLOOD, 0.55)
			for other in enemies:
				if other.pos.distance_to(e.pos) < 153.0:
					other.hurry = elapsed + 4.0
			if enemies.size() < 145:
				for i in range(corpses.size() - 1, -1, -1):
					if corpses[i].distance_to(e.pos) < 180.0:
						spawn(4, corpses[i])
						corpses.remove_at(i)
						break
		8:
			if distance > 560.0:
				return
			e.attack = elapsed + 5.4
			match e.pattern % 3:
				0:
					status(e, "casting", 2.15)
					for i in 3:
						warn("slam", e.pos + direct * (85.0 + i * 26.0), 77.0 + i * 7.0, 0.67 + i * 0.53, e)
				1:
					status(e, "casting", 0.84)
					warn("hook", e.pos, 14.0, 0.84, e, direct)
				2:
					warn("summon", e.pos, 116.0, 0.95, e)
			e.pattern += 1
		9:
			if distance > 600.0:
				return
			e.attack = elapsed + 6.2
			match e.pattern % 3:
				0:
					for i in 6:
						var point := player if i == 0 else player + Vector2.from_angle(TAU * i / 5.0) * (110.0 + (i % 2) * 49.0)
						if not field.blocked(point):
							warn("rune", point, 64.0, 0.9 + i * 0.10, e)
				1:
					warn("summon", e.pos, 126.0, 0.95, e)
				2:
					e.pos = Battlefield.BOUNDS.get_center()
					e.waypoint = e.pos
					status(e, "casting", 2.2)
					warn("gospel", e.pos, 560.0, 2.15, e)
					announce("타락한 복음 · 기둥 또는 벽 뒤로 피하세요", 2.2)
			e.pattern += 1


func warn(kind: String, pos: Vector2, radius: float, delay: float, source: Dictionary, direction: Vector2 = Vector2.ZERO) -> void:
	warnings.append({"kind": kind, "pos": pos, "radius": radius, "start": elapsed, "time": elapsed + delay, "source": source, "dir": direction})


func resolve_warnings() -> void:
	for i in range(warnings.size() - 1, -1, -1):
		var item := warnings[i]
		if item.source.hp <= 0.0:
			warnings.remove_at(i)
			continue
		if item.time > elapsed:
			continue
		warnings.remove_at(i)
		var reachable: bool = item.pos.distance_to(player) <= item.radius and field.clear_line(item.pos, player)
		match item.kind:
			"charge":
				item.source.charge_end = elapsed + 0.85
				item.source.charge_to = item.dir
				item.source.dash_hit = false
			"slam", "rune", "gospel":
				arsenal.flash("ring", item.pos, item.radius, Arsenal.BLOOD, 0.43)
				if reachable:
					hurt(42.0 if item.kind == "gospel" else 31.0)
				if item.kind == "rune":
					arsenal.add_zone("rot", item.pos, item.radius * 0.75, 3.0)
			"hook":
				arsenal.add_bolt(item.source.pos, item.dir * 640.0, 540.0, 26.0, 1, "hook", false, 12.0)
			"summon":
				arsenal.flash("ring", item.pos, item.radius, Arsenal.BLOOD, 0.43)
				var count := 7 if stage == 0 else 4
				for n in count:
					spawn(0 if stage == 0 else 5, item.pos + Vector2.from_angle(TAU * n / count) * 89.0)


func process_deaths() -> void:
	var won := false
	while not deaths.is_empty():
		var e: Dictionary = deaths.pop_back()
		kills += 1
		var pos: Vector2 = e.pos
		var data: Array = Catalog.ENEMIES[e.kind]
		drop(pos, "xp", data[3])
		if e.kind < 8:
			var coin_pos := pos + Vector2(9, 4)
			drop(pos if field.blocked(coin_pos) else coin_pos, "gold", data[4])
			corpses.append(pos)
			if corpses.size() > 45:
				corpses.pop_front()
		else:
			gold += data[4]
			won = true
		if e.kind == 3:
			arsenal.add_zone("rot", pos, 54.0, 4.0)
		if e.ash_until > elapsed:
			arsenal.flash("ring", pos, 71.0, Arsenal.BLUE, 0.37)
			hit_area(pos, 71.0, 45.0, "fire")
		if hero == 1:
			var remaining := 0.0
			for type in ["burn", "poison"]:
				if e.dots.has(type):
					var effect: Dictionary = e.dots[type]
					remaining += maxf(0.0, effect.until - elapsed) * effect.dps
			if remaining > 0.0:
				arsenal.flash("ring", pos, 86.0, Arsenal.POISON, 0.38)
				for other in enemies:
					if other.hp > 0.0 and other.pos.distance_to(pos) < 86.0 and field.clear_line(pos, other.pos):
						dot(other, "poison", remaining * 0.25, 2.0 / 1.35)
		if arsenal.levels.get(7, 0) == 5 and pos.distance_to(player) <= arsenal.aura_radius() and randf() < 0.10:
			drop(pos, "herb", 12)
		arsenal.flash("spark", pos, minf(34.0, e.radius * 1.45), Color("#bb6c63"), 0.27)
	for i in range(enemies.size() - 1, -1, -1):
		if enemies[i].hp <= 0.0:
			enemies.remove_at(i)
	if won:
		end_run(true)


func drop(pos: Vector2, kind: String, value: int) -> void:
	loot.append({"pos": pos, "kind": kind, "value": value, "magnet": false})


func update_loot(delta: float) -> void:
	var range_px := 71.0 * (1.4 if hero == 1 else 1.0) * (1.0 + perks[3] * 0.10)
	for i in range(loot.size() - 1, -1, -1):
		var item := loot[i]
		var distance: float = player.distance_to(item.pos)
		if distance < range_px and field.clear_line(item.pos, player):
			item.magnet = true
		if item.magnet:
			if not field.clear_line(item.pos, player):
				item.magnet = false
			else:
				item.pos = item.pos.move_toward(player, (250.0 + distance * 2.0) * delta)
		if distance > 17.0:
			continue
		match item.kind:
			"gold":
				gold += item.value
			"xp":
				xp += item.value
			"heal", "herb":
				heal(item.value)
			"relic":
				pending_reward += 1
		loot.remove_at(i)


func xp_goal() -> int:
	return 12 + level * 8 + floori(pow(level, 1.44) * 2.4)


func offer_reward() -> void:
	if pending_reward > 0:
		pending_reward -= 1
	else:
		xp -= xp_goal()
		level += 1
	var pool: Array[int] = []
	for id in Catalog.SKILLS.size():
		if arsenal.levels.get(id, 0) < 5:
			pool.append(id)
	pool.shuffle()
	var options: Array = pool.slice(0, 3)
	for fallback in [-1, -2, -3]:
		if options.size() < 3:
			options.append(fallback)
	paused = true
	choices_offered.emit(options)


func accept_reward(id: int) -> void:
	if id >= 0:
		arsenal.upgrade(id)
		if arsenal.levels[id] == 5:
			announce("각성 · " + Catalog.SKILLS[id][2], 3.5)
	elif id == -1:
		heal(32.0)
	elif id == -2:
		gold += 35
	else:
		buff_until = elapsed + 30.0
	paused = false


func announce(message: String, seconds: float) -> void:
	notice = message
	notice_until = elapsed + seconds


func end_run(victory: bool) -> void:
	if ended:
		return
	ended = true
	painter.queue_redraw()
	finished.emit(victory)
