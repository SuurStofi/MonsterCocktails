// Cloud save ("Autosave" in the early concept diagram): checks and trims what the game uploads.
// The save is a backup of the player's local progress only. The server never reads it for
// minting or the marketplace; those use hunt credits and on-chain checks.

export const MONSTERS = ['Blue Monster', 'Purple Monster', 'Violet Monster', 'Orange Monster'];
export const COCKTAILS = ['Basic Juice', 'Double Mix', 'Triple Blast'];
export const UPGRADES = ['hook_range', 'hook_speed', 'chamber_speed'];
const MAX_UPGRADE_LEVEL = 3;
export const MAX_SAVE_BYTES = 8192;
const MAX_COUNT = 100000;
const MAX_COINS = 1e9;
const MAX_HINTS = 50;
const FUTURE_SLACK_SECONDS = 300;

const isPlainObject = (v) => v !== null && typeof v === 'object' && !Array.isArray(v);
const count = (v, max = MAX_COUNT) =>
  Number.isFinite(v) && v >= 0 && v <= max ? Math.floor(v) : null;

// Returns { save, savedAt } or { error }.
export function sanitizeSave(data, savedAt, nowSeconds = Date.now() / 1000) {
  if (!isPlainObject(data)) return { error: 'Save data must be an object' };
  if (!Number.isFinite(savedAt) || savedAt <= 0) return { error: 'savedAt must be a unix time in seconds' };
  if (savedAt > nowSeconds + FUTURE_SLACK_SECONDS) return { error: 'savedAt is in the future' };
  if (JSON.stringify(data).length > MAX_SAVE_BYTES) return { error: 'Save is too large' };

  const save = {
    version: 1, monsters: {}, cocktails: {}, coins: 0, solana: 0, seen_hints: {},
    upgrades: {}, total_wins: 0, streak: 0, last_win_day: '',
  };
  for (const [field, names] of [['monsters', MONSTERS], ['cocktails', COCKTAILS]]) {
    const src = isPlainObject(data[field]) ? data[field] : {};
    for (const name of names) {
      const n = count(src[name] ?? 0);
      if (n === null) return { error: `Invalid ${field} count for ${name}` };
      save[field][name] = n;
    }
  }
  const coins = count(data.coins ?? 0, MAX_COINS);
  if (coins === null) return { error: 'Invalid coins' };
  save.coins = coins;
  const solana = Number(data.solana ?? 0);
  if (!Number.isFinite(solana) || solana < 0 || solana > MAX_COINS) return { error: 'Invalid solana' };
  save.solana = solana;
  const hints = isPlainObject(data.seen_hints) ? Object.entries(data.seen_hints) : [];
  for (const [key, value] of hints.slice(0, MAX_HINTS)) {
    if (typeof key === 'string' && key.length <= 40 && value === true) save.seen_hints[key] = true;
  }
  const upgrades = isPlainObject(data.upgrades) ? data.upgrades : {};
  for (const key of UPGRADES) {
    const level = count(upgrades[key] ?? 0, MAX_UPGRADE_LEVEL);
    if (level === null) return { error: `Invalid upgrade level for ${key}` };
    save.upgrades[key] = level;
  }
  for (const field of ['total_wins', 'streak']) {
    const n = count(data[field] ?? 0);
    if (n === null) return { error: `Invalid ${field}` };
    save[field] = n;
  }
  const day = data.last_win_day ?? '';
  if (typeof day !== 'string' || (day !== '' && !/^\d{4}-\d{2}-\d{2}$/.test(day))) {
    return { error: 'Invalid last_win_day' };
  }
  save.last_win_day = day;
  return { save, savedAt };
}
