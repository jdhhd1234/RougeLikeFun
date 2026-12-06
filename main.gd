extends Node2D

const Catalog = preload("res://game/catalog.gd")
const Arena = preload("res://game/arena.gd")
const Battlefield = preload("res://game/battlefield.gd")
const INK := Color("#121018")
const PANEL := Color("#211c26")
const EDGE := Color("#514046")
const GOLD := Color("#efbf75")
const TEXT := Color("#f3e4d4")
const MUTED := Color("#bca9ad")
const RED := Color("#ba525d")
const BLUE := Color("#72b4da")
const SAVE_FILE := "user://sanctuary.cfg"

var screen := "menu"
var hero := 0
var stage := 0
var wallet := 0
var victories := [false, false]
var upgrades: Array[int] = [0, 0, 0, 0]
var save_failed := false
var arena: Arena
var ui: Control
var menu_field: Battlefield
var theme_set: Theme
var time_label: Label
var run_label: Label
var notice_label: Label
var shrine_label: Label
var health_bar: ProgressBar
var hp_label: Label
var xp_bar: ProgressBar
var skill_strip: HBoxContainer
var skill_state := ""
var boss_panel: VBoxContainer
var boss_bar: ProgressBar
var modal: PanelContainer
var current_choices: Array = []


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	make_theme()
	read_save()
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.theme = theme_set
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	show_menu()


func _draw() -> void:
	if screen == "battle":
		return
	draw_rect(Rect2(Vector2.ZERO, Arena.VIEW), INK)
	if menu_field:
		draw_texture_rect(menu_field.chunks[Vector2i.ZERO].floor, Rect2(0, -140, 1152, 840), false, Color("#595360"))
	for i in 16:
		draw_rect(Rect2(i * 72, 0, 72, 720), Color(0.061, 0.043, 0.075, 0.91 - i * 0.008))
	draw_line(Vector2(44, 89), Vector2(1108, 89), Color("#6e5248"), 1.0)
	draw_line(Vector2(44, 663), Vector2(1108, 663), Color("#6e5248"), 1.0)


func make_theme() -> void:
	theme_set = Theme.new()
	var korean := SystemFont.new()
	korean.font_names = PackedStringArray(["Malgun Gothic", "Apple SD Gothic Neo", "Noto Sans CJK KR", "NanumGothic"])
	korean.font_weight = 550
	theme_set.default_font = korean
	theme_set.default_font_size = 16
	theme_set.set_color("font_color", "Label", TEXT)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var fill := PANEL
		var border := EDGE
		if state == "hover":
			fill = Color("#3b2b30")
			border = GOLD
		elif state == "pressed":
			fill = Color("#523632")
			border = GOLD
		elif state == "disabled":
			fill = Color("#1a1620")
		var style := box(fill, border, 12)
		if state == "focus":
			style = box(Color.TRANSPARENT, GOLD)
		theme_set.set_stylebox(state, "Button", style)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		theme_set.set_color(state, "Button", TEXT)
	theme_set.set_color("font_disabled_color", "Button", Color("#827078"))
	theme_set.set_stylebox("panel", "PanelContainer", box(PANEL, EDGE, 14))


