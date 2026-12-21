# global_inventory_combined.gd
# Complete inventory system with monsters, cocktails, coins, upgrades and the local save
# This is an Autoload singleton
extends Node

# Monster inventory
var monsters = {
	"Blue Monster": 0,
	"Purple Monster": 0,
	"Violet Monster": 0,
	"Orange Monster": 0
}

# Cocktail inventory
var cocktails = {
	"Basic Juice": 0,
	"Double Mix": 0,
	"Triple Blast": 0
}

# Currency
var coins: int = 0

# Signals
signal monster_added(monster_name, new_count)
signal monster_removed(monster_name, new_count)
signal cocktail_added(cocktail_name, new_count)
signal cocktail_removed(cocktail_name, new_count)
signal coins_changed(new_amount)

# Prices
var cocktail_prices = {
	"Basic Juice": 10,
	"Double Mix": 25,
	"Triple Blast": 50
}

var monster_prices = {
	"Blue Monster": 15,
	"Purple Monster": 30,
	"Violet Monster": 45,
	"Orange Monster": 60
}

func _ready():
	print("📦 Global Inventory initialized (Complete System)")
	print("   Monsters:", monsters)
	print("   Cocktails:", cocktails)
	
	# Restore saved progress, then autosave on every change
	load_from_file()
	for sig in [monster_added, monster_removed, cocktail_added, cocktail_removed]:
		sig.connect(_request_save.unbind(2))
	coins_changed.connect(_request_save.unbind(1))

# Several changes in one frame are written as a single save at the end of the frame
var _save_pending: bool = false

func _request_save():
	if _applying_save or _save_pending:
		return
	_save_pending = true
	_flush_save.call_deferred()

func _flush_save():
	_save_pending = false
	save_to_file()

# ============================================================================
# MONSTER MANAGEMENT METHODS
# ============================================================================

func add_monster(monster_name: String):
	"""Called when player captures a monster"""
	var matched_name = _match_monster_name(monster_name)
	
	if monsters.has(matched_name):
		monsters[matched_name] += 1
		monster_added.emit(matched_name, monsters[matched_name])
		print("👾 Caught ", matched_name, "! Total: ", monsters[matched_name])
		return true
	else:
		print("⚠️ Unknown monster type: ", monster_name)
		return false

# Gameplay node number -> inventory name ("Monster-1" ... "Monster-4")
const MONSTER_BY_NUMBER = {
	1: "Blue Monster",
	2: "Purple Monster",
	3: "Violet Monster",
	4: "Orange Monster"
}

func monster_type_from_node_name(node_name: String) -> String:
	"""Returns the inventory name for a gameplay node like "Monster-3", or "" if unknown"""
	var regex := RegEx.new()
	regex.compile("(?i)monster[-_ ]?(\\d+)")
	var m := regex.search(node_name)
	if m:
		return MONSTER_BY_NUMBER.get(int(m.get_string(1)), "")
	return ""

func _match_monster_name(name: String) -> String:
	"""Helper to match various monster name formats"""
	if monsters.has(name):
		return name
	var by_number := monster_type_from_node_name(name)
	if by_number != "":
		return by_number
	var lower_name = name.to_lower()
	for color in ["blue", "purple", "violet", "orange"]:
		if color in lower_name:
			return color.capitalize() + " Monster"
	return name

func remove_monster(monster_name: String) -> bool:
	if not monsters.has(monster_name):
		print("⚠️ Cannot remove: Unknown monster type: ", monster_name)
		return false
	if monsters[monster_name] <= 0:
		print("⚠️ Cannot remove: No ", monster_name, " in inventory")
		return false
	
	monsters[monster_name] -= 1
	monster_removed.emit(monster_name, monsters[monster_name])
	print("📦 Removed ", monster_name, " - Remaining: ", monsters[monster_name])
	return true

func get_monster_count(monster_name: String) -> int:
	if monsters.has(monster_name):
		return monsters[monster_name]
	return 0

func get_all_monsters() -> Dictionary:
	return monsters.duplicate()

func get_total_monsters() -> int:
	var total = 0
	for count in monsters.values():
		total += count
	return total

# ============================================================================
# CONVERTER INTEGRATION (for monsters)
# ============================================================================

