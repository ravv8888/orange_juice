// Native methods of the ActionScript 3 library, part two: RegExp, Date,
// ByteArray with its object format (AMF), and compression.
import std;
import math;
import unpack;
import strings;
import vm;
import natives;
import abc;
import avm2;
import nat_core;
import regexp2;

enum NatLib {
    RegExp_init, RegExp_get_dotall, RegExp_get_extended, RegExp_get_global, RegExp_get_ignoreCase, RegExp_get_multiline, RegExp_get_lastIndex, RegExp_set_lastIndex, RegExp_get_source, RegExp_exec, RegExp_test,
    Date_init, Date_toString, Date_toDateString, Date_toTimeString, Date_toLocaleString, Date_toLocaleTimeString, Date_toUTCString, Date_getUTCDay, Date_getDay, Date_getTimezoneOffset, Date_getTime, Date__setTime,
    Date_getFullYear, Date__setFullYear, Date_getMonth, Date__setMonth, Date_getDate, Date__setDate, Date_getHours, Date__setHours, Date_getMinutes, Date__setMinutes, Date_getSeconds, Date__setSeconds, Date_getMilliseconds,
    Date__setMilliseconds, Date_getUTCFullYear, Date__setUTCFullYear, Date_getUTCMonth, Date__setUTCMonth, Date_getUTCDate, Date__setUTCDate, Date_getUTCHours, Date__setUTCHours, Date_getUTCMinutes, Date__setUTCMinutes,
    Date_getUTCSeconds, Date__setUTCSeconds, Date_getUTCMilliseconds, Date__setUTCMilliseconds, Date_initCustomPrototype, Date_parse, Date_UTC,
    ByteArray_get_bytesAvailable, ByteArray_get_endian, ByteArray_set_endian, ByteArray_get_length, ByteArray_set_length, ByteArray_get_objectEncoding, ByteArray_set_objectEncoding, ByteArray_get_position, ByteArray_set_position,
    ByteArray_clear, ByteArray__compress, ByteArray__uncompress, ByteArray_toString, ByteArray_readBoolean, ByteArray_readByte, ByteArray_readBytes, ByteArray_readDouble, ByteArray_readFloat, ByteArray_readInt, ByteArray_readMultiByte,
    ByteArray_readObject, ByteArray_readShort, ByteArray_readUnsignedByte, ByteArray_readUnsignedInt, ByteArray_readUnsignedShort, ByteArray_readUTF, ByteArray_readUTFBytes, ByteArray_writeBoolean, ByteArray_writeByte,
    ByteArray_writeBytes, ByteArray_writeDouble, ByteArray_writeFloat, ByteArray_writeInt, ByteArray_writeMultiByte, ByteArray_writeShort, ByteArray_writeUnsignedInt, ByteArray_writeUTF, ByteArray_writeUTFBytes, ByteArray_writeObject,
    ByteArray_get_defaultObjectEncoding, ByteArray_set_defaultObjectEncoding,
}
var nat_lib: NatLib[>..];

fn eof2() -> V { err0(ER_EOF, 2030) }
// Takes n bytes at the position; -1 with an error when there are fewer.
fn ba_take(a: i64, n: i64) -> i64 { let q .= bas[a]; if q.pos + n > q.len || n < 0 { eof2(); return -1; } let p = q.off + q.pos; q.pos += n; p }
fn ba_room(a: i64, n: i64) -> i64 {            // makes room for n bytes at the position
    let need = bas[a].pos + n;
    if need > bas[a].len { if !ba_resize(a, need) { err0(ER_MEM, 1000); return -1; } }
    let p = bas[a].off + bas[a].pos;
    bas[a].pos = need;
    p
}
fn ba_num(a: i64, n: i64) -> i64 { let p = ba_take(a, n); if p < 0 { return 0; } var v = 0; for i in n { v |= (bh[p + (if bas[a].little { i } else { n - 1 - i })] as i64) << (i * 8); } v }
fn ba_put(a: i64, v: i64, n: i64) { let p = ba_room(a, n); if p < 0 { return; } for i in n { bh[p + (if bas[a].little { i } else { n - 1 - i })] = (v >> (i * 8) & 255) as! u8; } }
fn ba_write(a: i64, b: const u8[:]) { let p = ba_room(a, b.len); if p < 0 { return; } for c, i in b { bh[p + i] = c; } }
fn good_utf8(b: const u8[:]) -> i32 {          // text from bytes; a wrong byte is a character of its own
    var o: u8[>..] = [];
    var i = 0;
    while i < b.len {
        let c = b[i];
        if c < 128 { o.push(c); i++; continue; }
        let n = if c >= 0xF0 && c < 0xF8 { 4 } else if c >= 0xE0 { 3 } else if c >= 0xC0 { 2 } else { 0 };
        var ok = n > 0 && i + n <= b.len && c < 0xF8;
        if ok { for k in 1..n { if b[i + k] & 0xC0 != 0x80 { ok = false; } } }
        if ok { o.append(b[i..i + n]); i += n; } else { push_utf8(o, c); i++; }
    }
    mk(o)
}
fn cut_nul(b: const u8[:]) -> const u8[:] { let i = position(b, 0); if i >= 0 { b[..i] } else { b } }
fn strip_bom(b: const u8[:]) -> i32 {
    if b.len >= 3 && b[0] == 0xEF && b[1] == 0xBB && b[2] == 0xBF { return good_utf8(b[3..]); }
    if b.len >= 2 && (b[0] == 0xFF && b[1] == 0xFE || b[0] == 0xFE && b[1] == 0xFF) {
        var o: u8[>..] = [];
        var i = 2;
        while i + 1 < b.len { put_unit(o, if b[0] == 0xFF { b[i] as i64 | (b[i + 1] as i64) << 8 } else { (b[i] as i64) << 8 | b[i + 1] }); i += 2; }
        return mk(o);
    }
    good_utf8(b)
}
fn latin_charset(s: const u8[:]) -> i64 { var l: u8[>..] = []; l.append(s); to_lower(l); if l == "utf-8" || l == "utf8" || l == "unicode" { 0 } else if l == "utf-16" || l == "utf-16le" || l == "unicodefffe" && false { 2 } else if l == "utf-16be" || l == "unicodefffe" { 3 } else { 1 } }

