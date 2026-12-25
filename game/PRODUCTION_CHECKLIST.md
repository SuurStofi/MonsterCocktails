# Production checklist

> **Note (after 1.3):** the Phantom wallet, token, marketplace and cloud-save code was removed from the game, which is now offline only. Items below about wallet login, minting, the marketplace and cloud save apply only if that integration comes back.

What still has to happen before Monster Cocktails can ship, and before more than one person can work on it safely.
Status as of 2026-12-06, after the fixes listed in `CHANGELOG.md`.

Priorities:
- **P0**: blocks release. Do these first.
- **P1**: needed for a good launch.
- **P2**: polish and later work.

---

## 1. Set up the project so people can work on it (P0)

- [x] **Put the project in git.** Done: this repository. The steps below were the plan.
  - `git init`, then commit the current state as the baseline.
  - Add a Godot `.gitignore` (`.godot/`, `*.tmp`, `export/`, `.DS_Store`, `._*`).
  - Track large binaries with **Git LFS**: `*.wav`, `*.ogg`, `*.png`, `*.psd`, `*.zip`.
  - Push to a private GitHub or GitLab repository.
- [ ] **Pick one source of truth.** Archive the old copies outside the working folder: `MONSTER-COCKtail-FINAL`, `Monster-Cocktails-Main`, the zips, `../_unused_moved_out_2026-12-06/` and the backup tarball. Work moves forward from this folder only.
- [ ] **Delete the macOS `._*` files** (15 in the project) and stop them coming back. They appear because the project lives on an exFAT USB drive. Move the project to the internal disk, or run `dot_clean` before committing.
- [x] **Write a `README.md`** (in the repository root; details in `docs/`):
  - Godot version (4.7, GL Compatibility).
  - How to run the game and how to export it.
  - The scene flow: menu → café → search → hunt → converter.
  - What each autoload does.
  - How the backend and wallet fit in.
- [ ] **Pin the Godot version** for everyone. 4.7 is in `config/features`; write it in the README too.
- [ ] **Decide what to do with the `addons/GodotTogether` plugin.** It is not enabled. Remove it or document it.
- [ ] **Agree on a branch flow:** `main` always runs and exports; each feature or fix goes in its own branch with a short review.

## 2. Backend and blockchain (P0, security)

- [x] **Server-side mint check.** Minting now spends monster credits earned in server-tracked hunts (`POST /game/hunt/start` and `/finish`), with a daily cap and a cooldown per wallet (`backend/config/rules.js`).
  - [ ] A hunt result is still reported by the client, so a modified client can claim up to 4 monsters per hunt (at most `MAX_MONSTER_CREDITS` banked, `MINT_DAILY_CAP` mints a day). Tighter checks need server-side simulation or replay validation.
  - [ ] `POST /tokens/burn` does not exist on the server. Burning needs the player's own signature (a Phantom transaction built by the client). Nothing in the game calls it today.
- [x] **Marketplace payments are checked on chain.** `confirm-purchase` verifies the buyer's SOL transfer to the seller before releasing escrow, and each payment can be used once. New listings must show the seller's escrow deposit. Cancelling returns the tokens.
- [x] **Harden the login message.** The server now issues a Sign-In-With-Solana style message (domain, wallet, random nonce, issued-at, expiry). Nonces expire after 5 minutes and can be used once.
- [ ] **Keep the login across page reloads.** The auth token lives only in memory, so every refresh means signing in again. Store it in the browser with an expiry, or refresh it silently.
- [x] **Allow more than one request at a time.** [api_manager.gd](api_manager.gd) now creates one `HTTPRequest` per call, with a 15 s timeout, and returns the server's error text.
- [ ] **Handle errors in the UI:**
  - The server down or slow: add a timeout and show a message.
  - [x] A failed mint: the cocktail is now kept locally (`GlobalInventory.mint_failed` is emitted). It can still disappear at the next blockchain sync; see the next item.
  - A wallet that disconnects mid-action.
