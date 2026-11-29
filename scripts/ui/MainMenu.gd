extends Control
class_name MainMenu
## Title screen — pick player + AI civ + difficulty, then Hrát.


const MAP_SCENE := "res://scenes/map/Map.tscn"
const CIV_ORDER := [
	CivData.MORAVANE,
	CivData.PREMYSLOVCI,
	CivData.HUSITE,
	CivData.HABSBURKOVE,
]
## Display labels ↔ GameManager difficulty ids (string literals — safe at parse time).
const DIFF_LABELS := [
	["Snadná", "easy"],
	["Standard", "standard"],
	["Těžká", "hard"],
]

@onready var player_option: OptionButton = %PlayerCivOption
@onready var enemy_option: OptionButton = %EnemyCivOption
@onready var difficulty_option: OptionButton = %DifficultyOption
@onready var title_label: Label = %TitleLabel


func _ready() -> void:
	add_to_group("main_menu")
	_fill_civ_options()
	_fill_difficulty_options()
	_select_civ(player_option, CivData.DEFAULT_PLAYER)
	_select_civ(enemy_option, CivData.DEFAULT_ENEMY)
	_select_difficulty(GameManager.DIFF_STANDARD)

	var args := OS.get_cmdline_user_args()
	## Screenshot / sim flags first — avoid falling into the full headless smoke suite.
	if args.has("--menu-shot") or args.has("--t44-shot"):
		await _capture_menu_shot()
		return
	if args.has("--sim") or args.has("--sim-smoke"):
		get_tree().change_scene_to_file(MAP_SCENE)
		return
	# Feature screenshots that need the map.
	for flag in [
		"--hud-shot", "--victory-shot", "--formation-shot", "--ai-shot", "--t31-shot", "--t40-shot", "--t41-shot", "--t42-shot",
		"--camera-shot", "--mines-shot", "--blacksmith-shot", "--stable-shot", "--castle-shot",
		"--art-shot", "--walls-shot", "--art-v2-shot", "--monk-shot", "--university-shot",
		"--siege-shot", "--farms-shot", "--reseed-shot", "--build-bar-shot", "--controls-shot",
		"--team-shot", "--walk-shot", "--walk-v2-shot", "--cav-walk-shot", "--team-read-shot",
		"--fog-shot", "--fog-polish-shot", "--fog-snapshot-shot", "--command-panel-shot",
		"--garrison-shot", "--t36-ui-shot", "--dock-shot", "--t43b-shot", "--t45-shot", "--t46-shot",
		"--t47-shot", "--t48-shot",
	]:
		if args.has(flag):
			get_tree().change_scene_to_file(MAP_SCENE)
			return

	if DisplayServer.get_name() == "headless":
		if BalanceSim.active:
			# Balance suite / sim-smoke — skip menu civ smoke, go straight to Map.
			get_tree().change_scene_to_file(MAP_SCENE)
			return
		await _run_menu_civ_smoke()
		await _run_menu_difficulty_smoke()
		# Reset defaults so Map smokes stay stable, then load Map (runs all headless tests).
		GameManager.player_civ = CivData.DEFAULT_PLAYER
		GameManager.enemy_civ = CivData.DEFAULT_ENEMY
		GameManager.set_ai_difficulty(GameManager.DIFF_STANDARD)
		get_tree().change_scene_to_file(MAP_SCENE)
		return


func _fill_civ_options() -> void:
	for opt in [player_option, enemy_option]:
		if opt == null:
			continue
		opt.clear()
		for id in CIV_ORDER:
			opt.add_item(CivData.civ_name(id))
			opt.set_item_metadata(opt.item_count - 1, id)


func _fill_difficulty_options() -> void:
	if difficulty_option == null:
		return
	difficulty_option.clear()
	for entry in DIFF_LABELS:
		difficulty_option.add_item(str(entry[0]))
		difficulty_option.set_item_metadata(difficulty_option.item_count - 1, str(entry[1]))