func box(fill: Color, border: Color, padding: int = 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_content_margin(side, padding)
	return style


func clear_ui() -> void:
	for child in ui.get_children():
		ui.remove_child(child)
		child.queue_free()
	modal = null
	current_choices.clear()


func label(parent: Node, text: String, font_size: int = 16, color: Color = TEXT, centered: bool = false) -> Label:
	var result := Label.new()
	result.text = text
	result.add_theme_font_size_override("font_size", font_size)
	result.add_theme_color_override("font_color", color)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if centered:
		result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(result)
	return result


func button(parent: Node, caption: String, action: Callable, size: Vector2 = Vector2(150, 44)) -> Button:
	var result := Button.new()
	result.text = caption
	result.custom_minimum_size = size
	result.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	result.pressed.connect(action)
	parent.add_child(result)
	return result


func place(control: Control, pos: Vector2, size: Vector2 = Vector2.ZERO) -> void:
	control.position = pos
	if size != Vector2.ZERO:
		control.size = size


func column(parent: Node, gap: int = 8) -> VBoxContainer:
	var result := VBoxContainer.new()
	result.add_theme_constant_override("separation", gap)
	parent.add_child(result)
	return result


func row(parent: Node, gap: int = 8) -> HBoxContainer:
	var result := HBoxContainer.new()
	result.add_theme_constant_override("separation", gap)
	parent.add_child(result)
	return result


func texture(parent: Node, image: Texture2D, size: Vector2) -> TextureRect:
	var result := TextureRect.new()
	result.texture = image
	result.custom_minimum_size = size
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(result)
	return result


func show_shell(page: String) -> void:
	screen = page
	clear_ui()
	if ClassDB.class_exists(Battlefield.WORLD) and (not menu_field or menu_field.stage != stage):
		menu_field = Battlefield.new(stage, 163)
	queue_redraw()
	place(label(ui, "ASHEN CRUSADE   /   SURVIVORS", 16, GOLD), Vector2(46, 35))
	place(label(ui, "보유 금화  %s" % wallet, 17, GOLD, true), Vector2(893, 32), Vector2(210, 33))
	var footer := "이동  WASD / 방향키     ·     자동 공격     ·     일시정지  ESC"
	if save_failed:
		footer = "성소 진행을 저장할 수 없습니다. 이번 실행 중에는 진행이 유지됩니다."
	place(label(ui, footer, 15, MUTED), Vector2(46, 676))


func show_menu() -> void:
	show_shell("menu")
	place(label(ui, "잿빛 성전의 생존자들", 45), Vector2(44, 102))
	place(label(ui, "붉은 부패에 잠식된 발렌시아. 망자의 군세를 뚫고 10분 후 나타나는 보스를 처단하세요.", 16, MUTED), Vector2(48, 167))
	place(label(ui, "생존자 선택", 20, GOLD), Vector2(46, 215))
	var heroes := row(ui, 12)
	place(heroes, Vector2(46, 250))
	for i in Catalog.HEROES.size():
		var data: Array = Catalog.HEROES[i]
		var select_hero := func() -> void:
			hero = i
			show_menu()
		var card := button(heroes, "", select_hero, Vector2(345, 156))
		highlight(card, i == hero)
		place(texture(card, Catalog.sprite("characters", data[3]), Vector2(86, 86)), Vector2(12, 33))
		var text_col := column(card, 5)
		text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		place(text_col, Vector2(106, 13))
		label(text_col, data[1], 14, MUTED)
		label(text_col, data[0], 25)
		label(text_col, data[2], 14, GOLD)
		label(text_col, "체력 %d  ·  이동 %d" % [data[4], data[5]], 14, MUTED)
		label(text_col, Catalog.SKILLS[data[7]][0], 14)
	place(label(ui, "전장 선택", 20, GOLD), Vector2(46, 426))
	var stages := row(ui, 12)
	place(stages, Vector2(46, 462))
	for i in Catalog.STAGES.size():
		var data: Array = Catalog.STAGES[i]
		var select_stage := func() -> void:
			stage = i
			show_menu()
		var card := button(stages, "", select_stage, Vector2(523, 98))
		highlight(card, i == stage)
		var tile := AtlasTexture.new()
		tile.atlas = Catalog.sprite("maps", data[3])
		var tile_index := 6
		if i == 0:
			tile_index = 5
		tile.region = Catalog.tile(tile_index, 4)
		place(texture(card, tile, Vector2(64, 64)), Vector2(17, 16))
		var text_col := column(card, 3)
		text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		place(text_col, Vector2(94, 13))
		label(text_col, data[0], 22)
		var description := "%s  ·  %s" % [data[1], data[2]]
		if victories[i]:
			description += "  ·  정화 완료"
		label(text_col, description, 15, MUTED)
	var sanctuary := button(ui, "성소", show_sanctuary, Vector2(175, 54))
	place(sanctuary, Vector2(46, 589))
	var start := button(ui, "출정  ↗", begin_run, Vector2(236, 54))
	start.add_theme_font_size_override("font_size", 21)
	highlight(start, true)
	place(start, Vector2(868, 589))


func highlight(target: Button, selected: bool) -> void:
	if selected:
		target.add_theme_stylebox_override("normal", box(Color("#3b2b2c"), GOLD, 12))


func show_sanctuary() -> void:
	show_shell("sanctuary")
	place(label(ui, "성소", 45), Vector2(46, 109))
	place(label(ui, "전장에서 가져온 금화로 다음 출정의 기본 능력을 강화하세요.", 17, MUTED), Vector2(49, 169))
	for i in upgrades.size():
		var card := PanelContainer.new()
		ui.add_child(card)
		place(card, Vector2(46 + (i % 2) * 535, 224 + floori(i / 2.0) * 153), Vector2(523, 140))
		var body := column(card, 4)
		label(body, Catalog.UPGRADES[i][0] + "  %d / 5" % upgrades[i], 22, GOLD)
		label(body, Catalog.UPGRADES[i][1], 15, MUTED)
		var cost := upgrade_cost(i)
		var buy_text := "최대 레벨"
		if upgrades[i] < 5:
			buy_text = "%d 금화로 강화" % cost
		var buy := button(body, buy_text, purchase.bind(i), Vector2(160, 39))
		buy.disabled = upgrades[i] >= 5 or wallet < cost
	place(button(ui, "출정 준비로 돌아가기", show_menu, Vector2(212, 49)), Vector2(46, 589))


func upgrade_cost(id: int) -> int:
	return 30 + upgrades[id] * 25


func purchase(id: int) -> void:
	if upgrades[id] >= 5 or wallet < upgrade_cost(id):
		return
	wallet -= upgrade_cost(id)
	upgrades[id] += 1
	write_save()
	show_sanctuary()


func read_save() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_FILE) != OK:
		return
	wallet = maxi(0, int(config.get_value("sanctuary", "gold", 0)))
	for i in upgrades.size():
		upgrades[i] = clampi(int(config.get_value("sanctuary", "upgrade_%d" % i, 0)), 0, 5)
	for i in victories.size():
		victories[i] = bool(config.get_value("campaign", "stage_%d" % i, false))


