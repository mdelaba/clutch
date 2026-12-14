// General MIDI piano via webaudiofontdata (loader from references/render-recipe.md, piano and strings).
import { registerSound, getAudioContext } from 'superdough';
import { noteToMidi, freqToMidi } from '@strudel/core';
const BASE = 'https://felixroos.github.io/webaudiofontdata/sound';
const FONTS = { gm_string_ensemble_1: "0480_FluidR3_GM_sf2_file", gm_harp: "0460_FluidR3_GM_sf2_file", gm_nylon: "0240_FluidR3_GM_sf2_file", gm_recorder: "0740_FluidR3_GM_sf2_file", gm_flute: "0730_FluidR3_GM_sf2_file", gm_fiddle: "1100_FluidR3_GM_sf2_file", gm_dulcimer: "0150_FluidR3_GM_sf2_file", gm_pizz: "0450_FluidR3_GM_sf2_file", gm_cello: "0420_FluidR3_GM_sf2_file", gm_timpani: "0470_FluidR3_GM_sf2_file", gm_brass: "0610_FluidR3_GM_sf2_file", gm_horn: "0600_FluidR3_GM_sf2_file", gm_choir: "0520_FluidR3_GM_sf2_file", gm_harpsichord: "0060_FluidR3_GM_sf2_file", gm_acoustic_bass: "0320_FluidR3_GM_sf2_file", gm_trumpet: "0560_FluidR3_GM_sf2_file", gm_viola: "0410_FluidR3_GM_sf2_file", gm_contrabass: "0430_FluidR3_GM_sf2_file", gm_string_ensemble_2: "0490_FluidR3_GM_sf2_file" };
const zones = {}, bufs = {};
async function getZones(f) { return zones[f] ??= (async () => { const t = await (await fetch(`${BASE}/${f}.js`)).text(); const [, r] = t.split('={'); return new Function('return {' + r)().zones; })(); }
async function getBuf(f, midi, ctx) {
  const z = (await getZones(f)).find(z => z.keyRangeLow <= midi && z.keyRangeHigh + 1 >= midi);
  if (!z) throw new Error('no zone ' + f + ' ' + midi);
  const key = f + ':' + z.keyRangeLow + ':' + z.keyRangeHigh;
  bufs[key] ??= (async () => { const bin = Buffer.from(z.file, 'base64'); const ab = bin.buffer.slice(bin.byteOffset, bin.byteOffset + bin.length); return ctx.decodeAudioData(ab); })();
  return { buffer: await bufs[key], zone: z };
}
export function registerGm() {
  for (const [name, f] of Object.entries(FONTS)) registerSound(name, async (t, v, onended) => {
    const ctx = getAudioContext();
    const midi = v.freq ? freqToMidi(v.freq) : typeof v.note === 'number' ? v.note : noteToMidi(v.note ?? 'c3');
    const { buffer, zone } = await getBuf(f, midi, ctx);
    const src = ctx.createBufferSource(); src.buffer = buffer;
    src.playbackRate.value = Math.pow(2, (100 * midi - (zone.originalPitch - 100 * zone.coarseTune - zone.fineTune)) / 1200);
    if (zone.loopStart > 1 && zone.loopStart < zone.loopEnd) { src.loop = true; src.loopStart = zone.loopStart / zone.sampleRate; src.loopEnd = zone.loopEnd / zone.sampleRate; }
    const g = ctx.createGain(), dur = v.duration ?? 0.5, rel = v.release ?? 0.3, end = t + dur;
    const att = v.attack ?? 0.005; g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(0.5, t + att); g.gain.setValueAtTime(0.5, end); g.gain.linearRampToValueAtTime(0, end + rel);
    src.connect(g); src.start(t); src.stop(end + rel + 0.01); src.onended = () => onended();
    return { node: g, stop: () => {}, nodes: { source: [src] } };
  }, { type: 'soundfont' });
}
