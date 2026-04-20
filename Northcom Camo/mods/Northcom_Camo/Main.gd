extends Node

var gameData = preload("res://Resources/GameData.tres")

var camo_registry: Dictionary = {}
var gear_camo: float = 0.0
var effective_camo: float = 0.0

var has_faction_warfare: bool = false
var base_sight_multiplier: float = 1.0
var fw_settings = null

var poll_timer: float = 0.0
var poll_cycle: float = 0.5

var equipment_node = null
var camo_label: Label = null
var ui_injected: bool = false

func _ready():
	await get_tree().process_frame
	await get_tree().process_frame

	# Vanilla helmets
	register_camo("SSh_39", 0.03)
	register_camo("Helmet_Police", 0.02)

	# Vanilla head
	register_camo("Cap_M62", 0.05)
	register_camo("Hat_Mosquito", 0.02)
	register_camo("Hat_Sauna", 0.0)
	register_camo("Beanie_Flame", 0.0)

	# Vanilla torso
	register_camo("Jacket_M62", 0.08)
	register_camo("Fleece_Tactical_Green", 0.05)
	register_camo("Fleece_Tactical_Brown", 0.05)
	register_camo("Windbreaker_Green", 0.03)
	register_camo("Windbreaker_Black", 0.02)
	register_camo("Hoodie_Gray", 0.02)
	register_camo("Hoodie_Border_Zone", 0.02)
	register_camo("Jacket_Winter_Blue", 0.0)
	register_camo("Jacket_Winter_Red", 0.0)
	register_camo("Jacket_Santa", 0.0)

	# Vanilla legs
	register_camo("Jeans_Black", 0.02)
	register_camo("Pants_Hiking", 0.03)

	# Vanilla feet
	register_camo("Boots_Combat", 0.03)

	# Vanilla rigs
	register_camo("Vest_Fishing", 0.02)
	register_camo("LVPC_Green", 0.05)
	register_camo("LVPC_M05", 0.08)
	register_camo("LVPC_Winter", 0.05)
	register_camo("K19", 0.03)

	# Vanilla backpacks
	register_camo("Backpack_Jaeger_M05", 0.08)
	register_camo("Backpack_Jaeger_Green", 0.05)
	register_camo("Backpack_Jaeger_Brown", 0.04)
	register_camo("Backpack_Jaeger_Black", 0.03)
	register_camo("Backpack_Patrol", 0.03)
	register_camo("Backpack_Nomad", 0.02)
	register_camo("Duffel_Retro", 0.0)

	# Vanilla belt
	register_camo("Kukkaro_M05", 0.05)
	register_camo("Kukkaro_Green", 0.03)
	register_camo("Kukkaro_Brown", 0.03)
	register_camo("Kukkaro_Black", 0.02)

	# Vanilla hands
	register_camo("Gloves_Leather", 0.07)
	register_camo("Gloves_Work", 0.05)

	get_tree().node_added.connect(_on_node_added)
	print("[Northcom_Camo] Setup complete")

func register_camo(file: String, value: float):
	camo_registry[file] = value

func _physics_process(delta):
	if gameData.menu:
		return

	poll_timer += delta
	if poll_timer >= poll_cycle:
		poll_timer = 0.0
		_update_camo()

func _find_nodes():
	if !has_faction_warfare and get_node_or_null("/root/EnemyAIMain") != null:
		has_faction_warfare = true
		fw_settings = load("res://RoadToVostokEnemyAI/EnemyAISettings.tres")
		if fw_settings:
			base_sight_multiplier = fw_settings.ai_sight_multiplier
			print("[Northcom_Camo] Faction Warfare detected — using ai_sight_multiplier")
		else:
			has_faction_warfare = false
			push_warning("[Northcom_Camo] EnemyAISettings not found — falling back to extraVisibility")

	if equipment_node == null or !is_instance_valid(equipment_node):
		# Reset ui_injected so we re-inject after a scene reload.
		# Previously this stayed true while equipment_node went null,
		# permanently blocking re-injection on subsequent Map loads.
		ui_injected = false
		camo_label = null

		var map = get_tree().get_root().get_node_or_null("Map")
		if map == null:
			return

		# Confirmed path from log: /root/Map/Core/UI/Interface/Equipment
		equipment_node = map.get_node_or_null("Core/UI/Interface/Equipment")
		if equipment_node != null:
			print("[Northcom_Camo] Equipment node found at: %s" % equipment_node.get_path())

	if !ui_injected and equipment_node != null and is_instance_valid(equipment_node):
		var elements = equipment_node.get_node_or_null("Stats/Elements")
		if elements:
			_inject_camo_ui(elements)
		else:
			print("[Northcom_Camo] Stats/Elements not found. Equipment children: ", _child_names(equipment_node))

func _child_names(node: Node) -> Array:
	var names = []
	for child in node.get_children():
		names.append(child.name)
	return names

func _update_camo():
	_find_nodes()

	if equipment_node == null or !is_instance_valid(equipment_node):
		return

	gear_camo = 0.0
	for slot in equipment_node.get_children():
		if slot.get_child_count() != 0:
			var item = slot.get_child(0)
			if item.get("slotData") != null and item.slotData != null and item.slotData.itemData != null:
				var file = item.slotData.itemData.file
				if camo_registry.has(file):
					gear_camo += camo_registry[file]

	if gameData.isCrouching:
		effective_camo = 1.0 - ((1.0 - gear_camo) * 0.5)
	else:
		effective_camo = gear_camo

	if camo_label != null and is_instance_valid(camo_label):
		var display = int(round(effective_camo * 100.0))
		camo_label.text = str(display)
		if display <= 25:
			camo_label.modulate = Color.RED
		elif display <= 50:
			camo_label.modulate = Color.YELLOW
		else:
			camo_label.modulate = Color.GREEN

	if has_faction_warfare and fw_settings:
		fw_settings.ai_sight_multiplier = base_sight_multiplier * (1.0 - effective_camo)
	else:
		_apply_extra_visibility()

func _apply_extra_visibility():
	var ai_nodes = get_tree().get_nodes_in_group("AI")
	for ai in ai_nodes:
		if ai.get("extraVisibility") != null:
			ai.extraVisibility = -200.0 * effective_camo

func _inject_camo_ui(elements: Node):
	var icon_tex = ResourceLoader.load(
		"res://.godot/imported/Icon_Camo.png-4564bfbe0614aeef06e1f662ecaef20f.s3tc.ctex",
		"", ResourceLoader.CACHE_MODE_REUSE)

	var container = Control.new()
	container.name = "Camo"

	var icon = TextureRect.new()
	icon.name = "Icon"
	icon.modulate = Color(1, 1, 1, 0.12549)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	icon.layout_mode = 0
	icon.offset_left = -24.0
	icon.offset_top = 8.0
	icon.offset_right = -8.0
	icon.offset_bottom = 24.0
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	if icon_tex:
		icon.texture = icon_tex
	container.add_child(icon)

	var label = Label.new()
	label.name = "Value"
	label.modulate = Color.RED
	label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.layout_mode = 1
	label.anchors_preset = Control.PRESET_FULL_RECT
	label.text = "0"
	container.add_child(label)

	elements.add_child(container)
	camo_label = label
	ui_injected = true
	print("[Northcom_Camo] Camo UI injected")

func _on_node_added(node: Node):
	if node.is_in_group("AI") and !has_faction_warfare:
		await get_tree().process_frame
		await get_tree().process_frame
		if is_instance_valid(node) and node.get("extraVisibility") != null:
			node.extraVisibility = -200.0 * effective_camo