func write_save() -> void:
	var config := ConfigFile.new()
	config.set_value("sanctuary", "gold", wallet)
	for i in upgrades.size():
		config.set_value("sanctuary", "upgrade_%d" % i, upgrades[i])
	for i in victories.size():
		config.set_value("campaign", "stage_%d" % i, victories[i])
	save_failed = config.save(SAVE_FILE) != OK


func begin_run() -> void:
	if not ClassDB.class_exists(Battlefield.WORLD):
		var group := overlay("원정을 시작할 수 없습니다", "월드 생성 모듈을 불러오지 못했습니다.", Rect2(326, 236, 500, 240))
		button(group, "닫기", dismiss_overlay)
		return
	if is_instance_valid(arena):
		remove_child(arena)
		arena.queue_free()
	arena = Arena.new()
	arena.configure(hero, stage, upgrades.duplicate())
	arena.choices_offered.connect(show_reward)
	arena.finished.connect(show_result)
	add_child(arena)
	screen = "battle"
	queue_redraw()
	show_hud()


func bar(parent: Node, color: Color, size: Vector2) -> ProgressBar:
	var result := ProgressBar.new()
	parent.add_child(result)
	result.custom_minimum_size = size
	result.show_percentage = false
	result.max_value = 1.0
	result.step = 0.0
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.add_theme_stylebox_override("background", box(Color("#201723"), Color("#594751")))
	result.add_theme_stylebox_override("fill", box(color, color))
	return result


func show_hud() -> void:
	clear_ui()
	var health := column(ui, 3)
	place(health, Vector2(23, 18))
	label(health, Catalog.HEROES[hero][0], 19)
	health_bar = bar(health, RED, Vector2(235, 13))
	hp_label = label(health, "", 14, TEXT)
	xp_bar = bar(ui, BLUE, Vector2(1106, 9))
	place(xp_bar, Vector2(23, 698))
	skill_strip = row(ui, 5)
	place(skill_strip, Vector2(23, 641))
	skill_state = ""
	time_label = label(ui, "", 36, GOLD, true)
	place(time_label, Vector2(396, 12), Vector2(360, 54))
	run_label = label(ui, "", 15, TEXT, true)
	place(run_label, Vector2(376, 69), Vector2(400, 24))
	place(button(ui, "일시정지   ESC", toggle_pause, Vector2(132, 39)), Vector2(997, 21))
	boss_panel = column(ui, 3)
	place(boss_panel, Vector2(371, 102))
	label(boss_panel, Catalog.STAGES[stage][4], 17, TEXT, true)
	boss_bar = bar(boss_panel, RED, Vector2(410, 10))
	boss_panel.hide()
	notice_label = label(ui, "", 21, GOLD, true)
	place(notice_label, Vector2(226, 157), Vector2(700, 34))
	shrine_label = label(ui, "", 16, GOLD)
	place(shrine_label, Vector2(23, 102), Vector2(220, 28))


