// Native methods of the ActionScript 3 library, part four: the stage and its
// input, loading, sound, shared objects, and the table that joins the parts.
import std;
import math;
import os;
import swf;
import image;
import strings;
import vm;
import display;
import draw;
import edit;
import classes;
import sound;
import loader;
import abc;
import avm2;
import run2;
import nat_core;
import bytes2;
import stage2;
import disp2;
import dialog;

enum NatMedia {
    Stage_get_align, Stage_set_align, Stage_get_browserZoomFactor, Stage_get_color, Stage_set_color, Stage_get_contentsScaleFactor, Stage_get_displayState, Stage_set_displayState, Stage_get_focus, Stage_set_focus, Stage_get_frameRate,
    Stage_set_frameRate, Stage_get_fullScreenHeight, Stage_get_fullScreenWidth, Stage_get_scaleMode, Stage_set_scaleMode, Stage_get_showDefaultContextMenu, Stage_set_showDefaultContextMenu, Stage_get_stageWidth, Stage_set_stageWidth,
    Stage_get_stageHeight, Stage_set_stageHeight, Stage_get_stageFocusRect, Stage_set_stageFocusRect, Stage_get_allowsFullScreen, Stage_get_allowsFullScreenInteractive, Stage_get_quality, Stage_set_quality, Stage_get_stage3Ds, Stage_invalidate, Stage_set_tabChildren,
    LoaderInfo_get_actionScriptVersion, LoaderInfo_get_applicationDomain, LoaderInfo_get_bytesLoaded, LoaderInfo_get_bytesTotal, LoaderInfo_get_content, LoaderInfo_get_contentType, LoaderInfo_get_frameRate, LoaderInfo_get_height,
    LoaderInfo_get_isURLInaccessible, LoaderInfo_get_parentAllowsChild, LoaderInfo_get_swfVersion, LoaderInfo_get_url, LoaderInfo_get_width, LoaderInfo_get_bytes, LoaderInfo_get_loader, LoaderInfo_get_loaderURL, LoaderInfo_get_parameters,
    LoaderInfo_get_sharedEvents, LoaderInfo_get_sameDomain, LoaderInfo_get_childAllowsParent, LoaderInfo_get_uncaughtErrorEvents,
    Loader_load, Loader_loadBytes, Loader_unload, Loader_unloadAndStop, URLLoader_load,
    Sound_init, Sound_get_bytesLoaded, Sound_get_bytesTotal, Sound_get_isBuffering, Sound_get_isURLInaccessible, Sound_get_url, Sound_get_length, Sound_get_id3, Sound_play, Sound_extract, Sound_close, Sound_load,
    Sound_loadCompressedDataFromByteArray, Sound_loadPCMFromByteArray,
    SoundChannel_get_leftPeak, SoundChannel_get_rightPeak, SoundChannel_get_position, SoundChannel_get_soundTransform, SoundChannel_set_soundTransform, SoundChannel_stop,
    SoundMixer_get_soundTransform, SoundMixer_set_soundTransform, SoundMixer_get_bufferTime, SoundMixer_set_bufferTime, SoundMixer_stopAll, SoundMixer_areSoundsInaccessible, SoundMixer_computeSpectrum,
    SoundTransform_get_leftToLeft, SoundTransform_set_leftToLeft, SoundTransform_get_leftToRight, SoundTransform_set_leftToRight, SoundTransform_get_rightToLeft, SoundTransform_set_rightToLeft, SoundTransform_get_rightToRight,
    SoundTransform_set_rightToRight, SoundTransform_get_volume, SoundTransform_set_volume, SoundTransform_get_pan, SoundTransform_set_pan,
    SharedObject_getLocal, SharedObject_get_size, SharedObject_get_objectEncoding, SharedObject_set_objectEncoding, SharedObject_flush, SharedObject_close, SharedObject_clear, SharedObject_get_data,
    Capabilities_get_language, Capabilities_get_os, Capabilities_get_pixelAspectRatio, Capabilities_get_playerType, Capabilities_get_screenDPI, Capabilities_get_screenResolutionY, Capabilities_get_screenResolutionX, Capabilities_get_version,
    Security_get_pageDomain, Security_get_sandboxType, Security_allowDomain, Security_allowInsecureDomain, Security_loadPolicyFile, Security_showSettings, System_setClipboard, System_exit,
    ExternalInterface_get_available, ExternalInterface_addCallback, ExternalInterface_call, ExternalInterface_get_objectID, LocalConnection_get_domain, LocalConnection_close, LocalConnection_connect,
    Keyboard_get_capsLock, Keyboard_get_hasVirtualKeyboard, Keyboard_get_numLock, Keyboard_get_physicalKeyboardType, Keyboard_isAccessible, Mouse_hide, Mouse_show, Mouse_get_cursor, Mouse_set_cursor, Mouse_registerCursor, Mouse_unregisterCursor,
    g_navigateToURL, g_sendToURL, g_fscommand, Worker_get_isPrimordial, Worker_get_state, Worker_get_current, ObjectEncoding_get_dynamicPropertyWriter, ObjectEncoding_set_dynamicPropertyWriter,
    NetConnection_connect, NetConnection_close, NetConnection_get_connected, NetConnection_get_uri, NetConnection_addHeader, NetConnection_call, NetStream_get_client, NetStream_set_client, NetStream_get_time, NetStream_get_bytesLoaded,
    NetStream_get_bytesTotal, NetStream_play, NetStream_pause, NetStream_resume, NetStream_seek, NetStream_togglePause, Responder_init,
}
var nat_media: NatMedia[>..];
fn bind_more() { bind_enum<NatLib>(1, nat_lib); bind_enum<NatDisp>(2, nat_disp); bind_enum<NatMedia>(3, nat_media); disp_ranges(); media_ranges(); bind_rest(); }
recursive fn native_more(m: i64, k: i64, this: V, b: i64, n: i64, me: i64) -> V {
    match m { 1 => native_lib(k, this, b, n), 2 => native_disp(k, this, b, n), 3 => native_media(k, this, b, n), _ => native_rest(m, k, this, b, n, me) }
}
recursive fn alloc_more(o: i64, t: i64, k: i64) {
    match k {
        O_DISP => { alloc_disp(o, t); },
        O_SNDTR => { obs[o].a = new_st(blank_st()) as! i32; },
        O_SOUND => { obs[o].a = -1; },
        O_EVENT => { obs[o].a = -1; obs[o].b = -1; obs[o].c = -1; obs[o].d = PH_AT << 8; },
        _ => { alloc_rest(o, t, k); },
    }
}

// ---- events with details --------------------------------------------------------------------------------------

recursive fn new_event_of(pkg: const u8[:], cls: const u8[:], n: i64) -> i64 { let v = make1(lib_type(pkg, cls), n); report_error(); if v.t == OBJ { v.i } else { -1 } }
recursive fn fire_ob(o: i64, e: i64) -> bool { if e < 0 || o < 0 { return true; } dispatch2(o, e); obs[e].d & EF_PREV == 0 }
recursive fn fire_progress(o: i64, a: i64, b: i64) { R.push(sval("progress")); R.push(boo(false)); R.push(boo(false)); R.push(num(a as f64)); R.push(num(b as f64)); fire_ob(o, new_event_of("flash.events", "ProgressEvent", 5)); }
recursive fn fire_status(o: i64, st_: i64) { R.push(sval("httpStatus")); R.push(boo(false)); R.push(boo(false)); R.push(ival(st_)); R.push(boo(false)); fire_ob(o, new_event_of("flash.events", "HTTPStatusEvent", 5)); }
recursive fn fire_io_error(o: i64, text: const u8[:], id: i64) {
    let t = sval(text);
    if !has_listener(o, at("ioError")) { trace_unhandled(o, "ioError", t.i); return; }
    R.push(sval("ioError")); R.push(boo(false)); R.push(boo(false)); R.push(t); R.push(ival(id));
    fire_ob(o, new_event_of("flash.events", "IOErrorEvent", 5));
}
fn trace_unhandled(o: i64, name: const u8[:], text: i64) { warn(txt(text)); }

// ---- sound ------------------------------------------------------------------------------------------------------

