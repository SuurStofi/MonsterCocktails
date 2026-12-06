// Server-side game rules. Every number can be changed with an environment variable.
const int = (name, fallback) => {
  const value = parseInt(process.env[name], 10);
  return Number.isFinite(value) ? value : fallback;
};

export const RULES = {
  // Login
  NONCE_TTL_SECONDS: int('NONCE_TTL_SECONDS', 300),
  LOGIN_DOMAIN: process.env.LOGIN_DOMAIN || 'monster-cocktail.com',

  // Hunts: a hunt must last at least this long, and can award at most this many monsters
  HUNT_MIN_SECONDS: int('HUNT_MIN_SECONDS', 10),
  HUNT_MAX_MONSTERS: int('HUNT_MAX_MONSTERS', 4),
  // Unused monster credits a player can hold
  MAX_MONSTER_CREDITS: int('MAX_MONSTER_CREDITS', 12),

  // Minting
  MINT_DAILY_CAP: int('MINT_DAILY_CAP', 10),
  MINT_COOLDOWN_SECONDS: int('MINT_COOLDOWN_SECONDS', 20),
  // Requests per IP per minute to /tokens/mint (a second line of defence)
  MINT_RATE_LIMIT_PER_MINUTE: int('MINT_RATE_LIMIT_PER_MINUTE', 5),
};

// Monsters needed for each cocktail token (matches the converter: 1, 2 or 3 monsters)
export const MONSTERS_PER_TOKEN = {
  APPLE_JUICE: 1,
  ORANGE_JUICE: 2,
  GRAPE_SODA: 3,
};

export const TOKEN_ALIASES = {
  APPLE: 'APPLE_JUICE',
  ORANGE: 'ORANGE_JUICE',
  GRAPE: 'GRAPE_SODA',
};

export const normalizeTokenType = (tokenType) => {
  if (typeof tokenType !== 'string') return null;
  const upper = tokenType.toUpperCase();
  const type = TOKEN_ALIASES[upper] || upper;
  return MONSTERS_PER_TOKEN[type] ? type : null;
};

// UTC day as YYYY-MM-DD, used for the daily mint cap
export const utcDay = (date = new Date()) => date.toISOString().slice(0, 10);