func transfer_monster_to_converter(monster_name: String) -> bool:
	"""Transfer a monster from inventory back to the converter"""
	if not monsters.has(monster_name):
		return false
	if monsters[monster_name] <= 0:
		return false
	
	var zombie_type = _monster_to_zombie_type(monster_name)
	var zombie_node = _find_zombie_node(zombie_type)
	
	if zombie_node and zombie_node.has_method("add_zombie_back"):
		monsters[monster_name] -= 1
		monster_removed.emit(monster_name, monsters[monster_name])
		zombie_node.add_zombie_back()
		print("🔄 Transferred ", monster_name, " to converter")
		return true
	
	return false

func _monster_to_zombie_type(monster_name: String) -> String:
	"""Converter zombie nodes use the inventory monster name as their zombie_type"""
	return monster_name

func _find_zombie_node(zombie_type: String) -> Node:
	"""Find the zombie converter node in the scene tree"""
	var root = get_tree().current_scene
	
	# Check direct children first
	for child in root.get_children():
		if child.has_method("add_zombie_back") and child.get("zombie_type") == zombie_type:
			return child
	
	# Check Convert scene node
	var convert_scene = root.get_node_or_null("Convert")
	if convert_scene:
		for child in convert_scene.get_children():
			if child.has_method("add_zombie_back") and child.get("zombie_type") == zombie_type:
				return child
	
	return null

func auto_transfer_all_monsters():
	"""Transfer all monsters back to their converters"""
	print("\n🔄 Auto-transferring monsters...")
	for monster_name in monsters.keys():
		var count = monsters[monster_name]
		for i in range(count):
			if not transfer_monster_to_converter(monster_name):
				break
	print("✅ Transfer complete!")

# ============================================================================
# COCKTAIL MANAGEMENT METHODS
# ============================================================================

# Add a cocktail to inventory (local only - use collect_cocktail for gameplay)
func add_cocktail(cocktail_name: String):
	if cocktails.has(cocktail_name):
		cocktails[cocktail_name] += 1
		cocktail_added.emit(cocktail_name, cocktails[cocktail_name])
		print("📦 Added ", cocktail_name, " - Total: ", cocktails[cocktail_name])
	else:
		print("⚠️ Unknown cocktail type: ", cocktail_name)

# Collect a cocktail during gameplay
func collect_cocktail(cocktail_name: String) -> bool:
	if not cocktails.has(cocktail_name):
		print("⚠️ Unknown cocktail type: ", cocktail_name)
		return false
	add_cocktail(cocktail_name)
	return true

# Remove a cocktail from inventory
func remove_cocktail(cocktail_name: String) -> bool:
	if not cocktails.has(cocktail_name):
		print("⚠️ Cannot remove: Unknown cocktail type: ", cocktail_name)
		return false
	
	if cocktails[cocktail_name] <= 0:
		print("⚠️ Cannot remove: No ", cocktail_name, " in inventory")
		return false
	
	cocktails[cocktail_name] -= 1
	cocktail_removed.emit(cocktail_name, cocktails[cocktail_name])
	print("📦 Removed ", cocktail_name, " - Remaining: ", cocktails[cocktail_name])
	return true

# Set cocktail count directly (used by sync system)
func set_cocktail_count(cocktail_name: String, count: int):
	if not cocktails.has(cocktail_name):
		print("⚠️ Cannot set count: Unknown cocktail type: ", cocktail_name)
		return
	
	var old_count = cocktails[cocktail_name]
	cocktails[cocktail_name] = max(0, count)  # Ensure non-negative
	
	if count > old_count:
		cocktail_added.emit(cocktail_name, cocktails[cocktail_name])
	elif count < old_count:
		cocktail_removed.emit(cocktail_name, cocktails[cocktail_name])

# Get cocktail count
func get_cocktail_count(cocktail_name: String) -> int:
	if cocktails.has(cocktail_name):
		return cocktails[cocktail_name]
	return 0

# Get all cocktails with counts
func get_all_cocktails() -> Dictionary:
	return cocktails.duplicate()

# Use (consume) a cocktail in game
func use_cocktail(cocktail_name: String) -> bool:
	return remove_cocktail(cocktail_name)

# ============================================================================
# SELLING/ECONOMY METHODS
# ============================================================================

# Sell monster for coins
func sell_monster_for_coins(monster_name: String) -> bool:
	if not remove_monster(monster_name):
		return false
	var price = monster_prices.get(monster_name, 10)
	coins += price
	coins_changed.emit(coins)
	print("💰 Sold ", monster_name, " for ", price, " coins. Total: ", coins)
	return true