struct ST { ll: f64, lr: f64, rl: f64, rr: f64, vol: f64 }
var sts: ST[>..];
fn blank_st() -> ST { ST { 1.0, 0.0, 0.0, 1.0, 1.0 } }
fn new_st(s: ST) -> i64 { sts.push(blank_st()); sts.len - 1 }
fn cents(x: f64) -> f64 { trunc(x * 100.0 + 1.0e-9) / 100.0 }
fn st_pan(s: ST) -> f64 { if s.lr != 0.0 || s.rl != 0.0 { 0.0 } else { 1.0 - s.ll * s.ll } }
fn st_ob(s0: ST) -> V { let s = ST { cents(s0.ll), cents(s0.lr), cents(s0.rl), cents(s0.rr), cents(s0.vol) }; let t = lib_type("flash.media", "SoundTransform"); class_of_type(t); let o = new_ob(t); sts.push(s); obs[o].a = (sts.len - 1) as! i32; otag(o) }
struct DSt { d: i32, s: ST }
var dsts: DSt[>..];                            // what scripts set on display objects
fn sound_tr_of(d: i64) -> V { for q in dsts { if q.d == d { return st_ob(q.s); } } st_ob(blank_st()) }
fn set_sound_tr(d: i64, v: V) {
    if v.t != OBJ { return; }
    let s = sts[obs[v.i].a];
    dos[d].vol = s.vol * 100.0; dos[d].pan = clamp(fin(st_pan(s)), -1.0, 1.0) * 100.0;
    var have = false;
    for &q in dsts { if q.d == d { q.s = s; have = true; } }
    if !have { dsts.push(DSt { d as! i32, s }); }
    refresh_voices();
}
var mixer: ST = ST { 1.0, 0.0, 0.0, 1.0, 1.0 };
struct QPlay { snd: i32, chan: i32, from: f64, loops: i64 }
var qplays: QPlay[>..];                        // plays that wait for their sound to load
fn chan_live(o: i64) -> bool { obs[o].a >= 0 && voice_of(obs[o].a, o) }
fn chan_pos(o: i64) -> f64 { if chan_live(o) { voice_time(obs[o].a) } else { obs[o].n } }
fn start_chan(s: i64, c: i64, from: f64, loops: i64) {
    let v = play_sound(s, -1, c, max(0.0, from / 1000.0), max(1, loops), -1);
    obs[c].a = v as! i32;
    apply_chan(c);
}
fn apply_chan(c: i64) { if !chan_live(c) || obs[c].b < 0 { return; } let s = sts[obs[c].b]; let v = obs[c].a; voices[v].vol = max(0.0, fin(s.vol)); voices[v].pan = clamp(fin(st_pan(s)), -1.0, 1.0); if voices[v].dev != 0 { let a, p = levels(v); dev_set(voices[v].dev, a, p); } }
fn add_mp3(b: const u8[:]) -> i64 {
    let p = D.len;
    D.append(b);
    var a = p;
    if b.len > 10 && D[p] == 'I' && D[p + 1] == 'D' && D[p + 2] == '3' { a += 10 + ((D[p + 6] as i64) << 21 | (D[p + 7] as i64) << 14 | (D[p + 8] as i64) << 7 | D[p + 9]); }
    sounds.push(SoundC { fmt: 2, rate: 44100, bits16: true, stereo: true, samples: 0, off: a, end: D.len, pcm: -1, .. });
    let s = sounds.len - 1;
    decode_sound(s);
    sounds[s].samples = sounds[s].npcm / (if sounds[s].stereo { 2 } else { 1 });
    s
}
fn sound_ready(o: i64, s: i64) {
    obs[o].a = s as! i32;
    var w = 0;
    for i in qplays.len { let q = qplays[i]; if q.snd == o { start_chan(s, q.chan, q.from, q.loops); } else { qplays[w] = q; w++; } }
    qplays.resize(w);
}
recursive fn sound_ends2() { let n = ended.len; for i in n { if i < ended.len && ended[i].obj >= 0 { fire(ended[i].obj, "soundComplete", false, false); } } ended.clear(); }
recursive fn sound_fn(z: NatMedia, o: i64, b: i64, n: i64) -> V {
    match z {
        Sound_init => {
            obs[o].a = -1;
            var t = obs[o].ty as i64;
            let ch = symbol_of(t);
            if ch >= 0 && chars[ch].kind == C_SOUND { obs[o].a = chars[ch].a as! i32; }
        },
        Sound_get_bytesLoaded, Sound_get_bytesTotal => { return uval(if obs[o].a >= 0 { sounds[obs[o].a].end - sounds[obs[o].a].off } else { 0 }); },
        Sound_get_isBuffering, Sound_get_isURLInaccessible => { return boo(false); }, Sound_get_url, Sound_get_id3 => { return nul(); },
        Sound_get_length => { if obs[o].a < 0 { return num(0.0); } decode_sound(obs[o].a); let s = sounds[obs[o].a]; return num(s.npcm / (if s.stereo { 2 } else { 1 }) * 1000.0 / s.rate); },
        Sound_play => {
            let t = lib_type("flash.media", "SoundChannel");
            class_of_type(t);
            let c = new_ob(t);
            obs[c].a = -1; obs[c].n = an(b, 0);
            sts.push(if R[b + 2].t == OBJ { sts[obs[R[b + 2].i].a] } else { blank_st() });
            obs[c].b = (sts.len - 1) as! i32;
            if obs[o].a >= 0 { start_chan(obs[o].a, c, an(b, 0), ai(b, 1)); } else { qplays.push(QPlay { o as! i32, c as! i32, an(b, 0), ai(b, 1) }); }
            return otag(c);
        },
        Sound_extract => { return num(0.0); },
        Sound_load => { if obs[o].a >= 0 || obs[o].b == 1 { return err0(ER_IO, 2037); } if R[b].t != OBJ { return un(); } obs[o].b = 1; push_req(2, o, req_url(R[b]), -1); },
        Sound_loadCompressedDataFromByteArray => { if null_arg(R[b], "bytes") { return un(); } if obs[o].a >= 0 { return un(); } let q .= bas[obs[R[b].i].a]; let len = au(b, 1); if q.pos + len > q.len { return err0(ER_ARG, 2084); } let s = add_mp3(bh[q.off + q.pos..q.off + q.pos + len]); fire_progress(o, len, len); sound_ready(o, s); },
        Sound_loadPCMFromByteArray => {
            if null_arg(R[b], "bytes") || obs[o].a >= 0 { return un(); }
            let q = bas[obs[R[b].i].a]; let cnt = au(b, 1); let fl = txt(as_(b, 2)) == "float"; let stereo = ab(b, 3);
            let p0 = pcm.len;
            var p = q.pos;
            let step = if fl { 4 } else { 2 };
            for i in cnt * (if stereo { 2 } else { 1 }) { if p + step > q.len { break; } bas[obs[R[b].i].a].pos = p; let v = ba_num(obs[R[b].i].a, step); pcm.push(if fl { f32_of(v) } else { ((v as! i16) / 32768.0) as f32 }); p += step; }
            sounds.push(SoundC { fmt: 0, rate: an(b, 4) as! i32, bits16: true, stereo: stereo, samples: cnt, off: 0, end: 0, pcm: p0, npcm: pcm.len - p0, .. });
            sound_ready(o, sounds.len - 1);
        },
        SoundChannel_get_leftPeak, SoundChannel_get_rightPeak => { return num(if chan_live(o) { 0.5 } else { 0.0 }); },
        SoundChannel_get_position => { return num(chan_pos(o)); },
        SoundChannel_get_soundTransform => { return st_ob(if obs[o].b >= 0 { sts[obs[o].b] } else { blank_st() }); },
        SoundChannel_set_soundTransform => { if null_arg(R[b], "soundTransform") { return un(); } let s = sts[obs[R[b].i].a]; if obs[o].b < 0 { sts.push(s); obs[o].b = (sts.len - 1) as! i32; } else { sts[obs[o].b] = s; } apply_chan(o); },
        SoundChannel_stop => { if chan_live(o) { obs[o].n = voice_time(obs[o].a); stop_index(obs[o].a); } obs[o].a = -1; for i in qplays.len { if qplays[i].chan == o { qplays.remove_at(i); break; } } },
        SoundMixer_get_soundTransform => { return st_ob(mixer); }, SoundMixer_set_soundTransform => { if null_arg(R[b], "sndTransform") { return un(); } mixer = sts[obs[R[b].i].a]; master_vol = fin(mixer.vol) * 100.0; master_pan = fin(st_pan(mixer)) * 100.0; refresh_voices(); },
        SoundMixer_get_bufferTime => { return ival(0); }, SoundMixer_stopAll => { stop_all_sounds(); }, SoundMixer_areSoundsInaccessible => { return boo(false); },
        SoundMixer_computeSpectrum => { if null_arg(R[b], "outputArray") { return un(); } let a = obs[R[b].i].a; ba_resize(a, 2048); for i in 2048 { bh[bas[a].off + i] = 0; } bas[a].pos = 0; },
        SoundTransform_get_leftToLeft => { return num(sts[obs[o].a].ll); }, SoundTransform_set_leftToLeft => { sts[obs[o].a].ll = an(b, 0); }, SoundTransform_get_leftToRight => { return num(sts[obs[o].a].lr); }, SoundTransform_set_leftToRight => { sts[obs[o].a].lr = an(b, 0); },
        SoundTransform_get_rightToLeft => { return num(sts[obs[o].a].rl); }, SoundTransform_set_rightToLeft => { sts[obs[o].a].rl = an(b, 0); }, SoundTransform_get_rightToRight => { return num(sts[obs[o].a].rr); }, SoundTransform_set_rightToRight => { sts[obs[o].a].rr = an(b, 0); },
        SoundTransform_get_volume => { return num(sts[obs[o].a].vol); }, SoundTransform_set_volume => { sts[obs[o].a].vol = an(b, 0); }, SoundTransform_get_pan => { return num(st_pan(sts[obs[o].a])); },
        SoundTransform_set_pan => { let p = an(b, 0); let q .= sts[obs[o].a]; q.ll = sqrt(1.0 - p); q.rr = sqrt(1.0 + p); q.lr = 0.0; q.rl = 0.0; },
        _ => {},
    }
    un()
}
fn f32_of(v: i64) -> f32 { let s = if v >> 31 & 1 == 1 { -1.0 } else { 1.0 }; let e = v >> 23 & 255; let m = v & 0x7FFFFF; if e == 0 { return (s * m * pow(2.0, -149.0)) as f32; } (s * (m | 0x800000) * pow(2.0, (e - 150) as f64)) as f32 }

