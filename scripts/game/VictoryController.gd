extends Node
class_name VictoryController
## Win: enemy Radnice down + no enemy units. Loss: player Radnice down + no player units.

signal match_ended(player_won: bool)

var ended: bool = false
var player_won: bool = false
var _enemy_hall_down: bool = false
var _player_hall_down: bool = false
var _match_start_msec: int = 0
var _overlay: CanvasLayer
var _title_label: Label
var _time_label: Label
var _stats_panel: Control
var _end_panel: PanelContainer


func _ready() -> void:
	add_to_group("victory_controller")
	_match_start_msec = Time.get_ticks_msec()
	process_mode = Node.PROCESS_MODE_ALWAYS
	StatsTracker.reset()
	call_deferred("_connect_halls")


func _process(_delta: float) -> void:
	if ended:
		return
	if _enemy_hall_down and _no_units_in_group("enemy_units"):
		_end_match(true)
	elif _player_hall_down and _no_units_in_group("player_units"):
		_end_match(false)


func _connect_halls() -> void:
	for hall in get_tree().get_nodes_in_group("town_halls"):
		_watch_hall(hall)


func watch_new_hall(hall: DropOff) -> void:
	_watch_hall(hall)


func _watch_hall(hall: Variant) -> void:
	if hall == null or not is_instance_valid(hall):
		return
	if hall is DropOff and not (hall as DropOff).destroyed.is_connected(_on_hall_destroyed):
		(hall as DropOff).destroyed.connect(_on_hall_destroyed)


func _on_hall_destroyed(hall: DropOff) -> void:
	if hall.team != 0:
		_enemy_hall_down = true
		print("[VICTORY] enemy Radnice destroyed — waiting for remaining units")
		## Balance sim: win = destroy TC (do not wait for unit wipe).
		if BalanceSim.active:
			_end_match(true)
	else:
		_player_hall_down = true
		print("[DEFEAT] player Radnice destroyed — waiting for remaining units")
		if BalanceSim.active:
			_end_match(false)


func _no_units_in_group(group: String) -> bool:
	for n in get_tree().get_nodes_in_group(group):
		if is_instance_valid(n):
			return false
	return true


func match_elapsed_sec() -> float:
	return float(Time.get_ticks_msec() - _match_start_msec) / 1000.0


func force_check() -> void:
	## Headless / screenshot helper.
	_process(0.0)


func _end_match(won: bool) -> void:
	if ended:
		return
	ended = true
	player_won = won
	var secs := match_elapsed_sec()
	if won:
		print("[VICTORY] player wins after %.1fs" % secs)
		AudioManager.play_sfx("victory")
		if not BalanceSim.active:
			NotificationManager.show_message("Vítězství!")
	else:
		print("[DEFEAT] player loses after %.1fs" % secs)
		AudioManager.play_sfx("defeat")
		if not BalanceSim.active:
			NotificationManager.show_message("Porážka!")
	if BalanceSim.active:
		# Sim: no overlay / pause — BalanceSim advances the suite.
		match_ended.emit(won)
		return
	_show_overlay(won, secs)
	get_tree().paused = true
	match_ended.emit(won)