func _process(_delta: float) -> void:
	if screen != "battle" or not is_instance_valid(arena):
		return
	if not is_instance_valid(health_bar):
		return
	var seconds := floori(arena.elapsed)
	time_label.text = "%02d:%02d" % [floori(seconds / 60.0), seconds % 60]
	run_label.text = "웨이브 %d   ·   처치 %d   ·   금화 %d" % [arena.current_wave + 1, arena.kills, arena.gold]
	health_bar.value = arena.hp / arena.max_hp
	hp_label.text = "%d / %d HP    ·    레벨 %d" % [ceili(arena.hp), arena.max_hp, arena.level]
	xp_bar.value = float(arena.xp) / arena.xp_goal()
	notice_label.text = ""
	if arena.elapsed < arena.notice_until:
		notice_label.text = arena.notice
	boss_panel.visible = not arena.boss.is_empty() and not arena.ended
	if boss_panel.visible:
		boss_bar.value = arena.boss.hp / arena.boss.max_hp
	shrine_label.text = ""
	if not arena.shrine.is_empty():
		var offset: Vector2 = arena.shrine.pos - arena.player
		var compass := ["→", "↘", "↓", "↙", "←", "↖", "↑", "↗"]
		shrine_label.text = "%s 성소  %.1f / 10초" % [compass[posmod(roundi(offset.angle() / (PI / 4.0)), 8)], arena.shrine_progress]
	if arena.elapsed < arena.buff_until:
		shrine_label.text = "축복  %d초" % ceili(arena.buff_until - arena.elapsed)
	var signature := str(arena.arsenal.levels)
	if signature != skill_state:
		refresh_skill_strip()
		skill_state = signature


func refresh_skill_strip() -> void:
	for widget in skill_strip.get_children():
		skill_strip.remove_child(widget)
		widget.queue_free()
	for id in arena.arsenal.levels:
		var rank: int = arena.arsenal.levels[id]
		var card := PanelContainer.new()
		card.tooltip_text = Catalog.SKILLS[id][0]
		if rank >= 5:
			card.tooltip_text = Catalog.SKILLS[id][2]
		var border := EDGE
		var rank_text := "Lv.%d" % rank
		if rank == 5:
			border = GOLD
			rank_text = "각성"
		card.add_theme_stylebox_override("panel", box(INK, border, 4))
		skill_strip.add_child(card)
		var group := column(card, 0)
		texture(group, Catalog.icon(id), Vector2(32, 27))
		label(group, rank_text, 12, GOLD, true)


func overlay(title: String, subtitle: String, bounds: Rect2) -> VBoxContainer:
	var cover := ColorRect.new()
	cover.name = "Cover"
	cover.color = Color("#110d19c9")
	ui.add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal = PanelContainer.new()
	cover.add_child(modal)
	modal.add_theme_stylebox_override("panel", box(Color("#1d1722"), Color("#a67c5f"), 24))
	place(modal, bounds.position, bounds.size)
	var group := column(modal, 10)
	label(group, title, 31, TEXT, true)
	label(group, subtitle, 15, MUTED, true)
	return group


func dismiss_overlay() -> void:
	if not is_instance_valid(modal):
		return
	var cover := modal.get_parent()
	ui.remove_child(cover)
	cover.queue_free()
	modal = null