// ---- loading ------------------------------------------------------------------------------------------------------

struct Li { o: i32, movie: i32, d: i32, loader: i32, len: i64, loading: bool, loaded: bool, expose: bool, init: bool, done: bool, failed: bool, bytes_: bool, kind: i32, url: i32, unc: i32, shared: i32, params: i32, off: i64, end: i64, main: bool, gen: i32 }
var lis: Li[>..];
fn new_li(movie: i64, d: i64, loader: i64) -> i64 {
    class_of_type(t_loaderinfo);
    let o = new_ob(t_loaderinfo);
    lis.push(Li { o: o as! i32, movie: movie as! i32, d: d as! i32, loader: loader as! i32, len: 0, kind: 0, url: -1, unc: -1, shared: -1, params: -1, .. });
    obs[o].a = (lis.len - 1) as! i32;
    o
}
fn new_loader_info(m: i64, d: i64) -> i64 {    // of the main movie
    let o = new_li(m, d, -1);
    let q .= lis[obs[o].a];
    q.len = main_file.len; q.expose = true; q.loaded = true; q.main = true; q.kind = 1; q.url = movie_url(m); q.off = -1;
    o
}
fn loader_made(d: i64, o: i64) { let li = new_li(-1, -1, o); set_slot_named(o, "_contentLoaderInfo", otag(li)); }
fn root_made(d: i64) {}
struct Rq { kind: i32, o: i32, url: i32, off: i64, end: i64, dom: i32, wait: i32, movie: i32, gen: i32 }   // 0 Loader, 1 URLLoader, 2 Sound, 3 Loader.loadBytes
var rqs: Rq[>..];
fn push_req(kind: i64, o: i64, url: i64, dom: i64) { rqs.push(Rq { kind as! i32, o as! i32, url as! i32, 0, 0, dom as! i32, 0, -1, 0 }); }
recursive fn req_url(v: V) -> i64 {            // -1 with an error
    let u = slot_named(v.i, "_url");
    if u.t != STR { err(ER_TYPE, 2007, "url", "", ""); return -1; }
    let d = slot_named(v.i, "_data");
    let m = slot_named(v.i, "_method");
    if d.t > NUL && (m.t != STR || txt(m.i) != "POST") {
        let s = to_s2(d);
        if thrown { return -1; }
        let q = position(txt(u.i), '?') >= 0;
        return at(str(txt(u.i), if q { "" } else { "?" }, txt(s)));
    }
    u.i
}
fn li_of(loader: i64) -> i64 { let v = slot_named(loader, "_contentLoaderInfo"); if v.t == OBJ { obs[v.i].a } else { -1 } }
recursive fn unload2(l: i64) {
    let i = li_of(l);
    if i < 0 { return; }
    let d = obs[l].a as i64;
    let c = dos[d].first as i64;
    if c >= 0 { fire(lis[i].o, "unload", false, false); }
    let q .= lis[i];
    q.movie = -1; q.d = -1; q.loading = false; q.loaded = false; q.failed = false; q.init = false; q.done = false; q.expose = false; q.kind = 0; q.len = 0; q.gen++;
    if c >= 0 && dos[c].parent == d { remove2(c); }
}
fn ctx_dom(v: V) -> i64 { if v.t != OBJ { return -1; } let a = slot_named(v.i, "applicationDomain"); if a.t == OBJ { obs[a.i].a } else { -1 } }
recursive fn load_fn(z: NatMedia, o: i64, b: i64, n: i64) -> V {
    match z {
        Loader_load => {
            if null_arg(R[b], "request") { return un(); }
            unload2(o);
            let u = req_url(R[b]);
            if thrown { return un(); }
            lis[li_of(o)].loading = true;
            var dm = ctx_dom(R[b + 1]);
            push_req(0, o, u, if dm >= 0 { dm } else { -2 - caller_dom() });
            rqs[rqs.len - 1].gen = lis[li_of(o)].gen;
        },
        Loader_loadBytes => {
            if null_arg(R[b], "data") { return un(); }
            unload2(o);
            lis[li_of(o)].loading = true;
            var dm = ctx_dom(R[b + 1]);
            push_req(3, o, movie_url(main_movie), if dm >= 0 { dm } else { -2 - caller_dom() });
            let q = bas[obs[R[b].i].a];
            let r .= rqs[rqs.len - 1];
            r.off = D.len; D.append(bh[q.off..q.off + q.len]); r.end = D.len; r.gen = lis[li_of(o)].gen;
        },
        Loader_unload, Loader_unloadAndStop => { unload2(o); },
        URLLoader_load => { if null_arg(R[b], "request") { return un(); } let u = req_url(R[b]); if thrown { return un(); } push_req(1, o, u, -1); },
        _ => {},
    }
    un()
}
var file_buf: u8[>..<];                        // the file a request brought, for the length of its reports
recursive fn run_requests2() { for round in 40 { if rqs.len == 0 { break; } request_round(); } }   // answers may ask for more
recursive fn job_done(o: i64) {               // a ShaderJob that nobody waited for
    let t = slot_named(o, "_target");
    let k = if t.t == OBJ { obs[t.i].kind as i64 } else { -1 };
    R.push(sval("complete")); R.push(boo(false)); R.push(boo(false));
    R.push(if k == O_BMPDATA { t } else { nul() }); R.push(if k == O_BYTES { t } else { nul() }); R.push(if k == O_VECTOR { t } else { nul() });
    fire_ob(o, new_event_of("flash.events", "ShaderEvent", 6));
}
recursive fn request_round() {
    let n = rqs.len;
    for i in n {
        let q = rqs[i];
        script_start = clock() * 1000.0;
        if q.kind == 3 { load_movie2(q, true); report_error(); continue; }
        if q.kind == 5 { dialog_auto(); report_error(); continue; }
        if q.kind == 4 { job_done(q.o); report_error(); continue; }
        let ok = read_url(q.url);
        if !ok { missing(q.url as i64); }
        match q.kind { 0 => { load_movie2(q, ok); }, 1 => { load_data2(q.o, ok); }, _ => { load_sound2(q.o, ok); } }
        report_error();
    }
    var k = 0;
    for i in n..rqs.len { rqs[k] = rqs[i]; k++; }
    rqs.resize(k);
}
fn read_url(u: i64) -> bool {
    file_buf.clear();
    let file = local_path(txt(u));
    var data: u8[>..] = [];
    if file.len == 0 || !read_file(file, data) { return false; }
    file_buf.append(data);
    true
}
recursive fn load_data2(o: i64, ok: bool) {
    let len = file_buf.len;
    if !ok { set_slot_named(o, "bytesLoaded", uval(0)); set_slot_named(o, "bytesTotal", uval(0)); set_slot_named(o, "data", sval("")); fire_status(o, 0); fire_io_error(o, "Error #2032: Stream Error", 2032); return; }
    fire(o, "open", false, false);
    set_slot_named(o, "bytesLoaded", uval(len)); set_slot_named(o, "bytesTotal", uval(len));
    let f = slot_named(o, "dataFormat");
    let k = if f.t == STR { txt(f.i) } else { "text" };
    if k == "binary" { let t = lib_type("flash.utils", "ByteArray"); class_of_type(t); let a = alloc_ob(t); ba_replace(obs[a].a, file_buf); set_slot_named(o, "data", otag(a)); }
    else {
        let s = st(strip_bom(file_buf));
        if k == "variables" { if len > 0 { R.push(s); let v = make1(lib_type("flash.net", "URLVariables"), 1); if thrown { thrown = false; } else { set_slot_named(o, "data", v); } } }
        else { set_slot_named(o, "data", s); }
    }
    fire_progress(o, len, len);
    fire_status(o, 0);
    fire(o, "complete", false, false);
}
recursive fn load_sound2(o: i64, ok: bool) {
    if !ok { fire_io_error(o, "Error #2032: Stream Error", 2032); return; }
    let len = file_buf.len;
    let s = add_mp3(file_buf);
    if sounds[s].npcm == 0 { return; }
    sound_ready(o, s);
    fire(o, "open", false, false);
    fire_progress(o, len, len);
    fire(o, "complete", false, false);
}
var mdoms: i32[>..];                           // movie -> application domain, where not its own
recursive fn load_movie2(q: Rq, ok: bool) {
    let i = li_of(q.o);
    if i < 0 || lis[i].gen != q.gen { return; }
    let o = lis[i].o;
    let from_bytes = q.kind == 3;
    if !from_bytes { fire(o, "open", false, false); }
    if !ok { lis[i].failed = true; lis[i].loading = false; fire_status(o, 0); fire_io_error(o, str("Error #2035: URL Not Found. URL: ", abs_url(txt(q.url))), 2035); return; }
    if from_bytes { file_buf.clear(); file_buf.append(D[q.off..q.end]); }
    let len = file_buf.len;
    let u = if from_bytes { q.url } else { mk(abs_url(txt(q.url))) };
    lis[i].len = len; lis[i].url = u; lis[i].bytes_ = from_bytes;
    let off = if from_bytes { q.off } else { D.len };
    if !from_bytes { D.append(file_buf); }
    lis[i].off = off; lis[i].end = off + len;
    fire_progress(o, 0, len);
    if lis[i].gen != q.gen { return; }
    let m = load_swf(D[off..off + len]);
    if m >= 0 {
        while urls.len <= m { urls.push(u); }
        lis[i].kind = 1; lis[i].movie = m as! i32;
        while mdoms.len <= m { mdoms.push(-1); }
        if q.dom >= 0 { mdoms[m] = q.dom; }
        else { doms.push(Dom { max(0, -2 - q.dom) as! i32, -1, -1, -1, m as! i32, -1 }); mdoms[m] = (doms.len - 1) as! i32; domain_mem(doms.len - 1); }
        fire_progress(o, len, len);
        if lis[i].gen != q.gen { return; }
        if !movies[m].as3 { warn("a movie with ActionScript 1 or 2 inside one with ActionScript 3 plays without its scripts"); }
        run_imports(m);
        let d = new_root(m);
        d2[d].li = o; d2[d].timeline = true;
        lis[i].d = d as! i32;
        load_scenes(m);
        collect_eager(m);
        default_name(d);
        catch_up(d);
        d2[d].skip = true;
        if !d2[d].failed { lis[i].expose = true; insert_child(obs[q.o].a, d, 0); }
        lis[i].loaded = true; lis[i].loading = false;
        return;
    }
    let k = sniff(off, off + len);
    if k == 0 {
        lis[i].failed = true; lis[i].loading = false;
        fire_progress(o, len, len);
        fire_status(o, 0);
        let msg = str("Error #2124: Loaded file is an unknown type.", if from_bytes { "" } else { " URL: " }, if from_bytes { "" } else { txt(u) });
        fire_io_error(o, msg, 2124);
        return;
    }
    lis[i].kind = if D[off] == 0x89 { 3 } else if D[off] == 'G' { 4 } else { 2 };
    let b = decode_any(off, off + len);
    class_of_type(t_bmpdata);
    let bo = new_ob(t_bmpdata);
    obs[bo].a = b as! i32;
    R.push(otag(bo));
    let v = make1(t_bitmap, 1);
    if v.t != OBJ { return; }
    let d = ob_do(v);
    d2[d].root = true; d2[d].li = o;
    lis[i].d = d as! i32; lis[i].movie = -1;
    fire_progress(o, len, len);
    if lis[i].gen != q.gen { return; }
    lis[i].expose = true; lis[i].loading = false; lis[i].loaded = true;
    insert_child(obs[q.o].a, d, 0);
    init_complete(i);
}
recursive fn init_complete(i: i64) {
    let o = lis[i].o;
    lis[i].expose = true;
    if !lis[i].init { lis[i].init = true; fire(o, "init", false, false); }
    if !lis[i].done && lis[i].loaded {
        lis[i].done = true;
        if lis[i].main { fire_progress(o, lis[i].len, lis[i].len); }
        if !lis[i].bytes_ { fire_status(o, if lis[i].main { 200 } else { 0 }); }
        fire(o, "complete", false, false);
    }
}
recursive fn after_exit() { let n = lis.len; for i in n { if i < lis.len && lis[i].loaded && !lis[i].done && lis[i].d >= 0 && d2[lis[i].d].inited { init_complete(i); } } }
recursive fn info_fn(z: NatMedia, o: i64, b: i64) -> V {
    let i = obs[o].a;
    if i < 0 { return un(); }
    let q = lis[i];
    let ready = q.loaded;
    fn not_yet() -> V { err0(ER_ERROR, 2099) }
    match z {
        LoaderInfo_get_actionScriptVersion => { if !ready { return not_yet(); } return uval(if q.movie >= 0 && !movies[q.movie].as3 { 2 } else { 3 }); },
        LoaderInfo_get_applicationDomain => { return domain_ob(if q.movie >= 0 { movie_dom(q.movie) } else { 1 }); },
        LoaderInfo_get_bytesLoaded => { return uval(if q.loaded || q.failed || q.loading && (q.d >= 0 || q.movie >= 0) { q.len } else { 0 }); }, LoaderInfo_get_bytesTotal => { return uval(q.len); },
        LoaderInfo_get_content => { return if q.expose && q.d >= 0 { do_v(q.d) } else { nul() }; },
        LoaderInfo_get_contentType => { return if q.kind == 0 || !q.init { nul() } else { sval(["", "application/x-shockwave-flash", "image/jpeg", "image/png", "image/gif"][q.kind]) }; },
        LoaderInfo_get_frameRate => { if !ready { return not_yet(); } return num(if q.movie >= 0 { movies[q.movie].fps } else { 0.0 }); },
        LoaderInfo_get_width => { if !ready { return not_yet(); } if q.movie >= 0 { let s = movies[q.movie].size; return ival(((s.x1 - s.x0) / 20.0) as i64); } return ival(if q.d >= 0 && dos[q.d].bmp >= 0 { bmps[dos[q.d].bmp].w } else { 0 }); },
        LoaderInfo_get_height => { if !ready { return not_yet(); } if q.movie >= 0 { let s = movies[q.movie].size; return ival(((s.y1 - s.y0) / 20.0) as i64); } return ival(if q.d >= 0 && dos[q.d].bmp >= 0 { bmps[dos[q.d].bmp].h } else { 0 }); },
        LoaderInfo_get_isURLInaccessible, LoaderInfo_get_sameDomain => { return boo(false); }, LoaderInfo_get_parentAllowsChild, LoaderInfo_get_childAllowsParent => { if !ready { return not_yet(); } return boo(true); },
        LoaderInfo_get_swfVersion => { if !ready { return not_yet(); } return uval(if q.movie >= 0 { movies[q.movie].ver } else { swf_ver }); },
        LoaderInfo_get_url => { return if q.url >= 0 && (q.expose || q.main) { st(if q.bytes_ { mk(str(txt(q.url), "/[[DYNAMIC]]/1")) } else { q.url }) } else { nul() }; },
        LoaderInfo_get_loaderURL => { return st(movie_url(main_movie)); },
        LoaderInfo_get_bytes => {
            if !ready && !q.loading { return nul(); }
            let t = lib_type("flash.utils", "ByteArray"); class_of_type(t); let a = alloc_ob(t);
            if q.movie >= 0 { let mv = movies[q.movie]; file_buf.clear(); file_buf.append("FWS"); file_buf.push(mv.ver as! u8); for k in 4 { file_buf.push(((mv.raw_len >> (k * 8)) & 255) as! u8); } file_buf.append(D[mv.base..mv.end]); ba_replace(obs[a].a, file_buf); } else if q.end > q.off && q.kind > 1 { file_buf.clear(); file_buf.append(D[q.off..q.end]); ba_replace(obs[a].a, file_buf); }
            return otag(a);
        },
        LoaderInfo_get_loader => { return if q.loader >= 0 { otag(q.loader) } else { nul() }; },
        LoaderInfo_get_sharedEvents => { if q.shared < 0 { let t = t_dispatcher; class_of_type(t); let e = new_ob(t); lis[i].shared = e as! i32; } return otag(lis[i].shared); },
        LoaderInfo_get_uncaughtErrorEvents => { if q.unc < 0 { let v = make1(lib_type("flash.events", "UncaughtErrorEvents"), 0); if v.t != OBJ { return nul(); } lis[i].unc = v.i; } return otag(lis[i].unc); },
        LoaderInfo_get_parameters => {
            if q.movie < 0 && !q.main { return otag(new_plain()); }
            if q.params < 0 {
                let p = new_plain();
                lis[i].params = p as! i32;
                let u = if q.url >= 0 { txt(q.url) } else { "" };
                let k = position(u, '?');
                if k >= 0 { add_params(p, mk(u[k + 1..])); }
                if q.main { add_params(p, flash_args); }
            }
            return otag(lis[i].params);
        },
        _ => {},
    }
    un()
}
var main_file: u8[>..]; var flash_args = 0;
fn unpct(b: const u8[:]) -> i32 {
    var o: u8[>..] = [];
    var i = 0;
    while i < b.len {
        if b[i] == '%' && i + 2 < b.len { let n, ok = parse_int(b[i + 1..i + 3], 16); if ok { o.push(n as! u8); i += 3; continue; } }
        o.push(if b[i] == '+' { ' ' } else { b[i] });
        i++;
    }
    good_utf8(o)
}
fn add_params(p: i64, q: i64) {
    let t = txt(q);
    var a = 0;
    while a < t.len {
        var e = a;
        while e < t.len && txt(q)[e] != '&' { e++; }
        let part = txt(q)[a..e];
        let k = position(part, '=');
        if part.len > 0 { let n = atom(unpct(if k >= 0 { part[..k] } else { part })); let part2 = txt(q)[a..e]; let v = unpct(if k >= 0 { part2[k + 1..] } else { "" }); dset(p, n, st(v)); }
        a = e + 1;
    }
}
fn domain_ob(d: i64) -> V {
    if doms[d].obj >= 0 { return otag(doms[d].obj); }
    let t = lib_type("flash.system", "ApplicationDomain");
    class_of_type(t);
    let o = new_ob(t);
    obs[o].a = d as! i32;
    doms[d].obj = o as! i32;
    otag(o)
}

