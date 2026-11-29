extends PanelContainer
class_name CommandPanel
## Bottom-left command strip (AoE-like HUD). Context: villager builds / building trains.

const BUILD_BUTTONS := [
	{"id": "house", "name": "Dům"},
	{"id": "lumber_camp", "name": "Pila"},
	{"id": "mining_camp", "name": "Důlní tábor"},
	{"id": "mill", "name": "Mlýn"},
	{"id": "dock", "name": "Přístaviště"},
	{"id": "farm", "name": "Farma"},
	{"id": "barracks", "name": "Kasárna"},
	{"id": "palisade", "name": "Palisáda"},
	{"id": "stone_wall", "name": "Zeď"},
	{"id": "gate", "name": "Brána"},
	{"id": "watch_tower", "name": "Věž"},
	{"id": "archery_range", "name": "Střelnice"},
	{"id": "blacksmith", "name": "Kovárna"},
	{"id": "stable", "name": "Stáj"},
	{"id": "castle", "name": "Hrad"},
	{"id": "monastery", "name": "Klášter"},
	{"id": "market", "name": "Tržiště"},
	{"id": "university", "name": "Univerzita"},
	{"id": "siege_workshop", "name": "Obléhací dílna"},
]

@onready var age_label: Label = %AgeLabel
@onready var research_button: Button = %ResearchAgeButton
@onready var command_vbox: VBoxContainer = $CommandMargin/CommandVBox
@onready var train_row: HBoxContainer = $CommandMargin/CommandVBox/TrainRow
@onready var train_soldier: Button = $CommandMargin/CommandVBox/TrainRow/TrainSoldier
@onready var train_spearman: Button = $CommandMargin/CommandVBox/TrainRow/TrainSpearman
@onready var train_archer: Button = $CommandMargin/CommandVBox/TrainRow/TrainArcher
@onready var train_villager: Button = $CommandMargin/CommandVBox/TrainRow/TrainVillager

var _formation_buttons: Dictionary = {} # kind -> Button
var _build_buttons: Dictionary = {} # building_id -> Button
var _tech_buttons: Dictionary = {} # tech_id -> Button
var _uni_tech_buttons: Dictionary = {} # tech_id -> Button
var _cavalry_buttons: Dictionary = {} # unit_id -> Button
var _siege_buttons: Dictionary = {} # unit_id -> Button
var _unique_button: Button
var _monk_button: Button
var _market_buttons: Dictionary = {} # "buy_wood" / "sell_food" → Button
var _farm_reseed_button: Button
var _fishing_boat_button: Button
var _ungarrison_button: Button
var _town_bell_button: Button
var _formation_row: HBoxContainer
var _build_scroll: ScrollContainer
var _build_row: GridContainer
var _tech_row: HBoxContainer
var _uni_tech_row: HBoxContainer
var _cavalry_row: HBoxContainer
var _siege_row: HBoxContainer
var _unique_row: HBoxContainer
var _monk_row: HBoxContainer
var _market_row: HBoxContainer
var _farm_reseed_row: HBoxContainer
var _dock_row: HBoxContainer
var _garrison_row: HBoxContainer
var _research_refresh_accum: float = 0.0
var _smith_connected: Blacksmith = null
var _uni_connected: University = null
var _garrison_connected: GarrisonController = null
var _bell_connected: DropOff = null
## Scene-authored insets; width locked, height grows only for a compact scroll viewport.
var _panel_left: float = 0.0
var _panel_top: float = 0.0
var _panel_bottom_inset: float = 0.0
var _panel_width: float = 0.0


func _ready() -> void:
	add_to_group("hud_command_panel")
	clip_contents = true
	_panel_left = offset_left
	_panel_top = offset_top
	_panel_bottom_inset = offset_bottom
	# T-36: slightly wider so full Zbrojnoš/Kopiník labels fit without clipping.
	_panel_width = maxf(offset_right - offset_left, 304.0)
	offset_right = _panel_left + _panel_width
	SelectionManager.selection_changed.connect(_on_context_changed)
	SelectionManager.building_selection_changed.connect(_on_building_changed)
	SelectionManager.formation_changed.connect(_refresh_formation_buttons)
	GameManager.age_changed.connect(_refresh_age_ui)
	GameManager.tech_researched.connect(_on_tech_researched)
	GameManager.resources_changed.connect(_refresh_all_tech_buttons)
	_ensure_formation_row()
	_ensure_build_row()
	_ensure_tech_row()
	_ensure_uni_tech_row()
	_polish_train_villager_button()
	_polish_train_military_buttons()
	_refresh_age_ui()
	_refresh_formation_buttons(SelectionManager.formation)
	_refresh_context_ui()


## T-33: full "Vesničan" label (was truncated "Vesn") + tooltip + width.
func _polish_train_villager_button() -> void:
	if train_villager == null:
		return
	train_villager.text = "Vesničan"
	train_villager.tooltip_text = "Vesničan — 50 J"
	train_villager.clip_text = false
	train_villager.custom_minimum_size.x = maxf(train_villager.custom_minimum_size.x, 88.0)


## T-36: full unit labels (was Zbroj/Kop/Luc) + cost tooltips; smaller font so text fits.
func _polish_train_military_buttons() -> void:
	_apply_train_label(
		train_soldier,
		"Zbrojnoš",
		"Zbrojnoš — %s" % CivData.format_cost(Barracks.UNIT_DEFS["soldier"]["cost"]),
		96.0
	)
	_apply_train_label(
		train_spearman,
		"Kopiník",
		"Kopiník — %s" % CivData.format_cost(Barracks.UNIT_DEFS["spearman"]["cost"]),
		88.0
	)
	_apply_train_label(
		train_archer,
		"Lučištník",
		"Lučištník — %s" % CivData.format_cost(ArcheryRange.UNIT_DEFS["archer"]["cost"]),
		96.0
	)


func _apply_train_label(btn: Button, label: String, tip: String, min_w: float) -> void:
	if btn == null:
		return
	btn.text = label
	btn.tooltip_text = tip
	btn.clip_text = false
	btn.add_theme_font_size_override("font_size", 12)
	btn.custom_minimum_size.x = maxf(btn.custom_minimum_size.x, min_w)


func _process(delta: float) -> void:
	_research_refresh_accum += delta
	if _research_refresh_accum < 0.2:
		return
	_research_refresh_accum = 0.0
	_refresh_research_button()
	_refresh_build_costs()
	_refresh_all_tech_buttons()
	_refresh_farm_reseed_button()
	_refresh_market_buttons()
	_annotate_production_hotkeys()
	# Keep SelectionInfo research timer fresh while research building selected.
	var sel := SelectionManager.selected_building
	if sel != null and is_instance_valid(sel) and (sel is Blacksmith or sel is University):
		SelectionManager.building_selection_changed.emit(sel)


