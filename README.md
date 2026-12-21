# Monster Cocktails: monorepo (Godot 4.7 + React/Vite + Node)

- Game: https://app.monster-cocktail.com/
- Marketplace: https://marketplace.monster-cocktail.com/
- Website: https://monster-cocktail.com/

## What is in this repository

| Folder | What | Stack |
|---|---|---|
| `game/` | The game | Godot 4.7, GDScript, GL Compatibility, web export with Phantom wallet |
| `backend/` | API: wallet login, token mint/burn, marketplace | Node.js, Express, MongoDB, Solana (SPL tokens) |
| `markerplace/` | Marketplace web app | React, Vite, Tailwind, Solana Wallet Adapter |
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
- `CurrencyDisplay`: coins / SOL HUD
- `WalletManager`: Phantom connect and message signing (JavaScript bridge, web only)
- `ApiManager`: REST calls to the backend
- `UserManager`: logged-in user data
- `MusicManager`: music per scene
- `GlobalInventory` (`res://global_inventory.gd`): monsters, cocktails, coins; saves to `user://inventory_save.json`

Tests: `godot --headless --path game res://tests/run_tests.tscn` (exit code 1 on failure).

Export: Project → Export. Presets: **Web** (writes to `../release/itch-web/index.html`, outside the repo) and **Windows Desktop**.

High-level architecture (Godot client)
```mermaid
flowchart TD
    subgraph Client [Godot Client]
        Scenes[[Scenes]] --> |Transitions| SceneTransition
        Scenes --> |Zoom transitions| SceneInOut
        Scenes --> |HUD| CurrencyDisplay
        Scenes --> |Signals| GlobalInventory
        Scenes --> |Music events| MusicManager
        Scenes --> |Wallet connect, Auth| WalletManager
        WalletManager --> |REST| ApiManager
        ApiManager --> |User data| UserManager
        UserManager --> Scenes
    end

    ApiManager --> |HTTPS| Backend[(Monster Cocktails API)]
```

Typical scene flow
```mermaid
sequenceDiagram
    participant Boot as Boot (Globals)
    participant Load as Loading.tscn
    participant Menu as Menu.tscn
    participant Game as Gameplay.tscn
    participant HUD as CurrencyDisplay

    Boot->>Load: Preload res://Loading-Dependencies/loading.tscn
    Load->>Menu: Change scene → res://Menu-Dependencies/menu.tscn
    Menu->>WalletManager: Connect wallet (web/Phantom)
    WalletManager->>ApiManager: get_nonce(walletAddress)
    WalletManager->>WalletManager: sign(nonce) via JS bridge
    WalletManager->>ApiManager: verify_signature(addr, signature)
    ApiManager-->>UserManager: auth token + user data
    UserManager-->>HUD: balance_updated(coins)
    Menu->>Game: Start → SceneTransition.change_scene(Gameplay.tscn)
    Game->>HUD: show() and update on coins_changed
```

## Backend (`backend/`)

```bash
cd backend
cp .envExample .env   # fill in MongoDB, JWT secret, Solana RPC, authority key, mint addresses
npm install
npm run dev
```

Or with Docker from the repository root: `docker compose up --build` (port 3001).

Tests: `npm test` (unit) and `npm run test:integration` (in-memory MongoDB, Solana mocked).

How minting works: the game calls `POST /game/hunt/start` and `POST /game/hunt/finish` around each hunt; caught monsters become credits on the server. `POST /tokens/mint` spends 1, 2 or 3 credits (Apple Juice, Orange Juice, Grape Soda), with a daily cap and cooldown per wallet. The limits are in `backend/config/rules.js` and can be set with environment variables (see `backend/.envExample`).

Cloud save: when a wallet is logged in, the game also backs up its local progress with `GET`/`PUT /game/save` (checked and trimmed by `backend/utils/save.js`). The server never uses this backup for minting or the marketplace.

Marketplace: a listing needs the seller's escrow deposit signature, and a purchase needs the buyer's SOL payment signature. Both are checked on chain and can be used once.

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
