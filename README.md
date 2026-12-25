# Monster Cocktails: monorepo (Godot 4.7 + React/Vite + Node)

The game is a free, offline browser and Windows game. Since 1.3.1 it has no wallet, tokens or server connection; progress is saved on the player's device.

> **Nothing is online at the moment (checked on 2026-12-25).** The domain `monster-cocktail.com` expired on 2026-10-23, so the game, marketplace and website addresses do not open. Renew the domain at the registrar before publishing there, or publish somewhere else and change the two game links in `landing/index.html`.

## What is in this repository

| Folder | What | Stack |
|---|---|---|
| `game/` | The game | Godot 4.7, GDScript, GL Compatibility, web and Windows export |
| `backend/` | API: wallet login, token minting, marketplace. **Not used by the game since 1.3.1** | Node.js, Express, MongoDB, Solana (SPL tokens) |
| `markerplace/` | Marketplace web app (Solana devnet). **Not linked from the game since 1.3.1** | React, Vite, Tailwind, Solana Wallet Adapter |
| `landing/` | Landing page | Static HTML |
| `docs/` | Architecture and system notes | Markdown, Mermaid |

`game/CHANGELOG.md` lists recent game changes. `game/PRODUCTION_CHECKLIST.md` lists what is left before release.

## Game (`game/`)

1. Install **Godot 4.7** (the project uses the GL Compatibility renderer).
2. Open `game/project.godot` and press F5.

Git LFS is required: audio, images and fonts are stored with LFS (`game/.gitattributes`). Run `git lfs install` once before cloning.

Scene flow: menu → café (selling spot) → drone search → hunt → converter → café.

Main scenes:
- Main menu: `res://Menu-Dependencies/menu.tscn`
- Café / selling spot: `res://selling-spot/selling-spot.tscn`
- Drone search: `res://SearchGame/search_game.tscn`
- Hunt: `res://Game/Gameplay.tscn`
- Converter: `res://Convertor/Convert.tscn`
- Loading screen: `res://Loading-Dependencies/loading.tscn`

Autoloads (`game/project.godot`):
- `Globals` (`res://globals.gd`): shared state, next scene for the loading screen
- `SceneTransition`, `SceneInOut`: scene change effects
- `CurrencyDisplay`: coin HUD
- `Settings`: gear button, volume, reset progress
- `Sfx`: sound effects
- `MusicManager`: music per scene
- `GlobalInventory` (`res://global_inventory.gd`): monsters, cocktails, coins; saves to `user://inventory_save.json`

Tests: `godot --headless --path game res://tests/run_tests.tscn` (exit code 1 on failure).

Export: Project → Export. Presets: **Monster Cocktails** (web; writes to `../release/itch-web/index.html`, outside the repo) and **Windows Desktop**.

High-level architecture (Godot client)
```mermaid
flowchart TD
    subgraph Client [Godot Client]
        Scenes[[Scenes]] --> |Transitions| SceneTransition
        Scenes --> |Zoom transitions| SceneInOut
        Scenes --> |HUD| CurrencyDisplay
        Scenes --> |Signals| GlobalInventory
        Scenes --> |Music events| MusicManager
        GlobalInventory --> |Save and load| Save[(user://inventory_save.json)]
    end
```

Typical scene flow
```mermaid
sequenceDiagram
    participant Boot as Boot (Globals)
    participant Load as Loading.tscn
    participant Menu as Menu.tscn
    participant Cafe as selling-spot.tscn
    participant Search as search_game.tscn
    participant Game as Gameplay.tscn
    participant Conv as Convert.tscn
    participant HUD as CurrencyDisplay

    Boot->>Load: Preload res://Loading-Dependencies/loading.tscn
    Load->>Menu: Change scene → res://Menu-Dependencies/menu.tscn
    Menu->>Cafe: Play
    Cafe->>Search: Look for monsters
    Search->>Game: Zone found, tap the drone
    Game->>HUD: coins_changed (win and streak bonus)
    Game->>Cafe: Back to café
    Cafe->>Conv: Make cocktails
    Conv->>Cafe: Sell cocktails to customers
```

## Backend (`backend/`)

The game does not call this API any more. It is kept for the marketplace and only needs to run if the marketplace does.

```bash
cd backend
cp .envExample .env   # fill in MongoDB, JWT secret, Solana RPC, authority key, mint addresses
npm install
npm run dev
```

Or with Docker from the repository root: `docker compose up --build`. The port is open on the local machine only (`127.0.0.1:3001`), because the server trusts the address its reverse proxy reports; put nginx or another proxy in front of it.

The server does not start without `MONGODB_URI` and `JWT_SECRET`. In production the secret must be at least 32 characters, for example from `openssl rand -hex 32`.

Tests: `npm test` (unit) and `npm run test:integration` (in-memory MongoDB, Solana mocked).

How minting works: a client calls `POST /game/hunt/start` and `POST /game/hunt/finish` around each hunt; caught monsters become credits on the server. `POST /tokens/mint` spends 1, 2 or 3 credits (Apple Juice, Orange Juice, Grape Soda), with a daily cap and cooldown per wallet. The limits are in `backend/config/rules.js` and can be set with environment variables (see `backend/.envExample`).

Cloud save: a logged-in client can back up its progress with `GET`/`PUT /game/save` (checked and trimmed by `backend/utils/save.js`). The server never uses this backup for minting or the marketplace.

Marketplace: a listing needs the seller's escrow deposit signature, and a purchase needs the buyer's SOL payment signature. Both are checked on chain and can be used once, and a payment made before the listing existed does not count.

Listings with the status `pending` need a person: a token transfer failed, or its result is unknown. The signature is stored in `deliverySignature` before the transfer is sent, so look it up in a Solana explorer first. Send again only if that transaction failed, or is still not there after 5 minutes. No signature means nothing was sent, except on listings that became `pending` before 1.3.2: for those, check the escrow account's history first. With a `buyer` the tokens belong to the buyer, without one it is a refund to the seller. A buyer who paid but lost the listing to someone else (error 400 or 409) is not recorded: ask for their payment signature.

Never commit `.env` or keypair files. The root `.gitignore` ignores `*.json` for this reason (except `package.json`, `package-lock.json`, `tsconfig.json` and the Godot project's files).

## Marketplace (`markerplace/`)

```bash
cd markerplace
npm install
npm run dev      # or: npm run build && npm run preview
```

## CI

`.github/workflows/ci.yml` runs on every pull request and push to `main`: backend unit and integration tests, the marketplace build, the game tests, and a web export (downloadable as the `web-build` artifact).

## Docs

- Architecture: `docs/Architecture.md`
- Scenes: `docs/Scenes.md`
- Scripts and APIs: `docs/Scripts.md`
- Systems: `docs/Systems/` (Inventory, Currency, Converter, Music, SearchGame)
- Inputs: `docs/Inputs.md`
- Assets: `docs/Assets.md`
- Contributing: `docs/Contributing.md`
- Glossary: `docs/Glossary.md`
