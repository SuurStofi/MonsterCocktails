# Usage: python3 tools/make_sfx.py game/Sfx/sounds   (needs numpy)
# Synthesize small placeholder sound effects (22.05 kHz mono 16-bit WAV).
import numpy as np, wave, sys, os
SR = 22050
out = sys.argv[1]
rng = np.random.default_rng(7)

def env(n, attack=0.005, release=0.1):
    t = np.arange(n) / SR
    a = np.clip(t / attack, 0, 1)
    r = np.exp(-t / release)
    return a * r

def tone(freq_start, freq_end, dur, wave_type='sine', release=0.15):
    n = int(SR * dur)
    f = np.geomspace(freq_start, freq_end, n)
    phase = 2 * np.pi * np.cumsum(f) / SR
    if wave_type == 'square':
        s = np.sign(np.sin(phase)) * 0.5
    elif wave_type == 'tri':
        s = 2 / np.pi * np.arcsin(np.sin(phase))
    else:
        s = np.sin(phase)
    return s * env(n, release=release)

def noise(dur, release=0.1, lowpass=0.0):
    n = int(SR * dur)
    s = rng.uniform(-1, 1, n)
    if lowpass:
        k = int(lowpass)
        s = np.convolve(s, np.ones(k) / k, mode='same')
    return s * env(n, release=release)

def seq(*parts, gap=0.0):
    g = np.zeros(int(SR * gap))
    out = []
    for p in parts:
        out += [p, g]
    return np.concatenate(out)

def mix(*parts):
    n = max(len(p) for p in parts)
    return sum(np.pad(p, (0, n - len(p))) for p in parts)

def save(name, s, vol=0.6):
    s = s / (np.max(np.abs(s)) + 1e-9) * vol
    data = (s * 32767).astype(np.int16)
    with wave.open(os.path.join(out, name + '.wav'), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(data.tobytes())

save('hook_fire', mix(noise(0.18, release=0.06, lowpass=3), tone(900, 300, 0.18, release=0.08) * 0.5), 0.45)
save('catch', seq(tone(523, 523, 0.09, 'tri', 0.08), tone(659, 659, 0.09, 'tri', 0.08), tone(784, 784, 0.16, 'tri', 0.12)), 0.55)
save('box_drop', mix(tone(140, 50, 0.35, release=0.12), noise(0.12, release=0.04, lowpass=12) * 0.6), 0.7)
save('dodge', tone(250, 900, 0.22, 'square', release=0.12), 0.3)
save('miss', tone(500, 220, 0.25, 'tri', release=0.12), 0.4)
save('converter_done', seq(*[tone(f, f, 0.08, 'tri', 0.1) for f in (784, 988, 1175, 1568)]), 0.5)
save('coins', seq(tone(1319, 1319, 0.07, 'square', 0.05), tone(1760, 1760, 0.18, 'square', 0.1)), 0.3)
save('win', seq(*[tone(f, f, 0.12, 'tri', 0.12) for f in (523, 659, 784)], tone(1047, 1047, 0.4, 'tri', 0.3)), 0.55)
save('lose', seq(*[tone(f, f * 0.97, 0.18, 'tri', 0.15) for f in (392, 349, 311)], tone(262, 247, 0.45, 'tri', 0.3)), 0.5)
save('click', tone(1200, 800, 0.04, 'tri', release=0.02), 0.35)