// ---- shared objects ----------------------------------------------------------------------------------------------------

struct So2 { key: i32, o: i32, data: i32, name: i32 }
var sos2: So2[>..];
recursive fn so_pack(i: i64) -> i64 {          // a byte array with the file's contents; its body starts after the name
    let a = new_ba();
    bas[a].enc = 3;
    ba_write(a, [0, 0xBF, 0, 0, 0, 0, 'T', 'C', 'S', 'O', 0, 4, 0, 0, 0, 0]);
    let nm = txt(sos2[i].name);
    ba_put(a, nm.len, 2); ba_write(a, txt(sos2[i].name)); ba_put(a, 3, 4);
    let q = am_save();
    am_a = a; am_out.clear(); am_objs.clear(); am_strs.clear(); am_traits.clear(); am_robjs.clear(); am_rstrs.clear(); am_rtr.clear(); am_rnames.clear();
    var p = obs[sos2[i].data].first;
    while p >= 0 {
        let d = dps[p];
        if d.key >= 0 && d.key < KEY_OBJ { str3w(d.key); a3_put(d.val, 0); am_out.push(0); if thrown { break; } }
        p = d.next;
    }
    ba_write(a, am_out);
    am_restore(q);
    let n = bas[a].len - 6;
    for k in 4 { bh[bas[a].off + 2 + k] = (n >> (24 - k * 8) & 255) as! u8; }
    a
}
fn so_empty(i: i64) -> bool { obs[sos2[i].data].first < 0 }
recursive fn so_write(i: i64) {
    if so_dir.len == 0 { return; }
    let a = so_pack(i);
    if thrown { return; }
    make_dir(so_dir);
    write_file_atomic(so_file2(sos2[i].key), ba_slice(a));
}
fn so_file2(key: i64) -> u8[>..] { return str(so_dir, "/", txt(key), ".3.sol"); }
recursive fn so_read(key: i64) -> i64 {
    let o = new_plain();
    if so_dir.len == 0 { return o; }
    file_buf.clear();
    { var f: u8[>..] = []; if !read_file(so_file2(key), f) { return o; } file_buf.append(f); }
    if file_buf.len < 22 || file_buf[1] != 0xBF { return o; }
    let a = new_ba();
    ba_write(a, file_buf);
    bas[a].enc = 3;
    bas[a].pos = 16;
    let n = ba_num(a, 2);
    bas[a].pos += n + 4;
    let q = am_save();
    am_a = a; am_out.clear(); am_objs.clear(); am_strs.clear(); am_traits.clear(); am_robjs.clear(); am_rstrs.clear(); am_rtr.clear(); am_rnames.clear();
    while bas[a].pos < bas[a].len {
        let k = str3r();
        if thrown { break; }
        let v = a3_get(0);
        if thrown { break; }
        dset(o, atom(k), v);
        ba_num(a, 1);
    }
    thrown = false;
    am_restore(q);
    o
}
recursive fn save_all2() { for i in sos2.len { if !so_empty(i) { so_write(i); if thrown { thrown = false; } } } }
recursive fn so_fn(z: NatMedia, o: i64, b: i64, n: i64) -> V {
    match z {
        SharedObject_getLocal => {
            if R[b].t != STR { return err(ER_TYPE, 2007, "name", "", ""); }
            for c in txt(R[b].i) { for x in "~%&\\;:\"',<>?# " { if c == x { return err0(ER_ERROR, 2134); } } }
            let pt = if R[b + 1].t == STR { R[b + 1].i as i64 } else { -1 };
            if pt >= 0 && !shared_path_ok(txt(pt)) { return err0(ER_ERROR, 2134); }
            let key = atom(so_key(txt(R[b].i), pt));
            for q in sos2 { if q.key == key { return otag(q.o); } }
            let t = lib_type("flash.net", "SharedObject");
            class_of_type(t);
            let s = new_ob(t);
            let d = so_read(key);
            sos2.push(So2 { key, s as! i32, d as! i32, R[b].i });
            obs[s].a = (sos2.len - 1) as! i32;
            return otag(s);
        },
        SharedObject_get_data => { return otag(sos2[obs[o].a].data); },
        SharedObject_get_size => { let i = obs[o].a; if so_empty(i) { return uval(0); } let a = so_pack(i); return uval(bas[a].len); },
        SharedObject_flush => { if !so_empty(obs[o].a) { so_write(obs[o].a); } return sval("flushed"); },
        SharedObject_clear => { let d = sos2[obs[o].a].data; while obs[d].first >= 0 { ddel(d, dps[obs[d].first].key); } if so_dir.len > 0 { delete_file(so_file2(sos2[obs[o].a].key)); } },
        SharedObject_get_objectEncoding => { return uval(0); },
        _ => {},
    }
    un()
}
fn shared_path_ok(p: const u8[:]) -> bool { if p.len == 0 { return true; } if p == "/" { return true; } let u = txt(movie_url(main_movie)); let i = find(u, "//"); let host = if i >= 0 { u[i + 2..] } else { u }; let k = position(host, '/'); k >= 0 && starts_with(host[k..], p) }