recursive fn native_lib(k: i64, this: V, b: i64, n: i64) -> V {
    let o = if this.t == OBJ { this.i as i64 } else { -1 };
    let z = nat_lib[k];
    match z {
        RegExp_init => { return regexp_fn(0, o, b, n); }, RegExp_get_dotall => { return regexp_fn(1, o, b, n); }, RegExp_get_extended => { return regexp_fn(2, o, b, n); }, RegExp_get_global => { return regexp_fn(3, o, b, n); },
        RegExp_get_ignoreCase => { return regexp_fn(4, o, b, n); }, RegExp_get_multiline => { return regexp_fn(5, o, b, n); }, RegExp_get_lastIndex => { return regexp_fn(6, o, b, n); }, RegExp_set_lastIndex => { return regexp_fn(7, o, b, n); },
        RegExp_get_source => { return regexp_fn(8, o, b, n); }, RegExp_exec => { return regexp_fn(9, o, b, n); }, RegExp_test => { return regexp_fn(10, o, b, n); },
        Date_init, Date_toString, Date_toDateString, Date_toTimeString, Date_toLocaleString, Date_toLocaleTimeString, Date_toUTCString, Date_getUTCDay, Date_getDay, Date_getTimezoneOffset, Date_getTime, Date__setTime,
        Date_getFullYear, Date__setFullYear, Date_getMonth, Date__setMonth, Date_getDate, Date__setDate, Date_getHours, Date__setHours, Date_getMinutes, Date__setMinutes, Date_getSeconds, Date__setSeconds, Date_getMilliseconds,
        Date__setMilliseconds, Date_getUTCFullYear, Date__setUTCFullYear, Date_getUTCMonth, Date__setUTCMonth, Date_getUTCDate, Date__setUTCDate, Date_getUTCHours, Date__setUTCHours, Date_getUTCMinutes, Date__setUTCMinutes,
        Date_getUTCSeconds, Date__setUTCSeconds, Date_getUTCMilliseconds, Date__setUTCMilliseconds, Date_initCustomPrototype, Date_parse, Date_UTC => { return date2(k, o, b, n); },
        ByteArray_get_defaultObjectEncoding => { return ival(default_enc); }, ByteArray_set_defaultObjectEncoding => { default_enc = au(b, 0); return un(); },
        _ => {},
    }
    let a = obs[o].a as i64;
    match z {
        ByteArray_get_bytesAvailable => { return uval(max(0, bas[a].len - bas[a].pos)); },
        ByteArray_get_endian => { return sval(if bas[a].little { "littleEndian" } else { "bigEndian" }); },
        ByteArray_set_endian => { let s = txt(as_(b, 0)); if s == "littleEndian" { bas[a].little = true; } else if s == "bigEndian" { bas[a].little = false; } else { return err(ER_ARG, 2008, "type", "", ""); } },
        ByteArray_get_length => { return uval(bas[a].len); },
        ByteArray_set_length => { let c = au(b, 0); if !ba_resize(a, c) { return err0(ER_MEM, 1000); } bas[a].pos = min(bas[a].pos, c); },
        ByteArray_get_objectEncoding => { return ival(bas[a].enc); },
        ByteArray_set_objectEncoding => { let e = au(b, 0); if e != 0 && e != 3 { return err(ER_ARG, 2008, "objectEncoding", "", ""); } bas[a].enc = e as! u8; },
        ByteArray_get_position => { return uval(bas[a].pos); }, ByteArray_set_position => { bas[a].pos = au(b, 0); },
        ByteArray_clear => { bas[a].len = 0; bas[a].cap = 0; bas[a].pos = 0; bas[a].off = bh.len; },
        ByteArray__compress => { let m = pack_kind(R[b]); if m < 0 { return un(); } var d: u8[>..] = []; if m == 0 { d.append([0x78, 0xDA]); } deflate(ba_slice(a), d); if m == 0 { adler(d, ba_slice(a)); } ba_replace(a, d); bas[a].pos = d.len; },
        ByteArray__uncompress => {
            let m = pack_kind(R[b]);
            if m < 0 { return un(); }
            if bas[a].len == 0 { return un(); }
            var d: u8[>..] = [];
            let ok = if m == 0 { inflate_zlib(ba_slice(a), d) } else { inflate_raw(ba_slice(a), d) };
            if !ok && d.len == 0 { return err0(ER_IO, 2058); }
            if !ok { return err0(ER_IO, 2058); }
            ba_replace(a, d);
            bas[a].pos = 0;
        },
        ByteArray_toString => { return st(strip_bom(ba_slice(a))); },
        ByteArray_readBoolean => { return boo(ba_num(a, 1) != 0); }, ByteArray_readByte => { return ival(ba_num(a, 1) as! i8); }, ByteArray_readUnsignedByte => { return ival(ba_num(a, 1)); },
        ByteArray_readShort => { return ival(ba_num(a, 2) as! i16); }, ByteArray_readUnsignedShort => { return ival(ba_num(a, 2)); }, ByteArray_readInt => { return ival(ba_num(a, 4) as! i32); }, ByteArray_readUnsignedInt => { return uval(ba_num(a, 4)); },
        ByteArray_readFloat => { return num(gander_f32(ba_num(a, 4) as! u32)); }, ByteArray_readDouble => { return num(gander_f64(ba_num(a, 8) as! u64)); },
        ByteArray_readUTF => { let len = ba_num(a, 2); if thrown { return un(); } let p = ba_take(a, len); if p < 0 { return un(); } return st(good_utf8(cut_nul(bh[p..p + len]))); },
        ByteArray_readUTFBytes => { let len = au(b, 0); let p = ba_take(a, len); if p < 0 { return un(); } return st(strip_bom(cut_nul(bh[p..p + len]))); },
        ByteArray_readMultiByte => { let len = au(b, 0); let p = ba_take(a, len); if p < 0 { return un(); } let cs = latin_charset(txt(as_(b, 1))); if cs == 0 { return st(good_utf8(cut_nul(bh[p..p + len]))); } if cs >= 2 { var o2: u8[>..] = []; var i = 0; while i + 1 < len { let x = bh[p + i] as i64; let y = bh[p + i + 1] as i64; put_unit(o2, if cs == 2 { x | y << 8 } else { x << 8 | y }); i += 2; } return sval(cut_nul(o2)); } return st(decode_latin(cut_nul(bh[p..p + len]))); },
        ByteArray_readBytes => {
            let d = R[b];
            if d.t != OBJ { return err(ER_TYPE, 2007, "bytes", "", ""); }
            let off = au(b, 1); var len = au(b, 2);
            if len == 0 { len = max(0, bas[a].len - bas[a].pos); }
            let p = ba_take(a, len);
            if p < 0 { return un(); }
            var t: u8[>..] = [];
            t.append(bh[p..p + len]);
            let e = obs[d.i].a;
            if off + len > bas[e].len { if !ba_resize(e, off + len) { return err0(ER_MEM, 1000); } }
            for c, i in t { bh[bas[e].off + off + i] = c; }
        },
        ByteArray_writeBytes => {
            let d = R[b];
            if d.t != OBJ { return err(ER_TYPE, 2007, "bytes", "", ""); }
            let e = obs[d.i].a;
            let off = min(au(b, 1), bas[e].len); var len = au(b, 2);
            if len == 0 { len = bas[e].len - off; } else if off + len > bas[e].len { return err0(ER_RANGE, 2006); }
            var t: u8[>..] = [];
            t.append(bh[bas[e].off + off..bas[e].off + off + len]);
            ba_write(a, t);
        },
        ByteArray_writeBoolean => { ba_put(a, if ab(b, 0) { 1 } else { 0 }, 1); }, ByteArray_writeByte => { ba_put(a, ai(b, 0), 1); }, ByteArray_writeShort => { ba_put(a, ai(b, 0), 2); },
        ByteArray_writeInt => { ba_put(a, ai(b, 0), 4); }, ByteArray_writeUnsignedInt => { ba_put(a, au(b, 0), 4); },
        ByteArray_writeFloat => { ba_put(a, gander_f32_bits(an(b, 0)) as i64, 4); }, ByteArray_writeDouble => { ba_put(a, gander_bits(an(b, 0)) as! i64, 8); },
        ByteArray_writeUTF => { if R[b].t != STR { return err(ER_TYPE, 2007, "value", "", ""); } let l = lossy2(as_(b, 0)); if l.len > 65535 { return err0(ER_RANGE, 2006); } ba_put(a, l.len, 2); ba_write(a, l); },
        ByteArray_writeUTFBytes => { if R[b].t != STR { return err(ER_TYPE, 2007, "value", "", ""); } let l = lossy2(as_(b, 0)); ba_write(a, l); },
        ByteArray_writeMultiByte => {
            let s = as_(b, 0);
            let cs = latin_charset(txt(as_(b, 1)));
            var d: u8[>..] = [];
            if cs == 0 { d.append(txt(s)); } else if cs >= 2 { for i in slen(s) { let u = unit_at(s, i); if cs == 2 { d.push(u as! u8); d.push((u >> 8) as! u8); } else { d.push((u >> 8) as! u8); d.push(u as! u8); } } }
            else { for i in slen(s) { let u = unit_at(s, i); var c = u; if u >= 256 { c = '?'; for q, j in CP1252 { if q == u { c = 0x80 + j; } } } d.push(c as! u8); } }
            ba_write(a, d);
        },
        ByteArray_readObject => { return amf_get(a); },
        ByteArray_writeObject => { amf_put(a, R[b]); },
        _ => {},
    }
    un()
}
fn lossy2(s: i64) -> u8[>..] { let t = txt(s); if find(t, "\xED") >= 0 { return lossy(t); } var o: u8[>..] = []; o.append(t); return o; }
fn ba_replace(a: i64, d: const u8[:]) { bas[a].off = bh.len; bas[a].len = d.len; bas[a].cap = d.len; bh.append(d); }
fn pack_kind(v: V) -> i64 {
    if v.t != STR { err(ER_TYPE, 2007, "algorithm", "", ""); return -1; }
    let s = txt(v.i);
    if s == "zlib" { return 0; } if s == "deflate" { return 1; } if s == "lzma" { return if false { 2 } else { err0(ER_IO, 2058); -1 }; }
    err0(ER_IO, 2058);
    -1
}
fn adler(o: u8[>..]&, d: const u8[:]) { var a: u32 = 1; var b: u32 = 0; for x in d { a = (a + x) % 65521; b = (b + a) % 65521; } for k in [8, 0] { o.push((b >> k) as! u8); } for k in [8, 0] { o.push((a >> k) as! u8); } }

