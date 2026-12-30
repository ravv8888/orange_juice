// Sound: decoding a movie's sounds to samples and keeping track of voices.
// The device itself is behind dev_* (device.goose, or silent.goose without one).
import std;
import math;
import swf;
import strings;
import vm;
import display;
import mp3;

var pcm: f32[>..];                             // every decoded sound, one after another

const IDX: i8[48] = [-1,2, -1,-1,2,4, -1,-1,-1,-1,2,4,6,8, -1,-1,-1,-1,-1,-1,-1,-1,1,2,4,6,8,10,13,16, 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0];
const STEPS: i32[89] = [7,8,9,10,11,12,13,14,16,17,19,21,23,25,28,31,34,37,41,45,50,55,60,66,73,80,88,97,107,118,130,143,157,173,190,209,230,253,279,307,337,371,408,449,494,544,598,658,724,796,876,963,1060,1166,1282,1411,1552,1707,1878,2066,2272,2499,2749,3024,3327,3660,4026,4428,4871,5358,5894,6484,7132,7845,8630,9493,10442,11487,12635,13899,15289,16818,18500,20350,22385,24623,27086,29794,32767];
fn adpcm(a: i64, end: i64, ch: i64, count: i64) {
    var r = rd(a, end);
    let bits = ub(r, 2) + 2;
    let base = match bits { 2 => 0, 3 => 2, 4 => 6, _ => 14 };
    var s: i64[2] = [0; 2]; var ix: i64[2] = [0; 2];
    var n = 0;
    while n < count && r.p < end {
        for c in ch { s[c] = sb(r, 16); ix[c] = ub(r, 6); pcm.push(s[c] / 32768.0 as f32); }
        n++;
        for k in 4095 {
            if n >= count || r.p >= end { break; }
            for c in ch {
                let v = ub(r, bits);
                let sign = 1 << (bits - 1);
                let m = v & (sign - 1);
                let st = STEPS[clamp(ix[c], 0, 88)] as i64;
                var d = st >> (bits - 1);
                for b in bits - 1 { if m >> (bits - 2 - b) & 1 == 1 { d += st >> b; } }
                s[c] = clamp(if v & sign != 0 { s[c] - d } else { s[c] + d }, -32768, 32767);
                ix[c] = clamp(ix[c] + IDX[base + m], 0, 88);
                pcm.push((s[c] / 32768.0) as f32);
            }
            n++;
        }
    }
}
fn decode_sound(i: i64) {
    let s = sounds[i];
    if s.pcm >= 0 { return; }
    sounds[i].pcm = pcm.len;
    let ch = if s.stereo { 2 } else { 1 };
    match s.fmt {
        0, 3 => {
            if s.bits16 { var p = s.off; while p + 1 < s.end { pcm.push((((D[p] as i64 | (D[p + 1] as i64) << 8) as! i16) / 32768.0) as f32); p += 2; } }
            else { for p in s.off..s.end { pcm.push(((D[p] as i64 - 128) / 128.0) as f32); } }
        },
        1 => { adpcm(s.off, s.end, ch, s.samples); },
        2 => {
            let info = decode_mp3(D[s.off..s.end], pcm);
            sounds[i].rate = info.rate;
            sounds[i].stereo = info.channels == 2;
            let skip = clamp(s.delay, 0, (pcm.len - sounds[i].pcm) / info.channels) * info.channels;
            sounds[i].pcm += skip;
        },
        _ => { warn(str("sound codec ", s.fmt, " is not supported")); },
    }
    var n = pcm.len - sounds[i].pcm;
    let nch = if sounds[i].stereo { 2 } else { 1 };
    n -= n % nch;
    if s.fmt == 2 && s.samples > 0 { n = min(n, s.samples * nch); }
    sounds[i].npcm = n;
}

// ---- voices -----------------------------------------------------------------------------