func _select_civ(opt: OptionButton, civ_id: String) -> void:
	if opt == null:
		return
	for i in opt.item_count:
		if str(opt.get_item_metadata(i)) == civ_id:
			opt.select(i)
			return


func _select_difficulty(diff_id: String) -> void:
	if difficulty_option == null:
		return
	for i in difficulty_option.item_count:
		if str(difficulty_option.get_item_metadata(i)) == diff_id:
			difficulty_option.select(i)
			return


func selected_player_civ() -> String:
	if player_option == null or player_option.selected < 0:
		return CivData.DEFAULT_PLAYER
	return str(player_option.get_item_metadata(player_option.selected))


func selected_enemy_civ() -> String:
	if enemy_option == null or enemy_option.selected < 0:
		return CivData.DEFAULT_ENEMY
	return str(enemy_option.get_item_metadata(enemy_option.selected))


func selected_difficulty() -> String:
	if difficulty_option == null or difficulty_option.selected < 0:
		return GameManager.DIFF_STANDARD
	return str(difficulty_option.get_item_metadata(difficulty_option.selected))


func apply_civ_selection() -> void:
	GameManager.player_civ = selected_player_civ()
	GameManager.enemy_civ = selected_enemy_civ()
	GameManager.set_ai_difficulty(selected_difficulty())


func _on_play_pressed() -> void:
	apply_civ_selection()
	get_tree().change_scene_to_file(MAP_SCENE)


func _on_quit_pressed() -> void:
	get_tree().quit()


func _run_menu_civ_smoke() -> void:
	_select_civ(player_option, CivData.PREMYSLOVCI)
	_select_civ(enemy_option, CivData.HABSBURKOVE)
	apply_civ_selection()
	var ok := (
		GameManager.player_civ == CivData.PREMYSLOVCI
		and GameManager.enemy_civ == CivData.HABSBURKOVE
	)
	print("[TEST] menu civs player=%s enemy=%s" % [GameManager.player_civ, GameManager.enemy_civ])
	if ok:
		print("[TEST] PASS menu sets player_civ / enemy_civ")
	else:
		print("[TEST] FAIL menu sets player_civ / enemy_civ")
	await get_tree().process_frame


func _run_menu_difficulty_smoke() -> void:
	var seen: Dictionary = {}
	for entry in DIFF_LABELS:
		var label: String = str(entry[0])
		var diff_id: String = str(entry[1])
		_select_difficulty(diff_id)
		apply_civ_selection()
		var ok := GameManager.ai_difficulty == diff_id
		seen[diff_id] = ok
		print("[TEST] menu difficulty %s → %s ok=%s" % [label, GameManager.ai_difficulty, ok])
	var all_ok := (
		bool(seen.get(GameManager.DIFF_EASY, false))
		and bool(seen.get(GameManager.DIFF_STANDARD, false))
		and bool(seen.get(GameManager.DIFF_HARD, false))
	)
	## Leave Standard selected for Map smokes.
	_select_difficulty(GameManager.DIFF_STANDARD)
	GameManager.set_ai_difficulty(GameManager.DIFF_STANDARD)
	if all_ok:
		print("[TEST] PASS menu sets ai_difficulty")
	else:
		print("[TEST] FAIL menu sets ai_difficulty")
	await get_tree().process_frame


func _capture_menu_shot() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))
	## Show Těžká selected so the difficulty row is obvious in the shot.
	_select_difficulty(GameManager.DIFF_HARD)
	await get_tree().create_timer(0.8).timeout
	var img: Image = get_viewport().get_texture().get_image()
	if img == null or img.get_width() < 2:
		push_error("[SHOT] empty menu image")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs/screenshots"))
	var args := OS.get_cmdline_user_args()
	var path := "res://docs/screenshots/t44_difficulty.png" if args.has("--t44-shot") else "res://docs/screenshots/menu.png"
	var err := img.save_png(path)
	if err != OK:
		push_error("[SHOT] save failed %s" % err)
		get_tree().quit(1)
		return
	print("[SHOT] saved %s %dx%d" % [ProjectSettings.globalize_path(path), img.get_width(), img.get_height()])
	get_tree().quit(0)
