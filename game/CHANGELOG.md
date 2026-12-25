# Changelog

All changes since build 1.2 (`monkok_31_10_25`, 31 Oct 2025).

## [1.3.2] - 2026-12-25

### Fixed
- **Game could freeze on the loading screen.** Opening the pause menu on the win screen let its timer change scene while the game was paused. The win screen now waits until you unpause, and the pause key does nothing while the scene is changing.
- **Hunt ran behind an open hint.** The pause key under a first-time hint unpaused the hunt while the hint stayed on screen. The key does nothing there now. Hints, the pause menu, the settings and the "turn your phone" cover each hold their own pause, so closing one no longer undoes another's.
- **Turning a phone upright and back** unpaused the game under an open hint or pause menu.
- **Sell menu in the converter** opened in the corner, under the chamber controls, so parts of its buttons could not be pressed. It is centered now, with the screen behind it dimmed.
- **Missing sun in the hunt.** The export left out `sun3.png`, which the hunt scene uses.
- The coin counter no longer prints two log lines for every node added to the menu and loading screens.

### Removed
- "Use in Game" in the sell menu. It destroyed the cocktail and gave nothing for it.

### Added
- Tests for pausing and for the sell menu (36 tests).

## [1.3.1] - 2026-12-21

### Removed
- **Phantom wallet and all blockchain features.** The game is now fully offline. Gone: wallet login (`wallet_manager.gd`), the server client (`api_manager.gd`, `user_manager.gd`), the café wallet button and "Phantom Wallet Status" label, token minting and burning, server-tracked hunts, the "Sell for Solana" marketplace button, the SOL balance, cloud save (with its choice dialog), and the glitch-screen notice that reported wallet errors. Progress is kept in the local save only. Old saves still load; their `solana` and `cloud_wallet` fields are ignored.

### Fixed
- **Music was nearly silent.** Both tracks are mastered quiet and were played 15 dB lower on top of that. They now play at full level, and the Music slider in Settings turns them down.
- **Music stopped on the loading screen and in the shop.** Scenes without their own track now keep the current one, and the same track carries on between scenes instead of restarting. Music also keeps playing while the game is paused.
- **App icon.** The icon file pointed at a picture on someone's Windows PC, so Godot showed a blank icon. The original icon (the green ball from the logo, recovered from the 1.2 build) is back as `icon.png`, used for the project, the web/PWA icons and the Windows build.

## [1.3] - 2026-12-21

### Added
- **Monster customers at the SOL café.** Monsters walk up to the booth, queue and show the cocktail they want in a speech bubble. Tap one to sell it that cocktail for 60% more than "Sell for coins"; it hops, pays and walks off, and the queue moves up. If you don't have the cocktail it says "Make one in the converter"; if it waits too long it leaves. The path, monster pictures, prices, timing and queue are all set in the editor (`selling-spot/customers/`). This replaces the robot order board.
- **Hand-drawn menus and buttons.** Every panel and button (settings, shop, search menu and timer, hints, converter, coin counter) now uses drawn pictures with wobbly ink outlines and marker shading, in `UI/art/drawn/`, so they match the game's drawn art.
- **Flying hat (UFO) in the hunt.** The sombrero flies in from the sky, comes down and drops the hunter onto the ground, then the hunt starts. During the hunt it drifts above the player; when a box lands on a caught monster it flies over and beams the box up. Scene: `Game/ufo/ufo_hat.tscn`, every value in the Inspector.
- **Search hat beam only on a find.** The hat flies with no beam while searching and shines the blue beam down once monsters are found.
- **Shop is its own scene** (`selling-spot/shop/shop.tscn`) with one editable row scene per upgrade. The café's coin stack opens it.
- **Editable UI for the team.** Shared theme `UI/game_theme.tres`; guide in `EDITING.md`.
- Tests: UFO pick-up, intro drop, shop purchase, order serve (30 tests). The test runner now fails a test that crashes before its first check, and CI fails on any script error.
- **Hunt zones.** The drone finds one of three zones: Dusty Flats (Easy), Cactus Canyon (Normal, after 1 win) and Bone Valley (Hard, after 3 wins). Zones change monster speed, hop chance and how early they spook, and pay a win bonus (5 / 15 / 40 coins). Tuning is in `Game/hunt_rules.gd`.
- **Monster traits.** Blue hops more, Purple is quicker, Violet spooks earlier, Orange is slow and heavy.
- **Daily streak.** The first win of each day pays 10 coins per streak day, up to 70 at day 7. Missing a day restarts it. The win panel lists the zone and streak bonuses.
- **Café customer orders.** The robot from the unused art asks for a cocktail and pays 60% more than "Sell for coins". Serving takes one from the bag; then the next customer comes.
- **Coin shop** in the café (coin-stack art): Longer rope (hook range +15% per level), Faster hook (+15% speed), Turbo converter (20% faster per level), 3 levels each. Upgrades are saved, including in the cloud save.
- **Drone scanning beam.** The unused 5-frame scanning animation plays while the drone searches.
- **Replay tutorial** button in Settings.
- **"Turn your phone sideways"** cover on portrait screens; the web app asks for landscape.
- **Saving.** Monsters, cocktails, coins and SOL are saved to `user://inventory_save.json` on every change and loaded on startup. A corrupt or missing save file starts a fresh game instead of crashing.
- **Lost screen buttons.** The "You LOST" panel now has **Try again** and **Back to café** buttons, and says how many monsters you caught.
- **Purple monster slot in the converter.** The converter now shows all four monster types: Blue, Purple, Violet, Orange.
- **Hunt behaviour:**
  - Monsters wait until the START splash has finished (1.5 s).
  - They only run when you come close, and wander in place otherwise.
  - Once spooked, they keep running until you back off, then calm down again.
  - They can hop over an incoming hook (35% chance).