func _on_context_changed(_units: Array) -> void:
	_refresh_context_ui()


func _on_building_changed(_building: Node) -> void:
	_connect_smith_signal(_building as Blacksmith)
	_connect_uni_signal(_building as University)
	_refresh_context_ui()


func _on_tech_researched(_team: int, _tech_id: String) -> void:
	_refresh_all_tech_buttons()


func _refresh_all_tech_buttons(_a = null, _b = null) -> void:
	_refresh_tech_buttons()
	_refresh_uni_tech_buttons()


func _ensure_formation_row() -> void:
	if command_vbox == null:
		return
	if command_vbox.has_node("FormationRow"):
		_formation_row = command_vbox.get_node_or_null("FormationRow") as HBoxContainer
		if _formation_row:
			for kind in [FormationData.LINE, FormationData.SCATTERED, FormationData.BOX]:
				_formation_buttons[kind] = _formation_row.get_node_or_null("Formation_%s" % kind) as Button
		return
	_formation_row = HBoxContainer.new()
	_formation_row.name = "FormationRow"
	_formation_row.add_theme_constant_override("separation", 6)
	var stop_i := command_vbox.get_node_or_null("StopButton")
	var insert_at := stop_i.get_index() + 1 if stop_i else command_vbox.get_child_count()
	command_vbox.add_child(_formation_row)
	command_vbox.move_child(_formation_row, insert_at)
	for kind in [FormationData.LINE, FormationData.SCATTERED, FormationData.BOX]:
		var btn := Button.new()
		btn.name = "Formation_%s" % kind
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.text = FormationData.display_name(kind)
		btn.pressed.connect(_on_formation_pressed.bind(kind))
		_formation_row.add_child(btn)
		_formation_buttons[kind] = btn


func _ensure_build_row() -> void:
	if command_vbox == null:
		return
	if command_vbox.has_node("BuildScroll"):
		_build_scroll = command_vbox.get_node_or_null("BuildScroll") as ScrollContainer
		_build_row = _build_scroll.get_node_or_null("BuildRow") as GridContainer if _build_scroll else null
		if _build_row:
			for def in BUILD_BUTTONS:
				var bid: String = def["id"]
				_build_buttons[bid] = _build_row.get_node_or_null("Build_%s" % bid) as Button
		return
	# AoE-style: grid inside a scroll viewport so the panel stays bottom-left compact.
	_build_scroll = ScrollContainer.new()
	_build_scroll.name = "BuildScroll"
	_build_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_build_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_build_scroll.visible = false
	_build_row = GridContainer.new()
	_build_row.name = "BuildRow"
	_build_row.columns = 4
	_build_row.add_theme_constant_override("h_separation", 4)
	_build_row.add_theme_constant_override("v_separation", 4)
	_build_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build_scroll.add_child(_build_row)
	_build_scroll.resized.connect(_fit_build_grid_width)
	# Insert before TrainRow.
	var train_i := train_row.get_index() if train_row else command_vbox.get_child_count()
	command_vbox.add_child(_build_scroll)
	command_vbox.move_child(_build_scroll, train_i)
	for def in BUILD_BUTTONS:
		var bid: String = def["id"]
		var btn := Button.new()
		btn.name = "Build_%s" % bid
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.clip_text = false
		btn.add_theme_font_size_override("font_size", 11)
		btn.pressed.connect(_on_build_pressed.bind(bid))
		_build_row.add_child(btn)
		_build_buttons[bid] = btn
	_refresh_build_costs()


func _fit_build_grid_width() -> void:
	if _build_scroll == null or _build_row == null:
		return
	var w := _build_scroll.size.x
	var vbar := _build_scroll.get_v_scroll_bar()
	if vbar and vbar.visible:
		w -= vbar.size.x
	_build_row.custom_minimum_size.x = maxf(w, 0.0)


## Lock scene width; size height from content with a compact scroll viewport for builds.
func _sync_panel_to_content() -> void:
	offset_left = _panel_left
	offset_right = _panel_left + _panel_width
	offset_bottom = _panel_bottom_inset
	if _build_scroll and _build_scroll.visible and _build_row and _build_row.get_child_count() > 0:
		var btn := _build_row.get_child(0) as Control
		var row_h := btn.get_combined_minimum_size().y if btn else 0.0
		var sep := float(_build_row.get_theme_constant("v_separation"))
		# ~3 visible rows; remaining buildings scroll (derived from button metrics).
		_build_scroll.custom_minimum_size = Vector2(0.0, row_h * 3.0 + sep * 2.0)
		var ms := get_combined_minimum_size()
		offset_top = _panel_bottom_inset - ms.y
	else:
		if _build_scroll:
			_build_scroll.custom_minimum_size = Vector2.ZERO
		offset_top = _panel_top


