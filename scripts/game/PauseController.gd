extends Node
class_name PauseController
## T-48: AoE II-like pause (Esc/P) + game speed 1× / 1.5× / 2×.


const SPEEDS: Array[float] = [1.0, 1.5, 2.0]
const SPEED_LABELS: Array[String] = ["1×", "1.5×", "2×"]

signal speed_changed(scale: float)
signal pause_changed(paused: bool)

var _speed_idx: int = 0 ## default 1×
var _user_paused: bool = false
var _overlay: CanvasLayer
var _speed_btn: Button


func _ready() -> void:
	add_to_group("pause_controller")
	process_mode = Node.PROCESS_MODE_ALWAYS
	_speed_idx = 0
	if not BalanceSim.active:
		Engine.time_scale = SPEEDS[_speed_idx]
	call_deferred("_setup_speed_button")


func _exit_tree() -> void:
	if not BalanceSim.active:
		Engine.time_scale = 1.0
	if get_tree() and _user_paused and not _match_ended():
		get_tree().paused = false


func is_user_paused() -> bool:
	return _user_paused


func current_speed() -> float:
	return SPEEDS[_speed_idx]


func speed_label() -> String:
	return SPEED_LABELS[_speed_idx]


func set_speed_index(idx: int) -> void:
	if BalanceSim.active:
		return
	_speed_idx = clampi(idx, 0, SPEEDS.size() - 1)
	Engine.time_scale = SPEEDS[_speed_idx]
	_refresh_speed_button()
	speed_changed.emit(SPEEDS[_speed_idx])


func cycle_speed() -> void:
	set_speed_index((_speed_idx + 1) % SPEEDS.size())


func bump_speed(delta_steps: int) -> void:
	set_speed_index(_speed_idx + delta_steps)


func toggle_pause() -> void:
	if BalanceSim.active or _match_ended():
		return
	if _user_paused:
		resume()
	else:
		pause_game()


func pause_game() -> void:
	if BalanceSim.active or _match_ended() or _user_paused:
		return
	_user_paused = true
	get_tree().paused = true
	_show_overlay()
	pause_changed.emit(true)


func resume() -> void:
	if not _user_paused:
		return
	_user_paused = false
	_hide_overlay()
	if not _match_ended():
		get_tree().paused = false
	pause_changed.emit(false)


func _unhandled_input(event: InputEvent) -> void:
	if BalanceSim.active:
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var key := event as InputEventKey
	var code := key.keycode
	if code == KEY_NONE:
		code = key.physical_keycode

	if code == KEY_ESCAPE or code == KEY_P:
		# Esc while placing cancels placement first (no pause).
		if code == KEY_ESCAPE and not _user_paused:
			var placer := get_tree().get_first_node_in_group("building_placer") as BuildingPlacer
			if placer and placer.placing_type != "":
				placer.cancel()
				get_viewport().set_input_as_handled()
				return
		toggle_pause()
		get_viewport().set_input_as_handled()
		return

	if _match_ended():
		return

	if code == KEY_EQUAL or code == KEY_KP_ADD or code == KEY_PLUS:
		bump_speed(1)
		get_viewport().set_input_as_handled()
	elif code == KEY_MINUS or code == KEY_KP_SUBTRACT:
		bump_speed(-1)
		get_viewport().set_input_as_handled()


func _match_ended() -> bool:
	var victory := get_tree().get_first_node_in_group("victory_controller") as VictoryController
	return victory != null and victory.ended


func _setup_speed_button() -> void:
	var ui := get_parent().get_node_or_null("UI") as CanvasLayer
	if ui == null:
		return
	var existing := ui.get_node_or_null("SpeedButton") as Button
	if existing:
		_speed_btn = existing
	else:
		_speed_btn = Button.new()
		_speed_btn.name = "SpeedButton"
		_speed_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		_speed_btn.anchor_left = 1.0
		_speed_btn.anchor_right = 1.0
		_speed_btn.offset_left = -128.0
		_speed_btn.offset_top = 8.0
		_speed_btn.offset_right = -8.0
		_speed_btn.offset_bottom = 40.0
		_speed_btn.focus_mode = Control.FOCUS_NONE
		_speed_btn.process_mode = Node.PROCESS_MODE_ALWAYS
		ui.add_child(_speed_btn)
	if not _speed_btn.pressed.is_connected(_on_speed_pressed):
		_speed_btn.pressed.connect(_on_speed_pressed)
	_refresh_speed_button()


func _on_speed_pressed() -> void:
	if _match_ended():
		return
	cycle_speed()


func _refresh_speed_button() -> void:
	if _speed_btn and is_instance_valid(_speed_btn):
		_speed_btn.text = "Rychlost %s" % SPEED_LABELS[_speed_idx]
		_speed_btn.tooltip_text = "Rychlost hry (+/−): 1× / 1.5× / 2×"


func _show_overlay() -> void:
	if _overlay and is_instance_valid(_overlay):
		_overlay.visible = true
		return
	_overlay = CanvasLayer.new()
	_overlay.name = "PauseOverlay"
	_overlay.layer = 90
	_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	var root := get_tree().current_scene
	if root:
		root.add_child(_overlay)
	else:
		add_child(_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.5)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.add_child(dim)

	var panel := PanelContainer.new()
	panel.name = "PausePanel"
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -160.0
	panel.offset_top = -100.0
	panel.offset_right = 160.0
	panel.offset_bottom = 100.0
	_overlay.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)

	var title := Label.new()
	title.name = "PauseTitle"
	title.text = "Pauza"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	vbox.add_child(title)

	var cont := Button.new()
	cont.name = "ContinueButton"
	cont.text = "Pokračovat"
	cont.custom_minimum_size = Vector2(180, 36)
	cont.pressed.connect(resume)
	vbox.add_child(cont)

	var menu := Button.new()
	menu.name = "MenuButton"
	menu.text = "Hlavní menu"
	menu.custom_minimum_size = Vector2(180, 36)
	menu.pressed.connect(_on_menu_pressed)
	vbox.add_child(menu)


func _hide_overlay() -> void:
	if _overlay and is_instance_valid(_overlay):
		_overlay.queue_free()
	_overlay = null


func _on_menu_pressed() -> void:
	_user_paused = false
	_hide_overlay()
	Engine.time_scale = 1.0
	_speed_idx = 0
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")


func get_overlay() -> CanvasLayer:
	return _overlay


func reset_for_test() -> void:
	_user_paused = false
	_hide_overlay()
	_speed_idx = 0
	if not BalanceSim.active:
		Engine.time_scale = 1.0
	if get_tree():
		get_tree().paused = false
	_refresh_speed_button()