func _show_overlay(won: bool, secs: float) -> void:
	if _overlay and is_instance_valid(_overlay):
		_overlay.queue_free()
	_overlay = CanvasLayer.new()
	_overlay.name = "MatchEndOverlay"
	_overlay.layer = 100
	_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	var root := get_tree().current_scene
	if root:
		root.add_child(_overlay)
	else:
		add_child(_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.add_child(dim)

	_end_panel = PanelContainer.new()
	_end_panel.name = "EndPanel"
	_end_panel.set_anchors_preset(Control.PRESET_CENTER)
	_end_panel.offset_left = -240.0
	_end_panel.offset_top = -150.0
	_end_panel.offset_right = 240.0
	_end_panel.offset_bottom = 150.0
	_overlay.add_child(_end_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	_end_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	_title_label = Label.new()
	_title_label.name = "EndTitle"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.text = "Vítězství!" if won else "Porážka"
	_title_label.add_theme_font_size_override("font_size", 28)
	vbox.add_child(_title_label)

	_time_label = Label.new()
	_time_label.name = "EndTime"
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time_label.text = "Čas: %s" % _format_time(secs)
	vbox.add_child(_time_label)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(row)

	var stats_btn := Button.new()
	stats_btn.name = "StatsButton"
	stats_btn.text = "Statistiky"
	stats_btn.custom_minimum_size = Vector2(120, 36)
	stats_btn.pressed.connect(_on_stats_pressed)
	row.add_child(stats_btn)

	var again := Button.new()
	again.name = "AgainButton"
	again.text = "Znovu"
	again.custom_minimum_size = Vector2(120, 36)
	again.pressed.connect(_on_again_pressed)
	row.add_child(again)

	var menu := Button.new()
	menu.name = "MenuButton"
	menu.text = "Hlavní menu"
	menu.custom_minimum_size = Vector2(120, 36)
	menu.pressed.connect(_on_menu_pressed)
	row.add_child(menu)

	_stats_panel = null


func show_stats_panel() -> void:
	if _overlay == null or not is_instance_valid(_overlay):
		return
	if _stats_panel and is_instance_valid(_stats_panel):
		_stats_panel.visible = true
		if _end_panel:
			_end_panel.visible = false
		return
	_build_stats_panel()
	if _end_panel:
		_end_panel.visible = false


func _on_stats_pressed() -> void:
	show_stats_panel()


func _on_stats_back() -> void:
	if _stats_panel and is_instance_valid(_stats_panel):
		_stats_panel.visible = false
	if _end_panel and is_instance_valid(_end_panel):
		_end_panel.visible = true


func _build_stats_panel() -> void:
	_stats_panel = PanelContainer.new()
	_stats_panel.name = "StatsPanel"
	_stats_panel.set_anchors_preset(Control.PRESET_CENTER)
	_stats_panel.offset_left = -340.0
	_stats_panel.offset_top = -280.0
	_stats_panel.offset_right = 340.0
	_stats_panel.offset_bottom = 280.0
	_overlay.add_child(_stats_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_bottom", 12)
	_stats_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	margin.add_child(vbox)

	var title := Label.new()
	title.name = "StatsTitle"
	title.text = "Statistiky"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	vbox.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.name = "StatsScroll"
	scroll.custom_minimum_size = Vector2(640, 440)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	var grid := GridContainer.new()
	grid.name = "StatsGrid"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 3)
	scroll.add_child(grid)

	_add_stats_cell(grid, "", true)
	_add_stats_cell(grid, "Hráč", true)
	_add_stats_cell(grid, "AI", true)

	_add_section(grid, "Vojsko")
	_add_row(grid, "Vycvičeno", "units_trained")
	_add_row(grid, "Zabito", "units_killed")
	_add_row(grid, "Ztraceno", "units_lost")
	_add_row(grid, "Konvertováno", "units_converted")

	_add_section(grid, "Ekonomika")
	_add_row(grid, "Nasbíráno J", "gathered_food")
	_add_row(grid, "Nasbíráno D", "gathered_wood")
	_add_row(grid, "Nasbíráno Z", "gathered_gold")
	_add_row(grid, "Nasbíráno K", "gathered_stone")
	_add_row(grid, "Max. vesničanů", "max_villagers")
	_add_row(grid, "Obchody trhu", "market_trades")

	_add_section(grid, "Technologie")
	_add_row_custom(grid, "Věk", str(StatsTracker.bag(0)["age"]), str(StatsTracker.bag(1)["age"]))
	_add_row_custom(grid, "Čas věku 2", StatsTracker.format_age_time(0, 2), StatsTracker.format_age_time(1, 2))
	_add_row_custom(grid, "Čas věku 3", StatsTracker.format_age_time(0, 3), StatsTracker.format_age_time(1, 3))
	_add_row_custom(grid, "Čas věku 4", StatsTracker.format_age_time(0, 4), StatsTracker.format_age_time(1, 4))
	_add_row(grid, "Výzkumy", "research_count")

	_add_section(grid, "Skóre")
	_add_row_custom(grid, "Vojenské", str(StatsTracker.military_score(0)), str(StatsTracker.military_score(1)))
	_add_row_custom(grid, "Ekonomické", str(StatsTracker.economy_score(0)), str(StatsTracker.economy_score(1)))
	_add_row_custom(grid, "Technologické", str(StatsTracker.tech_score(0)), str(StatsTracker.tech_score(1)))
	_add_row_custom(grid, "Celkem", str(StatsTracker.total_score(0)), str(StatsTracker.total_score(1)))

	var back := Button.new()
	back.name = "StatsBackButton"
	back.text = "Zpět"
	back.custom_minimum_size = Vector2(140, 34)
	back.pressed.connect(_on_stats_back)
	vbox.add_child(back)


func _add_section(grid: GridContainer, title: String) -> void:
	var lbl := Label.new()
	lbl.text = title
	lbl.add_theme_font_size_override("font_size", 15)
	grid.add_child(lbl)
	grid.add_child(Label.new())
	grid.add_child(Label.new())


func _add_row(grid: GridContainer, label: String, key: String) -> void:
	_add_row_custom(grid, label, str(StatsTracker.bag(0)[key]), str(StatsTracker.bag(1)[key]))


func _add_row_custom(grid: GridContainer, label: String, left: String, right: String) -> void:
	_add_stats_cell(grid, label, false)
	_add_stats_cell(grid, left, false)
	_add_stats_cell(grid, right, false)


func _add_stats_cell(grid: GridContainer, text: String, boldish: bool) -> void:
	var lbl := Label.new()
	lbl.text = text
	if boldish:
		lbl.add_theme_font_size_override("font_size", 14)
	grid.add_child(lbl)


func _format_time(secs: float) -> String:
	var total := int(floor(secs))
	var m := total / 60
	var s := total % 60
	return "%d:%02d" % [m, s]


func _on_again_pressed() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/map/Map.tscn")


func _on_menu_pressed() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")


func get_overlay() -> CanvasLayer:
	return _overlay


func reset_for_test() -> void:
	ended = false
	player_won = false
	_enemy_hall_down = false
	_player_hall_down = false
	_match_start_msec = Time.get_ticks_msec()
	StatsTracker.reset()
	if get_tree():
		get_tree().paused = false
	if _overlay and is_instance_valid(_overlay):
		_overlay.queue_free()
	_overlay = null
	_title_label = null
	_time_label = null
	_stats_panel = null
	_end_panel = null
	call_deferred("_connect_halls")