// ---- the mouse, the keyboard and the focus ---------------------------------------------------------------------------------

// Whether (x, y) falls on d: the object hit, -1 for none, -2 to leave it to the parent.
recursive fn pick2(d: i64, x: f64, y: f64) -> i64 {
    let o = dos[d];
    if !o.visible { return -1; }
    match o.kind {
        C_BUTTON => {
            if !d2[d].mouse_on { return -1; }
            let c = button_child(d);
            if c >= 0 && interactive(c) && pick2(c, x, y) != -1 { return d; }
            let h = d2[d].hit as i64;
            if h < 0 { return -1; }
            if dos[h].parent < 0 { let m = mouse_at(d, x, y); if hit_shape(h, m.tx, m.ty, true) { return d; } }
            else if hit_shape(h, x, y, true) { return d; }
            -1
        },
        C_EDIT => { if !hit_shape(d, x, y, true) { -1 } else if d2[d].mouse_on && (edits[o.edit].select || o.ch < 0 || link_under(d, x, y) >= 0) { d } else { -2 } },
        C_SPRITE, C_NONE => {
            if o.mask >= 0 && !hit_shape(o.mask, x, y, false) || o.maskee >= 0 { return -1; }
            if o.has_scroll { let m = mouse_at(d, x, y); if m.tx < 0.0 || m.ty < 0.0 || m.tx >= o.scroll.x1 - o.scroll.x0 || m.ty >= o.scroll.y1 - o.scroll.y0 { return -1; } }
            var pass = false;
            for round in 2 {
                var c = dos[d].last;
                while c >= 0 {
                    let q = dos[c];
                    if interactive(c) == (round == 0) && q.clip_depth == 0 && q.maskee < 0 && (d == 0 || !masked_out(d, c, x, y)) {
                        var r = -1;
                        if round == 0 { r = pick2(c, x, y); }
                        else if hit_shape(c, x, y, true) && (q.mask < 0 || hit_shape(q.mask, x, y, false)) { r = if d2[d].mouse_on { d } else { -2 }; }
                        if r >= 0 {
                            if d2[d].mouse_kids && !(d2[d].loader >= 0 && d2[r].li >= 0) || r == d { return r; }
                            return if d2[d].mouse_on { d } else { -2 };
                        }
                        if r == -2 { pass = true; }
                    }
                    c = q.prev;
                }
            }
            if pass { return if d2[d].mouse_on { d } else { -2 }; }
            if d > 0 && o.draw >= 0 && hit_own(d, x, y) { return if d2[d].mouse_on { d } else { -2 }; }
            -1
        },
        _ => -1,
    }
}
fn mouse_at(d: i64, x: f64, y: f64) -> Mat { let m = mouse_in(d); Mat { tx: px(m, x, y), ty: py(m, x, y) } }
fn interactive(d: i64) -> bool { let k = dos[d].kind; k == C_SPRITE || k == C_BUTTON || k == C_EDIT }
fn hit_own(d: i64, x: f64, y: f64) -> bool {   // whether the clip's own drawing is hit
    let f = dos[d].first; let l = dos[d].last; let c = dos[d].clip_depth;
    dos[d].first = -1; dos[d].last = -1;
    let r = hit_shape(d, x, y, false);
    dos[d].first = f; dos[d].last = l;
    r
}
recursive fn mouse_event2(d: i64, name: const u8[:], related: i64, delta: i64, bub: bool) -> bool {
    if d2[d].o < 0 { return true; }
    let m = mouse_at(d, mouse_x, mouse_y);
    R.push(sval(name)); R.push(boo(bub)); R.push(boo(false));
    R.push(num(round_even(m.tx) / 20.0)); R.push(num(round_even(m.ty) / 20.0)); R.push(if related >= 0 { do_v(related) } else { nul() });
    R.push(boo(keys_down[17])); R.push(boo(keys_down[18])); R.push(boo(keys_down[16])); R.push(boo(mouse_btn)); R.push(ival(delta));
    fire_ob(d2[d].o, new_event_of("flash.events", "MouseEvent", 11))
}
recursive fn roll2(d: i64, name: const u8[:], other: i64) {
    let l0 = il.len;
    var q = d;
    while q >= 0 {
        var p = other; var stop_ = false;
        while p >= 0 { if p == q { stop_ = true; break; } p = dos[p].parent; }
        if stop_ || q == 0 { break; }
        il.push(q as! i32);
        q = dos[q].parent;
    }
    let l1 = il.len;
    for k in l0..l1 { mouse_event2(il[k], name, other, 0, false); }
    il_drop(l0);
}
var click_at = -1.0e9; var click_n = 0; var click_x = 0.0; var click_y = 0.0; var click_d = -1;
fn button2(d: i64, s: i64) { if d >= 0 && dos[d].kind == C_BUTTON && d2[d].enabled && dos[d].visible && dos[d].state != s { let was = dos[d].state; button_show(d, s); button_sound(d, if s == 2 && was != 4 { E_OVER } else if s == 4 { E_PRESS } else if s == 2 { E_RELEASE } else { E_OUT }); } }
recursive fn roll_out2(d: i64, to: i64) { button2(d, if pressed == d && mouse_btn { 2 } else { 1 }); mouse_event2(d, "mouseOut", to, 0, true); roll2(d, "rollOut", to); }
recursive fn roll_over2(d: i64, from: i64) { button2(d, if pressed == d && mouse_btn { 4 } else { 2 }); roll2(d, "rollOver", from); mouse_event2(d, "mouseOver", from, 0, true); }
fn gone2(d: i64) -> bool { d < 0 || d >= dos.len || !dos[d].live }
recursive fn update_mouse2(moved: bool, change: i64) {
    if d2[0].o < 0 { return; }
    let skip = !moved && change == CH_NONE && over >= 0 && !gone2(over) && dos[over].visible;
    let p = pick2(0, mouse_x, mouse_y);
    let now = if p > 0 && !d2[p].root { p } else { -1 };       // a movie's own root is never a target
    if gone2(over) { over = -1; }
    if gone2(pressed) { pressed = -1; }
    let old = over;
    if moved { mouse_event2(if now >= 0 { now } else { 0 }, "mouseMove", -1, 0, true); }
    if !skip { over = now; }
    if !skip && old != now { if old >= 0 { roll_out2(old, now); } if now >= 0 { roll_over2(now, old); } }
    if change == CH_DOWN {
        let t = if over >= 0 { over } else { 0 };
        if over >= 0 { pressed = over; }
        let near = if click_index >= 0 { false } else { now_ms - click_at < 500.0 && abs(click_x - mouse_x) < 80.0 && abs(click_y - mouse_y) < 80.0 };
        click_n = if click_index >= 0 { click_index } else if near { click_n + 1 } else { 0 };
        click_at = now_ms; click_x = mouse_x; click_y = mouse_y;
        button2(t, 4);
        focus_mouse2(t);
        mouse_event2(t, "mouseDown", -1, 0, true);
    } else if change == CH_UP {
        let t = if over >= 0 { over } else { 0 };
        mouse_event2(t, "mouseUp", -1, 0, true);
        let q = pressed;
        if q == over || q < 0 && over < 0 {
            let c = if q >= 0 { q } else { 0 };
            button2(c, 2);
            if q >= 0 && dos[q].kind == C_EDIT { let f = link_under(q, mouse_x, mouse_y); if f >= 0 { link2(q, lay_f[f].url, lay_f[f].target); } }
            mouse_event2(c, if click_n % 2 == 1 && d2[c].dbl { "doubleClick" } else { "click" }, -1, 0, true);
        } else {
            let c = if q >= 0 { q } else { 0 };
            button2(c, 1);
            mouse_event2(c, "releaseOutside", -1, 0, true);
        }
        pressed = -1;
    }
}
recursive fn link2(d: i64, url: i64, target: i64) {
    let u = txt(url);
    if u.len > 6 && same_fold(u[..6], "event:") { R.push(sval("link")); R.push(boo(true)); R.push(boo(false)); R.push(st(mk(u[6..]))); fire_ob(d2[d].o, new_event_of("flash.events", "TextEvent", 4)); }
    else { open_url = url; }
}
recursive fn focus_event2(o: i64, name: const u8[:], can: bool, related: i64, key: i64) -> bool {
    R.push(sval(name)); R.push(boo(true)); R.push(boo(can)); R.push(if related >= 0 { do_v(related) } else { nul() }); R.push(boo(key > 0 && keys_down[16])); R.push(uval(key)); R.push(sval("none"));
    fire_ob(o, new_event_of("flash.events", "FocusEvent", 7))
}
recursive fn focus2(d: i64) {
    let old = focus;
    if old == d { return; }
    focus = d;
    if old >= 0 && dos[old].kind == C_EDIT { edits[dos[old].edit].sel0 = edits[dos[old].edit].sel1; }
    if old >= 0 && d2[old].o >= 0 { focus_event2(d2[old].o, "focusOut", false, d, 0); }
    if d >= 0 && d2[d].o >= 0 { focus_event2(d2[d].o, "focusIn", false, old, 0); }
}
fn tab_on2(d: i64) -> bool { if d2[d].tab_on >= 0 { return d2[d].tab_on == 1; } dos[d].kind == C_BUTTON || dos[d].kind == C_EDIT && !edits[dos[d].edit].readonly || d2[d].btn }
recursive fn focus_mouse2(d0: i64) {
    let d = if d0 > 0 { d0 } else { -1 };
    let by_mouse = d >= 0 && (tab_on2(d) || dos[d].kind == C_EDIT);
    highlight = false;
    if d >= 0 {
        if focus != d {
            if !focus_event2(if focus >= 0 && d2[focus].o >= 0 { d2[focus].o } else { d2[0].o }, "mouseFocusChange", true, d, 0) { return; }
            focus2(if by_mouse { d } else { -1 });
        }
        if focus == d && dos[d].kind == C_EDIT { select_to(false); blink = 0; }
    } else if focus >= 0 && (tab_on2(focus) || dos[focus].kind == C_EDIT) {
        if focus_event2(d2[focus].o, "mouseFocusChange", true, -1, 0) { focus2(-1); }
    }
}
recursive fn mouse_to2(x: f64, y: f64) {
    if x == mouse_x && y == mouse_y { return; }
    mouse_x = x; mouse_y = y;
    move_drag();
    if mouse_btn && focus >= 0 && dos[focus].kind == C_EDIT && pressed == focus { select_to(true); }
    update_mouse2(true, CH_NONE);
}
recursive fn tell_fullscreen() { R.push(sval("fullScreen")); R.push(boo(false)); R.push(boo(false)); R.push(boo(fullscreen_on)); R.push(boo(true)); fire_ob(d2[0].o, new_event_of("flash.events", "FullScreenEvent", 5)); }
// What the pointer looks like: 0 arrow, 1 hand, 2 text.
fn cursor_kind() -> i64 {
    if cursor2 > 0 { let s = txt(cursor2); if s == "button" { return 1; } if s == "ibeam" { return 2; } if s != "auto" { return 0; } }
    if over < 0 || gone2(over) { return 0; }
    if dos[over].kind == C_EDIT { return if link_under(over, mouse_x, mouse_y) >= 0 { 1 } else if edits[dos[over].edit].select { 2 } else { 0 }; }
    if dos[over].kind == C_BUTTON { return if d2[over].enabled && d2[over].hand { 1 } else { 0 }; }
    var d = over;
    while d >= 0 { if d2[d].btn { return if d2[d].enabled && d2[d].hand { 1 } else { 0 }; } d = dos[d].parent; }
    0
}
// The middle and the right button: their own three events, and no more.
var other_down: i64[2] = [-1; 2];
var click_index = -1;                          // set by scripted input
recursive fn mouse_other2(b: i64, down: bool) {
    if d2[0].o < 0 { return; }
    let t = if over >= 0 && !gone2(over) { over } else { 0 };
    let i = b & 1;
    mouse_event2(t, if down { ["rightMouseDown", "middleMouseDown"][i] } else { ["rightMouseUp", "middleMouseUp"][i] }, -1, 0, true);
    if down { other_down[i] = t; } else { if other_down[i] == t && !gone2(t) { mouse_event2(t, ["rightClick", "middleClick"][i], -1, 0, true); } other_down[i] = -1; }
}
recursive fn mouse_btn2(down: bool) { mouse_btn = down; update_mouse2(false, if down { CH_DOWN } else { CH_UP }); }
recursive fn scroll2(n: i64) {
    let t = if over >= 0 && !gone2(over) { over } else { 0 };
    mouse_event2(t, "mouseWheel", -1, n, true);
    if dos[t].kind == C_EDIT && edits[dos[t].edit].wheel { let i = dos[t].edit; layout(i); let was = edits[i].scroll; edits[i].scroll = clamp(was - n, 1, max_scroll(i)); if edits[i].scroll != was { fire(d2[t].o, "scroll", false, false); } }
}
recursive fn key_event2(down: bool, code: i64, ch: i64) {
    let t = if focus >= 0 && !gone2(focus) && d2[focus].o >= 0 { focus } else { 0 };
    R.push(sval(if down { "keyDown" } else { "keyUp" })); R.push(boo(true)); R.push(boo(false)); R.push(uval(ch)); R.push(uval(code)); R.push(uval(0));
    R.push(boo(keys_down[17])); R.push(boo(keys_down[18])); R.push(boo(keys_down[16])); R.push(boo(keys_down[17]));
    fire_ob(d2[t].o, new_event_of("flash.events", "KeyboardEvent", 10));
}
recursive fn key_down2(code: i64, ch: i64) {
    key_event2(true, code, ch);
    if focus >= 0 && !gone2(focus) && dos[focus].kind == C_EDIT { if edit_key(focus, code, keys_down[16], keys_down[17]) { fire(d2[focus].o, "change", true, false); } blink = 0; }
    else if focus >= 0 && highlight && (code == 13 || code == 32) { mouse_event2(focus, "click", -1, 0, true); }
    if code == 9 { tab2(keys_down[16]); }
}
struct Tab2 { d: i32, idx: i32, x: f64, y: f64 }
var tabs2: Tab2[>..];
recursive fn collect_tabs(d: i64) {
    var c = dos[d].first;
    while c >= 0 {
        let q = c;
        c = dos[c].next;
        if !dos[q].visible || !interactive(q) { continue; }
        if tab_on2(q) { let b = bounds_in(q, to_stage(q)); tabs2.push(Tab2 { q, d2[q].tab_index, if valid(b) { b.x0 } else { 0.0 }, if valid(b) { b.y0 } else { 0.0 } }); }
        if dos[q].kind == C_SPRITE && d2[q].tab_kids { collect_tabs(q); }
    }
}
recursive fn tab2(back: bool) {
    tabs2.clear();
    collect_tabs(0);
    var custom = false;
    for t in tabs2 { if t.idx >= 0 { custom = true; } }
    if custom { var w = 0; for i in tabs2.len { if tabs2[i].idx >= 0 { tabs2[w] = tabs2[i]; w++; } } tabs2.resize(w); }
    let n = tabs2.len;
    if n == 0 { return; }
    for i in 1..n { var j = i; while j > 0 { let a = tabs2[j - 1]; let b = tabs2[j]; let less = if custom { b.idx < a.idx } else { b.y * 6.0 + b.x < a.y * 6.0 + a.x }; if !less { break; } tabs2[j] = a; tabs2[j - 1] = b; j--; } }
    var at_ = -1;
    for t, i in tabs2 { if t.d == focus { at_ = i; } }
    let k = if at_ < 0 { if back { n - 1 } else { 0 } } else if back { (at_ + n - 1) % n } else { (at_ + 1) % n };
    let d = tabs2[k].d;
    if !focus_event2(if focus >= 0 { d2[focus].o } else { d2[0].o }, "keyFocusChange", true, d, 9) { return; }
    focus2(d);
    highlight = true;
    if dos[d].kind == C_EDIT { select_all(); }
}
recursive fn typed2(t: const u8[:]) {
    if focus < 0 || dos[focus].kind != C_EDIT { return; }
    let d = focus;
    blink = 0;
    if edits[dos[d].edit].readonly { return; }
    let s = mk(t);
    R.push(sval("textInput")); R.push(boo(true)); R.push(boo(true)); R.push(st(s));
    if !fire_ob(d2[d].o, new_event_of("flash.events", "TextEvent", 4)) { return; }
    if focus == d && type_text(d, txt(s)) { fire(d2[d].o, "change", true, false); }
}