struct Voice { snd: i32, owner: i32, obj: i32, start: f64, from: f64, dur: f64, dev: u64, live: bool, stream: bool, vol: f64, pan: f64 }
var voices: Voice[>..];
var master_vol = 100.0; var master_pan = 0.0;

fn levels(v: i64) -> f64, f64 {
    let q = voices[v];
    var vol = master_vol / 100.0 * q.vol; var pan = clamp(master_pan / 100.0 + q.pan, -1.0, 1.0);
    if q.owner >= 0 {
        var d = q.owner as i64;
        while d > 0 { vol *= dos[d].vol / 100.0; pan = clamp(pan + dos[d].pan / 100.0, -1.0, 1.0); d = dos[d].parent; }
    }
    return clamp(vol, 0.0, 1.0), pan;
}
fn refresh_voices() { for i in voices.len { if voices[i].live && voices[i].dev != 0 { let v, p = levels(i); dev_set(voices[i].dev, v, p); } } }
// Starts sound `s` at `from` seconds; returns the voice's index, or -1.
fn play_sound(s: i64, owner: i64, obj: i64, from: f64, loops: i64, limit: i64) -> i64 {
    decode_sound(s);
    let q = sounds[s];
    let ch = if q.stereo { 2 } else { 1 };
    let len = q.npcm / ch / (q.rate as f64);
    var slot = -1;
    for i in voices.len { if !voices[i].live { slot = i; break; } }
    let one = max(0.0, len - from);
    let v = Voice { s as! i32, owner as! i32, obj as! i32, now_ms, from, (one + len * (loops - 1)) * 1000.0, 0, true, false, 1.0, 0.0 };
    if slot < 0 { voices.push(v); slot = voices.len - 1; } else { voices[slot] = v; }
    if q.npcm > 0 && one > 0.0 {
        if sounds[s].handle == 0 { sounds[s].handle = dev_load(s); }
        let vol, pan = levels(slot);
        voices[slot].dev = dev_play(s, vol, pan, loops > 1, from);
    }
    return slot;
}
fn voice_of(i: i64, obj: i64) -> bool { i < voices.len && voices[i].live && voices[i].obj == obj }
fn voice_time(i: i64) -> f64 { let v = voices[i]; let q = sounds[v.snd]; let len = q.npcm / (if q.stereo { 2 } else { 1 }) * 1000.0 / q.rate; let t = v.from * 1000.0 + now_ms - v.start; if len > 0.0 { t % len } else { 0.0 } }
fn stop_index(i: i64) { if voices[i].live { voices[i].live = false; if voices[i].dev != 0 { dev_stop(voices[i].dev); } } }
fn stop_sound(s: i64) { for i in voices.len { if voices[i].live && voices[i].snd == s { stop_index(i); } } }
fn stop_all_sounds() { for i in voices.len { stop_index(i); } for &d in dos { d.stream = 0; } }
// Stream handles are voice indexes plus one, with the start time mixed in by position in the list.
fn stop_voice(h: u64) { let i = (h - 1) as i64; if i < voices.len && voices[i].stream { stop_index(i); } }
fn voice_on(h: u64) -> bool { let i = (h - 1) as i64; i < voices.len && voices[i].live && voices[i].stream }
fn sound_playing(s: i64) -> bool { for v in voices { if v.live && v.snd == s { return true; } } false }

