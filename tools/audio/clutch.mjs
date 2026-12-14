// Clutch score. usage (from beat-studio/render, next to its node_modules): node clutch.mjs ranch <out.wav>
import * as wa from 'node-web-audio-api';
import fs from 'node:fs';
for (const k of Object.keys(wa)) globalThis[k] = wa[k];
await import('@strudel/core');
const sd = await import('superdough');
const gmMod = await import('./gm_cl.mjs');

const SONG = process.argv[2] || 'ranch';
const OUT = process.argv[3] || `${SONG}.wav`;

// chord tables: [bass, tones low->high]
const CH = {
  Dm: ['d2', ['d3', 'a3', 'd4', 'f4', 'a4']], C: ['c2', ['c3', 'g3', 'c4', 'e4', 'g4']], G: ['g1', ['g2', 'd3', 'g3', 'b3', 'd4']],
  F: ['f2', ['f3', 'c4', 'f4', 'a4', 'c5']], Am: ['a1', ['a2', 'e3', 'a3', 'c4', 'e4']], E: ['e2', ['e3', 'b3', 'e4', 'g#4', 'b4']],
  D: ['d2', ['d3', 'a3', 'd4', 'f#4', 'a4']], A: ['a1', ['a2', 'e3', 'a3', 'c#4', 'e4']], Bb: ['a#1', ['a#2', 'f3', 'a#3', 'd4', 'f4']],
  Gm: ['g2', ['g3', 'd4', 'g4', 'a#4', 'd5']], Em: ['e2', ['e3', 'b3', 'e4', 'g4', 'b4']], B: ['b1', ['b2', 'f#3', 'b3', 'd#4', 'f#4']],
  Cm: ['c2', ['c3', 'g3', 'c4', 'd#4', 'g4']], Ab: ['g#1', ['g#2', 'd#3', 'g#3', 'c4', 'd#4']], Fm: ['f2', ['f3', 'c4', 'f4', 'g#4', 'c5']],
  Gmaj: ['g1', ['g2', 'd3', 'g3', 'b3', 'd4']], Eb: ['d#2', ['d#3', 'a#3', 'd#4', 'g4', 'a#4']],
  Bm: ['b1', ['b2', 'f#3', 'b3', 'd4', 'f#4']],
};

// Clutch: one bright, adventurous loop for the ranch.
const SONGS = {
  ranch: { bpm: 104, beats: 4, steps: 8, chords: ['D', 'A', 'Bm', 'Gmaj', 'D', 'A', 'Gmaj', 'A'], lead: 'gm_fiddle', arp: 'gm_nylon', pad: 'gm_string_ensemble_1', bass: 'gm_acoustic_bass', hats: true,
    melA: ['f#4 _ a4 _ d5 _ a4 _', 'e5 _ _ _ c#5 _ a4 _', 'd5 _ b4 _ f#4 _ b4 _', 'g4 _ _ _ ~ ~ b4 _', 'a4 _ f#4 _ a4 _ d5 _', 'c#5 _ e5 _ a5 _ _ _', 'b4 _ d5 _ g5 _ f#5 _', 'e5 _ _ _ ~ ~ ~ ~'],
    melB: ['d5 _ _ f#5 e5 _ d5 _', 'c#5 _ _ _ a4 _ _ _', 'b4 _ d5 _ f#5 _ d5 _', 'b4 _ _ _ g4 _ _ _', 'f#4 _ g4 _ a4 _ b4 _', 'c#5 _ _ _ e5 _ _ _', 'd5 _ c#5 _ b4 _ g4 _', 'a4 _ _ _ _ _ ~ ~'],
    sections: [['pad arp bass', 4], ['pad arp bass drum lead:A', 8], ['arp bass drum lead:B', 8], ['pad arp bass drum', 4], ['pad arp bass drum lead:A', 8]] },
};

const S = SONGS[SONG];
const SR = 44100;
const BEAT = 60 / S.bpm;
const BAR = BEAT * S.beats;
const STEP = BAR / S.steps;
const BARS = S.sections.reduce((a, s) => a + s[1], 0);
const LEN = BARS * BAR;
const ctx = new wa.OfflineAudioContext(2, Math.ceil(SR * (LEN + 6)), SR);
sd.setAudioContext(ctx);
await sd.registerSynthSounds();
globalThis.window = globalThis;
await sd.initAudio({ maxPolyphony: 100000 });
await sd.samples('github:tidalcycles/dirt-samples');
gmMod.registerGm();

const rnd = (() => { let x = 12345; return () => ((x = (x * 1103515245 + 12345) % 2147483648) / 2147483648); })();
let errs = 0, count = 0;
async function play(v, t, dur) {
  try { await sd.superdough(v, Math.max(0.001, t), dur, 1 / BAR, t / BAR); count++; } catch (e) { errs++; if (errs < 4) console.log('ERR', v.s, e.message); }
}