// ---- the stage and what remains ---------------------------------------------------------------------------------------------------

recursive fn stage_fn(z: NatMedia, o: i64, b: i64, n: i64) -> V {
    match z {
        Stage_get_align => { file_buf.clear(); for c in "TBLR" { for x in stage_align { if x == c { file_buf.push(c); } } } return sval(file_buf); },
        Stage_set_align => { let s = txt(as_(b, 0)); stage_align.clear(); for c in "LTRB" { for x in s { if low(x) == low(c) { stage_align.push(c); break; } } } },
        Stage_get_browserZoomFactor, Stage_get_contentsScaleFactor => { return num(1.0); },
        Stage_get_color => { return uval((if has_background { background } else { 0xFFFFFFFF }) as i64); }, Stage_set_color => { background = (au(b, 0) & 0xFFFFFF | 0xFF000000) as! u32; has_background = true; },
        Stage_get_displayState => { return sval(if fullscreen_on { "fullScreenInteractive" } else { "normal" }); },
        Stage_set_displayState => {
            let s = txt(as_(b, 0)); let was = fullscreen_on;
            if s == "fullScreen" || s == "fullScreenInteractive" { fullscreen_on = true; } else if s == "normal" { fullscreen_on = false; } else { return err(ER_ARG, 2008, "displayState", "", ""); }
            if was != fullscreen_on { tell_fullscreen(); }
        },
        Stage_get_focus => { return if focus >= 0 && !gone2(focus) { do_v(focus) } else { nul() }; }, Stage_set_focus => { focus2(ob_do(R[b])); if focus >= 0 && dos[focus].kind == C_EDIT { blink = 0; } },
        Stage_get_frameRate => { return num(movies[main_movie].fps); }, Stage_set_frameRate => { let f = an(b, 0); movies[main_movie].fps = if is_nan(f) { 0.01 } else { clamp(f, 0.01, 1000.0) }; },
        Stage_get_fullScreenHeight => { return uval(768); }, Stage_get_fullScreenWidth => { return uval(1024); },
        Stage_get_scaleMode => { return sval(["showAll", "exactFit", "noBorder", "noScale"][scale_mode]); },
        Stage_set_scaleMode => { let s = txt(as_(b, 0)); var k = -1; for i in 4 { if ["showAll", "exactFit", "noBorder", "noScale"][i] == s { k = i; } } if k < 0 { return err(ER_ARG, 2008, "scaleMode", "", ""); } let was = scale_mode; scale_mode = k; if was != k && (was == 3 || k == 3) && (view_w != stage_w / 20.0 || view_h != stage_h / 20.0) { fire(d2[0].o, "resize", false, false); } },
        Stage_get_showDefaultContextMenu => { return boo(show_menu); }, Stage_set_showDefaultContextMenu => { show_menu = ab(b, 0); },
        Stage_get_stageWidth => { return ival((if scale_mode == 3 { floor(view_w) } else { floor(stage_w / 20.0) }) as i64); }, Stage_get_stageHeight => { return ival((if scale_mode == 3 { floor(view_h) } else { floor(stage_h / 20.0) }) as i64); },
        Stage_get_stageFocusRect => { return boo(focus_rects); }, Stage_set_stageFocusRect => { focus_rects = ab(b, 0); }, Stage_get_allowsFullScreen => { return boo(true); }, Stage_get_allowsFullScreenInteractive => { return boo(false); },
        Stage_get_quality => { return sval(QUALITIES[quality]); }, Stage_set_quality => { for i in 4 { if same_fold(txt(as_(b, 0)), QUALITIES[i]) { quality = i; } } },
        Stage_get_stage3Ds => { return otag(new_vector(lib_type("flash.display", "Stage3D"))); }, Stage_invalidate => { render_wanted = true; },
        Stage_set_tabChildren => { let r = root_clip(main_movie); if r >= 0 { d2[r].tab_kids = ab(b, 0); } },
        _ => {},
    }
    un()
}
var cursor2 = 0;
recursive fn native_media(k: i64, this: V, b: i64, n: i64) -> V {
    let o = if this.t == OBJ { this.i as i64 } else { -1 };
    let z = nat_media[k];
    if k <= stage_last { return stage_fn(z, o, b, n); }
    if k <= info_last { return info_fn(z, o, b); }
    if k <= load_last { return load_fn(z, o, b, n); }
    if k <= snd_last { return sound_fn(z, o, b, n); }
    if k <= so_last { return so_fn(z, o, b, n); }
    match z {
        Capabilities_get_language => { return sval("en"); }, Capabilities_get_os => { return sval("Windows 8"); }, Capabilities_get_pixelAspectRatio => { return num(1.0); }, Capabilities_get_playerType => { return sval("StandAlone"); },
        Capabilities_get_screenDPI => { return num(72.0); }, Capabilities_get_screenResolutionX => { return num(view_w); }, Capabilities_get_screenResolutionY => { return num(view_h); }, Capabilities_get_version => { return sval("WIN 32,0,0,0"); },
        Security_get_pageDomain => { return nul(); }, Security_get_sandboxType => { return sval("localTrusted"); }, System_setClipboard => { let s = to_s2(R[b]); if !thrown { clip_text.clear(); clip_text.append(txt(s)); clip_dirty = true; } },
        ExternalInterface_get_available => { return boo(false); }, ExternalInterface_addCallback, ExternalInterface_call => { return err0(ER_ERROR, 2067); }, ExternalInterface_get_objectID => { return nul(); }, LocalConnection_get_domain => { return sval("localhost"); },
        Keyboard_get_capsLock, Keyboard_get_hasVirtualKeyboard, Keyboard_get_numLock, Keyboard_isAccessible => { return boo(false); }, Keyboard_get_physicalKeyboardType => { return sval("alphanumeric"); },
        Mouse_hide => { cursor_on = false; }, Mouse_show => { cursor_on = true; }, Mouse_get_cursor => { return if cursor2 > 0 { st(cursor2) } else { sval("auto") }; },
        Mouse_set_cursor => { let s = txt(as_(b, 0)); if s != "auto" && s != "arrow" && s != "button" && s != "hand" && s != "ibeam" { return err(ER_ARG, 2008, "cursor", "", ""); } cursor2 = atom(as_(b, 0)); },
        g_navigateToURL => { if null_arg(R[b], "request") { return un(); } let u = req_url(R[b]); if thrown { return un(); } let t = txt(u); if t.len >= 10 && same_fold(t[..10], "fscommand:") { let a = if R[b + 1].t == STR { R[b + 1].i } else { a_empty }; fscommand(t[10..], a); return un(); } if t.len > 11 && same_fold(t[..11], "javascript:") { return un(); } open_url = u; },
        g_fscommand => { fscommand(txt(as_(b, 0)), as_(b, 1)); },
        Worker_get_isPrimordial => { return boo(true); }, Worker_get_state => { return sval("running"); },
        Worker_get_current => { if worker < 0 { let t = lib_type("flash.system", "Worker"); class_of_type(t); let w = new_ob(t); worker = w; } return otag(worker); },
        ObjectEncoding_get_dynamicPropertyWriter => { return nul(); },
        NetConnection_connect => {
            let null_ = aa(b, n, 0).t <= NUL;
            obs[o].d = if null_ { 1 } else { 0 };
            net_status(o, if null_ { "NetConnection.Connect.Success" } else { "NetConnection.Connect.Failed" }, null_);
        },
        NetConnection_close => { if obs[o].d == 1 { obs[o].d = 0; net_status(o, "NetConnection.Connect.Closed", true); } },
        NetConnection_get_connected => { return boo(obs[o].d == 1); }, NetConnection_get_uri => { return if obs[o].d == 1 { sval("null") } else { nul() }; },
        NetStream_get_client => { return otag(o); }, NetStream_get_time => { return num(0.0); }, NetStream_get_bytesLoaded, NetStream_get_bytesTotal => { return uval(0); },
        _ => {},
    }
    un()
}
var worker = -1;
recursive fn net_status(o: i64, code: const u8[:], good: bool) {
    let i = new_plain();
    dset(i, at("code"), sval(code)); dset(i, at("level"), sval(if good { "status" } else { "error" }));
    R.push(sval("netStatus")); R.push(boo(false)); R.push(boo(false)); R.push(otag(i));
    fire_ob(o, new_event_of("flash.events", "NetStatusEvent", 4));
}
var stage_last = 0; var info_last = 0; var load_last = 0; var snd_last = 0; var so_last = 0;
fn media_ranges() { for q, i in nat_media { match q { Stage_set_tabChildren => { stage_last = i; }, LoaderInfo_get_uncaughtErrorEvents => { info_last = i; }, URLLoader_load => { load_last = i; }, SoundTransform_set_pan => { snd_last = i; }, SharedObject_get_data => { so_last = i; }, _ => {} } } }