func show_reward(ids: Array) -> void:
	current_choices = ids
	var group := overlay("성장의 순간", "스킬을 선택하세요   ·   1 / 2 / 3", Rect2(129, 188, 894, 332))
	var choices := row(group, 10)
	for index in ids.size():
		var id: int = ids[index]
		var card := button(choices, "", choose.bind(index), Vector2(275, 202))
		var text_col := column(card, 5)
		text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		place(text_col, Vector2(13, 14), Vector2(249, 174))
		if id >= 0:
			var rank: int = arena.arsenal.levels.get(id, 0) + 1
			texture(text_col, Catalog.icon(id), Vector2(48, 48))
			var rank_text := "레벨 %d" % rank
			var skill_name: String = Catalog.SKILLS[id][0]
			var detail: String
			if rank == 5:
				rank_text = "각성"
				skill_name = Catalog.SKILLS[id][2]
				detail = Catalog.SKILLS[id][3]
			elif rank == 1:
				rank_text = "새 스킬"
				detail = Catalog.SKILLS[id][1]
			else:
				detail = Catalog.GROWTH[id]
			label(text_col, "%d   /   %s" % [index + 1, rank_text], 14, GOLD, true)
			label(text_col, skill_name, 18, TEXT, true)
			label(text_col, detail, 15, MUTED, true).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		else:
			label(text_col, "%d   /   전리품" % (index + 1), 15, GOLD, true)
			label(text_col, ["응급 치료", "금화 주머니", "성소의 축복"][-id - 1], 21, TEXT, true)
			label(text_col, ["체력 32 회복", "금화 35 획득", "30초간 공격력 +50%"][-id - 1], 15, MUTED, true)


func choose(index: int) -> void:
	if index >= current_choices.size():
		return
	var id: int = current_choices[index]
	current_choices.clear()
	dismiss_overlay()
	arena.accept_reward(id)


func toggle_pause() -> void:
	if screen != "battle" or arena.ended or not current_choices.is_empty():
		return
	if arena.paused:
		dismiss_overlay()
		arena.paused = false
		return
	arena.paused = true
	var group := overlay("일시정지", "이동  WASD / 방향키   ·   공격은 자동으로 발동", Rect2(350, 190, 452, 297))
	button(group, "계속하기", toggle_pause)
	var finish_run := func() -> void:
		dismiss_overlay()
		arena.end_run(false)
	button(group, "원정 종료 및 금화 정산", finish_run)
	button(group, "출정 준비로 돌아가기", return_to_menu)


func show_result(won: bool) -> void:
	dismiss_overlay()
	wallet += arena.gold
	if won:
		victories[stage] = true
	write_save()
	var seconds := floori(arena.elapsed)
	var title := "원정 종료"
	if won:
		title = "전장 정화 완료"
	var group := overlay(title, Catalog.STAGES[stage][0], Rect2(323, 159, 506, 396))
	label(group, "%02d:%02d 생존   ·   %d 처치   ·   레벨 %d" % [floori(seconds / 60.0), seconds % 60, arena.kills, arena.level], 18, TEXT, true)
	label(group, "획득 금화  +%d   /   보유 금화  %d" % [arena.gold, wallet], 17, GOLD, true)
	if save_failed:
		label(group, "이번 실행에만 금화가 유지됩니다.", 14, RED, true)
	button(group, "다시 출정", begin_run)
	var go_to_sanctuary := func() -> void:
		leave_arena()
		show_sanctuary()
	button(group, "성소로 이동", go_to_sanctuary)
	button(group, "출정 준비", return_to_menu)


func leave_arena() -> void:
	if is_instance_valid(arena):
		remove_child(arena)
		arena.queue_free()
		arena = null


func return_to_menu() -> void:
	if is_instance_valid(arena) and not arena.ended:
		arena.end_run(false)
	leave_arena()
	show_menu()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if screen == "battle":
		if event.keycode == KEY_ESCAPE:
			toggle_pause()
			get_viewport().set_input_as_handled()
		elif event.keycode in [KEY_1, KEY_2, KEY_3] and not current_choices.is_empty():
			choose(event.keycode - KEY_1)
			get_viewport().set_input_as_handled()
	elif screen == "sanctuary" and event.keycode == KEY_ESCAPE:
		show_menu()
	elif screen == "menu" and event.keycode == KEY_ENTER:
		begin_run()