struct Ended { obj: i32 }
var ended: Ended[>..];
fn update_voices() {
    for i in voices.len {
        let v = voices[i];
        if v.live && now_ms - v.start >= v.dur { stop_index(i); if v.obj >= 0 { ended.push(Ended { v.obj }); } }
    }
}
fn start_sound_tag(m: i64, t: Tag) {
    var r = rd(t.p, t.end);
    if t.code == 89 { return; }
    let c = char_of(m, u16r(r));
    if c < 0 || chars[c].kind != C_SOUND { return; }
    start_info(chars[c].a, r);
}
fn start_info(s: i64, r: Rd&) {
    let f = u8r(r);
    var from = 0.0; var loops = 1; var vol = 1.0; var pan = 0.0;
    if f & 1 != 0 { from = u32r(r) / 44100.0; }
    if f & 2 != 0 { u32r(r); }
    if f & 4 != 0 { loops = max(1, u16r(r)); }
    if f & 8 != 0 {
        let n = u8r(r);
        for i in n { u32r(r); let a = u16r(r) / 32768.0; let b = u16r(r) / 32768.0; if i == 0 || max(a, b) > vol { vol = max(a, b); pan = if vol > 0.0 { (b - a) / vol } else { 0.0 }; } }
    }
    if f & 32 != 0 { stop_sound(s); return; }
    if f & 16 != 0 && sound_playing(s) { return; }
    let v = play_sound(s, -1, -1, from, loops, -1);
    if v >= 0 { voices[v].vol = vol; voices[v].pan = pan; if voices[v].dev != 0 { let a, b = levels(v); dev_set(voices[v].dev, a, b); } }
}

// ---- streams ---------------------------------------------------------------------------------

struct Stream { ch: i32, snd: i32, first: i64 }
var streams: Stream[>..];
// Gathers a timeline's stream blocks into one sound, once.
fn stream_sound(c: i64) -> i64 {
    for s in streams { if s.ch == c { return s.snd; } }
    var fmt = -1; var rate = 44100; var b16 = true; var stereo = false; var per = 0;
    var frame = 1; var first = 0; var total = 0;
    let base = D.len;
    var delay = 0;
    let end = chars[c].end;
    var p = chars[c].off;
    while p < end {
        let t = next_tag(p, end);
        p = t.end;
        if t.code == 0 { break; }
        if t.code == 1 { frame++; }
        if t.code == 18 || t.code == 45 {
            var r = rd(t.p, t.end);
            u8r(r);
            let f = u8r(r);
            fmt = f >> 4; rate = RATES[f >> 2 & 3]; b16 = f & 2 != 0; stereo = f & 1 != 0;
            per = u16r(r);
            if fmt == 2 { delay = i16r(r); }
        }
        if t.code == 19 && fmt >= 0 {
            if first == 0 { first = frame; }
            let skip = if fmt == 2 { 4 } else { 0 };
            if fmt == 1 {
                // Each ADPCM block starts its own state: decode one by one.
                adpcm_blocks.push(Span { t.p, t.end });
                total += per;
            } else if t.end > t.p + skip { stream_buf.append(D[t.p + skip..t.end]); }
        }
    }
    if first == 0 { streams.push(Stream { c as! i32, -1, 0 }); return -1; }
    D.append(stream_buf);
    stream_buf.clear();
    sounds.push(SoundC { fmt: fmt, rate: rate, bits16: b16, stereo: stereo, samples: 0, off: base, end: D.len, pcm: -1, delay: delay, .. });
    let s = sounds.len - 1;
    if fmt == 1 {
        sounds[s].pcm = pcm.len;
        for b in adpcm_blocks { adpcm(b.a, b.b, if stereo { 2 } else { 1 }, per); }
        sounds[s].npcm = pcm.len - sounds[s].pcm;
        adpcm_blocks.clear();
    }
    streams.push(Stream { c as! i32, s as! i32, first });
    return s;
}
var stream_buf: u8[>..];
var adpcm_blocks: Span[>..];
fn stream_block(d: i64) {
    if dos[d].stream != 0 { return; }
    let c = dos[d].ch;
    let s = stream_sound(c);
    if s < 0 { return; }
    var first = 1;
    for q in streams { if q.ch == c { first = q.first; } }
    let from = max(0, dos[d].frame - first) as f64 / movies[main_movie].fps;
    let v = play_sound(s, d, -1, from, 1, -1);
    voices[v].stream = true;
    dos[d].stream = (v + 1) as! u64;
}