- [ ] **Decide how offline and blockchain inventories relate.** Offline, cocktails live in the local save. Online, cocktail counts are overwritten from the blockchain, and local cocktails can disappear on login. Pick one rule and write it down.
- [ ] **Coins and SOL are client-only numbers** in the save file and can be edited. Fine if they are only cosmetic. If they will ever buy anything, they must live on the server.
- [ ] **Show the marketplace and wallet only when they work.** The "Sell for Solana" button opens `https://marketplace.monster-cocktail.com/`, and the wallet buttons need Phantom in a browser. Hide or disable both on desktop builds and when Phantom is missing.
- [ ] **Legal:** terms of service and privacy policy (the game collects wallet addresses), and a check of the rules for crypto rewards in your target countries and stores. Apple and Google both restrict them.

## 3. Gameplay and content (P1)

- [x] **Close the point-blank loophole.** Done: the hook cannot grab during its first 180 px (`min_grab_distance`). Keyboard players can run up to a monster and shoot before it can hop. For example: the hook can't grab within the first ~120 px of its flight, or monsters dodge or jump over the player when you get very close.
- [ ] **Replace Comic Sans** (`font/ComicSansMS.ttf`, used by every label). Microsoft's licence does not allow bundling it; Comic Neue (SIL OFL) looks close.
- [ ] **Play-test the balance with real players**, on both touch and keyboard. Tune the Inspector settings on the Monsters node and the hook. Target: about 20–40 s to catch all 4, with some misses.
- [ ] **More than one level.** There is one hunt with 4 fixed monsters. Plan for more levels or random spawns, so repeat runs feel different.
- [ ] **A reason to keep playing.** Today coins only go up. Add something to spend them on, such as hook upgrades, a faster converter or cosmetics, or remove coins.
- [ ] **Better recipes.** A cocktail depends only on how many monsters go in (1, 2 or 3). Make the monster type matter, or say clearly in-game that it doesn't.
- [x] **Tutorial and first-time hints** for the hunt and the converter (`UI/hint_overlay.gd`). Still open: a hint for the café and drone search. how to aim and shoot, that monsters spook and hop, and how the converter works (drag in, then press Process).
- [x] **Replace the developer test UI in the converter.** Done with code-styled panels (`UI/ui_style.gd`); an artist pass with real textures would still help. The "=== MONSTER CHAMBER ===" text, the plain buttons and the instructions are created in code ([main-convert.gd](Convertor/main-convert.gd)). Replace them with designed UI.
- [x] **Make the lost-panel buttons match the game's art.** They are plain Godot buttons ([monster_counter_system.gd](Game/monster_counter_system.gd)).
- [ ] **Player/monster contact.** The player walks through monsters. Decide whether that is intended.
- [x] **Sound effects** (placeholders, synthesized; replace with designed sounds): hook fire, catch, box drop, dodge hop, converter, coins. Only the two music tracks exist.

## 4. Platforms and performance (P1)

- [ ] **Shrink the web download.** The last web `index.pck` was 56 MB.
  - [x] Music converted from 192 kHz WAV (282 MB) to 192 kbps MP3 (4.4 MB). The old WAVs are still in Git LFS history and count toward LFS storage until purged.
  - Compress large PNGs.
  - Aim for under 30 MB.
- [ ] **Add the missing export presets.** Only Web and Windows Desktop exist. Add **Android** and **iOS** if mobile is the target (the controls are touch-first), and **macOS** if wanted. Fill in the Windows company and product name.
- [ ] **Test the web build in Chrome, Safari and Firefox, on desktop and phones:**
  - Touch controls, multi-touch (run + fire at once), audio unlock, resizing.
  - The Phantom flow on mobile, which goes through the Phantom in-app browser.