- **Tuning settings in the Inspector:**
  - On the Monsters node: `monster_speed`, `flee_radius`, `calm_radius`, `wander_speed`, `dodge_chance`, `dodge_jump_speed`, `dodge_trigger_distance`, `start_delay`.
  - On the hook: `max_distance`.
  - On the MonsterCounterSystem node: `catch_goal`.

- **Sound effects:** hook fire, catch, box landing, miss, monster hop, cocktail done, coins, win, lose and button clicks (`Sfx` autoload). They are synthesized placeholders (`tools/make_sfx.py`); replace the WAVs in `Sfx/sounds/` with designed sounds of the same name.
- **Automated tests** in `tests/` (inventory, saving, hunt rules, hook reach, converter), run headless by CI.
- **First-time hints** in the hunt and the converter. They pause the game, and the save file remembers that they were seen. They carry the wooden "Tutorial" sign from the early concept art (`UI/art/tutorial_sign.png`).
- **Cloud save** (the "Autosave" box in the early concept diagram). When a wallet is logged in, progress is also backed up on the server (`GET`/`PUT /game/save`), at most every 5 s. On login the newer save wins. The first time a device meets a wallet that already has a cloud save, a "Cloud save found" dialog lets the player keep either one. An older upload never overwrites a newer cloud save (the server answers 409). The server checks and trims the save and never uses it for minting.
- **Glitch notice** (`UI/error_notice.gd`) using the glitched "DEBUG" screen from the concept art. It tells the player when a cocktail could not be sent to their wallet (the cocktail stays in the bag) or a wallet login failed. Before, these failures were silent.
- **Settings menu** (`Settings` autoload, `UI/settings_menu.gd`). The orange gear from the concept art sits next to the coin counter in the café, search and converter screens. It has music and sound sliders (saved to `user://settings.cfg`, on new `Music` and `SFX` audio buses) and **Reset progress**, which asks first. The hunt keeps its own pause menu.

### Fixed (found in play-testing)
- **First hunt could soft-lock.** The hunt hint paused the game while the scene fade-in was still running, so the screen stayed black and the hint could not be clicked. The fade now runs while paused, and hints wait for it to finish and draw above the hunt UI.
- **Café booth was only half clickable.** The booth's dark window and the robot picture took the clicks meant for the converter button; only the sign worked. They now ignore the mouse.
- **Search screen didn't say what to do next.** When the search ends it now says "Monsters found! Tap the drone".
- The currency display no longer prints a log line for every node added to the scene.

### Changed
- **Smaller web build: 31.8 MB to 23.7 MB.** Unused files (old hunter sheets, suns, test grass, web-font leftovers) and licence-risk files (pngtree stock images, a Gemini image, unused Comic Sans variants) are left out of the export (`exclude_filter` in `export_presets.cfg`). They are still in the repo; see the unused-assets list.
- **No point-blank catches.** The hook has to fly 180 px (`min_grab_distance`) before it can grab, and passes through monsters until then. Monsters further away get their chance to hop.
- **Styled buttons and panels** (`UI/ui_style.gd`): the cocktail "Sell" popup (now centred, larger, no emoji the font cannot draw), the lost-panel buttons, the converter's chamber panel ("Make cocktail" / "Empty chamber", which cocktail it will make) and the cocktail list's "Sell" buttons (were "Interact").
- **Music is MP3.** Both tracks were 192 kHz / 32-bit WAV (282 MB); they are now 192 kbps MP3 (4.4 MB). Looping is unchanged (handled by `MusicManager`).
- **The converter uses the monsters you catch.** Each slot's count comes from your inventory. Monsters are used up only when a cocktail finishes, so leaving the converter mid-way loses nothing.
- **Win/lose rules.** The round ends when every monster is caught or has escaped. You win by catching all of them, or `catch_goal` if set. Caught monsters stay in your inventory either way.
- **Hunt balance.** Monsters run at 230 (was 250). The hook reaches 550 (was 400).
- **Back to café** after a win now goes through the loading screen, like the rest of the game.
- **Converter monster sprites** are scaled to the same size.
- **Web export path** now points to `../release/itch-web/index.html` instead of another developer's Windows folder.