// ---- deflate, with the fixed code ------------------------------------------------------------------------------

struct Bw { v: u64, n: i64 }
fn bw_put(w: Bw&, o: u8[>..]&, v: i64, n: i64) { w.v |= (v as! u64) << w.n; w.n += n; while w.n >= 8 { o.push((w.v & 255) as! u8); w.v >>= 8; w.n -= 8; } }
fn bw_code(w: Bw&, o: u8[>..]&, c: i64, n: i64) { var r = 0; for i in n { r |= (c >> i & 1) << (n - 1 - i); } bw_put(w, o, r, n); }
fn bw_sym(w: Bw&, o: u8[>..]&, s: i64) { if s < 144 { bw_code(w, o, 0x30 + s, 8); } else if s < 256 { bw_code(w, o, 0x190 + s - 144, 9); } else if s < 280 { bw_code(w, o, s - 256, 7); } else { bw_code(w, o, 0xC0 + s - 280, 8); } }
const ZLEN_BASE: i64[29] = [3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258];
const ZLEN_BITS: i64[29] = [0,0,0,0,0,0,0,0,1,1,1,1,2,2,2,2,3,3,3,3,4,4,4,4,5,5,5,5,0];
const ZDIST_BASE: i64[30] = [1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073,4097,6145,8193,12289,16385,24577];
fn deflate(d: const u8[:], o: u8[>..]&) {
    var w = Bw { 0, 0 };
    bw_put(w, o, 1, 1); bw_put(w, o, 1, 2);
    var head: i32[>..] = []; head.resize(32768, -1);
    var prev: i32[>..] = []; prev.resize(32768, -1);
    var i = 0;
    while i < d.len {
        var best = 0; var dist = 0;
        if i + 3 <= d.len {
            let h = (d[i] as i64 * 506832829 ^ d[i + 1] as i64 * 7919 << 5 ^ d[i + 2] as i64 * 104729 << 3) & 32767;
            var j = head[h] as i64;
            var tries = 0;
            while j >= 0 && i - j < 32768 && tries < 32 {
                var k = 0;
                while k < 258 && i + k < d.len && d[j + k] == d[i + k] { k++; }
                if k > best { best = k; dist = i - j; }
                let q = prev[j & 32767] as i64;
                if q >= j { break; }
                j = q;
                tries++;
            }
            prev[i & 32767] = head[h]; head[h] = i as! i32;
        }
        if best >= 3 {
            var c = 28; while ZLEN_BASE[c] > best { c--; }
            bw_sym(w, o, 257 + c); bw_put(w, o, best - ZLEN_BASE[c], ZLEN_BITS[c]);
            var e = 29; while ZDIST_BASE[e] > dist { e--; }
            bw_code(w, o, e, 5); bw_put(w, o, dist - ZDIST_BASE[e], if e < 4 { 0 } else { e / 2 - 1 });
            for k in 1..best { let p = i + k; if p + 3 <= d.len { let h = (d[p] as i64 * 506832829 ^ d[p + 1] as i64 * 7919 << 5 ^ d[p + 2] as i64 * 104729 << 3) & 32767; prev[p & 32767] = head[h]; head[h] = p as! i32; } }
            i += best;
        } else { bw_sym(w, o, d[i]); i++; }
    }
    bw_sym(w, o, 256);
    if w.n > 0 { o.push((w.v & 255) as! u8); }
}

