import crypto from 'crypto';
import express from 'express';
import rateLimit from 'express-rate-limit';
import User from '../models/User.js';
import { authenticateToken } from '../middleware/auth.js';
import { RULES } from '../config/rules.js';
import { sanitizeSave } from '../utils/save.js';

const router = express.Router();

const huntLimiter = rateLimit({
  windowMs: 60 * 1000,
  max: 20,
  message: { error: 'Too many hunt requests. Please slow down.' },
  standardHeaders: true,
  legacyHeaders: false,
});

// The game calls this when a hunt starts. Starting a new hunt abandons any unfinished one.
router.post('/hunt/start', huntLimiter, authenticateToken, async (req, res) => {
  try {
    const huntId = crypto.randomUUID();
    const user = await User.findByIdAndUpdate(
      req.user.userId,
      { $set: { activeHuntId: huntId, activeHuntStartedAt: new Date() } },
      { returnDocument: 'after' }
    );
    if (!user) {
      return res.status(404).json({ error: 'User not found' });
    }
    res.json({ huntId, minSeconds: RULES.HUNT_MIN_SECONDS, maxMonsters: RULES.HUNT_MAX_MONSTERS });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: 'Server error' });
  }
});

// The game calls this when the hunt ends. Caught monsters become credits that minting spends.
router.post('/hunt/finish', huntLimiter, authenticateToken, async (req, res) => {
  try {
    const { huntId } = req.body;
    const caught = Number(req.body.caught);

    if (typeof huntId !== 'string' || !huntId) {
      return res.status(400).json({ error: 'huntId is required' });
    }
    if (!Number.isInteger(caught) || caught < 0 || caught > RULES.HUNT_MAX_MONSTERS) {
      return res.status(400).json({ error: `caught must be a whole number from 0 to ${RULES.HUNT_MAX_MONSTERS}` });
    }

    const latestStart = new Date(Date.now() - RULES.HUNT_MIN_SECONDS * 1000);

    // Close the hunt atomically, so the same huntId can only be finished once.
    const user = await User.findOneAndUpdate(
      { _id: req.user.userId, activeHuntId: huntId, activeHuntStartedAt: { $lte: latestStart } },
      { $set: { activeHuntId: null, activeHuntStartedAt: null } },
      { returnDocument: 'before' }
    );

    if (!user) {
      const current = await User.findById(req.user.userId);
      if (current && current.activeHuntId === huntId) {
        return res.status(400).json({ error: 'Hunt finished too quickly' });
      }
      return res.status(400).json({ error: 'Unknown or already finished hunt' });
    }

    // Two atomic steps (add, then cap), so a mint running at the same time is never overwritten.
    await User.updateOne({ _id: user._id }, { $inc: { monsterCredits: caught } });
    await User.updateOne(
      { _id: user._id, monsterCredits: { $gt: RULES.MAX_MONSTER_CREDITS } },
      { $set: { monsterCredits: RULES.MAX_MONSTER_CREDITS } }
    );
    const credits = (await User.findById(user._id))?.monsterCredits ?? 0;

    res.json({ success: true, caught, monsterCredits: credits });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: 'Server error' });
  }
});

router.get('/status', authenticateToken, async (req, res) => {
  try {
    const user = await User.findById(req.user.userId);
    if (!user) {
      return res.status(404).json({ error: 'User not found' });
    }
    res.json({
      monsterCredits: user.monsterCredits,
      mintsToday: user.mintDay === new Date().toISOString().slice(0, 10) ? user.mintsToday : 0,
      mintDailyCap: RULES.MINT_DAILY_CAP,
      mintCooldownSeconds: RULES.MINT_COOLDOWN_SECONDS,
    });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: 'Server error' });
  }
});

const saveLimiter = rateLimit({
  windowMs: 60 * 1000,
  max: 30,
  message: { error: 'Too many save requests. Please slow down.' },
  standardHeaders: true,
  legacyHeaders: false,
});

// Cloud save: the game's latest backup, or null if there is none yet.
router.get('/save', saveLimiter, authenticateToken, async (req, res) => {
  try {
    const user = await User.findById(req.user.userId).select('cloudSave cloudSaveAt');
    if (!user) {
      return res.status(404).json({ error: 'User not found' });
    }
    res.json({ save: user.cloudSave ?? null, savedAt: user.cloudSaveAt || 0 });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: 'Server error' });
  }
});

// Upload a backup. An older save than the stored one is refused with 409, so a device with
// stale progress cannot overwrite newer progress from another device.
router.put('/save', saveLimiter, authenticateToken, async (req, res) => {
  try {
    const checked = sanitizeSave(req.body?.save, Number(req.body?.savedAt));
    if (checked.error) {
      return res.status(400).json({ error: checked.error });
    }
    const updated = await User.findOneAndUpdate(
      { _id: req.user.userId, cloudSaveAt: { $not: { $gte: checked.savedAt } } },
      { $set: { cloudSave: checked.save, cloudSaveAt: checked.savedAt } },
      { returnDocument: 'after' }
    ).select('cloudSaveAt');
    if (!updated) {
      const user = await User.findById(req.user.userId).select('cloudSaveAt');
      if (!user) {
        return res.status(404).json({ error: 'User not found' });
      }
      return res.status(409).json({ error: 'A newer save exists', savedAt: user.cloudSaveAt });
    }
    res.json({ savedAt: updated.cloudSaveAt });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: 'Server error' });
  }
});

export default router;
