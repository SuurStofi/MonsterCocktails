# Architecture Overview

This document explains the overall architecture for the Monster Cocktails projects (Godot 4.7). All diagrams are in English and rendered with Mermaid.

Project composition
- game — active development project

Top-level modules
- Scenes: gameplay, menu, search, converter, selling spot, loading
- Autoloads (global singletons): transitions, HUD, settings, inventory, music, sound effects
- Addons: GodotTogether (optional multiplayer + collaboration)
- Assets: dependencies (backgrounds, monsters, character anims, UI controls)

Autoloads (Main)
Defined in game/project.godot:
- Globals (globals.gd)
- SceneTransition (SceneTransition.gd)
- SceneInOut (SceneInOut.gd)
- CurrencyDisplay (Currency/currency_display.tscn)
- Settings (UI/settings_menu.gd)
- MusicManager (MusicManager/music_manager.gd)
- GlobalInventory (global_inventory.gd)
- Sfx (Sfx/sfx.gd)

The game is offline: it makes no network requests. The wallet, API and user autoloads were removed in 1.3.1.

High‑level component diagram
```mermaid
flowchart LR
  subgraph Scenes
    Menu[Menu.tscn]
    Gameplay[Gameplay.tscn]
    Search[SearchGame/search_game.tscn]
    Convert[Convertor/Convert.tscn]
    Selling[selling-spot/selling-spot.tscn]
    Loading[Loading-Dependencies/loading.tscn]
  end

  SceneTransition[SceneTransition (fade)]
  SceneInOut[SceneInOut (zoom)]
  HUD[CurrencyDisplay]
  Inv[GlobalInventory]
  Music[MusicManager]
  Save[(user://inventory_save.json)]

  Loading --> Menu --> Selling
  Selling --> Search --> Gameplay --> Selling
  Selling --> Convert --> Selling

  Scenes -->|fade/zoom| SceneTransition
  Scenes -->|fade/zoom| SceneInOut
  Scenes -->|overlay| HUD
  Scenes <--> Inv
  Scenes --> Music
  Inv <--> Save
```

Music selection logic
- MusicManager listens to scene changes and selects between:
  - main_theme for scenes: Menu, Gameplay
  - exploration_theme for scenes: SearchGame, selling-spot, Convertor
- Can limit playback length per track and loop based on exported settings.

```mermaid
stateDiagram-v2
    [*] --> Idle
    Idle --> PlayingMain: Scene in main_theme_scenes
    Idle --> PlayingExplore: Scene in exploration_scenes
    PlayingMain --> Idle: Stop/Scene unloaded
    PlayingExplore --> Idle: Stop/Scene unloaded
    PlayingMain --> PlayingExplore: Scene switch
    PlayingExplore --> PlayingMain: Scene switch
```

Inventory responsibilities
- Track counts for monsters and cocktails.
- Track coins, shop upgrades, wins and the daily streak.
- Save every change to `user://inventory_save.json` and load it at startup.
- Emit signals on change: monster_added/removed, cocktail_added/removed, coins_changed.
- Provide pricing tables for cocktails and monsters.
- Integrates with Converter UI and gameplay pickups.

Scene transition services
- SceneTransition.gd: fade in/out and atomic scene change.
- SceneInOut.gd: camera zoom in/out across scene change.

Networking (addon)
- GodotTogether `GDTClient` handles client‑side connection, file sync (optional), and user list.
- Integration is optional; not required for single‑player gameplay.

Rendering and window
- GL Compatibility renderer.
- 1920x1080 viewport default; stretch mode "viewport" (Main) or "canvas_items" (Menu snapshot).

Input map (Main)
- move_left: A / controller DPAD left / axis
- move_right: D / controller DPAD right / axis
- move_jump: Space / controller button 1
- pause: Escape / controller button 5
- attack: Controller button 0

Build targets
- Desktop: OK
- Web: OK. Saves are kept in the browser (IndexedDB).