func _refresh_context_ui() -> void:
	var villager_sel := SelectionManager.has_selected_villager()
	if _build_scroll:
		_build_scroll.visible = villager_sel
	if _build_row:
		_build_row.visible = villager_sel
	if villager_sel:
		_refresh_build_costs()
	# Defer so GridContainer min-size includes freshly shown buttons.
	call_deferred("_sync_panel_to_content")

	var b := SelectionManager.selected_building
	# Guard before `is` — a queued-free building still holds a non-null ref and errors on `is`.
	var has_building := b != null and is_instance_valid(b)
	# T-33: formation (Řada/Rozptyl/Box) is unit-only — hide when a building is selected.
	_ensure_formation_row()
	if _formation_row:
		_formation_row.visible = not has_building and not SelectionManager.selected_units.is_empty()

	var is_smith := has_building and b is Blacksmith and (b as Blacksmith).is_complete
	var is_university := has_building and b is University and (b as University).is_complete
	var is_stable := has_building and b is Stable and (b as Stable).is_complete
	var is_siege := has_building and b is SiegeWorkshop and (b as SiegeWorkshop).is_complete
	var is_castle := has_building and b is Castle and (b as Castle).is_complete
	if _tech_row:
		_tech_row.visible = is_smith
	if is_smith:
		_refresh_tech_buttons()
	_ensure_uni_tech_row()
	if _uni_tech_row:
		_uni_tech_row.visible = is_university
	if is_university:
		_refresh_uni_tech_buttons()
	_ensure_cavalry_row()
	if _cavalry_row:
		_cavalry_row.visible = is_stable
	if is_stable:
		_refresh_cavalry_buttons()
	_ensure_siege_row()
	if _siege_row:
		_siege_row.visible = is_siege
	if is_siege:
		_refresh_siege_buttons()
	_ensure_unique_row()
	if _unique_row:
		_unique_row.visible = is_castle
	if is_castle:
		_refresh_unique_button()
	var is_monastery := has_building and b is Monastery and (b as Monastery).is_complete
	_ensure_monk_row()
	if _monk_row:
		_monk_row.visible = is_monastery
	if is_monastery:
		_refresh_monk_button()
	var is_market := has_building and b is Market and (b as Market).is_complete
	_ensure_market_row()
	if _market_row:
		_market_row.visible = is_market
	if is_market:
		_refresh_market_buttons()
	var is_farm := has_building and b is Farm and (b as Farm).is_complete
	_ensure_farm_reseed_row()
	if _farm_reseed_row:
		_farm_reseed_row.visible = is_farm
	if is_farm:
		_refresh_farm_reseed_button()
	var is_dock := has_building and b is Dock and (b as Dock).is_complete
	_ensure_dock_row()
	if _dock_row:
		_dock_row.visible = is_dock
	if is_dock:
		_refresh_dock_button()

	var is_garrison_host := has_building and GarrisonController.can_host(b)
	var is_hall := has_building and (b is DropOff or b.is_in_group("player_town_hall"))
	_ensure_garrison_row()
	_connect_garrison_signal(b if is_garrison_host else null)
	_connect_bell_signal(b as DropOff if is_hall else null)
	if _garrison_row:
		_garrison_row.visible = is_garrison_host
	if is_garrison_host:
		_refresh_garrison_buttons()

	var show_train := has_building and not is_smith and not is_university and not is_farm and not is_dock
	if train_row:
		train_row.visible = show_train
	if not show_train:
		return
	var is_barracks := b is Barracks
	var is_archery := b is ArcheryRange
	if train_villager:
		train_villager.visible = is_hall
		# Keep full label/tooltip even if scene was truncated.
		if is_hall:
			_polish_train_villager_button()
	if train_soldier:
		train_soldier.visible = is_barracks
	if train_spearman:
		train_spearman.visible = is_barracks
	if train_archer:
		train_archer.visible = is_archery
	if is_barracks or is_archery:
		_polish_train_military_buttons()
	# Hide generic train buttons when Stable/Siege/Castle/Monastery/Market selected.
	if is_stable or is_siege or is_castle or is_monastery or is_market:
		if train_villager:
			train_villager.visible = false
		if train_soldier:
			train_soldier.visible = false
		if train_spearman:
			train_spearman.visible = false
		if train_archer:
			train_archer.visible = false
	_annotate_production_hotkeys()


func _refresh_build_costs() -> void:
	for i in BUILD_BUTTONS.size():
		var def: Dictionary = BUILD_BUTTONS[i]
		var bid: String = def["id"]
		var btn: Button = _build_buttons.get(bid)
		if btn == null:
			continue
		var base: Dictionary = BuildingPlacer.COSTS.get(bid, {})
		var cost := GameManager.adjust_building_cost(base, 0)
		var cost_txt := CivData.format_cost(cost)
		var name_line := "%s" % def["name"]
		btn.text = "%s\n%s" % [GridHotkeys.annotate(name_line, i), cost_txt]
		var unlocked := GameManager.is_building_unlocked(bid)
		var prereq_ok := true
		if bid == "stable" or bid == "siege_workshop":
			var placer := get_tree().get_first_node_in_group("building_placer") as BuildingPlacer
			prereq_ok = placer != null and placer._prereq_met(bid)
		btn.disabled = not unlocked or not prereq_ok
		var hk := GridHotkeys.label_for_slot(i)
		var hk_tip := (" [%s]" % hk) if hk != "" else ""
		if not unlocked:
			var need_age := AgeData.building_unlock_age(bid)
			btn.tooltip_text = "Zamčeno do věku %s (%d)%s" % [AgeData.age_name(need_age), need_age, hk_tip]
		elif not prereq_ok:
			btn.tooltip_text = (
				("Vyžaduje dokončenou Univerzitu%s" % hk_tip) if bid == "siege_workshop"
				else ("Vyžaduje dokončenou Kasárnu%s" % hk_tip)
			)
		else:
			btn.tooltip_text = "Cena (civ): %s%s" % [cost_txt, hk_tip]


func _on_build_pressed(building_id: String) -> void:
	if not SelectionManager.has_selected_villager():
		NotificationManager.show_message("Vyber vesničana ke stavbě.")
		return
	var placer := get_tree().get_first_node_in_group("building_placer") as BuildingPlacer
	if placer:
		placer.begin_place(building_id)


func _on_formation_pressed(kind: String) -> void:
	SelectionManager.set_formation(kind)
	NotificationManager.show_message("Formace: %s" % FormationData.display_name(kind))
	_refresh_formation_buttons(kind)


func _refresh_formation_buttons(_kind: String = "") -> void:
	var current := SelectionManager.formation
	for kind in _formation_buttons.keys():
		var btn: Button = _formation_buttons[kind]
		btn.modulate = Color(0.75, 1.0, 0.75) if kind == current else Color.WHITE


func _refresh_age_ui() -> void:
	if age_label:
		age_label.text = "Věk: %s (%d)" % [GameManager.get_age_name(), GameManager.current_age]
	_refresh_research_button()
	_refresh_build_costs()


func _refresh_research_button() -> void:
	if age_label:
		age_label.text = "Věk: %s (%d)" % [GameManager.get_age_name(), GameManager.current_age]
	if research_button == null:
		return
	if GameManager.current_age >= AgeData.MAX_AGE:
		research_button.text = "Max věk"
		research_button.disabled = true
		return
	var hall := get_tree().get_first_node_in_group("player_town_hall") as DropOff
	if hall != null and hall.researching_age:
		research_button.text = "Výzkum %.0fs" % maxf(hall.research_remaining, 0.0)
		research_button.disabled = true
		return
	var target := AgeData.next_age(GameManager.current_age)
	research_button.text = "Výzkum: %s" % AgeData.age_name(target)
	research_button.disabled = false


func _on_stop_pressed() -> void:
	SelectionManager.issue_stop()
	NotificationManager.show_message("Stop")


func _on_research_age_pressed() -> void:
	var hall := get_tree().get_first_node_in_group("player_town_hall") as DropOff
	if hall == null:
		NotificationManager.show_message("Nemáš radnici.")
		return
	hall.start_age_research()
	_refresh_research_button()


func _on_train_soldier_pressed() -> void:
	_barracks_enqueue("soldier")


func _on_train_spearman_pressed() -> void:
	_barracks_enqueue("spearman")


func _on_train_archer_pressed() -> void:
	var range_b := SelectionManager.selected_building as ArcheryRange
	if range_b == null:
		range_b = get_tree().get_first_node_in_group("archery_ranges") as ArcheryRange
	if range_b == null:
		NotificationManager.show_message("Nejdřív postav Střelnici.")
		return
	range_b.enqueue_unit("archer")