// ---- AMF ------------------------------------------------------------------------------------------------------------

var am_out: u8[>..];
struct AmT { o: i32, id: i32 }
// A class that writes itself may start another writer; the state is stacked.
struct AmS { t: i64, l: i64, a: i64, b: i64, c: i64, d: i64 }
fn am_save() -> AmS {
    let q = AmS { tb.len, il.len, am_objs.len, am_strs.len, am_traits.len, am_robjs.len };
    tb.append(am_out); il.append(am_objs); il.append(am_strs); il.append(am_traits); il.append(am_robjs); il.append(am_rstrs);
    q
}
fn am_restore(q: AmS) {
    am_out.clear(); am_out.append(tb[q.t..]); tb.resize(q.t, 0);
    var i = q.l;
    am_objs.clear(); am_objs.append(il[i..i + q.a]); i += q.a;
    am_strs.clear(); am_strs.append(il[i..i + q.b]); i += q.b;
    am_traits.clear(); am_traits.append(il[i..i + q.c]); i += q.c;
    am_robjs.clear(); am_robjs.append(il[i..i + q.d]); i += q.d;
    am_rstrs.clear(); am_rstrs.append(il[i..]);
    il_drop(q.l);
}
var am_objs: i32[>..]; var am_strs: i32[>..]; var am_traits: i32[>..];
fn alias_of(t: i64) -> i32 { for q in class_aliases { if q.ty == t { return q.name; } } a_empty }
fn alias_type(s: i64) -> i64 { var i = class_aliases.len - 1; while i >= 0 { if S[s].len > 0 && seq(class_aliases[i].name, s) { return class_aliases[i].ty; } i--; } t_object }
recursive fn amf_put(a: i64, v: V) {
    am_out.clear(); am_objs.clear(); am_strs.clear(); am_traits.clear();
    if bas[a].enc == 0 { a0_put(v, 0); } else { a3_put(v, 0); }
    if !thrown { ba_write(a, am_out); }
}
fn u29w(n: i64) { if n < 0x80 { am_out.push(n as! u8); } else if n < 0x4000 { am_out.push((n >> 7 | 0x80) as! u8); am_out.push((n & 127) as! u8); } else if n < 0x200000 { am_out.push((n >> 14 | 0x80) as! u8); am_out.push((n >> 7 & 127 | 0x80) as! u8); am_out.push((n & 127) as! u8); } else { am_out.push((n >> 22 & 127 | 0x80) as! u8); am_out.push((n >> 15 & 127 | 0x80) as! u8); am_out.push((n >> 8 & 127 | 0x80) as! u8); am_out.push((n & 255) as! u8); } }
fn dblw(x: f64) { let b = gander_bits(x); for i in 8 { am_out.push((b >> (56 - i * 8) & 255) as! u8); } }
fn w32b(n: i64) { for k in [24, 16, 8, 0] { am_out.push((n >> k & 255) as! u8); } }
fn str3w(s0: i64) {
    let s = atom(s0);
    if S[s].len == 0 { u29w(1); return; }
    let i = position(am_strs, s);
    if i >= 0 { u29w(i << 1); return; }
    am_strs.push(s);
    let l = lossy2(s);
    u29w(l.len << 1 | 1);
    am_out.append(l);
}
fn seen_ob(o: i64) -> bool { let i = position(am_objs, o as! i32); if i >= 0 { u29w(i << 1); return true; } am_objs.push(o as! i32); false }
// Public variables, and accessors that work both ways, sorted; put on `il`.
fn amf_names(t: i64) {
    let l0 = il.len;
    public_names(t, il);
    var w = l0;
    for i in l0..il.len { var q = q_pub(il[i]); let e = ent_of(t, q); if e.kind == EK_VIRT && (e.get < 0 || e.set < 0) { continue; } il[w] = il[i]; w++; }
    il.resize(w, 0);
    sort(il[l0..]) { a, b => cmp16_(txt(a), txt(b)) < 0 };
}
recursive fn a3_put(v: V, d: i64) {
    if d > 200 || thrown { am_out.push(0); return; }
    match v.t {
        NUL => { am_out.push(1); return; }, BOO => { am_out.push(if v.i != 0 { 3 } else { 2 }); return; },
        INT => { if v.i >= -(1 << 28) && v.i < 1 << 28 { am_out.push(4); u29w((v.i as i64) & 0x1FFFFFFF); } else { am_out.push(5); dblw(v.i); } return; },
        NUM => { if v.n == trunc(v.n) && v.n >= -268435456.0 && v.n < 268435456.0 && !(v.n == 0.0 && 1.0 / v.n < 0.0) { am_out.push(4); u29w((v.n as i64) & 0x1FFFFFFF); } else { am_out.push(5); dblw(v.n); } return; },
        STR => { am_out.push(6); str3w(v.i); return; }, OBJ => {}, _ => { am_out.push(0); return; },
    }
    let o = v.i as i64;
    match obs[o].kind {
        O_FUNC, O_CLASS, O_DISP => { am_out.push(0); },
        O_ARRAY => {
            am_out.push(9);
            if seen_ob(o) { return; }
            var dense = 0;
            let n = arr_len(o);
            while dense < n && arr_get(o, dense).t != HOLE && !(arr_get(o, dense).t == OBJ && obs[arr_get(o, dense).i].kind == O_FUNC) { dense++; }
            u29w(dense << 1 | 1);
            var i = next_enum(o, dense);
            while i != 0 { let x = enum_value(o, i); if !(x.t == OBJ && obs[x.i].kind == O_FUNC) { let k = to_s2(enum_name(o, i)); str3w(k); a3_put(x, d + 1); } i = next_enum(o, i); }
            u29w(1);
            for k in dense { a3_put(arr_get(o, k), d + 1); }
        },
        O_VECTOR => {
            let e = obs[o].b;
            am_out.push(if e == t_int { 13 } else if e == t_uint { 14 } else if e == t_number { 15 } else { 16 });
            if seen_ob(o) { return; }
            let q = als[obs[o].a];
            u29w(q.len << 1 | 1);
            am_out.push(if obs[o].c == 1 { 1 } else { 0 });
            if e == t_int || e == t_uint { for i in q.len { w32b(to_i2(sv[q.off + i])); } } else if e == t_number { for i in q.len { dblw(to_n2(sv[q.off + i])); } }
            else { let al = if e >= 0 { alias_of(e) } else { a_empty }; str3w(al); for i in q.len { a3_put(sv[q.off + i], d + 1); } }
        },
        O_DATE => { am_out.push(8); if seen_ob(o) { return; } u29w(1); dblw(obs[o].n); },
        O_XML => { am_out.push(11); if seen_ob(o) { return; } let s = xml_string(v); u29w(S[s].len << 1 | 1); am_out.append(txt(s)); },
        O_BYTES => { am_out.push(12); if seen_ob(o) { return; } let a = obs[o].a; u29w(bas[a].len << 1 | 1); am_out.append(ba_slice(a)); },
        O_DICT => {
            am_out.push(17);
            if seen_ob(o) { return; }
            var c = 0; var i = next_enum(o, 0);
            while i != 0 { c++; i = next_enum(o, i); }
            u29w(c << 1 | 1); am_out.push(0);
            i = next_enum(o, 0);
            while i != 0 { a3_put(enum_name(o, i), d + 1); a3_put(enum_value(o, i), d + 1); i = next_enum(o, i); }
        },
        _ => {
            am_out.push(10);
            if seen_ob(o) { return; }
            let t = obs[o].ty;
            let ext = has_iface(t, "IExternalizable");
            let dyn = !obs[o].sealed;
            let l0 = il.len;
            if !ext { amf_names(t); }
            let l1 = il.len;
            let k = position(am_traits, t);
            if k >= 0 { u29w(k << 2 | 1); }
            else {
                am_traits.push(t);
                if ext { u29w(7); str3w(alias_of(t)); }
                else { u29w((l1 - l0) << 4 | (if dyn { 8 } else { 0 }) | 3); str3w(alias_of(t)); for z in l0..l1 { str3w(il[z]); } }
            }
            if ext {
                let sv_ = am_save();
                let bo = new_bytes("");
                call1(v, "writeExternal", otag(bo));
                am_restore(sv_);
                am_out.append(ba_slice(obs[bo].a));
                return;
            }
            for z in l0..l1 { var q = q_pub(il[z]); let x = get_q(v, q); if thrown { return; } a3_put(x, d + 1); }
            il_drop(l0);
            if dyn {
                var i = next_enum(o, 0);
                while i != 0 { let x = enum_value(o, i); if !(x.t == OBJ && obs[x.i].kind == O_FUNC) { let s = to_s2(enum_name(o, i)); if S[s].len > 0 { str3w(s); a3_put(x, d + 1); } } i = next_enum(o, i); }
                u29w(1);
            }
        },
    }
}
fn has_iface(t: i64, name: const u8[:]) -> bool { for i in tys[t].nall { if ty_name_is(alltab[tys[t].all0 + i], name) { return true; } } false }
fn str0w(s: i64) { let l = lossy2(s); let n = min(l.len, 65535); am_out.push((n >> 8) as! u8); am_out.push(n as! u8); am_out.append(l[..n]); }
recursive fn a0_props(v: V, d: i64) {
    let o = v.i as i64;
    let l0 = il.len;
    if obs[o].kind != O_ARRAY { amf_names(obs[o].ty); }
    let l1 = il.len;
    for z in l0..l1 { let nm = il[z]; var q = q_pub(nm); let x = get_q(v, q); if thrown { return; } str0w(nm); a0_put(x, d + 1); }
    il_drop(l0);
    var i = next_enum(o, 0);
    while i != 0 { let x = enum_value(o, i); if !(x.t == OBJ && obs[x.i].kind == O_FUNC) { let s = to_s2(enum_name(o, i)); str0w(s); a0_put(x, d + 1); } i = next_enum(o, i); }
    am_out.append([0, 0, 9]);
}
recursive fn a0_put(v: V, d: i64) {
    if d > 200 || thrown { am_out.push(6); return; }
    match v.t {
        NUL => { am_out.push(5); return; }, BOO => { am_out.push(1); am_out.push(if v.i != 0 { 1 } else { 0 }); return; }, INT => { am_out.push(0); dblw(v.i); return; }, NUM => { am_out.push(0); dblw(v.n); return; },
        STR => { if S[v.i].len > 65535 { am_out.push(12); w32b(S[v.i].len); am_out.append(txt(v.i)); } else { am_out.push(2); str0w(v.i); } return; }, OBJ => {}, _ => { am_out.push(6); return; },
    }
    let o = v.i as i64;
    match obs[o].kind {
        O_FUNC, O_CLASS, O_DISP => { am_out.push(6); },
        O_ARRAY => { am_out.push(8); w32b(arr_len(o)); a0_props(v, d); },
        O_DATE => { am_out.push(11); dblw(obs[o].n); am_out.append([0, 0]); },
        O_XML => { am_out.push(15); let s = xml_string(v); w32b(S[s].len); am_out.append(txt(s)); },
        O_VECTOR, O_BYTES, O_DICT => { am_out.push(17); a3_put(v, d); },
        _ => { let al = alias_of(obs[o].ty); if S[al].len > 0 { am_out.push(16); str0w(al); } else { am_out.push(3); } a0_props(v, d); },
    }
}