let bar0 = 0;
for (const [layers, n] of S.sections) {
  const L = layers.split(' ');
  for (let b = 0; b < n; b++) {
    const bar = bar0 + b, t0 = bar * BAR;
    const [bass, tones] = CH[S.chords[bar % 8]];
    const human = () => (rnd() - 0.5) * 0.012;
    if (L.includes('pad') && S.pad)
      for (const nt of tones.slice(1, 4)) await play({ s: S.pad, note: nt, gain: 0.32, duration: BAR * 0.98, release: 0.6, attack: 0.25, room: 0.35, roomsize: 6, orbit: 1, pan: 0.45 }, t0, BAR);
    if (L.includes('choir') && S.choir)
      for (const nt of tones.slice(2, 5)) await play({ s: S.choir, note: nt, gain: 0.22, duration: BAR * 0.98, release: 0.8, attack: 0.35, room: 0.5, roomsize: 8, orbit: 1 }, t0, BAR);
    if (L.includes('bass') && S.bass) {
      await play({ s: S.bass, note: bass.replace(/\d/, d => String(+d + 1)), gain: 0.5, duration: BEAT * 1.8, release: 0.3, orbit: 2 }, t0, BEAT * 2);
      if (S.beats === 4) await play({ s: S.bass, note: tones[1].replace(/\d/, d => String(+d - 1 + 1)), gain: 0.4, duration: BEAT * 1.6, release: 0.3, orbit: 2 }, t0 + BEAT * 2, BEAT * 2);
    }
    if (L.includes('arp')) {
      const order = S.steps === 6 ? [0, 1, 2, 3, 4, 3] : [0, 1, 2, 3, 4, 3, 2, 1];
      for (let k = 0; k < S.steps; k++) {
        const nt = tones[order[k]];
        await play({ s: S.arp, note: nt, gain: k % (S.steps / 2) === 0 ? 0.42 : 0.3, duration: STEP * 2.2, release: 0.6, room: 0.3, roomsize: 4, orbit: 3, pan: 0.55 }, t0 + k * STEP + human(), STEP);
      }
    }
    const lead = L.find(x => x.startsWith('lead:'));
    if (lead) {
      const mel = lead.endsWith('A') ? S.melA : S.melB;
      const steps = mel[bar % 8].split(' ');
      for (let k = 0; k < steps.length; k++) {
        const nt = steps[k];
        if (nt === '~' || nt === '_') continue;
        let len = 1; while (k + len < steps.length && steps[k + len] === '_') len++;
        await play({ s: S.lead, note: nt, gain: 0.5, duration: STEP * len * 0.92, release: 0.25, attack: 0.02, room: 0.3, roomsize: 5, orbit: 4, pan: 0.5 }, t0 + k * STEP + human(), STEP * len);
      }
    }
    if (L.includes('drum')) {
      for (let bt = 0; bt < S.beats; bt++) {
        const strong = bt === 0 || (S.beats === 4 && bt === 2);
        await play({ s: strong ? 'lt' : 'mt', gain: strong ? 0.45 : 0.22, lpf: 1800, room: 0.2, orbit: 5 }, t0 + bt * BEAT + human() * 0.5, BEAT);
        if (S.hats) await play({ s: 'hh', gain: 0.08, lpf: 6000, orbit: 5 }, t0 + bt * BEAT + BEAT / 2, BEAT / 2);
      }
    }
    if (L.includes('timp')) {
      await play({ s: 'gm_timpani', note: bass.replace(/\d/, d => String(+d + 1)), gain: 0.55, duration: BEAT, release: 1.2, room: 0.4, roomsize: 6, orbit: 6 }, t0, BEAT);
      if (bar % 4 === 3) for (let r = 0; r < 6; r++) await play({ s: 'gm_timpani', note: 'a2', gain: 0.18 + r * 0.04, duration: 0.2, release: 0.3, orbit: 6 }, t0 + BEAT * 2 + r * BEAT / 3, 0.2);
    }
  }
  bar0 += n;
}
console.log('notes', count, 'errors', errs, 'bars', BARS, 'secs', LEN.toFixed(1));
const buf = await ctx.startRendering();
const Lc = buf.getChannelData(0), Rc = buf.getChannelData(1);
const n = Math.round(LEN * SR);
// wrap the reverb tail onto the start so the loop is seamless
for (let i = n; i < Lc.length; i++) { Lc[i - n] += Lc[i]; Rc[i - n] += Rc[i]; }
let peak = 0;
for (let i = 0; i < n; i++) { Lc[i] = Math.tanh(Lc[i]); Rc[i] = Math.tanh(Rc[i]); peak = Math.max(peak, Math.abs(Lc[i]), Math.abs(Rc[i])); }
const gain = 0.8 / peak;
const out = Buffer.alloc(44 + n * 4);
out.write('RIFF', 0); out.writeUInt32LE(36 + n * 4, 4); out.write('WAVEfmt ', 8); out.writeUInt32LE(16, 16);
out.writeUInt16LE(1, 20); out.writeUInt16LE(2, 22); out.writeUInt32LE(SR, 24); out.writeUInt32LE(SR * 4, 28);
out.writeUInt16LE(4, 32); out.writeUInt16LE(16, 34); out.write('data', 36); out.writeUInt32LE(n * 4, 40);
let rms = 0;
for (let i = 0; i < n; i++) { out.writeInt16LE(Math.round(Lc[i] * gain * 32767), 44 + i * 4); out.writeInt16LE(Math.round(Rc[i] * gain * 32767), 46 + i * 4); rms += (Lc[i] * gain) ** 2; }
fs.writeFileSync(OUT, out);
console.log('raw peak', peak.toFixed(3), 'rms', Math.sqrt(rms / n).toFixed(3), 'wrote', OUT);
process.exit(0);