func _on_train_villager_pressed() -> void:
	var hall := SelectionManager.selected_building as DropOff
	if hall == null:
		hall = get_tree().get_first_node_in_group("player_town_hall") as DropOff
	if hall == null:
		NotificationManager.show_message("Nemáš radnici.")
		return
	hall.enqueue_villager()


func _barracks_enqueue(unit_id: String) -> void:
	var barracks := SelectionManager.selected_building as Barracks
	if barracks == null:
		barracks = get_tree().get_first_node_in_group("barracks") as Barracks
	if barracks == null:
		NotificationManager.show_message("Nejdřív postav Kasárnu.")
		return
	barracks.enqueue_unit(unit_id)


func _ensure_tech_row() -> void:
	if command_vbox == null or command_vbox.has_node("TechRow"):
		_tech_row = command_vbox.get_node_or_null("TechRow") as HBoxContainer
		return
	_tech_row = HBoxContainer.new()
	_tech_row.name = "TechRow"
	_tech_row.add_theme_constant_override("separation", 4)
	_tech_row.visible = false
	command_vbox.add_child(_tech_row)
	for tech_id in TechData.BLACKSMITH_ORDER:
		var btn := Button.new()
		btn.name = "Tech_%s" % tech_id
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(_on_tech_pressed.bind(tech_id))
		_tech_row.add_child(btn)
		_tech_buttons[tech_id] = btn
	_refresh_tech_buttons()


func _refresh_tech_buttons(_a = null, _b = null) -> void:
	if _tech_row == null:
		return
	var sel := SelectionManager.selected_building
	var smith: Blacksmith = sel as Blacksmith if sel != null and is_instance_valid(sel) else null
	for tech_id in TechData.BLACKSMITH_ORDER:
		var btn: Button = _tech_buttons.get(tech_id)
		if btn == null:
			continue
		var def := TechData.tech_def(tech_id)
		var cost_txt := CivData.format_cost(def.get("cost", {}))
		var done := GameManager.has_tech(0, tech_id)
		btn.text = "%s\n%s" % [TechData.tech_name(tech_id), cost_txt]
		if done:
			btn.disabled = true
			btn.modulate = Color(0.55, 0.55, 0.55)
			btn.tooltip_text = "Už vyzkoumáno"
		elif smith == null or not smith.can_enqueue(tech_id):
			btn.disabled = true
			btn.modulate = Color(0.65, 0.65, 0.65)
			if smith and smith.is_researching():
				btn.tooltip_text = "Fronta plná (1)"
			else:
				btn.tooltip_text = "Nedostatek surovin / nelze"
		else:
			btn.disabled = false
			btn.modulate = Color.WHITE
			btn.tooltip_text = cost_txt


func _on_tech_pressed(tech_id: String) -> void:
	var smith := SelectionManager.selected_building as Blacksmith
	if smith == null:
		NotificationManager.show_message("Vyber Kovárnu.")
		return
	smith.enqueue_tech(tech_id)
	_refresh_tech_buttons()


func _connect_smith_signal(smith: Blacksmith) -> void:
	if _smith_connected and is_instance_valid(_smith_connected):
		if _smith_connected.research_changed.is_connected(_on_smith_research_changed):
			_smith_connected.research_changed.disconnect(_on_smith_research_changed)
	_smith_connected = smith
	if smith and not smith.research_changed.is_connected(_on_smith_research_changed):
		smith.research_changed.connect(_on_smith_research_changed)


func _on_smith_research_changed() -> void:
	_refresh_tech_buttons()
	if SelectionManager.selected_building is Blacksmith:
		SelectionManager.building_selection_changed.emit(SelectionManager.selected_building)


func _ensure_uni_tech_row() -> void:
	if command_vbox == null:
		return
	if command_vbox.has_node("UniTechRow"):
		_uni_tech_row = command_vbox.get_node_or_null("UniTechRow") as HBoxContainer
		for tech_id in TechData.UNIVERSITY_ORDER:
			_uni_tech_buttons[tech_id] = _uni_tech_row.get_node_or_null("UniTech_%s" % tech_id) as Button
		return
	_uni_tech_row = HBoxContainer.new()
	_uni_tech_row.name = "UniTechRow"
	_uni_tech_row.add_theme_constant_override("separation", 4)
	_uni_tech_row.visible = false
	command_vbox.add_child(_uni_tech_row)
	for tech_id in TechData.UNIVERSITY_ORDER:
		var btn := Button.new()
		btn.name = "UniTech_%s" % tech_id
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(_on_uni_tech_pressed.bind(tech_id))
		_uni_tech_row.add_child(btn)
		_uni_tech_buttons[tech_id] = btn
	_refresh_uni_tech_buttons()


func _refresh_uni_tech_buttons(_a = null, _b = null) -> void:
	if _uni_tech_row == null:
		return
	var sel := SelectionManager.selected_building
	var uni: University = sel as University if sel != null and is_instance_valid(sel) else null
	for tech_id in TechData.UNIVERSITY_ORDER:
		var btn: Button = _uni_tech_buttons.get(tech_id)
		if btn == null:
			continue
		var def := TechData.tech_def(tech_id)
		var cost_txt := CivData.format_cost(def.get("cost", {}))
		var done := GameManager.has_tech(0, tech_id)
		btn.text = "%s\n%s" % [TechData.tech_name(tech_id), cost_txt]
		if done:
			btn.disabled = true
			btn.modulate = Color(0.55, 0.55, 0.55)
			btn.tooltip_text = "Už vyzkoumáno"
		elif uni == null or not uni.can_enqueue(tech_id):
			btn.disabled = true
			btn.modulate = Color(0.65, 0.65, 0.65)
			if uni and uni.is_researching():
				btn.tooltip_text = "Fronta plná (1)"
			else:
				btn.tooltip_text = "Nedostatek surovin / nelze"
		else:
			btn.disabled = false
			btn.modulate = Color.WHITE
			btn.tooltip_text = cost_txt


func _on_uni_tech_pressed(tech_id: String) -> void:
	var uni := SelectionManager.selected_building as University
	if uni == null:
		NotificationManager.show_message("Vyber Univerzitu.")
		return
	uni.enqueue_tech(tech_id)
	_refresh_uni_tech_buttons()


func _connect_uni_signal(uni: University) -> void:
	if _uni_connected and is_instance_valid(_uni_connected):
		if _uni_connected.research_changed.is_connected(_on_uni_research_changed):
			_uni_connected.research_changed.disconnect(_on_uni_research_changed)
	_uni_connected = uni
	if uni and not uni.research_changed.is_connected(_on_uni_research_changed):
		uni.research_changed.connect(_on_uni_research_changed)


func _on_uni_research_changed() -> void:
	_refresh_uni_tech_buttons()
	if SelectionManager.selected_building is University:
		SelectionManager.building_selection_changed.emit(SelectionManager.selected_building)