var am_a = 0;                                  // the byte array being read
var am_robjs: i32[>..]; var am_rstrs: i32[>..];
struct RTr { ty: i32, name0: i32, n: i32, dyn: bool, ext: bool }
var am_rtr: RTr[>..]; var am_rnames: i32[>..];
recursive fn amf_get(a: i64) -> V {
    let old = am_a;
    am_a = a;
    am_robjs.clear(); am_rstrs.clear(); am_rtr.clear(); am_rnames.clear();
    let little = bas[a].little;
    bas[a].little = false;
    let v = if bas[a].enc == 0 { a0_get(0) } else { a3_get(0) };
    bas[a].little = little;
    am_a = old;
    v
}
fn u29r() -> i64 { var v = 0; for i in 4 { let b = ba_num(am_a, 1); if thrown { return 0; } if i == 3 { return v << 8 | b; } v = v << 7 | b & 127; if b < 128 { break; } } v }
fn str_n(n: i64) -> i32 { let p = ba_take(am_a, n); if p < 0 { return a_empty; } good_utf8(bh[p..p + n]) }
fn str3r() -> i32 { let n = u29r(); if n & 1 == 0 { return if n >> 1 < am_rstrs.len { am_rstrs[n >> 1] } else { a_empty }; } if n >> 1 == 0 { return a_empty; } let s = str_n(n >> 1); am_rstrs.push(s); s }
fn ob3r(n: i64) -> V { if n >> 1 < am_robjs.len { otag(am_robjs[n >> 1]) } else { un() } }
fn dblr() -> f64 { gander_f64(ba_num(am_a, 8) as! u64) }
recursive fn a3_get(d: i64) -> V {
    if thrown || d > 200 { return un(); }
    let k = ba_num(am_a, 1);
    if thrown { return un(); }
    match k {
        0 => un(), 1 => nul(), 2 => boo(false), 3 => boo(true), 4 => { let n = u29r(); ival(if n >= 1 << 28 { n - (1 << 29) } else { n }) }, 5 => num(dblr()), 6 => st(str3r()),
        7, 11 => { let n = u29r(); if n & 1 == 0 { return ob3r(n); } let s = str_n(n >> 1); if thrown { return un(); } let x = xml_from(s); if x.t == OBJ { am_robjs.push(x.i); } x },
        8 => { let n = u29r(); if n & 1 == 0 { return ob3r(n); } let o = new_ob(t_date); obs[o].n = dblr(); am_robjs.push(o as! i32); otag(o) },
        9 => {
            let n = u29r();
            if n & 1 == 0 { return ob3r(n); }
            let o = new_arr();
            am_robjs.push(o as! i32);
            loop { let s = str3r(); if thrown || S[s].len == 0 { break; } let v = a3_get(d + 1); let i = key_index(atom(s)); if i >= 0 { arr_set(o, i, v); } else { dset(o, atom(s), v); } }
            for i in n >> 1 { let v = a3_get(d + 1); if thrown { return un(); } arr_set(o, i, v); }
            otag(o)
        },
        10 => {
            let n = u29r();
            if n & 1 == 0 { return ob3r(n); }
            var ti = 0;
            if n & 2 == 0 { ti = n >> 2; if ti >= am_rtr.len { return un(); } }
            else {
                let nm = str3r();
                let t0 = am_rnames.len;
                let c = if n & 4 != 0 { 0 } else { n >> 4 };
                for i in c { let s = str3r(); if thrown { return un(); } am_rnames.push(atom(s)); }
                am_rtr.push(RTr { alias_type(nm) as! i32, t0 as! i32, c as! i32, n & 8 != 0, n & 4 != 0 });
                ti = am_rtr.len - 1;
            }
            let q = am_rtr[ti];
            let c = class_of_type(q.ty);
            let v = construct2(otag(c), R.len, 0);
            if thrown || v.t != OBJ { return un(); }
            am_robjs.push(v.i);
            if q.ext {
                let sv_ = am_save();
                let bo = new_kind(t_bytearray, O_BYTES); let sh = am_a; obs[bo].a = sh as! i32;
                call1(v, "readExternal", otag(bo));
                am_a = sh; am_restore(sv_);
                return v;
            }
            for i in q.n { let x = a3_get(d + 1); if thrown { return un(); } amf_set(v, am_rnames[q.name0 + i], x); }
            if q.dyn { loop { let s = str3r(); if thrown || S[s].len == 0 { break; } let x = a3_get(d + 1); amf_set(v, atom(s), x); } }
            v
        },
        12 => { let n = u29r(); if n & 1 == 0 { return ob3r(n); } let p = ba_take(am_a, n >> 1); if p < 0 { return un(); } var t: u8[>..] = []; t.append(bh[p..p + (n >> 1)]); let o = new_bytes(t); am_robjs.push(o as! i32); otag(o) },
        13, 14, 15, 16 => {
            let n = u29r();
            if n & 1 == 0 { return ob3r(n); }
            let fixed = ba_num(am_a, 1);
            var e = if k == 13 { t_int as i64 } else if k == 14 { t_uint as i64 } else if k == 15 { t_number as i64 } else { -1 };
            if k == 16 { let nm = str3r(); e = alias_type(nm); if e == t_object && S[nm].len == 0 { e = t_object; } }
            let o = new_vector(e);
            am_robjs.push(o as! i32);
            for i in n >> 1 { let x = if k == 13 { ival(ba_num(am_a, 4) as! i32) } else if k == 14 { uval(ba_num(am_a, 4)) } else if k == 15 { num(dblr()) } else { a3_get(d + 1) }; if thrown { return un(); } vec_push(o, x); }
            obs[o].c = fixed as! i32;
            otag(o)
        },
        17 => {
            let n = u29r();
            if n & 1 == 0 { return ob3r(n); }
            ba_num(am_a, 1);
            let o = new_ob(t_dictionary);
            class_of_type(t_dictionary); obs[o].proto = tys[t_dictionary].proto;
            am_robjs.push(o as! i32);
            for i in n >> 1 { let kk = a3_get(d + 1); let x = a3_get(d + 1); if thrown { return un(); } if kk.t == OBJ { dset(o, KEY_OBJ | (kk.i as i64), x); } else { let s = to_s2(kk); dset(o, atom(s), x); } }
            otag(o)
        },
        _ => un(),
    }
}
recursive fn amf_set(v: V, name: i64, x: V) {
    var q = q_pub(name);
    let e = ent_of(vty(v), q);
    if e.kind == EK_NONE && obs[v.i].sealed || e.kind == EK_CONST || e.kind == EK_VIRT && e.set < 0 { return; }
    set_q(v, q, x, false);
    // A value of the wrong kind is dropped without a word.
    if thrown { thrown = false; }
}
recursive fn a0_get(d: i64) -> V {
    if thrown || d > 200 { return un(); }
    let k = ba_num(am_a, 1);
    if thrown { return un(); }
    match k {
        0 => num(dblr()), 1 => boo(ba_num(am_a, 1) != 0), 2 => st(str_n(ba_num(am_a, 2))), 5 => nul(), 12 => st(str_n(ba_num(am_a, 4))),
        3, 8, 16 => {
            var t = t_object as i64;
            if k == 16 { let nm = str_n(ba_num(am_a, 2)); t = alias_type(nm); }
            let len = if k == 8 { ba_num(am_a, 4) } else { 0 };
            let v = if k == 8 { otag(new_arr()) } else { construct2(otag(class_of_type(t)), R.len, 0) };
            if thrown || v.t != OBJ { return un(); }
            am_robjs.push(v.i);
            loop {
                let s = str_n(ba_num(am_a, 2));
                if thrown { return un(); }
                if S[s].len == 0 { let e = ba_num(am_a, 1); if e == 9 || thrown { break; } bas[am_a].pos--; }
                let x = a0_get(d + 1);
                if thrown { return un(); }
                if k == 8 { let i = key_index(atom(s)); if i >= 0 { arr_set(v.i, i, x); } else { dset(v.i, atom(s), x); } } else { amf_set(v, atom(s), x); }
            }
            if k == 8 && len < 1 << 24 { obs[v.i].n = max(obs[v.i].n, len as f64); }
            v
        },
        7 => { let i = ba_num(am_a, 2); if i < am_robjs.len { otag(am_robjs[i]) } else { un() } },
        10 => { let n = ba_num(am_a, 4); let o = new_arr(); am_robjs.push(o as! i32); for i in n { let x = a0_get(d + 1); if thrown { return un(); } arr_push(o, x); } otag(o) },
        11 => { let o = new_ob(t_date); obs[o].n = dblr(); ba_num(am_a, 2); otag(o) },
        15 => { let n = ba_num(am_a, 4); let s = str_n(n); xml_from(s) },
        17 => a3_get(d),
        _ => un(),
    }
}