# Sell cocktail for coins
func sell_cocktail_for_coins(cocktail_name: String) -> bool:
	if not remove_cocktail(cocktail_name):
		return false
	
	var price = cocktail_prices.get(cocktail_name, 0)
	add_coins(price)
	print("💰 Sold ", cocktail_name, " for ", price, " coins")
	return true

# ============================================================================
# CURRENCY MANAGEMENT
# ============================================================================

# Add coins
func add_coins(amount: int):
	coins += amount
	if amount > 0:
		Sfx.play("coins")
	coins_changed.emit(coins)
	print("💰 Added ", amount, " coins. Total: ", coins)

# Remove coins (for purchases)
func remove_coins(amount: int) -> bool:
	if coins < amount:
		print("⚠️ Not enough coins. Have: ", coins, ", Need: ", amount)
		return false
	coins -= amount
	coins_changed.emit(coins)
	print("💰 Removed ", amount, " coins. Total: ", coins)
	return true

# Get current coins
func get_coins() -> int:
	return coins

# ============================================================================
# SAVE/LOAD FUNCTIONS
# ============================================================================

const SAVE_PATH := "user://inventory_save.json"
# Tests point this at a scratch file so they never touch the player's save
var save_path: String = SAVE_PATH

# First-time hints the player has closed (see UI/hint_overlay.gd)
var seen_hints: Dictionary = {}

func has_seen_hint(id: String) -> bool:
	return seen_hints.get(id, false)

func mark_hint_seen(id: String) -> void:
	seen_hints[id] = true
	_request_save()

# --- Saving -------------------------------------------------------------
# saved_at is the unix time of the last real change.
var saved_at: float = 0.0

# Progress beyond the bag: shop upgrades, hunt wins and the daily streak
const UPGRADE_KEYS := ["hook_range", "hook_speed", "chamber_speed"]
var upgrades: Dictionary = {"hook_range": 0, "hook_speed": 0, "chamber_speed": 0}
var total_wins: int = 0
var streak: int = 0
var last_win_day: String = ""
signal upgrades_changed
var _applying_save: bool = false

## The progress part of the save.
func to_save_dict() -> Dictionary:
	return {
		"version": 1,
		"monsters": monsters.duplicate(),
		"cocktails": cocktails.duplicate(),
		"coins": coins,
		"seen_hints": seen_hints.duplicate(),
		"upgrades": upgrades.duplicate(),
		"total_wins": total_wins,
		"streak": streak,
		"last_win_day": last_win_day
	}

func save_to_file(touch: bool = true):
	if touch:
		saved_at = Time.get_unix_time_from_system()
	var save_data := to_save_dict()
	save_data["saved_at"] = saved_at
	var file = FileAccess.open(save_path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(save_data))
		file.close()
	else:
		push_warning("Failed to save inventory: " + str(FileAccess.get_open_error()))

func load_from_file():
	if not FileAccess.file_exists(save_path):
		return
	var file = FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		push_warning("Failed to open save file")
		return
	var json = JSON.new()
	var parse_result = json.parse(file.get_as_text())
	file.close()
	if parse_result != OK or typeof(json.data) != TYPE_DICTIONARY:
		push_warning("Save file is corrupt, starting fresh")
		return
	var save_data: Dictionary = json.data
	saved_at = max(0.0, float(save_data.get("saved_at", 0.0)))
	apply_save_dict(save_data)
	print("💾 Inventory loaded: ", monsters, " ", cocktails, " coins=", coins)