## Test helpers
func get_build_button(building_id: String) -> Button:
	return _build_buttons.get(building_id) as Button


func get_tech_button(tech_id: String) -> Button:
	return _tech_buttons.get(tech_id) as Button


func get_uni_tech_button(tech_id: String) -> Button:
	return _uni_tech_buttons.get(tech_id) as Button


func is_build_row_visible() -> bool:
	return _build_scroll != null and _build_scroll.visible and _build_row != null and _build_row.visible


## Visible build-bar control (scroll viewport) for layout smoke / overlap checks.
func get_build_bar_control() -> Control:
	return _build_scroll

func is_tech_row_visible() -> bool:
	return _tech_row != null and _tech_row.visible


func is_uni_tech_row_visible() -> bool:
	return _uni_tech_row != null and _uni_tech_row.visible


func _ensure_cavalry_row() -> void:
	if command_vbox == null:
		return
	if command_vbox.has_node("CavalryRow"):
		_cavalry_row = command_vbox.get_node_or_null("CavalryRow") as HBoxContainer
		return
	_cavalry_row = HBoxContainer.new()
	_cavalry_row.name = "CavalryRow"
	_cavalry_row.add_theme_constant_override("separation", 4)
	_cavalry_row.visible = false
	command_vbox.add_child(_cavalry_row)
	for unit_id in ["light_cavalry", "knight"]:
		var btn := Button.new()
		btn.name = "Train_%s" % unit_id
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(_on_cavalry_train_pressed.bind(unit_id))
		_cavalry_row.add_child(btn)
		_cavalry_buttons[unit_id] = btn
	_refresh_cavalry_buttons()


func _refresh_cavalry_buttons() -> void:
	if _cavalry_row == null:
		return
	for unit_id in ["light_cavalry", "knight"]:
		var btn: Button = _cavalry_buttons.get(unit_id)
		if btn == null:
			continue
		var def: Dictionary = Stable.UNIT_DEFS.get(unit_id, {})
		var cost_txt := CivData.format_cost(def.get("cost", {}))
		btn.text = "%s\n%s" % [
			"Lehký jezdec" if unit_id == "light_cavalry" else "Rytíř",
			cost_txt,
		]
		var unlocked := GameManager.is_unit_unlocked(unit_id)
		btn.disabled = not unlocked
		btn.modulate = Color.WHITE if unlocked else Color(0.6, 0.6, 0.6)
		if unlocked:
			btn.tooltip_text = cost_txt
		else:
			var need := AgeData.unit_unlock_age(unit_id)
			btn.tooltip_text = "Zamčeno do věku %s (%d)" % [AgeData.age_name(need), need]


func _on_cavalry_train_pressed(unit_id: String) -> void:
	var stable := SelectionManager.selected_building as Stable
	if stable == null:
		NotificationManager.show_message("Vyber Stáj.")
		return
	if not GameManager.is_unit_unlocked(unit_id):
		var need := AgeData.unit_unlock_age(unit_id)
		NotificationManager.show_message(
			"Zamčeno do věku %s (%d)." % [AgeData.age_name(need), need]
		)
		_refresh_cavalry_buttons()
		return
	stable.enqueue_unit(unit_id)
	_refresh_cavalry_buttons()


func _ensure_siege_row() -> void:
	if command_vbox == null:
		return
	if command_vbox.has_node("SiegeRow"):
		_siege_row = command_vbox.get_node_or_null("SiegeRow") as HBoxContainer
		return
	_siege_row = HBoxContainer.new()
	_siege_row.name = "SiegeRow"
	_siege_row.add_theme_constant_override("separation", 4)
	_siege_row.visible = false
	command_vbox.add_child(_siege_row)
	for unit_id in ["ram", "trebuchet"]:
		var btn := Button.new()
		btn.name = "Train_%s" % unit_id
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(_on_siege_train_pressed.bind(unit_id))
		_siege_row.add_child(btn)
		_siege_buttons[unit_id] = btn
	_refresh_siege_buttons()


func _refresh_siege_buttons() -> void:
	if _siege_row == null:
		return
	for unit_id in ["ram", "trebuchet"]:
		var btn: Button = _siege_buttons.get(unit_id)
		if btn == null:
			continue
		var def: Dictionary = SiegeWorkshop.UNIT_DEFS.get(unit_id, {})
		var cost_txt := CivData.format_cost(def.get("cost", {}))
		btn.text = "%s\n%s" % [
			"Beranidlo" if unit_id == "ram" else "Trebuchet",
			cost_txt,
		]
		var unlocked := GameManager.is_unit_unlocked(unit_id)
		btn.disabled = not unlocked
		btn.modulate = Color.WHITE if unlocked else Color(0.6, 0.6, 0.6)
		if unlocked:
			btn.tooltip_text = cost_txt
		else:
			var need := AgeData.unit_unlock_age(unit_id)
			btn.tooltip_text = "Zamčeno do věku %s (%d)" % [AgeData.age_name(need), need]


func _on_siege_train_pressed(unit_id: String) -> void:
	var shop := SelectionManager.selected_building as SiegeWorkshop
	if shop == null:
		NotificationManager.show_message("Vyber Obléhací dílnu.")
		return
	if not GameManager.is_unit_unlocked(unit_id):
		var need := AgeData.unit_unlock_age(unit_id)
		NotificationManager.show_message(
			"Zamčeno do věku %s (%d)." % [AgeData.age_name(need), need]
		)
		_refresh_siege_buttons()
		return
	shop.enqueue_unit(unit_id)
	_refresh_siege_buttons()


func _ensure_unique_row() -> void:
	if command_vbox == null:
		return
	if command_vbox.has_node("UniqueRow"):
		_unique_row = command_vbox.get_node_or_null("UniqueRow") as HBoxContainer
		_unique_button = _unique_row.get_node_or_null("TrainUnique") as Button if _unique_row else null
		return
	_unique_row = HBoxContainer.new()
	_unique_row.name = "UniqueRow"
	_unique_row.add_theme_constant_override("separation", 4)
	_unique_row.visible = false
	command_vbox.add_child(_unique_row)
	_unique_button = Button.new()
	_unique_button.name = "TrainUnique"
	_unique_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_unique_button.pressed.connect(_on_unique_train_pressed)
	_unique_row.add_child(_unique_button)
	_refresh_unique_button()


