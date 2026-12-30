// The collector for ActionScript 3: marks from what scripts and the stage can
// reach, then rebuilds the tables that hold what is left.
import std;
import image;
import raster;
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
import regexp2;
import bytes2;
import e4x;
import stage2;
import disp2;
import dialog;
import media2;
import text2;
import geom3;

// The tables as they were, while new ones are filled.
var g_old: Lsn[>..];
var g_fs: Fs[>..];
var g_om: M4[>..];
var g_ot: ST[>..];
var g_of: TF[>..];
var g_oq: Xq[>..];
var g_ox: Xd[>..];
var g_ov: V[>..];
var g_od: Dp[>..];
var g_ob_: u8[>..];
var g_h: u8[>..];
var dmark: bool[>..]; var xmark: bool[>..]; var lmark: bool[>..]; var bamark: bool[>..]; var scmark: bool[>..];
fn g_ob(o: i64) { if o >= 0 && o < obs.len && !obs[o].mark && obs[o].live { obs[o].mark = true; work.push(o as! i32); } }
fn g_v(v: V) { if v.t == STR { mark_s(v.i); } else if v.t == OBJ { g_ob(v.i); } }
fn g_al(a: i64) { if a < 0 || lmark[a] { return; } lmark[a] = true; let q = als[a]; for i in q.off..q.off + q.len { g_v(sv[i]); } }
fn g_sc(s0: i64) { var s = s0; while s >= 0 && !scmark[s] { scmark[s] = true; g_v(scs[s].v); s = scs[s].up; } }
var dwork: i32[>..<];                          // display objects and XML nodes whose surroundings are still to be marked
var xwork: i32[>..<];
fn g_do(d: i64) { if d < 0 || d >= dos.len || dmark[d] || !dos[d].live { return; } dmark[d] = true; dwork.push(d as! i32); }
fn g_xn(n: i64) { if n >= 0 && !xmark[n] { xmark[n] = true; xwork.push(n as! i32); } }
fn g_edges(d: i64) {                           // of one display object
    let q = dos[d]; let z = d2[d];
    mark_s(q.name);
    g_ob(z.o); g_v(z.meta); g_v(z.menu); g_ob(z.loader); g_ob(z.bd); g_ob(z.li);
    for x in [q.parent, q.mask, q.maskee, z.up, z.over, z.down, z.hit, z.hitarea, q.drop] { g_do(x); }
    var c = q.first;
    while c >= 0 { g_do(c); c = dos[c].next; }
    if q.bmp >= 0 { bmark[q.bmp] = true; }
    var f = z.scripts;
    while f >= 0 { g_ob(fscripts[f].f); f = fscripts[f].next; }
    if q.edit >= 0 { let e = edits[q.edit]; mark_s(e.text); mark_s(e.var_name); mark_s(e.restrict); mark_tf(e.fmt); var s = e.spans; while s >= 0 { mark_tf(spans[s].f); s = spans[s].next; } }
    if z.tx > 0 { g_ob(tx_extra[z.tx - 1].sheet); }
}
fn g_node(n: i64) {
    let q = xns[n];
    mark_s(q.name); mark_s(q.uri); mark_s(q.pre); mark_s(q.val); g_ob(q.noti);
    g_xn(q.par);
    for a in [q.kids, q.attrs] { if a >= 0 { lmark[a] = true; for i in xl_len(a) { g_xn(xl_at(a, i)); } } }
    var d = q.decls;
    while d >= 0 { mark_s(xds[d].uri); mark_s(xds[d].pre); d = xds[d].next; }
}
fn g_object(o: i64) {
    let q = obs[o];
    for i in q.nsl { g_v(sv[q.slots + i]); }
    g_ob(q.proto);
    var p = q.first;
    while p >= 0 {
        let k = dps[p].key;
        if k < KEY_OBJ { mark_s(k); } else if k < KEY_BOUND { g_ob(k & 0xFFFFFFFF); } else if k >= 2 * (KEY_BOUND as i64) { mark_s(k - 2 * (KEY_BOUND as i64)); }
        g_v(dps[p].val);
        p = dps[p].next;
    }
    var l = q.ls;
    while l >= 0 { mark_s(lsns[l].name); g_ob(lsns[l].f); l = lsns[l].next; }
    match q.kind {
        O_ARRAY, O_VECTOR => { g_al(q.a); }, O_BYTES => { if q.a >= 0 { bamark[q.a] = true; } }, O_FUNC => { g_sc(q.b); if q.c >= 0 { g_v(sv[q.c]); } g_ob(q.d); },
        O_NS, O_QNAME, O_ERROR, O_REGEXP => { mark_s(q.b); }, O_EVENT => { mark_s(q.a); g_ob(q.b); g_ob(q.c); }, O_XML => { g_xn(q.a); },
        O_XMLLIST => { let a = q.a; if a >= 0 && !lmark[a] { lmark[a] = true; for i in als[a].len { let v = sv[als[a].off + i]; if v.t == OBJ { g_ob(v.i); } else { g_xn(v.i); } } } g_ob(q.b); if q.c >= 0 { mark_s(xqs[q.c].name); mark_s(xqs[q.c].uri); } },
        O_DISP => { g_do(q.a); g_ob(q.b); }, O_GRAPHICS => { g_do(q.a); }, O_BMPDATA => { if q.a >= 0 { bmark[q.a] = true; } }, O_FORMAT => { if q.a >= 0 { mark_tf(fmts[q.a]); } g_ob(q.b); mark_s(q.c); },
        O_LOADERINFO => { if q.a >= 0 { let i = lis[q.a]; g_ob(i.loader); g_ob(i.unc); g_ob(i.shared); g_ob(i.params); g_do(i.d); } },
        O_SO => { if q.a >= 0 { g_ob(sos2[q.a].data); } }, _ => {},
    }
}
fn g_trace() {
    loop {
        if work.len > 0 { g_object(work.pop()); }
        else if dwork.len > 0 { g_edges(dwork.pop()); }
        else if xwork.len > 0 { g_node(xwork.pop()); }
        else { break; }
    }
}
fn g_roots() {
    for i in s_perm { smark[i] = true; }
    for i in s_perm { mark_s(i); }
    for s in a_str { mark_s(s); } for q in nst { mark_s(q.uri); } for q in mns { mark_s(q.name); } for q in nat_names { mark_s(q.key); } for s in smalls { mark_s(s); } for s in meta_kv { mark_s(s); } for q in metas { mark_s(q.name); }
    for q in ens { mark_s(q.name); } for q in hids { mark_s(q.name); } for q in scenes { mark_s(q.name); } for q in trs { mark_s(q.name); } for q in defs2 { mark_s(q.name); } for s in xml_names { mark_s(s); }
    for q in tys { mark_s(q.name); g_ob(q.obj); g_ob(q.proto); g_sc(q.scope); }
    for q in scrs { g_ob(q.obj); }
    for q in doms { g_ob(q.obj); g_ob(q.mem); g_ob(q.own_mem); }
    for v in svdef { g_v(v); } for v in konst { g_v(v); } for v in mopt { g_v(v); }
    for q in class_aliases { mark_s(q.name); }
    for q in rnames { mark_s(q.name); } for q in res_ { mark_s(q.src); }
    for q in timers2 { g_v(q.f); g_ob(q.args); g_ob(q.tm); }
    for v in R { g_v(v); }
    for i in 1024 { mark_s(ints[i]); }
    for s in ev_atoms { mark_s(s); } for s in prop_atoms { mark_s(s); } for s in edit_atoms { mark_s(s); }
    g_v(tv); g_ob(worker); g_ob(dlg_o); mark_s(cursor2); mark_s(flash_args); mark_s(dxns); mark_s(open_url);
    for u in urls { mark_s(u); }
    for q in rqs { g_ob(q.o); mark_s(q.url); }
    for q in qplays { g_ob(q.snd); g_ob(q.chan); }
    for q in lis { mark_s(q.url); if q.main || q.loading || q.loaded && !q.done { g_ob(q.o); } }
    for q in sos2 { g_ob(q.o); g_ob(q.data); mark_s(q.key); mark_s(q.name); }
    for q in voices { if q.live { g_ob(q.obj); } }
    for q in ended { g_ob(q.obj); }
    for q in bcasts { mark_s(q.name); }
    for q in roots { if q.movie == main_movie { g_do(q.d); } }
    for d in [0, focus, over, pressed, drag] { g_do(d); }
    for d in cleanup { g_do(d); }
    for v in films { if v.bmp >= 0 { bmark[v.bmp] = true; } }
    for c in chars { if c.kind == C_BITMAP && c.done && c.a >= 0 { bmark[c.a] = true; } }
    for p in protos { if p > 0 { mark_o(p); } }
}
// Keeps the filled-in shaders that a living object still draws with, and their images.
fn pack_shaders() {
    if pb_runs.len == 0 { return; }
    var runs: PbRun[>..] = []; var sets: PbSet[>..] = []; var tex: PbTex[>..] = []; var fl: f32[>..] = [];
    fn keep(r: i64, runs: PbRun[>..]&, sets: PbSet[>..]&, tex: PbTex[>..]&, fl: f32[>..]&) -> i64 {
        var q = pb_runs[r];
        let s0 = sets.len; let t0 = tex.len;
        sets.append(pb_sets[q.s0..q.s0 + q.sn]);
        for i in q.t0..q.t0 + q.tn {
            var t = pb_tex[i];
            if t.kind == TX_BMP { bmark[t.id] = true; }
            if t.kind == TX_FLOATS { let f0 = fl.len; fl.append(pb_floats[t.id..t.id + t.w * t.h * t.ch]); t.id = f0; }
            tex.push(t);
        }
        q.s0 = s0; q.t0 = t0;
        runs.push(q);
        runs.len - 1
    }
    for d in dos.len {
        if d > 0 && !dos[d].live { dos[d].bsh = 0; continue; }
        if dos[d].bsh > 0 { let k = keep(dos[d].bsh as i64 - 1, runs, sets, tex, fl); dos[d].bsh = (k + 1) as! i32; }
        var f = dos[d].filters as i64;
        while f >= 0 { if filters[f].kind == FL_SHADER { let k = keep(filters[f].color as i64, runs, sets, tex, fl); filters[f].color = k as! u32; } f = filters[f].next; }
    }
    pb_runs.clear(); pb_runs.append(runs); pb_sets.clear(); pb_sets.append(sets); pb_tex.clear(); pb_tex.append(tex); pb_floats.clear(); pb_floats.append(fl);
}
fn collect2() {                                // only between scripts
    gc_runs++;
    smark.clear(); smark.resize(S.len, false); bmark.clear(); bmark.resize(bmps.len, false); dmark.clear(); dmark.resize(dos.len, false); xmark.clear(); xmark.resize(xns.len, false);
    lmark.clear(); lmark.resize(als.len, false); bamark.clear(); bamark.resize(bas.len, false); scmark.clear(); scmark.resize(scs.len, false);
    work.clear();
    // What is left of the other machine keeps its strings and objects.
    for o in objs { if o.live { var p = o.first; while p >= 0 { mark_s(props[p].name); if props[p].val.t == STR { mark_s(props[p].val.i); } p = props[p].next; } } }
    g_roots();
    g_trace();
    for s in styles { if s.fill.is_bmpdata && s.fill.bmp >= 0 { bmark[s.fill.bmp] = true; } }
    // Display objects that nothing holds.
    for d in 1..dos.len {
        if dmark[d] || !dos[d].live { continue; }
        let q .= dos[d];
        q.live = false;
        if q.stream != 0 { stop_voice(q.stream); q.stream = 0; }
        if q.draw >= 0 { clear_drawing(q.draw); draw_free.push(q.draw); q.draw = -1; }
        if q.edit >= 0 { drop_edit(d); edit_free.push(q.edit); q.edit = -1; }
        q.first = -1; q.last = -1; q.parent = -1; q.mask = -1; q.maskee = -1;
        if d2[d].tx > 0 { tx_extra[d2[d].tx - 1].d = -1; }
        d2[d] = blank2();
        d_free.push(d as! i32);
    }
    retain(orphans) { dmark[it] };
    { var w = 0; for i in tqs.len { if dmark[tqs[i].d] { tqs[w] = tqs[i]; w++; } } tqs.resize(w); }
    retain(dsts) { dmark[it.d] };
    retain(bcasts) { obs[it.o].mark };
    retain(roots) { dmark[it.d] };
    pack_shaders();
    for b in bmps.len { if !bmps[b].dead && !bmark[b] { free_bmp(b); } }
    // Objects, and the small tables that only they point into.
    var alive = 0;
    { g_old.clear(); g_old.append(lsns); lsns.clear(); g_fs.clear(); g_fs.append(fscripts); fscripts.clear(); g_om.clear(); g_om.append(m4s); m4s.clear(); g_ot.clear(); g_ot.append(sts); sts.clear(); g_of.clear(); g_of.append(fmts); fmts.clear(); g_oq.clear(); g_oq.append(xqs); xqs.clear(); g_ox.clear(); g_ox.append(xds); xds.clear(); g_ov.clear(); g_ov.append(sv); sv.clear(); g_od.clear(); g_od.append(dps); dps.clear();
      for i in obs.len {
        let q .= obs[i];
        if !q.live { continue; }
        if !q.mark { q.live = false; q.first = -1; q.last = -1; ob_free.push(i as! i32); continue; }
        q.mark = false;
        alive++;
        let base = sv.len;
        for k in q.nsl { sv.push(g_ov[q.slots + k]); }
        q.slots = base as! i32;
        if q.kind == O_FUNC && q.c >= 0 { sv.push(g_ov[q.c]); q.c = (sv.len - 1) as! i32; }
        var l = q.ls as i64; var tail = -1;
        while l >= 0 { var z = g_old[l]; l = z.next; z.next = -1; lsns.push(z); let n = (lsns.len - 1) as! i32; if tail < 0 { q.ls = n; } else { lsns[tail].next = n; } tail = n; }
        var p = q.first as i64; tail = -1;
        while p >= 0 { var z = g_od[p]; p = z.next; z.next = -1; z.prev = tail as! i32; dps.push(z); let n = (dps.len - 1) as! i32; if tail < 0 { q.first = n; } else { dps[tail].next = n; } tail = n; }
        q.last = tail as! i32;
        match q.kind {
            O_MATRIX3D => { if q.a >= 0 { m4s.push(g_om[q.a]); q.a = (m4s.len - 1) as! i32; } }, O_SNDTR => { if q.a >= 0 { sts.push(g_ot[q.a]); q.a = (sts.len - 1) as! i32; } }, O_CHANNEL => { if q.b >= 0 { sts.push(g_ot[q.b]); q.b = (sts.len - 1) as! i32; } },
            O_FORMAT => { if q.a >= 0 { fmts.push(g_of[q.a]); q.a = (fmts.len - 1) as! i32; } }, O_XMLLIST => { if q.c >= 0 { xqs.push(g_oq[q.c]); q.c = (xqs.len - 1) as! i32; } }, _ => {},
        }
      }
      for d in dos.len { if !dos[d].live { continue; } var l = d2[d].scripts as i64; var tail = -1; while l >= 0 { var z = g_fs[l]; l = z.next; z.next = -1; fscripts.push(z); let n = (fscripts.len - 1) as! i32; if tail < 0 { d2[d].scripts = n; } else { fscripts[tail].next = n; } tail = n; } }
      for n in xns.len {
        let q .= xns[n];
        if q.kind == X_DEAD { continue; }
        if !xmark[n] { q.kind = X_DEAD as! u8; q.kids = -1; q.attrs = -1; q.decls = -1; xn_free.push(n as! i32); continue; }
        var l = q.decls as i64; var tail = -1;
        while l >= 0 { var z = g_ox[l]; l = z.next; z.next = -1; xds.push(z); let k = (xds.len - 1) as! i32; if tail < 0 { q.decls = k; } else { xds[tail].next = k; } tail = k; }
      }
      for a in als.len {
        let q .= als[a];
        if !q.live { continue; }
        if !lmark[a] { q.live = false; q.len = 0; q.cap = 0; al_free.push(a as! i32); continue; }
        let base = sv.len;
        for k in q.len { sv.push(g_ov[q.off + k]); }
        q.off = base; q.cap = q.len;
      }
    }
    dtab_grow();
    { g_ob_.clear(); g_ob_.append(bh); bh.clear(); for a in bas.len { let q .= bas[a]; if !q.live { continue; } if !bamark[a] { q.live = false; q.len = 0; q.cap = 0; ba_free.push(a as! i32); continue; } let base = bh.len; bh.append(g_ob_[q.off..q.off + q.len]); q.off = base; q.cap = q.len; } }
    for s in scs.len { if scs[s].live && !scmark[s] { scs[s].live = false; sc_free.push(s as! i32); } }
    // Strings, moved together.
    { g_h.clear(); g_h.append(sheap); sheap.clear();
      for s in S.len {
        let e .= S[s];
        if e.dead { continue; }
        if !smark[s] { e.dead = true; s_free.push(s as! i32); continue; }
        let o = sheap.len;
        sheap.append(g_h[e.off..e.off + e.len]);
        e.off = o;
      }
    }
    rehash(max(4096, atab.len));
    made = 0; alloced = 0;
    gc_made = max(200000, alive);
    gc_heap = max(16000000, sheap.len * 2); gc_sv = max(4000000, sv.len * 2); gc_bh = max(64000000, bh.len * 2); gc_dps = max(1000000, dps.len * 2);
}