- [ ] **Screen layouts.** The game is built for 1920×1080 with `viewport` stretch. Check 4:3, 19.5:9 phones and the notch area. The currency display and the cocktail list overlap at the top right of the converter.
- [ ] **Silence the console in release builds.** There are about 185 `print()` calls left. Wrap them in a small `Log` helper that only prints in debug builds, or turn stdout off for release.
- [x] **Set the version** in `project.godot` and show it in game. The café label (`selling-spot.tscn`) is separate: change both.

## 5. Saving and data (P1)

- [ ] **Version the save format.** The save file has `"version": 1`; add migration code the first time its structure changes.
- [x] **Settings menu:** music and sound volume, and a "reset progress" button (`UI/settings_menu.gd`). Still open: language, and a "replay tutorial" button.
- [x] **Cloud save for logged-in players** (`GET`/`PUT /game/save`, `backend/utils/save.js`). The newer save wins; the first time a device meets a wallet that already has a cloud save, the player picks which to keep. Still open: players who never log in keep their save only in the browser (IndexedDB), so tell them, and test the sync on two real devices.

## 6. Code quality (P2)

- [ ] **Stop finding nodes by name.** `_find_node_by_name(root, "World")`, the `"Monsters"` lookup and `find_player()` all search the whole tree. Use groups (`player`, `monsters`, `world`) or `@export` node references.
- [ ] **Remove `get_node_or_null("/root/…")` checks for autoloads.** Use the autoload names directly; they always exist.
- [ ] **Split up `global_inventory.gd`** (about 540 lines: inventory, economy, blockchain sync, converter hooks, saving), for example into an `Inventory` part and a `BlockchainSync` part.
- [ ] **Move the inline JavaScript** in [wallet_manager.gd](wallet_manager.gd) (about 150 lines including a Base58 encoder) into its own `.js` file loaded by a custom HTML shell. That makes it easier to review and update.
- [ ] **Keep the two scene-change helpers consistent.** `SceneTransition` and `SceneInOut` both change scenes, and some code uses `get_tree().change_scene_to_file` directly. Route everything through the loading screen.
- [x] **Turn the headless checks into tests.** Done without addons: `game/tests/` (run with `godot --headless --path game res://tests/run_tests.tscn`); the backend has `npm test` and `npm run test:integration`. Old note: This session's checks (catch → inventory → converter → save → load, and the balance bot) were throwaway scripts. Rebuild them with GUT or gdUnit4 so they run on every change.
- [ ] **Static typing.** Add types to the untyped `var`s in the core scripts, and turn on the GDScript warnings for untyped code.
- [ ] **Translation.** Some code comments are in Russian; pick one language for comments. If the game will be translated, move UI text into translation files (`tr()`).

## 7. Build and release (P1)

- [x] **CI:** `.github/workflows/ci.yml` runs the backend tests, the marketplace build, the game tests and a web export on every pull request and push to `main`. Old note: on every push to `main`, export the web build headless (`godot --headless --export-release "Monster Cocktails"`) and fail if there are script errors.
- [ ] **Automate publishing:** push the web build to itch.io with `butler`, or to your own host. A custom host needs the cross-origin isolation headers if threads are ever turned on (`thread_support` is off now).
- [ ] **Crash and error reporting:** at least catch `push_error`/`push_warning` in the web build and log them to the backend.
- [ ] **Analytics (optional):** hunt start/win/lose, catches, cocktails made, sell actions. These numbers are needed for balancing.
- [ ] **Release checklist for each version:**
  - Bump the version.
  - Update `CHANGELOG.md`.
  - Export.
  - Smoke-test the full loop: menu → search → hunt → converter → sell → reload keeps progress.
  - Publish.

---

## Suggested order

1. Git, README, single source of truth (section 1).
2. Server-side mint limits and login hardening (section 2). Must happen before any token has real value.
3. A size pass (music is done), then the mobile and web test pass (section 4).
4. Gameplay: point-blank fix, tutorial, converter UI, sound effects (section 3).
5. CI export, automatic tests, release checklist (sections 6 and 7).
6. Content and progression: more levels, coin spending, recipes.
