// Creates FajrRise's own alarm sounds from scratch, so there is no copyright
// to clear. Run: node tool/make_sounds.mjs
import { writeFileSync } from 'node:fs';

const RATE = 16000, SECONDS = 20;

// Bell: a few inharmonic partials that fade at different speeds.
const bell = (f, t) => t < 0 ? 0 :
  [[1, 1, 2.2], [2, 0.5, 3.2], [2.76, 0.35, 4.5], [5.4, 0.15, 7]]
    .reduce((s, [k, a, d]) => s + a * Math.exp(-d * t) * Math.sin(2 * Math.PI * f * k * t), 0) / 2;

const melody = (notes, gap) => (t) => {
  let sum = 0;
  const now = Math.floor(t / gap);
  for (let i = Math.max(0, now - 4); i <= now; i++) sum += bell(notes[i % notes.length], t - i * gap);
  return sum;
};
const beeps = (t) => {
  const p = t % 1, on = p < 0.6 && (p % 0.2) < 0.13;
  return on ? 0.6 * Math.sin(2 * Math.PI * 880 * t) + 0.4 * Math.sin(2 * Math.PI * 1760 * t) : 0;
};

const sounds = {
  dawn: { wave: melody([523.25, 659.25, 783.99, 1046.5], 0.9), from: 0.15 },
  rise: { wave: melody([659.25, 783.99, 987.77, 783.99, 1174.66], 0.45), from: 0.35 },
  strong: { wave: beeps, from: 0.9 },
};

for (const [name, { wave, from }] of Object.entries(sounds)) {
  const n = RATE * SECONDS, data = Buffer.alloc(44 + n * 2);
  data.write('RIFF', 0); data.writeUInt32LE(36 + n * 2, 4); data.write('WAVEfmt ', 8);
  data.writeUInt32LE(16, 16); data.writeUInt16LE(1, 20); data.writeUInt16LE(1, 22);
  data.writeUInt32LE(RATE, 24); data.writeUInt32LE(RATE * 2, 28);
  data.writeUInt16LE(2, 32); data.writeUInt16LE(16, 34);
  data.write('data', 36); data.writeUInt32LE(n * 2, 40);
  for (let i = 0; i < n; i++) {
    const t = i / RATE;
    const gain = from + (1 - from) * Math.min(1, t / (SECONDS * 0.8));
    const v = Math.max(-1, Math.min(1, wave(t) * gain * 0.95));
    data.writeInt16LE(Math.round(v * 32767), 44 + i * 2);
  }
  writeFileSync(new URL(`../sounds/res/raw/${name}.wav`, import.meta.url), data);
}