func _refresh_unique_button() -> void:
	if _unique_button == null:
		return
	var uid := CivData.unique_unit_id(GameManager.player_civ)
	var def := CivData.unique_unit_def(uid)
	var cost_txt := CivData.format_cost(def.get("cost", {}))
	_unique_button.text = "%s\n%s" % [CivData.unique_unit_label(uid), cost_txt]
	var unlocked := GameManager.is_unit_unlocked(uid)
	_unique_button.disabled = not unlocked
	_unique_button.modulate = Color.WHITE if unlocked else Color(0.6, 0.6, 0.6)
	if unlocked:
		_unique_button.tooltip_text = cost_txt
	else:
		var need := AgeData.unit_unlock_age(uid)
		_unique_button.tooltip_text = "Zamčeno do věku %s (%d)" % [AgeData.age_name(need), need]


func _on_unique_train_pressed() -> void:
	var castle := SelectionManager.selected_building as Castle
	if castle == null:
		NotificationManager.show_message("Vyber Hrad.")
		return
	castle.enqueue_unique()
	_refresh_unique_button()


func _ensure_monk_row() -> void:
	if command_vbox == null:
		return
	if command_vbox.has_node("MonkRow"):
		_monk_row = command_vbox.get_node_or_null("MonkRow") as HBoxContainer
		_monk_button = _monk_row.get_node_or_null("TrainMonk") as Button if _monk_row else null
		return
	_monk_row = HBoxContainer.new()
	_monk_row.name = "MonkRow"
	_monk_row.visible = false
	command_vbox.add_child(_monk_row)
	_monk_button = Button.new()
	_monk_button.name = "TrainMonk"
	_monk_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_monk_button.pressed.connect(_on_monk_train_pressed)
	_monk_row.add_child(_monk_button)
	_refresh_monk_button()


func _refresh_monk_button() -> void:
	if _monk_button == null:
		return
	_monk_button.text = "Mnich\n100 Z"
	var unlocked := GameManager.is_unit_unlocked("monk")
	_monk_button.disabled = not unlocked
	_monk_button.tooltip_text = "100 Zlato" if unlocked else "Zamčeno do věku Husitství"


func _on_monk_train_pressed() -> void:
	var mon := SelectionManager.selected_building as Monastery
	if mon == null:
		NotificationManager.show_message("Vyber Klášter.")
		return
	mon.enqueue_monk()
	_refresh_monk_button()


func _ensure_market_row() -> void:
	if command_vbox == null:
		return
	if command_vbox.has_node("MarketRow"):
		_market_row = command_vbox.get_node_or_null("MarketRow") as HBoxContainer
		_market_buttons.clear()
		if _market_row:
			for child in _market_row.get_children():
				if child is Button:
					_market_buttons[child.name] = child as Button
		return
	_market_row = HBoxContainer.new()
	_market_row.name = "MarketRow"
	_market_row.visible = false
	command_vbox.add_child(_market_row)
	_market_buttons.clear()
	# Buy ×3 then Sell ×3 — left→right maps to T-43b grid slots QWERTY/A.
	for action in ["buy", "sell"]:
		for res in GameManager.MARKET_RESOURCES:
			var key := "%s_%s" % [action, res]
			var btn := Button.new()
			btn.name = key
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.clip_text = false
			btn.add_theme_font_size_override("font_size", 11)
			btn.custom_minimum_size = Vector2(72, 44)
			btn.pressed.connect(_on_market_trade_pressed.bind(action, res))
			_market_row.add_child(btn)
			_market_buttons[key] = btn
	_refresh_market_buttons()


func _market_res_short(resource: String) -> String:
	match resource:
		"food":
			return "J"
		"wood":
			return "D"
		"stone":
			return "K"
		_:
			return resource


func _market_res_cz(resource: String) -> String:
	match resource:
		"food":
			return "jídlo"
		"wood":
			return "dřevo"
		"stone":
			return "kámen"
		_:
			return resource


func _refresh_market_buttons(_a = null, _b = null) -> void:
	if _market_row == null or not _market_row.visible:
		return
	var team := 0
	for res in GameManager.MARKET_RESOURCES:
		var price := GameManager.get_market_price(team, res)
		var gain := GameManager.market_sell_gold(price)
		var short := _market_res_short(res)
		var cz := _market_res_cz(res)
		var buy_btn: Button = _market_buttons.get("buy_%s" % res) as Button
		if buy_btn:
			buy_btn.text = "Koupit %s\n%d Z → 100 %s" % [cz, price, short]
			buy_btn.disabled = not GameManager.can_market_buy(team, res)
			buy_btn.tooltip_text = "Koupit 100 %s za %d zlata" % [cz, price]
		var sell_btn: Button = _market_buttons.get("sell_%s" % res) as Button
		if sell_btn:
			sell_btn.text = "Prodat %s\n100 %s → %d Z" % [cz, short, gain]
			sell_btn.disabled = not GameManager.can_market_sell(team, res)
			sell_btn.tooltip_text = "Prodat 100 %s za %d zlata (poplat. 30 %%)" % [cz, gain]


func _on_market_trade_pressed(action: String, resource: String) -> void:
	var mkt := SelectionManager.selected_building as Market
	if mkt == null:
		NotificationManager.show_message("Vyber Tržiště.")
		return
	if action == "buy":
		mkt.trade_buy(resource)
	else:
		mkt.trade_sell(resource)
	_refresh_market_buttons()


func _ensure_farm_reseed_row() -> void:
	if command_vbox == null:
		return
	if command_vbox.has_node("FarmReseedRow"):
		_farm_reseed_row = command_vbox.get_node_or_null("FarmReseedRow") as HBoxContainer
		_farm_reseed_button = (
			_farm_reseed_row.get_node_or_null("ReseedFarm") as Button if _farm_reseed_row else null
		)
		return
	_farm_reseed_row = HBoxContainer.new()
	_farm_reseed_row.name = "FarmReseedRow"
	_farm_reseed_row.visible = false
	command_vbox.add_child(_farm_reseed_row)
	_farm_reseed_button = Button.new()
	_farm_reseed_button.name = "ReseedFarm"
	_farm_reseed_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_farm_reseed_button.pressed.connect(_on_farm_reseed_pressed)
	_farm_reseed_row.add_child(_farm_reseed_button)
	_refresh_farm_reseed_button()


func _refresh_farm_reseed_button(_a = null, _b = null) -> void:
	if _farm_reseed_button == null:
		return
	var cost_txt := CivData.format_cost(Farm.RESEED_COST)
	_farm_reseed_button.text = "Znovu osít\n%s" % cost_txt
	var sel := SelectionManager.selected_building
	var farm: Farm = sel as Farm if sel != null and is_instance_valid(sel) else null
	# Active only when farm is empty AND player can pay 60 wood; tooltip always shows cost.
	if farm == null or not farm.is_complete:
		_farm_reseed_button.disabled = true
		_farm_reseed_button.tooltip_text = "Znovuosití: %s — vyber farmu" % cost_txt
		return
	var empty := farm.can_reseed()
	var can_pay := GameManager.can_afford(Farm.RESEED_COST)
	_farm_reseed_button.disabled = not (empty and can_pay)
	if not empty:
		_farm_reseed_button.tooltip_text = "Znovuosití: %s — farma ještě není prázdná" % cost_txt
	elif not can_pay:
		_farm_reseed_button.tooltip_text = "Znovuosití: %s — nedostatek dřeva" % cost_txt
	else:
		_farm_reseed_button.tooltip_text = "Znovu osít za %s" % cost_txt


