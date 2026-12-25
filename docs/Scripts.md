# Scripts Reference

This document summarizes key scripts in the Monster Cocktails Main project, their responsibilities, important APIs (functions, signals), and how they interact with other systems. Paths are relative to `res://`.

Conventions
- Signals are shown with their argument names and types.
- Public functions show important parameters and return values.
- Many scripts log with emoji-prefixed messages for easier filtering in the Output.

GlobalInventory — global_inventory.gd
- Path: res://global_inventory.gd
- Type: Autoload (Node)
- Responsibility: Game-side inventory of monsters, cocktails, and coins; pricing and signals for HUD/UI.
- State
  - `monsters: {"Blue Monster", "Purple Monster", "Violet Monster", "Orange Monster"}`
  - `cocktails: {"Basic Juice", "Double Mix", "Triple Blast"}`
  - `coins: int`, `upgrades`, `total_wins`, `streak`
  - pricing dictionaries for cocktails and monsters
- Signals
  - `monster_added(name, count)`, `monster_removed(name, count)`
  - `cocktail_added(name, count)`, `cocktail_removed(name, count)`
  - `coins_changed(amount)`, `upgrades_changed`
- Key functions
  - Monster: `add_monster(name)`, `remove_monster(name)`, counts and totals
  - Converter integration: `transfer_monster_to_converter(name)`, `collect_cocktail(cocktail_name)`
  - Currency: `add_coins(n)`, `remove_coins(n)`, `buy_upgrade(key)`, getters

CurrencyDisplay — Currency/currency_display.gd
- Path: res://Currency/currency_display.gd
- Type: Autoload (CanvasLayer)
- Responsibility: HUD overlay showing current coins, with show/hide rules per scene and small pulse animation on changes.
- Key points
  - Hides on `loading.tscn` and `menu.tscn`.
  - Connects to `GlobalInventory.coins_changed` signal to update UI.
  - Builds UI elements programmatically; optional `coin_texture` export.

SceneTransition — SceneTransition.gd
- Path: res://SceneTransition.gd
- Type: Autoload (CanvasLayer)
- Responsibility: Fullscreen fade transitions and safe scene changes.
- API
  - `change_scene(scene_path: String, duration: float = 0.5)`
  - `change_scene_to_packed(packed_scene: PackedScene, duration: float = 0.5)`
  - `fade_out_only(duration: float = 0.5)` / `fade_in_only(duration: float = 0.5)`
  - `set_fade_color(new_color: Color)`

SceneInOut — SceneInOut.gd
- Path: res://SceneInOut.gd
- Type: Autoload (likely CanvasLayer/Node)
- Responsibility: Zoom-in/zoom-out style transitions across scene changes.
- Note: Used similarly to `SceneTransition` where a camera-based zoom is preferred.

MusicManager — MusicManager/music_manager.gd
- Path: res://MusicManager/music_manager.gd
- Type: Autoload (Node)
- Responsibility: Scene-aware background music playback, volume and length control, optional looping.
- Config
  - Exported streams: `main_theme`, `exploration_theme`
  - Scenes lists: `main_theme_scenes`, `exploration_scenes`
  - Volume DB values
  - Track length & loop settings per track
- Behavior
  - Listens to scene load events, chooses track by scene path.
  - Uses a one-shot Timer for custom clip length; reconnects/loops as configured.

Search Drones — SearchGame/drones.gd
- Path: res://SearchGame/drones.gd
- Type: Node2D
- Responsibility: Drone orbit movement, random motion, and timed search with an on-screen timer overlay.
- Key exports: `search_time`, `speed`, `search_radius`, `randomness`
- UI: Builds a `CanvasLayer` + panel + labels at runtime; shows countdown; cleans up on exit.

Converter Chamber — Convertor/Chamber/chamber.gd
- Path: res://Convertor/Chamber/chamber.gd
- Type: Node2D
- Responsibility: Drag-and-drop chamber for ingredients ("zombies"), capacity control, processing animation and crafting cocktails.
- Signals: `zombie_added`, `zombie_removed`, `chamber_full`, `processing_started`, `cocktail_ready(cocktail_name, sell_price)`
- Key exports: `max_zombies`, `processing_time`, `zombie_slot_spacing`, `piston_speed`
- Behavior: Tracks an internal list of zombies; animates piston effect during processing; emits `cocktail_ready` when done.

Gameplay
- Player — res://Game/player_improved.gd
  - 2D platformer controls (move left/right/jump/attack), integrates with input map items `move_left`, `move_right`, `move_jump`, `attack`.
- Camera — res://Game/camera_2d.gd
  - Smooth follow of the player, screen-shake hooks (if any).
- UI Root — res://Game/ui_root.gd
  - Mobile-friendly on-screen controls and pause menu wiring to `pause_ui.gd`.

Selling Spot
- Start button — res://selling-spot/start.gd
  - Sets `Globals.next_scene` and navigates to the desired scene (SearchGame or back to Menu).

Globals — globals.gd
- Path: res://globals.gd
- Responsibility: Boot-time preload of `loading.tscn` and a `next_scene` pointer (defaults to Menu).
