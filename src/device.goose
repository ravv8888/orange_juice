// The sound device: SDL's mixer, through the gfx package.
import std;
import audio;
import swf;
import sound;

var dev_ok = false;
var dev_used: i64[>..<];                       // loaded sounds, oldest first
fn dev_load(s: i64) -> u64 {
    if !dev_ok { return 0; }
    if dev_used.len >= audio::MAX_SOUNDS - 1 {
        let old = dev_used[0];
        dev_used.remove_at(0);
        audio::release_sound(audio::Sound { id: sounds[old].handle });
        sounds[old].handle = 0;
    }
    let q = sounds[s];
    let b = pcm[q.pcm..q.pcm + q.npcm];
    for &x in b { x = if x > 1.0 { 1.0 } else if x < -1.0 { -1.0 } else { x }; }
    let h = audio::create_sound(b, max(q.rate, 8000), if q.stereo { 2 } else { 1 });
    if h.id != 0 { dev_used.push(s); }
    h.id
}
fn dev_play(s: i64, vol: f64, pan: f64, loop_: bool, from: f64) -> u64 {
    if !dev_ok || sounds[s].handle == 0 { return 0; }
    // The mixer takes no rate under 8 kHz: those play slowed down from 8 kHz.
    let v = audio::play(audio::Sound { id: sounds[s].handle }, vol as f32, pan as f32, (min(sounds[s].rate, 8000) as f64 / 8000.0) as f32, loop_);
    if from > 0.0 && v.id != 0 { audio::seek(v, from); }
    v.id
}
fn dev_set(h: u64, vol: f64, pan: f64) { audio::set_voice(audio::Voice { id: h }, vol as f32, pan as f32, 1.0); }
fn dev_stop(h: u64) { audio::stop(audio::Voice { id: h }); }