## Replaces progress with the given save (from the save file). Unknown keys are ignored.
func apply_save_dict(save_data: Dictionary) -> void:
	_applying_save = true
	# Merge known keys only (JSON numbers load as float, so cast back to int)
	var saved_monsters = save_data.get("monsters", {})
	if typeof(saved_monsters) == TYPE_DICTIONARY:
		for key in monsters.keys():
			monsters[key] = max(0, int(saved_monsters.get(key, 0)))
	var saved_cocktails = save_data.get("cocktails", {})
	if typeof(saved_cocktails) == TYPE_DICTIONARY:
		for key in cocktails.keys():
			cocktails[key] = max(0, int(saved_cocktails.get(key, 0)))
	coins = max(0, int(save_data.get("coins", 0)))
	var saved_hints = save_data.get("seen_hints", {})
	seen_hints = {}
	if typeof(saved_hints) == TYPE_DICTIONARY:
		for key in saved_hints.keys():
			seen_hints[str(key)] = bool(saved_hints[key])
	var saved_upgrades = save_data.get("upgrades", {})
	for key in UPGRADE_KEYS:
		upgrades[key] = 0
		if typeof(saved_upgrades) == TYPE_DICTIONARY:
			upgrades[key] = clampi(int(saved_upgrades.get(key, 0)), 0, 3)
	total_wins = max(0, int(save_data.get("total_wins", 0)))
	streak = max(0, int(save_data.get("streak", 0)))
	last_win_day = str(save_data.get("last_win_day", ""))
	coins_changed.emit(coins)
	upgrades_changed.emit()
	_applying_save = false

# Clear all inventory (useful for logout/reset)
func clear_inventory():
	monsters = {
		"Blue Monster": 0,
		"Purple Monster": 0,
		"Violet Monster": 0,
		"Orange Monster": 0
	}
	cocktails = {
		"Basic Juice": 0,
		"Double Mix": 0,
		"Triple Blast": 0
	}
	coins = 0
	seen_hints = {}
	upgrades = {"hook_range": 0, "hook_speed": 0, "chamber_speed": 0}
	total_wins = 0
	streak = 0
	last_win_day = ""
	coins_changed.emit(coins)
	upgrades_changed.emit()
	print("🗑️ Inventory cleared")

# --- Shop upgrades -------------------------------------------------------
# Each upgrade has 3 levels. Prices and effects live here so the shop and the game agree.
const UPGRADES := {
	"hook_range": {"name": "Longer rope", "about": "Hook flies 15% further per level", "prices": [40, 90, 180]},
	"hook_speed": {"name": "Faster hook", "about": "Hook flies and comes back 15% faster per level", "prices": [30, 70, 150]},
	"chamber_speed": {"name": "Turbo converter", "about": "Cocktails finish 20% faster per level", "prices": [35, 80, 160]},
}
const MAX_UPGRADE_LEVEL := 3

func upgrade_level(key: String) -> int:
	return int(upgrades.get(key, 0))

## Price of the next level, or -1 when maxed.
func upgrade_price(key: String) -> int:
	var level := upgrade_level(key)
	if level >= MAX_UPGRADE_LEVEL:
		return -1
	return UPGRADES[key].prices[level]

func buy_upgrade(key: String) -> bool:
	var price := upgrade_price(key)
	if price < 0 or coins < price:
		return false
	if not remove_coins(price):
		return false
	upgrades[key] = upgrade_level(key) + 1
	upgrades_changed.emit()
	return true

## Multipliers used by the hook and the converter.
func hook_range_multiplier() -> float:
	return 1.0 + 0.15 * upgrade_level("hook_range")

func hook_speed_multiplier() -> float:
	return 1.0 + 0.15 * upgrade_level("hook_speed")

func chamber_time_multiplier() -> float:
	return 1.0 - 0.2 * upgrade_level("chamber_speed")

# --- Hunt wins and the daily streak --------------------------------------
## Call when a hunt is won. Pays the zone bonus and, for the first win of the day, the streak
## bonus. Returns {"zone_bonus", "streak_bonus", "streak"} for the win panel.
func record_win(zone_id: String) -> Dictionary:
	var today := Time.get_date_string_from_system(true)
	var yesterday := Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_system()) - 86400)
	var s := HuntRules.streak_after_win(last_win_day, streak, today, yesterday)
	streak = s.streak
	last_win_day = s.last_day
	total_wins += 1
	var zone_bonus: int = HuntRules.zone(zone_id).win_bonus
	add_coins(zone_bonus + int(s.bonus))
	return {"zone_bonus": zone_bonus, "streak_bonus": int(s.bonus), "streak": streak}

# ============================================================================
# DEBUG/UTILITY METHODS
# ============================================================================

func print_status():
	"""Print complete inventory status for debugging"""
	print("\n=== INVENTORY STATUS ===")
	print("Monsters:")
	for monster in monsters:
		print("  ", monster, ": ", monsters[monster])
	print("Cocktails:")
	for cocktail in cocktails:
		print("  ", cocktail, ": ", cocktails[cocktail])
	print("Currency:")
	print("  Coins: ", coins)
	print("========================\n")
