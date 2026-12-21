extends TestCase
# Shop upgrades, unlocking zones and the daily streak.

func before_each() -> void:
	GlobalInventory.clear_inventory()

func test_buy_upgrade() -> void:
	check(not GlobalInventory.buy_upgrade("hook_range"), "no coins, no upgrade")
	GlobalInventory.add_coins(1000)
	check(GlobalInventory.buy_upgrade("hook_range"), "bought level 1")
	check_eq(GlobalInventory.upgrade_level("hook_range"), 1)
	check_eq(GlobalInventory.coins, 1000 - GlobalInventory.UPGRADES.hook_range.prices[0])
	check_eq(GlobalInventory.hook_range_multiplier(), 1.15)
	GlobalInventory.buy_upgrade("hook_range")
	GlobalInventory.buy_upgrade("hook_range")
	check_eq(GlobalInventory.upgrade_price("hook_range"), -1, "maxed")
	check(not GlobalInventory.buy_upgrade("hook_range"), "cannot go past max")

func test_upgrades_saved() -> void:
	GlobalInventory.add_coins(100)
	GlobalInventory.buy_upgrade("chamber_speed")
	var data := GlobalInventory.to_save_dict()
	GlobalInventory.clear_inventory()
	GlobalInventory.apply_save_dict(data)
	check_eq(GlobalInventory.upgrade_level("chamber_speed"), 1)
	check_eq(GlobalInventory.chamber_time_multiplier(), 0.8)

func test_zone_unlocks() -> void:
	check_eq(HuntRules.unlocked_zones(0), ["flats"])
	check_eq(HuntRules.unlocked_zones(1), ["flats", "canyon"])
	check_eq(HuntRules.unlocked_zones(5), ["flats", "canyon", "bones"])

func test_streak_rules() -> void:
	var s := HuntRules.streak_after_win("", 0, "2026-12-21", "2026-12-20")
	check_eq(s.streak, 1, "first win starts a streak")
	check_eq(s.bonus, 10)
	s = HuntRules.streak_after_win("2026-12-20", 3, "2026-12-21", "2026-12-20")
	check_eq(s.streak, 4, "next day continues")
	check_eq(s.bonus, 40)
	s = HuntRules.streak_after_win("2026-12-21", 4, "2026-12-21", "2026-12-20")
	check_eq(s.bonus, 0, "second win the same day pays no streak bonus")
	s = HuntRules.streak_after_win("2026-12-18", 6, "2026-12-21", "2026-12-20")
	check_eq(s.streak, 1, "missed day resets")
	s = HuntRules.streak_after_win("2026-12-20", 9, "2026-12-21", "2026-12-20")
	check_eq(s.bonus, 70, "capped at 7 days")