// ---- dates -------------------------------------------------------------------------------------------------------------

fn good_time(t: f64) -> f64 { if is_finite(t) && abs(t) <= 8.64e15 { trunc(t) } else { NAN } }
fn two(o: u8[>..]&, n: f64) { format_int(o, n as i64, 10, 2, '0'); }
// kind: 0 full, 1 date, 2 time, 3 locale, 4 locale time, 5 UTC
fn date_string2(v: f64, kind: i64) -> i32 {
    if is_nan(v) { return mk("Invalid Date"); }
    let t = split_time(if kind == 5 { v } else { v + tz_minutes * 60000.0 });
    var o: u8[>..] = [];
    if kind != 2 && kind != 4 { format(o, WDAYS[t.wd as i64], " ", MONTHS[t.m as i64], " ", t.d as i64); if kind == 1 || kind == 3 { format(o, " ", t.y as i64); } if kind != 1 { o.push(' '); } }
    if kind != 1 {
        two(o, t.h); o.push(':'); two(o, t.mi); o.push(':'); two(o, t.s);
        if kind == 0 || kind == 2 { let z = abs(tz_minutes) as i64; o.append(" GMT"); o.push(if tz_minutes < 0.0 { '-' } else { '+' }); format_int(o, z / 60, 10, 2, '0'); format_int(o, z % 60, 10, 2, '0'); }
        if kind == 3 || kind == 4 { o.append(if t.h < 12.0 { " AM" } else { " PM" }); }
        if kind == 0 { format(o, " ", t.y as i64); }
        if kind == 5 { format(o, " ", t.y as i64, " UTC"); }
    }
    mk(o)
}
recursive fn date_ctor(b: i64, n: i64) -> V {
    let o = new_ob(t_date);
    date_init(o, b, n);
    if thrown { return un(); }
    otag(o)
}
recursive fn date_init(o: i64, b: i64, n: i64) {
    obs[o].n = NAN;
    let v = aa(b, n, 0);
    if n == 0 || v.t == UND && n == 1 { obs[o].n = wall_ms(); return; }
    if n == 1 { if v.t == STR { obs[o].n = parse_date2(txt(v.i)); } else { obs[o].n = good_time(to_n2(v)); } return; }
    obs[o].n = good_time(date_parts(b, n) - tz_minutes * 60000.0);
}
recursive fn date_parts(b: i64, n: i64) -> f64 {
    var t = DT { 1970.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0 };
    for i in min(n, 7) {
        let x = trunc(to_n2(R[b + i]));
        if is_nan(x) || is_inf(x) { return NAN; }
        match i { 0 => { t.y = if x < 100.0 { x + 1900.0 } else { x }; }, 1 => { t.m = x; }, 2 => { t.d = x; }, 3 => { t.h = x; }, 4 => { t.mi = x; }, 5 => { t.s = x; }, _ => { t.ms = x; } }
    }
    if abs(t.y) > 400000.0 || abs(t.m) > 5.0e6 { return NAN; }
    join_time(t)
}
fn all_num(s: const u8[:]) -> i64 { if s.len == 0 || s.len > 9 { return -1; } var v = 0; for c in s { if !ascii::is_digit(c) { return -1; } v = v * 10 + (c - '0'); } v }
fn part_at(w: const u8[:], sep: u8, k: i64) -> const u8[:] {   // the k-th piece of w; "" past the end
    var a = 0; var n = 0;
    for i in w.len + 1 { if i == w.len || w[i] == sep { if n == k { return w[a..i]; } n++; a = i + 1; } }
    ""
}
fn parts_in(w: const u8[:], sep: u8) -> i64 { var n = 1; for c in w { if c == sep { n++; } } n }
fn parse_date2(s: const u8[:]) -> f64 {
    var y = -1; var m = -1; var d = -1; var h = -1; var mi = 0; var se = 0; var tz = tz_minutes; var got_tz = false;
    var at_ = 0;
    while at_ < s.len {
        while at_ < s.len && blank(s[at_]) { at_++; }
        let from_ = at_;
        while at_ < s.len && !blank(s[at_]) { at_++; }
        let w = s[from_..at_];
        if w.len == 0 { break; }
        if parts_in(w, '/') == 3 {
            let a = part_at(w, '/', 0); let b = part_at(w, '/', 1); let c = part_at(w, '/', 2);
            if y >= 0 || m >= 0 || d >= 0 { return NAN; }
            if a.len == 4 && b.len == 2 && c.len == 2 { y = all_num(a); m = all_num(b) - 1; d = all_num(c); }
            else if a.len == 2 && b.len == 2 && c.len == 4 { m = all_num(a) - 1; d = all_num(b); y = all_num(c); }
            else if a.len == 3 && b.len == 2 && c.len == 4 { m = month_no(a); d = all_num(b); y = all_num(c); }
            if y < 0 || m < 0 || d < 0 { return NAN; }
            continue;
        }
        if parts_in(w, ':') == 3 && w.len == 8 && w[2] == ':' && w[5] == ':' { if h >= 0 { return NAN; } h = all_num(w[..2]); mi = all_num(w[3..5]); se = all_num(w[6..]); if h < 0 || mi < 0 || se < 0 { return NAN; } continue; }
        var day = false;
        for k in WDAYS { if w == k { day = true; break; } }
        if day { continue; }
        if month_no(w) >= 0 { m = month_no(w); continue; }
        if starts_with(w, "GMT") || starts_with(w, "UTC") {
            if got_tz { return NAN; }
            got_tz = true;
            if w.len == 3 { tz = 0.0; }
            else if w.len == 8 && (w[3] == '-' || w[3] == '+') { let a = all_num(w[4..6]); let b = all_num(w[6..]); if a < 0 || b < 0 { return NAN; } tz = (a * 60 + b) as f64; if w[3] == '-' { tz = -tz; } }
            else { return NAN; }
            continue;
        }
        let x = all_num(w);
        if x < 0 { return NAN; }
        if x >= 70 { if y >= 0 { return NAN; } y = if x < 100 { x + 1900 } else { x }; } else { if d >= 0 { return NAN; } d = x; }
    }
    if y < 0 || m < 0 || d < 0 { return NAN; }
    good_time(join_time(DT { y as f64, m as f64, d as f64, max(0, h) as f64, mi as f64, se as f64, 0.0, 0.0 }) - tz * 60000.0)
}
fn month_no(w: const u8[:]) -> i64 { for k, i in MONTHS { if w == k { return i; } } -1 }
recursive fn date2(k: i64, o: i64, b: i64, n: i64) -> V {
    let z = nat_lib[k];
    match z {
        Date_initCustomPrototype => { let p = tys[obs[o].a].proto; obs[p].kind = O_DATE as! u8; obs[p].n = NAN; obs[p].ty = obs[o].a; return un(); },
        Date_parse => { let s = to_s2(R[b]); return num(parse_date2(txt(s))); },
        Date_UTC => { return num(good_time(date_parts(b, n))); },
        Date_init => { date_init(o, b, n); return un(); },
        Date_getTimezoneOffset => { return num(-tz_minutes); },
        _ => {},
    }
    let v = obs[o].n;
    match z {
        Date_toString => { return st(date_string2(v, 0)); }, Date_toDateString => { return st(date_string2(v, 1)); }, Date_toTimeString => { return st(date_string2(v, 2)); }, Date_toLocaleString => { return st(date_string2(v, 3)); },
        Date_toLocaleTimeString => { return st(date_string2(v, 4)); }, Date_toUTCString => { return st(date_string2(v, 5)); }, Date_getTime => { return num(v); },
        Date__setTime => { obs[o].n = good_time(to_n2(aa(b, n, 0))); return num(obs[o].n); }, _ => {},
    }
    let utc = match z { Date_getUTCDay, Date_getUTCFullYear, Date__setUTCFullYear, Date_getUTCMonth, Date__setUTCMonth, Date_getUTCDate, Date__setUTCDate, Date_getUTCHours, Date__setUTCHours, Date_getUTCMinutes, Date__setUTCMinutes, Date_getUTCSeconds, Date__setUTCSeconds, Date_getUTCMilliseconds, Date__setUTCMilliseconds => true, _ => false };
    let sh = if utc { 0.0 } else { tz_minutes * 60000.0 };
    var t = split_time((if is_nan(v) { 0.0 } else { v }) + sh);
    if is_nan(v) { t = DT { 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0 }; }
    var f = -1;                                // the first field that a setter sets
    match z {
        Date_getFullYear, Date_getUTCFullYear => { return num(if is_nan(v) { NAN } else { t.y }); }, Date_getMonth, Date_getUTCMonth => { return num(if is_nan(v) { NAN } else { t.m }); }, Date_getDate, Date_getUTCDate => { return num(if is_nan(v) { NAN } else { t.d }); },
        Date_getDay, Date_getUTCDay => { return num(if is_nan(v) { NAN } else { t.wd }); }, Date_getHours, Date_getUTCHours => { return num(if is_nan(v) { NAN } else { t.h }); }, Date_getMinutes, Date_getUTCMinutes => { return num(if is_nan(v) { NAN } else { t.mi }); },
        Date_getSeconds, Date_getUTCSeconds => { return num(if is_nan(v) { NAN } else { t.s }); }, Date_getMilliseconds, Date_getUTCMilliseconds => { return num(if is_nan(v) { NAN } else { t.ms }); },
        Date__setFullYear, Date__setUTCFullYear => { f = 0; }, Date__setMonth, Date__setUTCMonth => { f = 1; }, Date__setDate, Date__setUTCDate => { f = 2; }, Date__setHours, Date__setUTCHours => { f = 3; },
        Date__setMinutes, Date__setUTCMinutes => { f = 4; }, Date__setSeconds, Date__setUTCSeconds => { f = 5; }, _ => { f = 6; },
    }
    if is_nan(v) && f != 0 { return num(NAN); }
    let most = if f == 0 { 3 } else if f == 1 { 2 } else if f == 2 { 1 } else { 7 - f };
    var bad = false;
    for i in min(n, most) {
        let x = trunc(to_n2(R[b + i]));
        if thrown { return un(); }
        if !is_finite(x) { bad = true; }
        match f + i { 0 => { t.y = x; }, 1 => { t.m = x; }, 2 => { t.d = x; }, 3 => { t.h = x; }, 4 => { t.mi = x; }, 5 => { t.s = x; }, _ => { t.ms = x; } }
    }
    obs[o].n = if bad || abs(t.y) > 400000.0 || abs(t.m) > 5.0e6 { NAN } else { good_time(join_time(t) - sh) };
    num(obs[o].n)
}