func _on_farm_reseed_pressed() -> void:
	var farm := SelectionManager.selected_building as Farm
	if farm == null:
		NotificationManager.show_message("Vyber farmu.")
		return
	if not farm.can_reseed():
		NotificationManager.show_message("Farma ještě není prázdná.")
		_refresh_farm_reseed_button()
		return
	farm.try_reseed(0, true)
	_refresh_farm_reseed_button()


func get_farm_reseed_button() -> Button:
	return _farm_reseed_button


func _ensure_dock_row() -> void:
	if command_vbox == null:
		return
	if command_vbox.has_node("DockRow"):
		_dock_row = command_vbox.get_node_or_null("DockRow") as HBoxContainer
		_fishing_boat_button = (
			_dock_row.get_node_or_null("TrainFishingBoat") as Button if _dock_row else null
		)
		return
	_dock_row = HBoxContainer.new()
	_dock_row.name = "DockRow"
	_dock_row.visible = false
	command_vbox.add_child(_dock_row)
	_fishing_boat_button = Button.new()
	_fishing_boat_button.name = "TrainFishingBoat"
	_fishing_boat_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fishing_boat_button.pressed.connect(_on_fishing_boat_train_pressed)
	_dock_row.add_child(_fishing_boat_button)
	_refresh_dock_button()


func _refresh_dock_button() -> void:
	if _fishing_boat_button == null:
		return
	var cost_txt := CivData.format_cost(Dock.UNIT_DEFS["fishing_boat"]["cost"])
	_fishing_boat_button.text = "Rybářská loď\n%s" % cost_txt
	_fishing_boat_button.tooltip_text = "Rybářská loď — %s" % cost_txt
	_fishing_boat_button.clip_text = false
	_fishing_boat_button.add_theme_font_size_override("font_size", 12)
	var unlocked := GameManager.is_unit_unlocked("fishing_boat")
	_fishing_boat_button.disabled = not unlocked
	_fishing_boat_button.modulate = Color.WHITE if unlocked else Color(0.6, 0.6, 0.6)


func _on_fishing_boat_train_pressed() -> void:
	var dock := SelectionManager.selected_building as Dock
	if dock == null:
		NotificationManager.show_message("Vyber Přístaviště.")
		return
	dock.enqueue_fishing_boat()
	_refresh_dock_button()


func get_fishing_boat_button() -> Button:
	return _fishing_boat_button


func is_formation_row_visible() -> bool:
	return _formation_row != null and _formation_row.visible


func get_train_villager_button() -> Button:
	return train_villager


func get_train_soldier_button() -> Button:
	return train_soldier


func get_train_spearman_button() -> Button:
	return train_spearman


func get_train_archer_button() -> Button:
	return train_archer


func _ensure_garrison_row() -> void:
	if command_vbox == null:
		return
	if command_vbox.has_node("GarrisonRow"):
		_garrison_row = command_vbox.get_node_or_null("GarrisonRow") as HBoxContainer
		_ungarrison_button = (
			_garrison_row.get_node_or_null("Ungarrison") as Button if _garrison_row else null
		)
		_town_bell_button = (
			_garrison_row.get_node_or_null("TownBell") as Button if _garrison_row else null
		)
		return
	_garrison_row = HBoxContainer.new()
	_garrison_row.name = "GarrisonRow"
	_garrison_row.add_theme_constant_override("separation", 4)
	_garrison_row.visible = false
	command_vbox.add_child(_garrison_row)
	_ungarrison_button = Button.new()
	_ungarrison_button.name = "Ungarrison"
	_ungarrison_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ungarrison_button.text = "Vyprázdnit"
	_ungarrison_button.tooltip_text = "Vyprázdnit posádku (na shromaždiště)"
	_ungarrison_button.pressed.connect(_on_ungarrison_pressed)
	_garrison_row.add_child(_ungarrison_button)
	_town_bell_button = Button.new()
	_town_bell_button.name = "TownBell"
	_town_bell_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_town_bell_button.text = "Zvonek (H)"
	_town_bell_button.tooltip_text = "Zvonek — vesničané do posádky (H)"
	_town_bell_button.pressed.connect(_on_town_bell_pressed)
	_garrison_row.add_child(_town_bell_button)
	_refresh_garrison_buttons()


func _refresh_garrison_buttons() -> void:
	if _ungarrison_button == null:
		return
	var b := SelectionManager.selected_building
	var g := GarrisonController.of(b) if b != null and is_instance_valid(b) else null
	var n := g.count() if g else 0
	_ungarrison_button.disabled = n <= 0
	_ungarrison_button.text = "Vyprázdnit" if n <= 0 else "Vyprázdnit (%d)" % n
	_ungarrison_button.tooltip_text = "Vyprázdnit posádku na shromaždiště"
	var is_hall := b is DropOff and is_instance_valid(b)
	if _town_bell_button:
		_town_bell_button.visible = is_hall
		if is_hall:
			var hall := b as DropOff
			_town_bell_button.text = "Zpět (H)" if hall.bell_active else "Zvonek (H)"
			_town_bell_button.tooltip_text = (
				"Vrátit vesničany k práci (H)" if hall.bell_active
				else "Zvonek — blízké vesničany do posádky (H)"
			)


func _connect_garrison_signal(building: Node) -> void:
	if _garrison_connected and is_instance_valid(_garrison_connected):
		if _garrison_connected.garrison_changed.is_connected(_on_garrison_changed):
			_garrison_connected.garrison_changed.disconnect(_on_garrison_changed)
	_garrison_connected = null
	if building == null or not is_instance_valid(building):
		return
	var g := GarrisonController.ensure(building)
	_garrison_connected = g
	if g and not g.garrison_changed.is_connected(_on_garrison_changed):
		g.garrison_changed.connect(_on_garrison_changed)


func _on_garrison_changed(_count: int, _cap: int) -> void:
	_refresh_garrison_buttons()
	if SelectionManager.selected_building != null:
		SelectionManager.building_selection_changed.emit(SelectionManager.selected_building)


func _connect_bell_signal(hall: DropOff) -> void:
	if _bell_connected and is_instance_valid(_bell_connected):
		if _bell_connected.bell_changed.is_connected(_on_bell_changed):
			_bell_connected.bell_changed.disconnect(_on_bell_changed)
	_bell_connected = hall
	if hall and not hall.bell_changed.is_connected(_on_bell_changed):
		hall.bell_changed.connect(_on_bell_changed)