### Security
- **Minting needs monsters caught in hunts.** Logged-in hunts are reported to the server, and each cocktail token spends 1, 2 or 3 of those monsters. Daily cap and cooldown per wallet.
- **Login** signs a server-issued message with an expiry and a single-use nonce.
- **The café wallet button** no longer mints a free Apple Juice token on every press.
- **API calls** each use their own request, so parallel calls no longer break each other; errors from the server are shown in the log.
- **A failed mint keeps the cocktail** in the local inventory instead of losing it.

### Fixed
- **Music manager error** when a node added to the root was freed within 0.1 s.
- **Free cocktails.** The converter no longer refills 3 free zombies on every visit.
- **Too easy to "win".** Catching 1 monster and letting 3 escape used to show the win screen. That is now a loss.
- **Drone search timer** never appeared, because `add_child()` failed during `_ready()`.
- **Cocktail sell menu** never opened, for the same reason. It is now also freed when you leave the scene.
- **Converter status label** always read "Chamber: 0/3".
- **Wrong monster types:**
  - Any node name containing a digit was matched to a type, so "Monster-12" counted as Blue.
  - Violet monsters were added to the converter as Purple.
- **Debug spam.** Removed the per-monster log every 60 frames, the print on every jump, and music debug logs (now off by default).

### Removed
- 20 unused scripts and the old CryptoCatchers `Export/` folder, moved out of the project (see the change list below). Nothing was deleted.
- `release/` moved out of the project, so release screenshots are no longer packed into the game. The project went from 655 MB to 391 MB.

### Known issues
- **Token minting is not secure (server side).** `POST /tokens/mint` mints whenever the client asks. Anyone with a login token can mint without limit. This must be fixed on `api.monster-cocktail.com`.
- **Point-blank shots.** A keyboard player can run up to a monster and shoot from right next to it, before it can hop. Stop-and-fire players (touch) find the hunt much harder than keyboard players.
- **Player and monsters pass through each other.** After you run past a monster it flees the other way, so you have to turn around.

---

# Change list

Before/after copies: `../backup_before_fixes_2026-12-06.tar.gz` holds every script and scene as it was before these changes.

## Modified (13 files, plus 1 new)

| File | Change |
|---|---|
| `global_inventory.gd` | Autosave on every change (at most one save per frame); safe load that merges known keys and casts JSON numbers back to int; `monster_type_from_node_name()` (regex, `Monster-N`); exact-name matching; converter zombie type is now the monster name; `clear_inventory()` emits coin/SOL signals |
| `Game/monster_counter_system.gd` | Rewritten: counts caught and escaped separately; round ends when all monsters are resolved; `catch_goal`; lost panel with Try again / Back to café buttons; returns via loading screen |
| `Game/monsters.gd` | Start delay, spook/calm radius, wander, dodge hop, speed 230; removed per-frame debug logging |
| `Game/hook_code_withbox.gd` | `MAX_DISTANCE` const turned into `@export max_distance` (550); monster type from node meta, then the regex |
| `Game/player_improved.gd` | Removed print on every jump |
| `Convertor/zombie.gd` | Count comes from `GlobalInventory`; default type `"Blue Monster"`; sprite scaled to `display_size` |
| `Convertor/Chamber/chamber.gd` | Removes monsters from the inventory when processing finishes; fallback colours use the monster names |
| `Convertor/Convert.tscn` | 4 visible slots (Blue, Purple, Violet, Orange), new Purple slot `Zombie4` |
| `Convertor/main-convert.gd` | Status label kept as a direct reference, so it updates |
| `cocktail_inventory.gd` | Menu added with `call_deferred`; freed in `_exit_tree()` |
| `SearchGame/drones.gd` | Timer UI added with `call_deferred` |
| `MusicManager/music_manager.gd` | `enable_debug_logs` defaults to `false` |
| `export_presets.cfg` | Web `export_path` set to `../release/itch-web/index.html` |
| `CHANGELOG.md` | New (this file) |

## Moved out of the project

Moved to `../_unused_moved_out_2026-12-06/`, each with its `.uid` file. None were referenced by any scene, script or setting:

- `camera.gd`, `camera_2d.gd` (both empty)
- `global_inventory_enhanced.gd`, `Game/global_inventory_integrated.gd`, `Game/fixed/global_inventory_fixed.gd` (old inventory versions)
- `SceneTransition2.gd`
- `token_claim_button.gd`, `wallet_connect_button.gd`
- `Game/hook_code.gd`, `Game/player.gd`, `Game/monster_ui_display.gd`, `Game/catch_em_all_script.gd`
- `Menu-Dependencies/monster_1_squish.gd` … `monster_4_squish.gd`, `static.gd`, `static_squish.gd`
- `SearchGame/zone_3.gd`
- `selling-spot/button_market_place.gd` (duplicate of `button_marketplace.gd`)
- `Export/` (old CryptoCatchers web build), `GodotTogether.zip`

Moved to `../release/`:

- `release/` (itch.io web build, zips, screenshots)