func _on_bell_changed(_active: bool) -> void:
	_refresh_garrison_buttons()


func _on_ungarrison_pressed() -> void:
	SelectionManager.eject_selected_building_garrison()
	_refresh_garrison_buttons()


func _on_town_bell_pressed() -> void:
	SelectionManager.toggle_town_bell()
	_refresh_garrison_buttons()


func get_ungarrison_button() -> Button:
	return _ungarrison_button


func get_town_bell_button() -> Button:
	return _town_bell_button


func is_garrison_row_visible() -> bool:
	return _garrison_row != null and _garrison_row.visible


## T-43b: AoE grid hotkey — villager builds or selected-building production/techs.
func try_grid_hotkey(keycode: int) -> bool:
	var slot := GridHotkeys.slot_for_keycode(keycode)
	if slot < 0:
		return false
	if SelectionManager.has_selected_villager():
		return _try_build_grid_hotkey(slot)
	return _try_production_grid_hotkey(slot)


func _try_build_grid_hotkey(slot: int) -> bool:
	if slot < 0 or slot >= BUILD_BUTTONS.size():
		return false
	var bid: String = BUILD_BUTTONS[slot]["id"]
	var btn: Button = _build_buttons.get(bid) as Button
	if btn != null and btn.disabled:
		NotificationManager.show_message("Nelze postavit: %s" % BUILD_BUTTONS[slot]["name"])
		return true
	_on_build_pressed(bid)
	return true


func _try_production_grid_hotkey(slot: int) -> bool:
	var entries := _production_hotkey_entries()
	if slot < 0 or slot >= entries.size():
		return false
	var entry: Dictionary = entries[slot]
	var btn: Button = entry.get("btn") as Button
	if btn != null and btn.disabled:
		return true
	var run: Callable = entry.get("run") as Callable
	if run.is_valid():
		run.call()
	return true


## Ordered left→right production / research actions for the current building context.
func _production_hotkey_entries() -> Array:
	var entries: Array = []
	if train_row != null and train_row.visible:
		if train_villager != null and train_villager.visible:
			entries.append({"btn": train_villager, "run": Callable(self, "_on_train_villager_pressed")})
		if train_soldier != null and train_soldier.visible:
			entries.append({"btn": train_soldier, "run": Callable(self, "_on_train_soldier_pressed")})
		if train_spearman != null and train_spearman.visible:
			entries.append({"btn": train_spearman, "run": Callable(self, "_on_train_spearman_pressed")})
		if train_archer != null and train_archer.visible:
			entries.append({"btn": train_archer, "run": Callable(self, "_on_train_archer_pressed")})
	if _tech_row != null and _tech_row.visible:
		for tech_id in TechData.BLACKSMITH_ORDER:
			var btn: Button = _tech_buttons.get(tech_id) as Button
			if btn != null and btn.visible:
				entries.append({"btn": btn, "run": Callable(self, "_on_tech_pressed").bind(tech_id)})
	if _uni_tech_row != null and _uni_tech_row.visible:
		for tech_id in TechData.UNIVERSITY_ORDER:
			var btn: Button = _uni_tech_buttons.get(tech_id) as Button
			if btn != null and btn.visible:
				entries.append({"btn": btn, "run": Callable(self, "_on_uni_tech_pressed").bind(tech_id)})
	if _cavalry_row != null and _cavalry_row.visible:
		for unit_id in ["light_cavalry", "knight"]:
			var btn: Button = _cavalry_buttons.get(unit_id) as Button
			if btn != null and btn.visible:
				entries.append({"btn": btn, "run": Callable(self, "_on_cavalry_train_pressed").bind(unit_id)})
	if _siege_row != null and _siege_row.visible:
		for unit_id in ["ram", "trebuchet"]:
			var btn: Button = _siege_buttons.get(unit_id) as Button
			if btn != null and btn.visible:
				entries.append({"btn": btn, "run": Callable(self, "_on_siege_train_pressed").bind(unit_id)})
	if _unique_row != null and _unique_row.visible and _unique_button != null and _unique_button.visible:
		entries.append({"btn": _unique_button, "run": Callable(self, "_on_unique_train_pressed")})
	if _monk_row != null and _monk_row.visible and _monk_button != null and _monk_button.visible:
		entries.append({"btn": _monk_button, "run": Callable(self, "_on_monk_train_pressed")})
	if _market_row != null and _market_row.visible:
		for action in ["buy", "sell"]:
			for res in GameManager.MARKET_RESOURCES:
				var key := "%s_%s" % [action, res]
				var btn: Button = _market_buttons.get(key) as Button
				if btn != null and btn.visible:
					entries.append({
						"btn": btn,
						"run": Callable(self, "_on_market_trade_pressed").bind(action, res),
					})
	if _farm_reseed_row != null and _farm_reseed_row.visible and _farm_reseed_button != null and _farm_reseed_button.visible:
		entries.append({"btn": _farm_reseed_button, "run": Callable(self, "_on_farm_reseed_pressed")})
	if _dock_row != null and _dock_row.visible and _fishing_boat_button != null and _fishing_boat_button.visible:
		entries.append({"btn": _fishing_boat_button, "run": Callable(self, "_on_fishing_boat_train_pressed")})
	if _garrison_row != null and _garrison_row.visible and _ungarrison_button != null and _ungarrison_button.visible:
		entries.append({"btn": _ungarrison_button, "run": Callable(self, "_on_ungarrison_pressed")})
	return entries


func _annotate_production_hotkeys() -> void:
	var entries := _production_hotkey_entries()
	for i in entries.size():
		var btn: Button = entries[i].get("btn") as Button
		if btn == null:
			continue
		var letter := GridHotkeys.label_for_slot(i)
		if letter == "":
			continue
		# Avoid stacking annotations on periodic refresh.
		var base := _strip_hotkey_annotation(btn.text)
		btn.text = GridHotkeys.annotate(base, i)
		var tip := _strip_hotkey_annotation(str(btn.tooltip_text))
		if tip == "":
			btn.tooltip_text = "Klávesa %s" % letter
		else:
			btn.tooltip_text = "%s [%s]" % [tip, letter]


func _strip_hotkey_annotation(text: String) -> String:
	# Remove leading "[Q] " or trailing " [Q]" markers from any line.
	var lines := text.split("\n")
	for i in lines.size():
		var line: String = lines[i]
		if line.length() >= 4 and line.begins_with("[") and line.find("] ") == 2:
			lines[i] = line.substr(4)
			continue
		var idx := line.rfind(" [")
		if idx >= 0 and line.ends_with("]") and line.length() - idx <= 5:
			lines[i] = line.substr(0, idx)
	return "\n".join(lines)
