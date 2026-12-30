// Native methods of the ActionScript 3 library, part one: the language's own
// classes. Each enum lists its module's methods as Class_method; the library
// finds them by these names.
import std;
import math;
import swf;
import strings;
import vm;
import natives;
import abc;
import avm2;
import run2;

enum NatCore {
    Object_isPrototypeOf, Object_hasOwnProperty, Object_propertyIsEnumerable, Object__setPropertyIsEnumerable, Object__toString, Class_get_prototype,
    Function_get_length, Function_get_prototype, Function_set_prototype, Function_apply, Function_call, Function__initFunctionClass,
    Error_getStackTrace, Error_initCustomPrototype, Error_getErrorMessage,
    Array_concat, Array_every, Array_filter, Array_forEach, Array__indexOf, Array_insertAt, Array_join, Array__lastIndexOf, Array_get_length, Array_set_length, Array_map, Array_pop, Array_push, Array_removeAt,
    Array_reverse, Array_shift, Array_slice, Array_some, Array_sort, Array_sortOn, Array_splice, Array_unshift, Array_initCustomPrototype,
    int_toExponential, int_toFixed, int_toPrecision, int_toString, int_valueOf, uint_toExponential, uint_toFixed, uint_toPrecision, uint_toString, uint_valueOf,
    Number_toString, Number_valueOf, Number_abs, Number_acos, Number_asin, Number_atan, Number_atan2, Number_ceil, Number_cos, Number_exp, Number_floor, Number_log, Number_max, Number_min, Number_pow, Number_random,
    Number_round, Number_sin, Number_sqrt, Number_tan, Number__convert,
    String_get_length, String_charAt, String_charCodeAt, String_concat, String_indexOf, String_lastIndexOf, String_localeCompare, String_matchInternal, String_replace, String_search, String_slice, String_split, String_substr,
    String_substring, String_toLowerCase, String_toUpperCase, String_fromCharCode,
    Vector_init, Vector_get_fixed, Vector_set_fixed, Vector_get_length, Vector_set_length, Vector_concat, Vector_every, Vector_filter, Vector_forEach, Vector_indexOf, Vector_insertAt, Vector_join, Vector_lastIndexOf, Vector_map,
    Vector_pop, Vector_push, Vector_removeAt, Vector_reverse, Vector_shift, Vector_slice, Vector__some, Vector_sort, Vector_splice, Vector_unshift,
    JSON_parseCore, JSON_stringify, Namespace_get_prefix, Namespace_get_uri, QName_get_localName, QName_get_uri, QName_toString,
    Math_abs, Math_acos, Math_asin, Math_atan, Math_ceil, Math_cos, Math_exp, Math_floor, Math_log, Math_round, Math_sin, Math_sqrt, Math_tan, Math_atan2, Math_pow, Math_max, Math_min, Math_random,
    Proxy_isAttribute, ApplicationDomain_init, ApplicationDomain_get_domainMemory, ApplicationDomain_set_domainMemory, ApplicationDomain_get_parentDomain, ApplicationDomain_getDefinition, ApplicationDomain_hasDefinition,
    ApplicationDomain_getQualifiedDefinitionNames, ApplicationDomain_get_currentDomain,
    g_isDependent, g_stub_method, g_stub_getter, g_stub_setter, g_stub_constructor, g_log_warn, g_getQualifiedClassName, g_getQualifiedSuperclassName, g_describeTypeJSON, g_mfence, g_casi32, g_generateRandomBytes,
    g_registerClassAlias, g_getClassByAlias, g_getDefinitionByName, g_getTimer, g_setInterval, g_clearInterval, g_setTimeout, g_clearTimeout, g_escapeMultiByte, g_unescapeMultiByte, g_encodeURI, g_encodeURIComponent,
    g_decodeURI, g_decodeURIComponent, g_escape, g_unescape, g_isXMLName, g_isFinite, g_isNaN, g_parseFloat, g_parseInt, g_trace,
    Timer_updateDelay, Timer_get_running, Timer_clearTimer, Timer_stop, Timer_start,
}
var nat_core: NatCore[>..];
struct NatName { key: i32, id: i32, next: i32 }
var nat_names: NatName[>..];
var nat_index: i32[1024] = [-1; 1024];
fn bind_enum<T>(m: i64, table: T[>..]&) {
    const for <N, V> in variants<T> {
        let k = at(N);
        nat_names.push(NatName { k, (m * 1000 + table.len) as! i32, nat_index[k & 1023] });
        nat_index[k & 1023] = (nat_names.len - 1) as! i32;
        table.push(V);
    }
}
var list_missing = false;
fn bind_natives() {
    bind_enum<NatCore>(0, nat_core);
    bind_more();
    for i in mets.len {
        if mets[i].flags & M_NATIVE == 0 { continue; }
        var key: u8[>..] = [];
        let own = mets[i].own;
        if own < 0 { continue; }
        if tys[own].pair < 0 { key.append("g"); }
        else { for c in txt(tys[own].name) { if c == '$' { break; } key.push(c); } }
        key.push('_');
        let t = mets[i].tname;
        if t < 0 { key.append("init"); }
        else {
            if trs[t].kind == T_GET { key.append("get_"); } else if trs[t].kind == T_SET { key.append("set_"); }
            key.append(txt(trs[t].name));
        }
        let k = at(key);
        var j = nat_index[k & 1023];
        while j >= 0 { if nat_names[j].key == k { mets[i].nat = nat_names[j].id; break; } j = nat_names[j].next; }
        if j < 0 { if t >= 0 && trs[t].kind == T_GET { mets[i].nat = 9000; } else if t >= 0 && trs[t].kind == T_SET { mets[i].nat = 9001; } if list_missing { print(key); } }
    }
}
recursive fn native2(id: i64, this: V, b: i64, n: i64, m: i64) -> V {
    let k = id % 1000;
    match id / 1000 {
        0 => native_core2(k, this, b, n, m),
        _ => native_more(id / 1000, k, this, b, n, m),
    }
}

// Buffers for text and names that must outlive calls back into scripts: each
// user marks its place, and takes off what it put on.
var tb: u8[>..<];
var il: i32[>..<];
fn tb_take(mark: i64) -> V { let s = mk(tb[mark..]); tb.resize(mark, 0); st(s) }
fn il_drop(mark: i64) { il.resize(mark, 0); }

// ---- arguments -------------------------------------------------------------------------------------
fn aa(b: i64, n: i64, i: i64) -> V { if i < n { R[b + i] } else { un() } }
fn an(b: i64, i: i64) -> f64 { num_of(R[b + i]) }                 // of a parameter declared a number
fn ai(b: i64, i: i64) -> i64 { let v = R[b + i]; if v.t == INT { v.i as i64 } else if v.t == NUM { to_i32(v.n) } else if v.t == BOO { v.i as i64 } else { 0 } }
fn au(b: i64, i: i64) -> i64 { let v = R[b + i]; if v.t == INT { v.i as i64 } else if v.t == NUM { to_i32(v.n) & 0xFFFFFFFF } else { 0 } }
fn as_(b: i64, i: i64) -> i64 { let v = R[b + i]; if v.t == STR { v.i } else { a_empty } }
fn ab(b: i64, i: i64) -> bool { to_b2(R[b + i]) }
fn sval(b: const u8[:]) -> V { st(mk(b)) }

fn obj_text(v: V) -> i32 {
    var o: u8[>..] = [];
    if v.t == OBJ && obs[v.i].kind == O_CLASS { o.append("[class "); let t = obs[v.i].a; if is_vec_ty(t) { vec_text(o, t); } else { o.append(txt(tys[t].name)); } o.push(']'); return mk(o); }
    if v.t == OBJ && obs[v.i].kind == O_FUNC { return mk("[object Function]"); }
    o.append("[object ");
    let t = vty(v);
    if is_vec_ty(t) { vec_text(o, t); } else { o.append(txt(tys[t].name)); }
    o.push(']');
    mk(o)
}
fn vec_text(o: u8[>..]&, t: i64) { if t == t_vint { o.append("Vector.<int>"); } else if t == t_vuint { o.append("Vector.<uint>"); } else if t == t_vnum { o.append("Vector.<Number>"); } else if t == t_vobj { o.append("Vector.<*>"); } else { o.append(txt(tys[t].name)); } }

recursive fn native_core2(k: i64, this: V, b: i64, n: i64, m: i64) -> V {
    let o = if this.t == OBJ { this.i as i64 } else { -1 };
    match nat_core[k] {
        Object_isPrototypeOf => { let v = R[b]; if v.t <= NUL || o < 0 { return boo(false); } if v.t == OBJ && v.i == o { return boo(true); } var p = proto_of(v); while p >= 0 { if p == o { return boo(true); } p = obs[p].proto; } return boo(false); },
        Object_hasOwnProperty => { let s = to_s2(R[b]); var q = q_pub(atom(s)); return boo(has_own(this, q) || o >= 0 && obs[o].kind == O_DISP && disp_child(o, q.name).t != HOLE); },
        Object_propertyIsEnumerable => { if o < 0 { return boo(false); } let s = to_s2(R[b]); let a = atom(s); if obs[o].kind == O_ARRAY { let i = key_index(a); if i >= 0 && arr_get(o, i).t != HOLE { return boo(true); } } let i = dfind(o, a); return boo(i >= 0 && !dps[i].hide); },
        Object__setPropertyIsEnumerable => { let v = R[b]; let a = atom(as_(b, 1)); if v.t != OBJ { var q = q_pub(a); return err_q(ER_REF, 1056, q, vty(v)); } let i = dfind(v.i, a); if i >= 0 { dps[i].hide = !ab(b, 2); } },
        Object__toString => { return st(obj_text(R[b])); },
        Class_get_prototype => { return if o >= 0 && obs[o].kind == O_CLASS { otag(tys[obs[o].a].proto) } else { un() }; },
        Function_get_length => { return if obs[o].kind == O_FUNC { ival(mets[obs[o].a].npar) } else { un() }; },
        Function_get_prototype => { if obs[o].kind == O_FUNC { let p = func_proto(o); return if p >= 0 { otag(p) } else { un() }; } },
        Function_set_prototype => { let v = R[b]; if obs[o].kind == O_FUNC { obs[o].d = if v.t == OBJ { v.i } else { -2 }; } },
        Function_apply => { return fn_apply(this, R[b], aa(b, n, 1)); },
        Function_call => { return if n > 1 { call_v(this, R[b], b + 1, n - 1) } else { call_v(this, R[b], b, 0) }; },
        Function__initFunctionClass => {
            // The prototype of functions is a function.
            let f = new_dummy();
            obs[f].proto = tys[t_object].proto;
            tys[t_function].proto = f as! i32;
            dhide(f, a_ctor, otag(tys[t_function].obj));
        },
        Error_getStackTrace => { return stack_text(o); },
        Error_initCustomPrototype, Array_initCustomPrototype => {
            // Their prototypes are an Error and an Array themselves.
            let t = obs[o].a;
            let p = tys[t].proto;
            obs[p].kind = tys[t].kind;
            obs[p].ty = t; obs[p].slots = sv.len as! i32; obs[p].nsl = tys[t].nslots;
            for i in tys[t].nslots { sv.push(svdef[tys[t].vals + i]); }
            if tys[t].kind == O_ARRAY { obs[p].a = new_al(0, hole()) as! i32; }
        },
        Error_getErrorMessage => { var s: u8[>..] = []; format(s, "Error #", ai(b, 0)); let k = s.len; s.append(": "); if ai(b, 0) != 0 { put_message(s, ai(b, 0), "%1", "%2", "%3"); } if s.len == k + 2 { s.resize(k, 0); } return sval(s); },
        Array_concat => { return array_concat(o, b, n); },
        Array_every, Vector_every => { return each_item(o, aa(b, n, 0), aa(b, n, 1), 0); },
        Array_some, Vector__some => { return each_item(o, aa(b, n, 0), aa(b, n, 1), 1); },
        Array_forEach, Vector_forEach => { return each_item(o, aa(b, n, 0), aa(b, n, 1), 2); },
        Array_filter, Vector_filter => { return each_item(o, aa(b, n, 0), aa(b, n, 1), 3); },
        Array_map, Vector_map => { return each_item(o, aa(b, n, 0), aa(b, n, 1), 4); },
        Array__indexOf => { return ival(array_find(o, R[b], ai(b, 1), false)); },
        Array__lastIndexOf => { return ival(array_find(o, R[b], ai(b, 1), true)); },
        Array_insertAt => { arr_dense(o); arr_splice(o, rel_index(ai(b, 0) as f64, arr_len(o)), 0, b + 1, 1); },
        Array_removeAt => { arr_dense(o); let i = rel_index(ai(b, 0) as f64, arr_len(o)); if i >= arr_len(o) { return un(); } let r = arr_splice(o, i, 1, 0, 0); return arr_val(r, 0); },
        Array_join => { let s = if R[b].t == UND { at(",") } else { to_s2(R[b]) }; if thrown { return un(); } return array_join(o, s); },
        Array_get_length => { return uval(arr_len(o)); },
        Array_set_length => { arr_setlen(o, au(b, 0)); },
        Array_pop => {
            let len = arr_len(o);
            if len == 0 { return un(); }
            let v = arr_get(o, len - 1);
            arr_setlen(o, len - 1);
            return if v.t == HOLE { un() } else { v };
        },
        Array_push => { for i in n { arr_push(o, R[b + i]); } return uval(arr_len(o)); },
        Array_reverse => {
            if arr_dense(o) {
                let a = als[obs[o].a];
                var last = 0;
                for i in a.len { if sv[a.off + i].t != HOLE { last = i + 1; } }
                for i in last / 2 { let x = sv[a.off + i]; sv[a.off + i] = sv[a.off + last - 1 - i]; sv[a.off + last - 1 - i] = x; }
            }
            return this;
        },
        Array_shift => { if arr_len(o) == 0 { return un(); } if !arr_dense(o) { return un(); } let q .= als[obs[o].a]; let v = sv[q.off]; q.off++; q.len--; q.cap--; obs[o].n -= 1.0; return if v.t == HOLE { un() } else { v }; },
        Array_slice => {
            let len = arr_len(o);
            let i0 = rel_index(to_n2(R[b]), len); let i1 = rel_index(to_n2(aa(b, n, 1)), len);
            if thrown { return un(); }
            let r = new_arr();
            for i in i0..max(i0, i1) { arr_push(r, arr_val(o, i)); }
            return otag(r);
        },
        Array_sort => { return array_sort(o, b, n); },
        Array_sortOn => { return array_sort_on(o, b, n); },
        Array_splice => {
            if n == 0 { return un(); }
            if !arr_dense(o) { return un(); }
            let len = arr_len(o);
            let i0 = rel_index(to_n2(R[b]), len);
            let del = max(0, if n > 1 { to_i2(R[b + 1]) } else { len });
            for i in i0..len { arr_set(o, i, arr_val(o, i)); }
            return otag(arr_splice(o, i0, del, b + 2, max(0, n - 2)));
        },
        Array_unshift => { if arr_dense(o) { arr_splice(o, 0, 0, b, n); } return uval(arr_len(o)); },
        int_toExponential, uint_toExponential => { return num_format(num_of(this), ai(b, 0), 0); },
        int_toFixed, uint_toFixed => { return num_format(num_of(this), ai(b, 0), 1); },
        int_toPrecision, uint_toPrecision => { return num_format(num_of(this), ai(b, 0), 2); },
        Number__convert => { return num_format(an(b, 0), ai(b, 1), ai(b, 2)); },
        int_toString, uint_toString, Number_toString => { let r = to_i2(R[b]); if thrown { return un(); } if r < 2 || r > 36 { let s = num_s(r as f64); return err(ER_RANGE, 1003, txt(s), "", ""); } return st(radix_text2(if this.t == OBJ { 0.0 } else { num_of(this) }, r)); },
        int_valueOf, uint_valueOf, Number_valueOf => { return if this.t == OBJ { ival(0) } else { this }; },
        Number_abs, Math_abs => { return num(abs(an(b, 0))); }, Number_acos, Math_acos => { return num(acos(an(b, 0))); }, Number_asin, Math_asin => { return num(asin(an(b, 0))); }, Number_atan, Math_atan => { return num(atan(an(b, 0))); },
        Number_atan2, Math_atan2 => { return num(atan2(an(b, 0), an(b, 1))); }, Number_ceil, Math_ceil => { return num(ceil(an(b, 0))); }, Number_cos, Math_cos => { return num(cos(an(b, 0))); }, Number_exp, Math_exp => { return num(exp(an(b, 0))); },
        Number_floor, Math_floor => { return num(floor(an(b, 0))); }, Number_log, Math_log => { return num(log(an(b, 0))); }, Number_pow, Math_pow => { return num(pow2(an(b, 0), an(b, 1))); }, Number_random, Math_random => { return num(rand_flt(rnd)); },
        Number_round, Math_round => { return num(floor(an(b, 0) + 0.5)); }, Number_sin, Math_sin => { return num(sin(an(b, 0))); }, Number_sqrt, Math_sqrt => { return num(sqrt(an(b, 0))); }, Number_tan, Math_tan => { return num(tan(an(b, 0))); },
        Number_max, Math_max, Number_min, Math_min => {
            let mx = match nat_core[k] { Number_max, Math_max => true, _ => false };
            var r = if mx { -INF } else { INF };
            for i in n { let x = to_n2(R[b + i]); if thrown { return un(); } if is_nan(x) { r = NAN; } else if mx && (x > r || x == r && 1.0 / r < 0.0) || !mx && (x < r || x == r && 1.0 / x < 0.0) { r = x; } }
            return num(r);
        },
        String_get_length => { return ival(slen(this_str(this))); },
        String_charAt => { let x = an(b, 0); let s = this_str(this); let i = if is_nan(x) { 0 } else { trunc(x) as i64 }; return if x <= -1.0 || x < 0.0 || x >= slen(s) { st(a_empty) } else { st(ssub(s, i, i + 1)) }; },
        String_charCodeAt => { let x = an(b, 0); let s = this_str(this); if x < 0.0 { return num(NAN); } let c = unit_at(s, if is_nan(x) { 0 } else { trunc(min(x, 1.0e12)) as i64 }); return if c < 0 { num(NAN) } else { ival(c) }; },
        String_concat => { var s = this_str(this); for i in n { let t = to_s2(R[b + i]); if thrown { return un(); } s = scat(s, t); } return st(s); },
        String_indexOf => { if R[b].t == NUL { return ival(-1); } let s = this_str(this); let x = an(b, 1); return ival(sfind(s, as_(b, 0), if x > 0.0 { min(trunc(x) as i64, slen(s)) } else { 0 })); },
        String_lastIndexOf => {
            let s = this_str(this); let t = as_(b, 0); let x = an(b, 1);
            if x < 0.0 { return ival(-1); }
            var i = min(if is_nan(x) { 0x7FFFFFFF } else { trunc(min(x, 2147483647.0)) as i64 }, slen(s) - slen(t));
            let u = txt(t); let w = txt(s);
            while i >= 0 { let p = if is_ascii(s) { i } else { uoff(w, i) }; if p + u.len <= w.len && w[p..p + u.len] == u { return ival(i); } i--; }
            return ival(-1);
        },
        String_localeCompare => {
            let s = this_str(this); let t = to_s2(R[b]);
            let n = min(slen(s), slen(t));
            for j in n { let x = unit_at(s, j); let y = unit_at(t, j); if x != y { return ival(x - y); } }
            return ival(slen(s) - slen(t));
        },
        String_matchInternal => { return str_match(this_str(this), R[b]); },
        String_search => { return str_search(this_str(this), R[b]); },
        String_replace => { return str_replace(this_str(this), R[b], aa(b, n, 1)); },
        String_split => { return str_split(this_str(this), R[b], aa(b, n, 1)); },
        String_slice => { let s = this_str(this); let len = slen(s); let i = wrap_pos(an(b, 0), len); let j = wrap_pos(an(b, 1), len); return st(if i < j { ssub(s, i, j) } else { a_empty }); },
        String_substr => {
            let s = this_str(this); let len = slen(s); let i = wrap_pos(an(b, 0), len);
            var c = an(b, 1);
            if is_nan(c) { c = 0.0; }
            c = min(c, 2147483647.0);
            if c < 0.0 { if c == -INF { c = 0.0; } else if c <= -1.0 { let w = len + c; if (max(0.0, w) as i64) + i >= len { return st(a_empty); } c = max(0.0, w); } else { c = 0.0; } }
            return st(ssub(s, i, min(len, i + (trunc(c) as i64))));
        },
        String_substring => { let s = this_str(this); let len = slen(s); let x = clamp_pos(an(b, 0), len); let y = clamp_pos(an(b, 1), len); return st(ssub(s, min(x, y), max(x, y))); },
        String_toLowerCase => { return st(lower(this_str(this))); },
        String_toUpperCase => { return st(upper2(this_str(this))); },
        String_fromCharCode => { for i in n { { let z_ = ival(to_i2(R[b + i]) & 0xFFFF); R[b + i] = z_; } if thrown { return un(); } } return char_codes(b, n); },
        Vector_init, Vector_get_fixed, Vector_set_fixed, Vector_get_length, Vector_set_length, Vector_concat, Vector_indexOf, Vector_insertAt, Vector_join, Vector_lastIndexOf, Vector_pop, Vector_push, Vector_removeAt, Vector_reverse,
        Vector_shift, Vector_slice, Vector_sort, Vector_splice, Vector_unshift => { return vector_fn(k, o, b, n); },
        JSON_parseCore => { return json_parse(as_(b, 0), aa(b, n, 1)); },
        JSON_stringify => { return json_text(R[b], R[b + 1], R[b + 2]); },
        Namespace_get_prefix => { return if obs[o].b >= 0 { st(obs[o].b) } else { un() }; },
        Namespace_get_uri => { return st(nst[obs[o].a].uri); },
        QName_get_localName => { return st(if obs[o].b >= 0 { obs[o].b } else { a_star }); },
        QName_get_uri => { return if obs[o].a < 0 || nst[obs[o].a].kind == N_ANY { nul() } else { st(nst[obs[o].a].uri) }; },
        QName_toString => { var s: u8[>..] = []; let a = obs[o].a; if a < 0 || nst[a].kind == N_ANY { s.append("*::"); } else if S[nst[a].uri].len > 0 { s.append(txt(nst[a].uri)); s.append("::"); } if obs[o].b >= 0 { s.append(txt(obs[o].b)); } else { s.push('*'); } return sval(s); },
        Proxy_isAttribute => { let v = R[b]; return boo(v.t == OBJ && obs[v.i].kind == O_QNAME && obs[v.i].c == 1); },
        ApplicationDomain_init => { let p = aa(b, n, 0); if obs[o].a < 0 { doms.push(Dom { if p.t == OBJ { obs[p.i].a } else { 0 }, -1, -1, o as! i32, -1, -1 }); obs[o].a = (doms.len - 1) as! i32; domain_mem(doms.len - 1); } },
        ApplicationDomain_get_currentDomain => { return domain_obj(caller_dom()); },
        ApplicationDomain_get_parentDomain => { let p = doms[obs[o].a].parent; return if p > 0 { domain_obj(p) } else { nul() }; },
        ApplicationDomain_get_domainMemory => { let x = doms[obs[o].a].mem; return if x >= 0 && !doms_default(obs[o].a) { otag(x) } else { nul() }; },
        ApplicationDomain_set_domainMemory => { let v = R[b]; let d = obs[o].a; if v.t == OBJ { if bas[obs[v.i].a].len < 1024 { return err0(ER_ERROR, 1504); } doms[d].mem = v.i; } else { doms[d].mem = doms[d].own_mem; if doms[d].mem < 0 { domain_mem(d); } } },
        ApplicationDomain_getDefinition => { return definition(obs[o].a, as_(b, 0), 1065); },
        ApplicationDomain_hasDefinition => { if R[b].t != STR { return boo(false); } var one: i32 = 0; let nm = split_def(as_(b, 0), one); return boo(find_def(obs[o].a, nm, one, 0, 0) >= 0); },
        ApplicationDomain_getQualifiedDefinitionNames => { let v = new_vector(t_string); for i in defs2.len { if def_dom[i] == obs[o].a { var s: u8[>..] = []; let u = nst[defs2[i].ns].uri; if S[u].len > 0 { s.append(txt(u)); s.append("::"); } s.append(txt(defs2[i].name)); vec_push(v, sval(s)); } } return otag(v); },
        g_isDependent => { return boo(false); },
        g_stub_method, g_stub_getter, g_stub_setter, g_stub_constructor => { warn_stub(b, n); },
        g_log_warn => { warn(txt(to_s2(R[b]))); },
        g_getQualifiedClassName => { return st(class_name_of(R[b])); },
        g_getQualifiedSuperclassName => {
            let v = R[b];
            var t = if v.t == OBJ && obs[v.i].kind == O_CLASS { obs[v.i].a as i64 } else if v.t <= NUL { -1 } else if v.t == INT { t_int as i64 } else { vty(v) };
            if t < 0 || tys[t].sup < 0 { return nul(); }
            let s = ty_text(tys[t].sup, "::");
            return sval(s);
        },
        g_describeTypeJSON => { return describe_type(R[b], au(b, 1)); },
        g_mfence => {},
        g_casi32 => { let p = mem_at(cur_dom, ai(b, 0), 4); if p < 0 { return un(); } let old = mem_u32(p) as! i32; if old == ai(b, 1) as! i32 { put_le(p, ai(b, 2), 4); } return ival(old); },
        g_generateRandomBytes => { let c = au(b, 0); if c < 1 || c > 1024 { return err0(ER_ERROR, 2004); } var d: u8[>..] = []; for i in c { d.push(rand_int(rnd, 256) as! u8); } return otag(new_bytes(d)); },
        g_registerClassAlias => { if R[b].t != STR { return err(ER_TYPE, 2007, "aliasName", "", ""); } if R[b + 1].t != OBJ { return err(ER_TYPE, 2007, "classObject", "", ""); } class_aliases.push(AliasT { as_(b, 0) as! i32, obs[R[b + 1].i].a }); },
        g_getClassByAlias => { let s = as_(b, 0); var i = class_aliases.len - 1; while i >= 0 { if seq(class_aliases[i].name, s) { return otag(class_of_type(class_aliases[i].ty)); } i--; } return err(ER_REF, 1014, txt(s), "", ""); },
        g_getDefinitionByName => { return definition(caller_dom(), as_(b, 0), 1065); },
        g_getTimer => { return ival(floor(clock_ms() - start_ms) as i64); },
        g_setInterval, g_setTimeout => { let once = match nat_core[k] { g_setTimeout => true, _ => false }; let a = new_arr(); for i in max(0, n - 2) { arr_push(a, R[b + 2 + i]); } return uval(add_timer2(R[b], a, an(b, 1), once, -1)); },
        g_clearInterval, g_clearTimeout => { let id = au(b, 0); for i in timers2.len { if timers2[i].id == id && timers2[i].tm < 0 { timers2[i].dead = true; } } },
        g_escapeMultiByte => { return st(escape_mb(txt(as_(b, 0)))); },
        g_unescapeMultiByte => { return st(unescape_mb(txt(as_(b, 0)))); },
        g_encodeURI => { return uri_encode(R[b], "@;/?:@&=+$,#-_.!~*'()", "encodeURI"); },
        g_encodeURIComponent => { return uri_encode(R[b], "-_.!~*'()", "encodeURIComponent"); },
        g_decodeURI => { return uri_decode(R[b], "#$&+,/:;=?@", "decodeURI"); },
        g_decodeURIComponent => { return uri_decode(R[b], "", "decodeURIComponent"); },
        g_escape => { let s = to_s2(R[b]); var o2: u8[>..] = []; for i in slen(s) { let c = unit_at(s, i); if c < 128 && (ascii::is_alnum(c as! u8) || contains("@-_.*+/", c as! u8)) { o2.push(c as! u8); } else if c < 256 { o2.push('%'); format_int(o2, c, 16, 2, '0'); let z = o2.len; to_upper(o2[z - 2..]); } else { o2.append("%u"); format_int(o2, c, 16, 4, '0'); let z = o2.len; to_upper(o2[z - 4..]); } } return sval(o2); },
        g_unescape => { return st(unescape2(to_s2(R[b]))); },
        g_isXMLName => { if R[b].t <= NUL { return boo(false); } let s = to_s2(R[b]); return boo(is_xml_name(txt(s))); },
        g_isFinite => { return boo(is_finite(an(b, 0))); },
        g_isNaN => { return boo(is_nan(an(b, 0))); },
        g_parseFloat => { return num(str_n2(txt(as_str(R[b])), false)); },
        g_parseInt => { return num(parse_int2(txt(as_str(R[b])), ai(b, 1))); },
        g_trace => { let k0 = tb.len; for i in n { if i > 0 { tb.push(' '); } let t = to_s2(R[b + i]); if thrown { tb.resize(k0, 0); return un(); } tb.append(txt(t)); } trace(tb_take(k0).i, false); },
        Timer_updateDelay => { for i in timers2.len { if timers2[i].tm == o && !timers2[i].dead { timers2[i].every = to_n2(slot_named(o, "_delay")); timers2[i].next = now_ms + timers2[i].every; } } },
        Timer_get_running => { for t in timers2 { if t.tm == o && !t.dead { return boo(true); } } return boo(false); },
        Timer_stop, Timer_clearTimer => { for i in timers2.len { if timers2[i].tm == o { timers2[i].dead = true; } } },
        Timer_start => { for t in timers2 { if t.tm == o && !t.dead { return un(); } } add_timer2(un(), -1, to_n2(slot_named(o, "_delay")), false, o); },
    }
    un()
}
fn char_codes(b: i64, n: i64) -> V { var s: u8[>..] = []; for i in n { put_unit(s, R[b + i].i); } sval(s) }
fn as_str(v: V) -> i32 { if v.t == STR { v.i } else if v.t == NUL { at("null") } else { a_empty } }
fn pow2(x: f64, y: f64) -> f64 { if is_nan(y) { NAN } else if y == 0.0 { 1.0 } else if abs(x) == 1.0 && is_inf(y) { NAN } else { pow(x, y) } }
recursive fn this_str(v: V) -> i32 { if v.t == STR { v.i } else if v.t == OBJ && obs[v.i].kind == O_PLAIN && obs[v.i].ty == t_string { a_empty } else { to_s2(v) } }
fn wrap_pos(x: f64, len: i64) -> i64 { if is_nan(x) { 0 } else if x < 0.0 { let k = if x < -1.0e15 { -1000000000000 } else { trunc(x) as i64 }; max(0, len + k) } else { trunc(min(x, len as f64)) as i64 } }
fn clamp_pos(x: f64, len: i64) -> i64 { if is_nan(x) || x < 0.0 { 0 } else { trunc(min(x, len as f64)) as i64 } }
fn rel_index(x: f64, len: i64) -> i64 { if is_nan(x) { 0 } else if x < 0.0 { max(0, len + (trunc(max(x, -1.0e12)) as i64)) } else { trunc(min(x, len as f64)) as i64 } }
// UTF-16 units, of which characters beyond the BMP have two.
fn unit_at(s: i64, i: i64) -> i64 {
    if i < 0 || i >= slen(s) { return -1; }
    let t = txt(s);
    if is_ascii(s) { return t[i]; }
    var p = 0; var n = 0;
    loop {
        let c, k = decode_any(t, p);
        if c < 0x10000 { if n == i { return c; } n++; }
        else { if n == i { return 0xD800 + ((c - 0x10000) >> 10); } if n + 1 == i { return 0xDC00 + ((c - 0x10000) & 0x3FF); } n += 2; }
        p += k;
        if p >= t.len { return 0; }
    }
}
fn decode_any(t: const u8[:], p: i64) -> i64, i64 {      // like decode_utf8, but surrogates stay what they are
    let a = t[p] as i64;
    if a < 0x80 { return a, 1; }
    if a >= 0xE0 && a < 0xF0 && p + 2 < t.len { return (a & 15) << 12 | ((t[p + 1] as i64) & 63) << 6 | ((t[p + 2] as i64) & 63), 3; }
    let c, k = decode_utf8(t[p..]);
    return c, max(1, k);
}
fn put_unit(o: u8[>..]&, c: i64) {             // joins a surrogate pair into one character
    if c >= 0xDC00 && c < 0xE000 && o.len >= 3 && o[o.len - 3] == 0xED && o[o.len - 2] >= 0xA0 && o[o.len - 2] < 0xB0 {
        let h = 0xD000 | ((o[o.len - 2] as i64) & 63) << 6 | ((o[o.len - 1] as i64) & 63);
        o.pop_n(3);
        push_utf8(o, 0x10000 + ((h - 0xD800) << 10) + (c - 0xDC00));
        return;
    }
    if c >= 0xD800 && c < 0xE000 { o.push(0xED); o.push((0x80 | c >> 6 & 63) as! u8); o.push((0x80 | c & 63) as! u8); return; }
    push_utf8(o, c);
}
fn upper2(s: i64) -> i32 { upper(s) }

recursive fn fn_apply(f: V, this: V, a: V) -> V {
    let b = R.len;
    if a.t > NUL {
        if a.t != OBJ || obs[a.i].kind != O_ARRAY { return err0(ER_TYPE, 1116); }
        for i in arr_len(a.i) { R.push(arr_val(a.i, i)); }
    }
    let r = call_v(f, this, b, R.len - b);
    R.resize(b);
    r
}
var dummy_m = -1;
fn new_dummy() -> i64 {                        // what `new Function()` gives
    if dummy_m < 0 {
        let k = own_trait(tys[t_function].pair, at("createDummyFunction"));
        // Its body makes the function that is wanted; that one is empty.
        for i in mets.len { if mets[i].abc == 0 && mets[i].name >= 0 && mets[i].own < 0 && mets[i].npar == 0 && mets[i].end - mets[i].p <= 3 && mets[i].p >= 0 { dummy_m = i; break; } }
        if dummy_m < 0 { dummy_m = trs[k].m; }
    }
    mets[dummy_m].fun = true;
    new_func(dummy_m, tys[tys[t_function].pair].scope)
}
fn warn_stub(b: i64, n: i64) { if !show_warnings || n > 0 && R[b].t == STR && starts_with(txt(R[b].i), "flash.display.Shader") { return; } var s: u8[>..] = []; s.append("not implemented:"); for i in n { if R[b + i].t == STR { s.push(' '); s.append(txt(R[b + i].i)); } } warn(s); }
struct AliasT { name: i32, ty: i32 }
var class_aliases: AliasT[>..];
fn caller_dom() -> i64 {                       // of the nearest frame that is not the library's
    var i = frs.len - 1;
    while i >= 0 { let d = abs_[mets[frs[i].m].abc].dom; if d != 0 { return d; } i--; }
    if root_dom > 0 { root_dom } else { 0 }
}
var root_dom = 0;
fn domain_obj(d: i64) -> V {
    if doms[d].obj < 0 { let o = new_ob(lib_type("flash.system", "ApplicationDomain")); obs[o].a = d as! i32; doms[d].obj = o as! i32; }
    otag(doms[d].obj)
}
fn domain_mem(d: i64) { var z: u8[>..] = []; z.resize(1024, 0); doms[d].mem = new_bytes(z) as! i32; doms[d].own_mem = doms[d].mem; obs[doms[d].mem].d = 77; }
fn doms_default(d: i64) -> bool { doms[d].mem >= 0 && obs[doms[d].mem].d == 77 }
fn split_def(s: i64, ns: i32&) -> i32 {        // "a.b::C" or "a.b.C"
    let t = txt(s);
    var i = rfind(t, "::");
    var k = 2;
    if find(t, ".<") >= 0 { ns = NS_PUB as! i32; return atom(s); }
    if i < 0 { i = rfind(t, "."); k = 1; }
    if i < 0 { ns = NS_PUB as! i32; return atom(s); }
    let pkg = at(t[..i]);
    ns = intern_ns(N_PUBLIC, pkg);
    at(txt(s)[i + k..])
}
recursive fn definition(dom: i64, s: i64, code: i64) -> V {
    let t = txt(s);
    let vp = find(t, "Vector.<");
    if vp >= 0 && t.len > 0 && t[t.len - 1] == '>' {
        let inner = mk(txt(s)[vp + 8..txt(s).len - 1]);
        if txt(inner) == "*" { return otag(class_of_type(t_vobj)); }
        let p = definition(dom, inner, code);
        if thrown || p.t != OBJ { return un(); }
        return otag(class_of_type(vec_type(obs[p.i].a)));
    }
    var one: i32 = 0;
    let name = split_def(s, one);
    let v = def_value(dom, name, one, 0, 0);
    if thrown { return un(); }
    if v.t == HOLE { return err(ER_REF, code, txt(name), "", ""); }
    v
}
fn class_name_of(v: V) -> i32 {
    if v.t == NUL { return at("null"); } if v.t == UND { return at("void"); }
    if v.t == INT || v.t == NUM && v.n == trunc(v.n) && abs(v.n) < 2147483648.0 && !(v.n == 0.0 && 1.0 / v.n < 0.0) { return at("int"); }
    let t = if v.t == OBJ && obs[v.i].kind == O_CLASS { obs[v.i].a as i64 } else { vty(v) };
    mk(ty_text(t, "::"))
}
fn stack_text(o: i64) -> V {
    if swf_ver < 18 { return nul(); }
    let h = to_s2(otag(o));
    var s: u8[>..] = [];
    s.append(txt(h));
    if obs[o].b >= 0 { s.append(txt(obs[o].b)); }
    sval(s)
}
fn note_stack(o: i64) {                        // called when an Error is made
    if swf_ver < 18 && !show_warnings { return; }
    var s: u8[>..] = [];
    var i = frs.len - 1;
    // The constructors of the error itself do not count.
    while i >= 0 { let m = mets[frs[i].m]; if m.own >= 0 && tys[m.own].init == frs[i].m && is_sub(m.own, t_error) { i--; } else { break; } }
    var c = 0;
    while i >= 0 && c < 64 { s.append("\n\tat "); put_method(s, frs[i].m); i--; c++; }
    obs[o].b = mk(s);
}
fn slot_named(o: i64, name: const u8[:]) -> V { // a private field of a library object
    let a = at(name);
    var t = obs[o].ty as i64;
    while t >= 0 { let k = own_trait(t, a); if k >= 0 { return if trs[k].kind == T_SLOT || trs[k].kind == T_CONST { slot_get(o, trs[k].slot) } else { un() }; } t = tys[t].sup; }
    un()
}
fn set_slot_named(o: i64, name: const u8[:], v: V) {
    let a = at(name);
    var t = obs[o].ty as i64;
    while t >= 0 { let k = own_trait(t, a); if k >= 0 { slot_put(o, trs[k].slot, v); return; } t = tys[t].sup; }
}

// ---- making objects ---------------------------------------------------------------------------------

recursive fn alloc_ob(t: i64) -> i64 {
    var c = t;
    while c >= 0 { if tys[c].special & SP_ABSTRACT != 0 && c == t { let s = ty_text(t, "::"); var x: u8[>..] = []; x.append(txt(tys[t].name)); x.push('$'); err(ER_ARG, 2012, x, "", ""); return -1; } c = tys[c].sup; }
    let k = tys[t].kind;
    let o = new_ob(t);
    match k {
        O_ARRAY => { obs[o].a = new_al(0, hole()) as! i32; },
        O_VECTOR => { obs[o].a = new_al(0, un()) as! i32; obs[o].b = vec_elem(t) as! i32; obs[o].c = 0; },
        O_BYTES => { obs[o].a = new_ba() as! i32; bas[obs[o].a].enc = default_enc as! u8; if symbols.len > 0 { let c = symbol_up(t); if c >= 0 { if chars[c].kind != C_BINARY || chars[c].tag != 87 { err0(ER_ERROR, 2136); return -1; } ba_replace(obs[o].a, D[chars[c].off..chars[c].end]); } } },
        O_CLASS => { err(ER_TYPE, 1115, "Class$", "", ""); return -1; },
        O_ERROR => { note_stack(o); },
        O_DATE => { obs[o].n = NAN; },
        _ => { alloc_more(o, t, k); },
    }
    o
}
var default_enc = 3;
fn new_vector(elem: i64) -> i64 { let o = new_ob(vec_type(elem)); let t = obs[o].ty; class_of_type(t); obs[o].proto = tys[t].proto; obs[o].a = new_al(0, un()) as! i32; obs[o].b = elem as! i32; obs[o].c = 0; o }
recursive fn class_ctor(t: i64, b: i64, n: i64) -> V {
    if t == t_object { return if n > 0 && R[b].t > NUL { R[b] } else { otag(new_plain()) }; }
    if t == t_int || t == t_uint || t == t_number { return if n == 0 { if t == t_number { num(0.0) } else { ival(0) } } else { coerce(R[b], t) }; }
    if t == t_string { return if n == 0 { st(a_empty) } else { st(to_s2(R[b])) }; }
    if t == t_boolean { return boo(n > 0 && to_b2(R[b])); }
    if t == t_function { if n > 0 { return err(ER_EVAL, 1066, "", "", ""); } return otag(new_dummy()); }
    if t == t_namespace { return ns_ctor(b, n); }
    if t == t_qname { return qname_ctor(b, n); }
    if t == t_date { return date_ctor(b, n); }
    un()
}
recursive fn class_call(t: i64, b: i64, n: i64) -> V {
    if is_vec_ty(t) { return vector_call(t, b, n); }
    if t == t_int || t == t_uint || t == t_number || t == t_string || t == t_boolean { return class_ctor(t, b, n); }
    if t == t_qname { if n == 1 && R[b].t == OBJ && obs[R[b].i].kind == O_QNAME { return R[b]; } return qname_ctor(b, n); }
    if t == t_date { return st(date_string2(wall_ms(), 0)); }
    if t == t_regexp { if n > 0 && R[b].t == OBJ && obs[R[b].i].kind == O_REGEXP && (n == 1 || R[b + 1].t == UND) { return R[b]; } return construct2(otag(tys[t].obj), b, n); }
    if t == t_xml || t == t_xmllist { return xml_class_call(t, b, n); }
    err(ER_TYPE, 1075, "", "", "")
}
recursive fn ns_ctor(b: i64, n: i64) -> V {
    if n == 0 { return otag(new_ns(NS_PUB, st(a_empty))); }
    let v = R[b + n - 1];
    var uri = 0;
    var from = -1;
    if v.t == OBJ && obs[v.i].kind == O_NS { from = v.i; uri = nst[obs[v.i].a].uri; }
    else if v.t == OBJ && obs[v.i].kind == O_QNAME && obs[v.i].a > 0 { uri = nst[obs[v.i].a].uri; }
    else { uri = to_s2(v); if thrown { return un(); } uri = atom(uri); }
    var p = un();
    if n == 1 { if from >= 0 { p = if obs[from].b >= 0 { st(obs[from].b) } else { un() }; } else if S[uri].len == 0 { p = st(a_empty); } }
    else {
        let q = R[b];
        if S[uri].len == 0 {
            let s = to_s2(q); if thrown { return un(); } if q.t == UND || S[s].len == 0 { p = st(a_empty); } else { return err(ER_TYPE, 1098, txt(s), "", ""); }
        } else if q.t == UND { p = un(); }
        else if q.t == OBJ && obs[q.i].kind == O_QNAME && obs[q.i].a < 0 { p = un(); }
        else { let s = to_s2(q); if thrown { return un(); } p = if S[s].len > 0 && !is_xml_name(txt(s)) { un() } else { st(atom(s)) }; }
    }
    otag(new_ns(intern_ns(N_PUBLIC, uri), p))
}
recursive fn qname_ctor(b: i64, n: i64) -> V {
    let nv = if n >= 2 { R[b + 1] } else if n == 1 { R[b] } else { un() };
    if n == 1 && nv.t == OBJ && obs[nv.i].kind == O_QNAME { return otag(new_qname(obs[nv.i].a, obs[nv.i].b, false)); }
    var name = 0;
    if nv.t == OBJ && obs[nv.i].kind == O_QNAME { name = obs[nv.i].b; }
    else if nv.t == UND { name = a_empty; } else { let s = to_s2(nv); if thrown { return un(); } name = atom(s); }
    if name >= 0 && txt(name) == "*" { name = -1; }
    var ns = -1;
    if n >= 2 {
        let v = R[b];
        if v.t == OBJ && obs[v.i].kind == O_NS { ns = obs[v.i].a; }
        else if v.t == NUL { ns = -1; }
        else if v.t == UND { ns = NS_PUB; }
        else if v.t == OBJ && obs[v.i].kind == O_QNAME { ns = obs[v.i].a; }
        else { let s = to_s2(v); if thrown { return un(); } ns = intern_ns(N_PUBLIC, atom(s)); }
    } else if name >= 0 { ns = if S[dxns].len > 0 { intern_ns(N_PUBLIC, atom(dxns)) as i64 } else { NS_PUB }; }
    otag(new_qname(ns, name, false))
}

// ---- arrays ----------------------------------------------------------------------------------------------

recursive fn item_count(o: i64) -> i64 { if obs[o].kind == O_ARRAY { arr_len(o) } else if obs[o].kind == O_VECTOR { als[obs[o].a].len } else { let v = get_name(otag(o), "length"); to_i2(v) } }
fn item_at(o: i64, i: i64) -> V { if obs[o].kind == O_ARRAY { arr_val(o, i) } else { sv[als[obs[o].a].off + i] } }
recursive fn each_item(o: i64, f: V, recv: V, mode: i64) -> V {
    let isv = obs[o].kind == O_VECTOR;
    var r = -1;
    if mode >= 3 { r = if isv { let e = obs[o].b; let q = new_ob(obs[o].ty); obs[q].a = new_al(0, un()) as! i32; obs[q].b = e; obs[q].c = 0; q } else { new_arr() }; }
    if f.t != OBJ { return match mode { 0 => boo(true), 1 => boo(false), 2 => un(), _ => otag(r) }; }
    if obs[f.i].kind != O_FUNC && obs[f.i].kind != O_CLASS { return err(ER_TYPE, 1006, "value", "", ""); }
    if recv.t > NUL && obs[f.i].kind == O_FUNC && obs[f.i].c >= 0 && !mets[obs[f.i].a].fun { return err0(ER_TYPE, 1510); }
    let n = item_count(o);
    for i in n {
        if isv && i >= als[obs[o].a].len { let a = num_s(i as f64); let c = num_s(als[obs[o].a].len as f64); return err(ER_RANGE, 1125, txt(a), txt(c), ""); }
        let v = item_at(o, i);
        let b = R.len;
        R.push(v); R.push(ival(i)); R.push(otag(o));
        let x = call_v(f, recv, b, 3);
        R.resize(b);
        if thrown { return un(); }
        match mode {
            0 => { if !to_b2(x) { return boo(false); } },
            1 => { if to_b2(x) { return boo(true); } },
            3 => { if to_b2(x) { if isv { vec_push(r, v); } else { arr_push(r, v); } } },
            4 => { if isv { let c = coerce(x, obs[o].b); if thrown { return un(); } vec_push(r, c); } else { arr_push(r, x); } },
            _ => {},
        }
    }
    match mode { 0 => boo(true), 1 => boo(false), 2 => un(), _ => otag(r) }
}
fn array_find(o: i64, v: V, from0: i64, back: bool) -> i64 {
    let n = arr_len(o);
    let from = if from0 >= 0 { from0 } else { max(0, n + from0) };
    if back { var i = min(from, n - 1); while i >= 0 { if eq_strict2(arr_val(o, i), v) { return i; } i--; } return -1; }
    var i = from;
    while i < n { if eq_strict2(arr_val(o, i), v) { return i; } i++; }
    -1
}
recursive fn array_join(o: i64, sep: i64) -> V {
    let k = tb.len;
    let n = arr_len(o);
    if n > 20000000 { return err0(ER_ERROR, 1000); }
    for i in n { if i > 0 { tb.append(txt(sep)); } let v = arr_val(o, i); if v.t > NUL { let s = to_s2(v); if thrown { tb.resize(k, 0); return un(); } tb.append(txt(s)); } }
    tb_take(k)
}
fn array_concat(o: i64, b: i64, n: i64) -> V {
    let r = new_arr();
    copy_items(r, o);
    for i in n { let v = R[b + i]; if is_arr(v) { copy_items(r, v.i); } else { arr_push(r, v); } }
    otag(r)
}
fn copy_items(r: i64, o: i64) { let base = arr_len(r); let n = arr_len(o); if n > 50000000 { return; } for i in n { let v = arr_get(o, i); if v.t != HOLE { arr_set(r, base + i, v); } } if arr_len(r) < base + n { obs[r].n = (base + n) as f64; } }
// Replaces del elements at i0 by n values from R[b]; returns an array of those removed.
fn arr_splice(o: i64, i0: i64, del0: i64, b: i64, n: i64) -> i64 {
    let len = arr_len(o);
    let del = min(del0, len - i0);
    let r = new_arr();
    let a = obs[o].a;
    for i in del { let v = sv[als[a].off + i0 + i]; if v.t == HOLE { obs[r].n += 1.0; } else { arr_set(r, i, v); } }
    al_splice(a, i0, del, b, n);
    obs[o].n = (len - del + n) as f64;
    r
}
fn al_splice(a: i64, i0: i64, del: i64, b: i64, n: i64) {
    let len = als[a].len;
    let nl = len - del + n;
    if nl > len { al_resize(a, nl, hole()); }
    let off = als[a].off;
    if n > del { var i = len - 1; while i >= i0 + del { sv[off + i + n - del] = sv[off + i]; i--; } }
    else if n < del { for i in i0 + del..len { sv[off + i + n - del] = sv[off + i]; } }
    for i in n { sv[off + i0 + i] = R[b + i]; }
    als[a].len = nl;
}

let SO_NOCASE = 1; let SO_DESC = 2; let SO_UNIQUE = 4; let SO_INDEX = 8; let SO_NUM = 16;
var sort_same = false;
recursive fn cmp_values(a: V, b: V, f: V, this: V, opt: i64, isvec: bool) -> i64 {
    var c = 0;
    if !isvec {
        if a.t == UND && b.t == UND { sort_same = true; return 0; }
        if a.t == UND { return 1; }
        if b.t == UND { return -1; }
    }
    if f.t == OBJ {
        let k = R.len;
        R.push(a); R.push(b);
        let r = call_v(f, this, k, 2);
        R.resize(k);
        if thrown { return 0; }
        if swf_ver < 13 && !isvec { c = to_i2(r); } else { let x = to_n2(r); c = if x > 0.0 { 1 } else if x < 0.0 { -1 } else { 0 }; }
    } else if opt & SO_NUM != 0 {
        fn whole(v: V) -> bool { v.t == INT || v.t == NUM && v.n == trunc(v.n) && abs(v.n) < 2147483648.0 }
        if swf_ver < 11 && whole(a) && whole(b) { let d = ((num_of(a) as i64) << 3) - ((num_of(b) as i64) << 3); c = d as! i32; }
        else {
            let x = to_n2(a); if thrown { return 0; }
            let y = to_n2(b); if thrown { return 0; }
            c = if is_nan(x) && is_nan(y) { 0 } else if is_nan(x) { 1 } else if is_nan(y) { -1 } else if x < y { -1 } else if x > y { 1 } else { 0 };
        }
    } else {
        let x = to_s2(a); if thrown { return 0; }
        let y = to_s2(b); if thrown { return 0; }
        c = if opt & SO_NOCASE != 0 { cmp16_(txt(lower(x)), txt(lower(y))) } else { cmp16_(txt(x), txt(y)) };
    }
    if c == 0 { sort_same = true; 0 } else if opt & SO_DESC != 0 { -c } else { c }
}
// The player's quicksort; its order of comparisons shows with odd callbacks.
// Values are R[b..], and `keys` says how to compare: see cmp_at.
struct Srt { b: i64, f: V, this: V, opt: i64, isvec: bool, nk: i64 }
var srt: Srt = Srt { 0, un(), un(), 0, false, 0 };
var perm: i32[>..<]; var perm_at = 0;         // the order found so far, above perm_at
var srt_op = 0;                                // where in `il` the options of each field are
recursive fn cmp_at(x: i64, y: i64) -> i64 {
    let i = perm[perm_at + x] as i64; let j = perm[perm_at + y] as i64;
    if srt.nk == 0 { return cmp_values(R[srt.b + i], R[srt.b + j], srt.f, srt.this, srt.opt, srt.isvec); }
    let same = sort_same;
    let q = srt;
    for k in q.nk {
        let c = cmp_values(R[q.b + i * q.nk + k], R[q.b + j * q.nk + k], un(), un(), il[srt_op + k], false);
        if thrown { return 0; }
        if c != 0 { sort_same = same; return c; }
    }
    sort_same = true;
    0
}
fn swp(x: i64, y: i64) { let t = perm[perm_at + x]; perm[perm_at + x] = perm[perm_at + y]; perm[perm_at + y] = t; }
recursive fn qsort2(lo: i64, n: i64) {
    if n < 2 || thrown { return; }
    if n == 2 { if cmp_at(lo, lo + 1) > 0 { swp(lo, lo + 1); } return; }
    if n == 3 { if cmp_at(lo, lo + 1) > 0 { swp(lo, lo + 1); } if cmp_at(lo + 1, lo + 2) > 0 { swp(lo + 1, lo + 2); if cmp_at(lo, lo + 1) > 0 { swp(lo, lo + 1); } } return; }
    swp(lo, lo + n / 2);
    var left = 0; var right = n;
    loop {
        loop { left++; if left >= n || cmp_at(lo + left, lo) > 0 { break; } }
        loop { right--; if right == 0 || cmp_at(lo + right, lo) < 0 { break; } }
        if thrown { return; }
        if right < left { break; }
        swp(lo + left, lo + right);
    }
    swp(lo, lo + right);
    let a = right; let b = n - left;
    if a >= b { qsort2(lo + left, b); qsort2(lo, a); } else { qsort2(lo, a); qsort2(lo + left, b); }
}
fn sort_args(b: i64, n: i64, f: V&, opt: i64&) -> bool {
    if n == 0 { return true; }
    let v = R[b];
    if v.t == INT || v.t == NUM { opt = to_i2(v) & 31; return true; }
    if v.t != OBJ || obs[v.i].kind != O_FUNC { err_cast(v, t_function); return false; }
    f = v;
    if n > 1 { let w = R[b + 1]; if w.t == INT || w.t == NUM { opt = to_i2(w) & 31; } else { err_cast(w, t_number); return false; } }
    true
}
recursive fn array_sort(o: i64, b0: i64, n0: i64) -> V {
    var f = un(); var opt = 0;
    if !sort_args(b0, n0, f, opt) { return un(); }
    let n = arr_len(o);
    if n > 20000000 { return un(); }
    let b = R.len;
    for i in n { R.push(arr_val(o, i)); }
    let old = srt;
    let pm = perm.len; let old_at = perm_at;
    perm_at = pm;
    for i in n { perm.push(i as! i32); }
    srt = Srt { b, f, otag(o), opt, false, 0 };
    sort_same = false;
    qsort2(0, n);
    let r = finish_sort2(o, b, n, opt);
    srt = old;
    perm.resize(pm, 0); perm_at = old_at;
    R.resize(b);
    r
}
fn finish_sort2(o: i64, b: i64, n: i64, opt: i64) -> V {
    if thrown { return un(); }
    if opt & SO_UNIQUE != 0 && sort_same { return ival(0); }
    if opt & SO_INDEX != 0 { let r = new_arr(); for i in n { arr_push(r, ival(perm[perm_at + i])); } return otag(r); }
    var out_: V[>..] = [];
    for i in n { let v = arr_get(o, perm[perm_at + i]); out_.push(v); }
    arr_setlen(o, 0);
    for v, i in out_ { if v.t != HOLE { arr_set(o, i, v); } }
    obs[o].n = n as f64;
    otag(o)
}
recursive fn array_sort_on(o: i64, b0: i64, n0: i64) -> V {
    let fv = R[b0];
    let l0 = il.len;
    if is_arr(fv) { for i in arr_len(fv.i) { let s = to_s2(arr_val(fv.i, i)); if thrown { il_drop(l0); return un(); } il.push(atom(s)); } }
    else if fv.t == STR { il.push(atom(fv.i)); }
    let nk = il.len - l0;
    let ov = aa(b0, n0, 1);
    var cnt = 0;
    if is_arr(ov) { for i in arr_len(ov.i) { il.push((to_i2(arr_val(ov.i, i)) & 31) as! i32); cnt++; } } else { il.push((to_i2(ov) & 31) as! i32); cnt = 1; }
    if thrown || nk == 0 { il_drop(l0); return if thrown { un() } else { otag(o) }; }
    // One set of options serves every field; a list of the wrong length is ignored.
    if cnt != nk { let z: i32 = if is_arr(ov) { 0 } else { il[l0 + nk] }; il_drop(l0 + nk); for i in nk { il.push(z); } }
    let n = arr_len(o);
    let b = R.len;
    for i in n {
        let v = arr_val(o, i);
        for z in nk {
            if v.t <= NUL { R.push(un()); continue; }
            var q = q_pub(il[l0 + z]);
            let x = if v.t == OBJ && obs[v.i].kind != O_PROXY && !has_in(v, q) && ent_of(vty(v), q).kind == EK_NONE { un() } else { get_q(v, q) };
            if thrown { R.resize(b); il_drop(l0); return un(); }
            R.push(x);
        }
    }
    let old = srt;
    let pm = perm.len; let old_at = perm_at;
    perm_at = pm;
    for i in n { perm.push(i as! i32); }
    let old_so = srt_op;
    srt_op = l0 + nk;
    srt = Srt { b, un(), otag(o), il[l0 + nk], false, nk };
    sort_same = false;
    qsort2(0, n);
    let r = finish_sort2(o, b, n, il[l0 + nk]);
    srt_op = old_so;
    il_drop(l0);
    srt = old;
    perm.resize(pm, 0); perm_at = old_at;
    R.resize(b);
    r
}

// ---- vectors ---------------------------------------------------------------------------------------------------

fn vec_default(o: i64) -> V { let e = obs[o].b; if e == t_int || e == t_uint { ival(0) } else if e == t_number { num(0.0) } else if e == t_boolean { nul() } else { nul() } }
fn vec_fixed(o: i64) -> bool { if obs[o].c == 1 { err0(ER_RANGE, 1126); return true; } false }
fn vec_like(o: i64) -> i64 { let r = new_ob(obs[o].ty); obs[r].a = new_al(0, un()) as! i32; obs[r].b = obs[o].b; obs[r].c = 0; r }
recursive fn vector_fn(k: i64, o: i64, b: i64, n: i64) -> V {
    let a = obs[o].a as i64;
    let len = als[a].len;
    match nat_core[k] {
        Vector_init => { let c = au(b, 0); if c > 50000000 { return err0(ER_ERROR, 1000); } al_resize(a, c, vec_default(o)); obs[o].c = if ab(b, 1) { 1 } else { 0 }; },
        Vector_get_fixed => { return boo(obs[o].c == 1); }, Vector_set_fixed => { obs[o].c = if ab(b, 0) { 1 } else { 0 }; },
        Vector_get_length => { return uval(len); },
        Vector_set_length => { if vec_fixed(o) { return un(); } let c = au(b, 0); if c > 50000000 { return err0(ER_ERROR, 1000); } al_resize(a, c, vec_default(o)); },
        Vector_concat => {
            let r = vec_like(o);
            for i in len { vec_push(r, sv[als[a].off + i]); }
            for i in n {
                let v = R[b + i];
                if v.t <= NUL { return err0(ER_TYPE, if v.t == UND { 1010 } else { 1009 }); }
                if v.t != OBJ || obs[v.i].kind != O_VECTOR { return err_cast(v, if obs[o].ty == t_vint || obs[o].ty == t_vuint || obs[o].ty == t_vnum { obs[o].ty as i64 } else { t_vobj as i64 }); }
                let w = obs[v.i].a;
                for j in als[w].len { let c = coerce(sv[als[w].off + j], obs[o].b); if thrown { return un(); } vec_push(r, c); }
            }
            return otag(r);
        },
        Vector_indexOf => { var i = ai(b, 1); if i < 0 { i = max(0, len + i); } while i < len { if eq_strict2(sv[als[a].off + i], R[b]) { return ival(i); } i++; } return ival(-1); },
        Vector_lastIndexOf => { var i = ai(b, 1); if i < 0 { i = len + i; } i = min(i, len - 1); while i >= 0 { if eq_strict2(sv[als[a].off + i], R[b]) { return ival(i); } i--; } return ival(-1); },
        Vector_insertAt => { let v = coerce(R[b + 1], obs[o].b); if thrown || vec_fixed(o) { return un(); } R[b + 1] = v; al_splice(a, rel_index(ai(b, 0) as f64, len), 0, b + 1, 1); },
        Vector_removeAt => { if vec_fixed(o) { return un(); } var i = ai(b, 0); if i < 0 { i = max(0, len + i); } if i >= len { let x = num_s(ai(b, 0) as f64); let y = num_s(len as f64); return err(ER_RANGE, 1125, txt(x), txt(y), ""); } let v = sv[als[a].off + i]; al_splice(a, i, 1, 0, 0); return v; },
        Vector_join => { let k0 = tb.len; for i in len { if i > 0 { tb.append(txt(as_(b, 0))); } let v = sv[als[a].off + i]; let s = if v.t <= NUL { at("null") } else { to_s2(v) }; if thrown { tb.resize(k0, 0); return un(); } tb.append(txt(s)); } return tb_take(k0); },
        Vector_pop => { if vec_fixed(o) { return un(); } if len == 0 { return if obs[o].b == t_int || obs[o].b == t_uint || obs[o].b == t_number { ival(0) } else { un() }; } let v = sv[als[a].off + len - 1]; als[a].len--; return v; },
        Vector_push => { for i in n { let c = coerce(R[b + i], obs[o].b); if thrown { return un(); } R[b + i] = c; } if vec_fixed(o) { return un(); } for i in n { vec_push(o, R[b + i]); } return uval(als[a].len); },
        Vector_unshift => { for i in n { let c = coerce(R[b + i], obs[o].b); if thrown { return un(); } R[b + i] = c; } if n > 0 && vec_fixed(o) { return un(); } al_splice(a, 0, 0, b, n); return uval(als[a].len); },
        Vector_shift => { if vec_fixed(o) { return un(); } if len == 0 { return if obs[o].b == t_int || obs[o].b == t_uint || obs[o].b == t_number { ival(0) } else { un() }; } let v = sv[als[a].off]; als[a].off++; als[a].len--; als[a].cap--; return v; },
        Vector_reverse => { let q = als[a].off; for i in len / 2 { let x = sv[q + i]; sv[q + i] = sv[q + len - 1 - i]; sv[q + len - 1 - i] = x; } return otag(o); },
        Vector_slice => { let r = vec_like(o); let i0 = rel_index(ai(b, 0) as f64, len); let i1 = rel_index(ai(b, 1) as f64, len); for i in i0..max(i0, i1) { vec_push(r, sv[als[a].off + i]); } return otag(r); },
        Vector_splice => {
            let i0 = rel_index(ai(b, 0) as f64, len);
            let d = ai(b, 1);
            let e = max(i0, min(if d < 0 { rel_index(d as f64, len) } else { i0 + d }, len));
            for i in 2..n { let c = coerce(R[b + i], obs[o].b); if thrown { return un(); } R[b + i] = c; }
            if e - i0 != max(0, n - 2) && vec_fixed(o) { return un(); }
            let r = vec_like(o);
            for i in i0..e { vec_push(r, sv[als[a].off + i]); }
            al_splice(a, i0, e - i0, b + 2, max(0, n - 2));
            return otag(r);
        },
        Vector_sort => {
            var f = un(); var opt = 0;
            if !sort_args(b, n, f, opt) { return un(); }
            let c = R.len;
            for i in len { R.push(sv[als[a].off + i]); }
            let old = srt; let pm = perm.len; let old_at = perm_at;
            perm_at = pm;
            for i in len { perm.push(i as! i32); }
            srt = Srt { c, f, otag(o), opt, true, 0 };
            sort_same = false;
            qsort2(0, len);
            if !thrown && opt & SO_INDEX == 0 && (opt & SO_UNIQUE == 0 || !sort_same) { for i in min(len, als[a].len) { sv[als[a].off + i] = R[c + perm[perm_at + i]]; } }
            srt = old; perm.resize(pm, 0); perm_at = old_at;
            R.resize(c);
            return otag(o);
        },
        _ => {},
    }
    un()
}
recursive fn vector_call(t: i64, b: i64, n: i64) -> V {
    if n != 1 { let s = num_s(n as f64); return err(ER_ARG, 1112, txt(s), "", ""); }
    let v = R[b];
    if v.t != OBJ { return err_cast(v, t); }
    if obs[v.i].ty == t { return v; }
    let o = new_ob(t);
    obs[o].a = new_al(0, un()) as! i32; obs[o].b = vec_elem(t) as! i32; obs[o].c = 0;
    let c = item_count(v.i);
    if thrown { return un(); }
    for i in c {
        let x = if obs[v.i].kind == O_ARRAY || obs[v.i].kind == O_VECTOR { item_at(v.i, i) } else { var q = q_pub(at_num(i)); get_q(v, q) };
        let y = coerce(x, obs[o].b);
        if thrown { return un(); }
        vec_push(o, y);
    }
    otag(o)
}

// ---- numbers as text ------------------------------------------------------------------------------------------------

fn radix_text2(x0: f64, r: i64) -> i32 {
    if r == 10 { return num_s(x0); }
    if is_nan(x0) { return mk("NaN"); }
    if is_inf(x0) { return mk(if x0 < 0.0 { "-Infinity" } else { "Infinity" }); }
    var d: u8[>..] = [];
    var x = abs(x0);
    loop { let g = trunc(fmod(x, r as f64)) as i64; d.push((if g < 10 { g + '0' } else { g - 10 + 'a' }) as! u8); x /= r; if x < 1.0 { break; } }
    if x0 < 0.0 { d.push('-'); }
    reverse(d);
    mk(d)
}
fn num_format(x: f64, digits: i64, mode: i64) -> V {
    let c = if mode == 2 { digits - 1 } else { digits };
    if c < 0 || c > 20 { return err0(ER_RANGE, 1002); }
    if !is_finite(x) { return st(num_s(x)); }
    var o: u8[>..] = [];
    if mode == 1 { format_flt(o, if x == 0.0 { 0.0 } else { x }, digits); return sval(o); }
    if mode == 0 {
        if x == 0.0 { if digits == 0 { return sval("1e-15"); } o.append("0."); for i in digits { o.push('0'); } o.append("e-16"); return sval(o); }
        if x < 0.0 { o.push('-'); }
        var e = 0;
        let m = sci(abs(x), digits, e);
        o.append(m);
        if e != 0 { o.push('e'); o.push(if e < 0 { '-' } else { '+' }); format_int(o, abs(e)); }
        return sval(o);
    }
    var avail = floor(log10(abs(x)));
    if is_nan(avail) || is_inf(avail) { avail = 1.0; }
    let k = pow(10.0, digits - avail - 1.0);
    let p = floor(x * k) / k;
    if digits as f64 <= avail {
        num_plain(o, p / pow(10.0, avail));
        o.push('e'); o.push(if avail < 0.0 { '-' } else { '+' }); num_text2(o, abs(avail));
    } else { num_plain(o, p); }
    sval(o)
}
fn num_plain(o: u8[>..]&, x: f64) { num_text2(o, x); }
// d.ddd with the exact value rounded half to even, and the power of ten.
fn sci(a: f64, digits: i64, e: i64&) -> u8[>..] {
    var t: u8[>..] = [];
    // The exact decimal expansion, then rounding by hand.
    format_flt(t, a, if a < 1.0 { min(1074, digits + 2 - (floor(log10(a)) as i64) + 25) } else { digits + 25 });
    var d: u8[>..] = [];
    var point = 0; var seen = false; var after = false; var lead = 0;
    for c in t { if c == '.' { after = true; continue; } if c != '0' || seen { if !seen { seen = true; } d.push(c); if !after { point++; } } else if after { lead++; } }
    e = if point > 0 { point - 1 } else { -lead - 1 };
    while d.len < digits + 2 { d.push('0'); }
    var up = d[digits + 1] >= '5';
    if d[digits + 1] == '5' { var tail = false; for c in d[digits + 2..] { if c != '0' { tail = true; } } if !tail { up = (d[digits] - '0') & 1 == 1; } }
    d.resize(digits + 1, 0);
    if up { var i = digits; while i >= 0 { if d[i] == '9' { d[i] = '0'; i--; } else { d[i] += 1; break; } } if i < 0 { insert_at(d, 0, '1' as! u8); d.pop_n(1); e++; } }
    var o: u8[>..] = [];
    o.push(d[0]);
    if digits > 0 { o.push('.'); o.append(d[1..]); }
    return o;
}
fn parse_int2(b: const u8[:], radix0: i64) -> f64 {
    var i = skip_wide(b, 0);
    var neg = false;
    if i < b.len && (b[i] == '-' || b[i] == '+') { neg = b[i] == '-'; i++; }
    var r = radix0;
    if (r == 0 || r == 16) && i + 1 < b.len && b[i] == '0' && (b[i + 1] == 'x' || b[i + 1] == 'X') { i += 2; r = 16; }
    if r == 0 { r = 10; }
    if r < 2 || r > 36 { return NAN; }
    let st_ = i;
    var v = 0.0;
    while i < b.len { let c = b[i] as i64; let d = if c >= '0' && c <= '9' { c - '0' } else if c >= 'a' && c <= 'z' { c - 'a' + 10 } else if c >= 'A' && c <= 'Z' { c - 'A' + 10 } else { 99 }; if d >= r { break; } v = v * r + d; i++; }
    if i == st_ { return NAN; }
    if r == 10 && i - st_ > 15 { let x, ok = parse_flt(b[st_..i]); if ok { v = x; } }
    if neg { -v } else { v }
}

// ---- escapes ------------------------------------------------------------------------------------------------------------

recursive fn uri_encode(v: V, keep: const u8[:], name: const u8[:]) -> V {
    let s = if v.t == STR { v.i } else { to_s2(v) };
    var o: u8[>..] = [];
    let t = txt(s);
    for c, i in t {
        if c == 0xED && i + 1 < t.len && t[i + 1] >= 0xA0 { return err(ER_URI, 1052, name, "", ""); }
        if ascii::is_alnum(c) || c < 128 && contains(keep, c) { o.push(c); }
        else { o.push('%'); format_int(o, c, 16, 2, '0'); let z = o.len; to_upper(o[z - 2..]); }
    }
    sval(o)
}
fn hex2(t: const u8[:], i: i64) -> i64 { if i + 1 >= t.len { return -1; } let a = ascii::hex_value(t[i]); let b = ascii::hex_value(t[i + 1]); if a < 0 || b < 0 { -1 } else { a << 4 | b } }
recursive fn uri_decode(v: V, keep: const u8[:], name: const u8[:]) -> V {
    let s = if v.t == STR { v.i } else { to_s2(v) };
    var o: u8[>..] = [];
    let t = txt(s);
    var i = 0;
    while i < t.len {
        if t[i] != '%' { if t[i] == 0xED && i + 1 < t.len && t[i + 1] >= 0xA0 { return err(ER_URI, 1052, name, "", ""); } o.push(t[i]); i++; continue; }
        let c = hex2(t, i + 1);
        if c < 0 { return err(ER_URI, 1052, name, "", ""); }
        i += 3;
        if c < 128 { if contains(keep, c as! u8) { o.push('%'); format_int(o, c, 16, 2, '0'); let z = o.len; to_upper(o[z - 2..]); } else { o.push(c as! u8); } continue; }
        let k = if c >= 0xF8 || c < 0xC0 { 0 } else if c >= 0xF0 { 4 } else if c >= 0xE0 { 3 } else { 2 };
        if k == 0 { return err(ER_URI, 1052, name, "", ""); }
        o.push(c as! u8);
        for j in 1..k {
            if i >= t.len || t[i] != '%' { return err(ER_URI, 1052, name, "", ""); }
            let d = hex2(t, i + 1);
            if d < 0 || d & 0xC0 != 0x80 || k == 4 && j == 1 && (c > 0xF4 || c == 0xF4 && d >= 0x90) { return err(ER_URI, 1052, name, "", ""); }
            o.push(d as! u8);
            i += 3;
        }
    }
    sval(o)
}
fn unescape2(s: i64) -> i32 {
    var o: u8[>..] = [];
    let t = txt(s);
    var i = 0;
    while i < t.len {
        if t[i] == '%' {
            if i + 5 < t.len && t[i + 1] == 'u' { let a = hex2(t, i + 2); let b = hex2(t, i + 4); if a >= 0 && b >= 0 { put_unit(o, a << 8 | b); i += 6; continue; } }
            let a = hex2(t, i + 1);
            if a >= 0 { put_unit(o, a); i += 3; continue; }
        }
        o.push(t[i]);
        i++;
    }
    mk(o)
}
fn escape_mb(t: const u8[:]) -> i32 { var o: u8[>..] = []; for c in t { if ascii::is_alnum(c) { o.push(c); } else if c == 0 { break; } else { o.push('%'); format_int(o, c, 16, 2, '0'); let z = o.len; to_upper(o[z - 2..]); } } mk(o) }
fn unescape_mb(t: const u8[:]) -> i32 { var o: u8[>..] = []; var i = 0; while i < t.len { if t[i] == '%' { let a = hex2(t, i + 1); if a >= 0 { o.push(a as! u8); i += 3; continue; } } o.push(t[i]); i++; } mk(o) }

// ---- timers ----------------------------------------------------------------------------------------------------------------

struct Timer2 { id: i64, f: V, args: i32, every: f64, next: f64, once: bool, tm: i32, dead: bool }
var timers2: Timer2[>..];
var timer2_ids = 0;
fn add_timer2(f: V, args: i64, every0: f64, once: bool, tm: i64) -> i64 {
    timer2_ids++;
    let every = max(if is_nan(every0) { 0.0 } else { every0 }, if tm >= 0 { 0.0 } else { 10.0 });
    timers2.push(Timer2 { timer2_ids, f, args as! i32, every, now_ms + every, once, tm as! i32, false });
    timer2_ids
}
fn run_timers2() {
    if timers2.len == 0 { return; }
    var left = 0;
    loop {
        var best = -1;
        for t, i in timers2 { if !t.dead && t.next <= now_ms && (best < 0 || t.next < timers2[best].next) { best = i; } }
        if best < 0 || left > 200 { break; }
        left++;
        let t = timers2[best];
        timers2[best].next = t.next + max(1.0, t.every);
        if t.next + 10.0 * t.every < now_ms { timers2[best].next = now_ms + max(1.0, t.every); }
        if t.once { timers2[best].dead = true; }
        script_start = clock() * 1000.0;
        halted = false;
        if t.tm >= 0 { let r = call_v(slot_named(t.tm, "_onUpdateClosure"), nul(), R.len, 0); if !thrown && to_b2(r) { for i in timers2.len { if timers2[i].tm == t.tm { timers2[i].dead = true; } } } }
        else { fn_apply(t.f, nul(), otag(t.args)); }
        report_error();
    }
    retain(timers2) { !it.dead };
}
// Calls a method whatever its namespace.
recursive fn call_ns(v: V, name: const u8[:], b: i64, n: i64) -> V { var q = Q { at(name), 0, 0, 0, false, false, hole() }; call_q(v, q, b, n) }

// ---- JSON -------------------------------------------------------------------------------------------------------------------

var js_p = 0; var js_bad = false;
fn js_ws(t: const u8[:]) { while js_p < t.len && (t[js_p] == ' ' || t[js_p] >= 9 && t[js_p] <= 13 && t[js_p] != 11 && t[js_p] != 12) { js_p++; } }
recursive fn json_parse(s: i64, f: V) -> V {
    js_p = 0; js_bad = false;
    let v = js_value(s, f, 0);
    if thrown { return un(); }
    if !js_bad { js_ws(txt(s)); if js_p < txt(s).len { js_bad = true; } }
    if js_bad { return err0(ER_SYNTAX, 1132); }
    if f.t == OBJ { return js_revive(f, st(a_empty), v); }
    v
}
recursive fn js_revive(f: V, k: V, v: V) -> V { let b = R.len; R.push(k); R.push(v); let p = js_p; let r = call_v(f, nul(), b, 2); js_p = p; R.resize(b); r }
fn js_string(s: i64) -> i32 {
    var o: u8[>..] = [];
    let t = txt(s);
    js_p++;
    loop {
        if js_p >= t.len { js_bad = true; return a_empty; }
        let c = t[js_p];
        if c == '"' { js_p++; break; }
        if c < 32 { js_bad = true; return a_empty; }
        if c == '\\' {
            js_p++;
            if js_p >= t.len { js_bad = true; return a_empty; }
            match t[js_p] {
                'n' => { o.push('\n'); }, 't' => { o.push('\t'); }, 'r' => { o.push('\r'); }, 'b' => { o.push(8); }, 'f' => { o.push(12); }, '"' => { o.push('"'); }, '\\' => { o.push('\\'); }, '/' => { o.push('/'); },
                'u' => { let a = hex2(t, js_p + 1); let b = hex2(t, js_p + 3); if a < 0 || b < 0 { js_bad = true; return a_empty; } put_unit(o, a << 8 | b); js_p += 4; },
                _ => { js_bad = true; return a_empty; },
            }
            js_p++;
            continue;
        }
        o.push(c);
        js_p++;
    }
    mk(o)
}
recursive fn js_value(s: i64, f: V, d: i64) -> V {
    if d > 500 { js_bad = true; return un(); }
    js_ws(txt(s));
    if js_p >= txt(s).len { js_bad = true; return un(); }
    let c = txt(s)[js_p];
    if c == '"' { return st(js_string(s)); }
    if c == '{' {
        js_p++;
        let o = new_plain();
        js_ws(txt(s));
        if js_p < txt(s).len && txt(s)[js_p] == '}' { js_p++; return otag(o); }
        loop {
            js_ws(txt(s));
            if js_p >= txt(s).len || txt(s)[js_p] != '"' { js_bad = true; return un(); }
            let k = js_string(s);
            js_ws(txt(s));
            if js_bad || js_p >= txt(s).len || txt(s)[js_p] != ':' { js_bad = true; return un(); }
            js_p++;
            var v = js_value(s, f, d + 1);
            if js_bad || thrown { return un(); }
            if f.t == OBJ { v = js_revive(f, st(k), v); if thrown { return un(); } }
            if v.t == UND { ddel(o, atom(k)); } else { dset(o, atom(k), v); }
            js_ws(txt(s));
            if js_p >= txt(s).len { js_bad = true; return un(); }
            let e = txt(s)[js_p];
            js_p++;
            if e == '}' { break; }
            if e != ',' { js_bad = true; return un(); }
        }
        return otag(o);
    }
    if c == '[' {
        js_p++;
        let o = new_arr();
        js_ws(txt(s));
        if js_p < txt(s).len && txt(s)[js_p] == ']' { js_p++; return otag(o); }
        loop {
            var v = js_value(s, f, d + 1);
            if js_bad || thrown { return un(); }
            if f.t == OBJ { v = js_revive(f, ival(arr_len(o)), v); if thrown { return un(); } }
            arr_push(o, v);
            js_ws(txt(s));
            if js_p >= txt(s).len { js_bad = true; return un(); }
            let e = txt(s)[js_p];
            js_p++;
            if e == ']' { break; }
            if e != ',' { js_bad = true; return un(); }
        }
        return otag(o);
    }
    let t = txt(s)[js_p..];
    if starts_with(t, "true") { js_p += 4; return boo(true); }
    if starts_with(t, "false") { js_p += 5; return boo(false); }
    if starts_with(t, "null") { js_p += 4; return nul(); }
    var i = 0;
    if i < t.len && t[i] == '-' { i++; }
    let d0 = i;
    while i < t.len && ascii::is_digit(t[i]) { i++; }
    if i == d0 || i - d0 > 1 && t[d0] == '0' { js_bad = true; return un(); }
    if i < t.len && t[i] == '.' { i++; let k = i; while i < t.len && ascii::is_digit(t[i]) { i++; } if i == k { js_bad = true; return un(); } }
    if i < t.len && (t[i] == 'e' || t[i] == 'E') { i++; if i < t.len && (t[i] == '-' || t[i] == '+') { i++; } let k = i; while i < t.len && ascii::is_digit(t[i]) { i++; } if i == k { js_bad = true; return un(); } }
    js_p += i;
    let x, ok = parse_flt(t[..i]);
    if x == trunc(x) && abs(x) < 2147483648.0 && x != 0.0 { ival(x as i64) } else if x == 0.0 && t[0] != '-' { ival(0) } else { num(x) }
}
fn json_quote(o: u8[>..<]&, t: const u8[:]) {
    o.push('"');
    for c in t {
        match c { '"' => { o.append("\\\""); }, '\\' => { o.append("\\\\"); }, '\n' => { o.append("\\n"); }, '\r' => { o.append("\\r"); }, '\t' => { o.append("\\t"); }, 8 => { o.append("\\b"); }, 12 => { o.append("\\f"); },
            _ => { if c < 32 { o.append("\\u00"); format_int(o, c, 16, 2, '0'); } else { o.push(c); } } }
    }
    o.push('"');
}
struct Js { f: V, list: i32, ind: i32 }
var js_stack: i32[>..<];
recursive fn json_text(v: V, rep: V, space: V) -> V {
    var j = Js { un(), -1, -1 };
    if rep.t != NUL {
        if rep.t != OBJ { return err0(ER_TYPE, 1131); }
        if obs[rep.i].kind == O_FUNC { j.f = rep; } else if obs[rep.i].kind == O_ARRAY { j.list = rep.i; } else { return err0(ER_TYPE, 1131); }
    }
    if space.t == STR { if S[space.i].len > 0 { j.ind = ssub(space.i, 0, min(10, slen(space.i))); } }
    else if space.t == INT || space.t == NUM { let k = clamp(num_of(space), 0.0, 10.0) as i64; if k > 0 { j.ind = mk("          "[..k]); } }
    let k = tb.len; let j0 = js_stack.len;
    let x = js_map(j, st(a_empty), v);
    if !thrown { js_write(j, x, 0, j0); }
    js_stack.resize(j0, 0);
    if thrown { tb.resize(k, 0); return un(); }
    tb_take(k)
}
recursive fn js_map(j: Js, k: V, v0: V) -> V {
    var v = v0;
    if v.t == OBJ { var q = q_pub(at("toJSON")); if has_in(v, q) { let b = R.len; R.push(st(to_s2(k))); v = call_q(v, q, b, 1); R.resize(b); if thrown { return un(); } } }
    if j.f.t == OBJ { let b = R.len; R.push(st(to_s2(k))); R.push(v); v = call_v(j.f, nul(), b, 2); R.resize(b); }
    v
}
fn js_nl(j: Js, d: i64) { if j.ind >= 0 { tb.push('\n'); for i in d { tb.append(txt(j.ind)); } } }
recursive fn js_member(j: Js, k: V, v: V, d: i64, first: bool&, j0: i64) {
    let x = js_map(j, k, v);
    if thrown || x.t == UND || x.t == OBJ && obs[x.i].kind == O_FUNC { return; }
    if !first { tb.push(','); }
    first = false;
    js_nl(j, d + 1);
    let s = to_s2(k);
    json_quote(tb, txt(s));
    tb.push(':');
    if j.ind >= 0 { tb.push(' '); }
    js_write(j, x, d + 1, j0);
}
recursive fn js_write(j: Js, v: V, d: i64, j0: i64) {
    match v.t {
        BOO => { tb.append(if v.i != 0 { "true" } else { "false" }); return; }, STR => { json_quote(tb, txt(v.i)); return; },
        INT => { format_int(tb, v.i); return; }, NUM => { if is_finite(v.n) { num_text2(tb, v.n); } else { tb.append("null"); } return; }, OBJ => {}, _ => { tb.append("null"); return; },
    }
    let p = v.i as i64;
    for q in js_stack[j0..] { if q == p { err0(ER_TYPE, 1129); return; } }
    if obs[p].kind == O_FUNC { tb.append("null"); return; }
    js_stack.push(p as! i32);
    if obs[p].kind == O_ARRAY || obs[p].kind == O_VECTOR {
        let n = item_count(p);
        tb.push('[');
        for i in n { if i > 0 { tb.push(','); } js_nl(j, d + 1); let x = js_map(j, ival(i), item_at(p, i)); if thrown { return; } js_write(j, x, d + 1, j0); if thrown { return; } }
        if n > 0 { js_nl(j, d); }
        tb.push(']');
    } else {
        tb.push('{');
        var first = true;
        if j.list >= 0 {
            for i in arr_len(j.list) { let k = to_s2(arr_val(j.list, i)); var q = q_pub(atom(k)); let x = get_q(v, q); if thrown { return; } js_member(j, st(k), x, d, first, j0); if thrown { return; } }
        } else {
            let l0 = il.len;
            public_names(obs[p].ty, il);
            let l1 = il.len;
            for z in l0..l1 { let nm = il[z]; var q = q_pub(nm); let e = ent_of(obs[p].ty, q); if e.kind == EK_VIRT && e.get < 0 { continue; } let x = get_q(v, q); if thrown { return; } js_member(j, st(nm), x, d, first, j0); if thrown { return; } }
            il_drop(l0);
            var i = next_enum(p, 0);
            while i != 0 { let k = enum_name(p, i); let x = enum_value(p, i); if thrown { return; } js_member(j, k, x, d, first, j0); if thrown { return; } i = next_enum(p, i); if thrown { return; } }
        }
        if !first { js_nl(j, d); }
        tb.push('}');
    }
    js_stack.pop_n(1);
}
fn public_names(t: i64, names: i32[>..<]&) {    // readable public variables and accessors, the parent's first
    let n0 = names.len;
    var chain: i32[>..] = [];
    var c = t;
    while c >= 0 { chain.push(c as! i32); c = tys[c].sup; }
    var i = chain.len - 1;
    while i >= 0 {
        let q = chain[i];
        for k in tys[q].ntr { let r = trs[tys[q].tr0 + k]; if r.ns == NS_PUB && (r.kind == T_SLOT || r.kind == T_CONST || r.kind == T_GET) && !contains(names[n0..], r.name) { names.push(r.name); } }
        i--;
    }
}

// ---- describeType ---------------------------------------------------------------------------------------------------------------

fn put_s(o: i64, name: const u8[:], v: const u8[:]) { pub_set(o, name, sval(v)); }
fn mn_name(mn: i64) -> V { if mn <= 0 { return sval("*"); } let m = mns[mn]; if m.base >= 0 { let t = mn_type(mn, cur_dom); if t != T_NONE { let s = ty_text(t, "::"); return sval(s); } } var q = q_of(mn); if q.one < 0 && q.sn > 0 { q.one = NS_PUB; let d = find_def(caller_dom(), q.name, -1, q.s0, q.sn); if d >= 0 { q.one = defs2[d].ns; } } let s = mn_text(q, "::"); sval(s) }
fn meta_array(t: i64) -> i64 {
    let a = new_arr();
    if t < 0 { return a; }
    for i in trs[t].nmeta {
        let q = metas[tr_metas[trs[t].meta + i]];
        if q.name < 0 || starts_with(txt(q.name), "Ruffle") { continue; }
        let o = new_plain();
        pub_set(o, "name", st(q.name));
        let vals = new_arr();
        for j in q.n { let e = new_plain(); let kk = meta_kv[q.kv + j * 2]; let vv = meta_kv[q.kv + j * 2 + 1]; pub_set(e, "key", if kk >= 0 { st(kk) } else { st(a_empty) }); pub_set(e, "value", if vv >= 0 { st(vv) } else { st(a_empty) }); arr_push(vals, otag(e)); }
        pub_set(o, "value", otag(vals));
        arr_push(a, otag(o));
    }
    a
}
fn param_array(m: i64) -> i64 {
    let a = new_arr();
    for i in mets[m].npar { let o = new_plain(); pub_set(o, "type", mn_name(mpar[mets[m].par + i].ty)); pub_set(o, "optional", boo(i >= mets[m].npar - mets[m].nopt)); arr_push(a, otag(o)); }
    a
}
fn in_ifaces(t: i64, ns: i64, name: i64) -> bool { for i in tys[t].nall { var k = own_trait(alltab[tys[t].all0 + i], name); while k >= 0 { if trs[k].ns == ns { return true; } k = trs[k].next; } } false }
recursive fn describe_type(v: V, fl: i64) -> V {
    var t = if v.t == OBJ { obs[v.i].ty as i64 } else if v.t == INT || v.t == NUM && v.n == trunc(v.n) && abs(v.n) < 2147483648.0 { t_int as i64 } else { vty(v) };
    let is_cls = v.t == OBJ && obs[v.i].kind == O_CLASS;
    if fl & 512 != 0 { if !tys[t].is_static { return nul(); } t = tys[t].pair; }
    link_ty(t);
    let o = new_plain();
    if v.t <= NUL { put_s(o, "name", if v.t == UND { "void" } else { "null" }); }
    else { let nm = ty_text(if tys[t].is_static { tys[t].pair as i64 } else { t }, "::"); put_s(o, "name", nm); }
    pub_set(o, "isDynamic", boo(tys[t].flags & TF_SEALED == 0));
    pub_set(o, "isFinal", boo(tys[t].flags & TF_FINAL != 0 || tys[t].is_static));
    pub_set(o, "isStatic", boo(is_cls));
    let tr = new_plain();
    pub_set(o, "traits", otag(tr));
    let bases = new_arr(); let ifs = new_arr(); let vars = new_arr(); let accs = new_arr(); let mts = new_arr();
    pub_set(tr, "bases", if fl & 2 != 0 { otag(bases) } else { nul() }); pub_set(tr, "interfaces", if fl & 4 != 0 { otag(ifs) } else { nul() });
    pub_set(tr, "variables", if fl & 8 != 0 { otag(vars) } else { nul() }); pub_set(tr, "accessors", if fl & 16 != 0 { otag(accs) } else { nul() }); pub_set(tr, "methods", if fl & 32 != 0 { otag(mts) } else { nul() });
    pub_set(tr, "constructor", nul()); pub_set(tr, "metadata", if fl & 64 != 0 { otag(new_arr()) } else { nul() });
    if v.t <= NUL { return otag(o); }
    var s = tys[t].sup as i64;
    while s >= 0 { let x = ty_text(s, "::"); arr_push(bases, sval(x)); s = tys[s].sup; }
    for i in tys[t].nall { let x = ty_text(alltab[tys[t].all0 + i], "::"); arr_push(ifs, sval(x)); }
    // From the class at hand upwards, each name once.
    var seen: i64[>..] = [];
    var c = t;
    while c >= 0 {
        for i in tys[c].ntr {
            let k = tys[c].tr0 + i;
            let r = trs[k];
            if nst[r.ns].kind != N_PUBLIC || is_hidden(r.ns) { continue; }
            let id = (r.name as i64) << 24 | r.ns;
            if contains(seen, id) { continue; }
            seen.push(id);
            let uri = nst[r.ns].uri;
            if fl & 1 != 0 && S[uri].len > 0 && (c != t || uri_in_parents(tys[t].sup, r.ns)) { continue; }
            var q = Q { r.name, r.ns, 0, 0, false, false, hole() };
            let e = ent_of(t, q);
            let x = new_plain();
            pub_set(x, "name", st(r.name)); pub_set(x, "uri", if S[uri].len > 0 { st(uri) } else { nul() });
            pub_set(x, "metadata", if fl & 64 != 0 { otag(meta_array(k)) } else { nul() });
            if r.kind == T_SLOT || r.kind == T_CONST || r.kind == T_CLASS || r.kind == T_FUNC {
                pub_set(x, "type", if r.ty > 0 { mn_name(r.ty) } else { sval("*") }); put_s(x, "access", if r.kind == T_SLOT { "readwrite" } else { "readonly" });
                arr_push(vars, otag(x));
            } else if r.kind == T_METHOD {
                if in_ifaces(c, r.ns, r.name) { continue; }
                if fl & 1024 != 0 && c == t_object { continue; }
                pub_set(x, "returnType", mn_name(mets[r.m].ret));
                let d = ty_text(if tys[c].is_static { tys[c].pair as i64 } else { c }, "::"); put_s(x, "declaredBy", d);
                pub_set(x, "parameters", otag(param_array(r.m)));
                arr_push(mts, otag(x));
            } else {
                let dc = if e.get >= 0 { e.gown } else { e.sown };
                if in_ifaces(dc, r.ns, r.name) { continue; }
                put_s(x, "access", if e.get >= 0 && e.set >= 0 { "readwrite" } else if e.get >= 0 { "readonly" } else { "writeonly" });
                pub_set(x, "type", if e.get >= 0 { mn_name(mets[e.get].ret) } else { mn_name(mpar[mets[e.set].par].ty) });
                let d = ty_text(if tys[dc].is_static { tys[dc].pair as i64 } else { dc as i64 }, "::"); put_s(x, "declaredBy", d);
                let ma = meta_array(if e.get >= 0 { mets[e.get].tname as i64 } else { -1 });
                if e.set >= 0 { let mb = meta_array(mets[e.set].tname); for j in arr_len(mb) { arr_push(ma, arr_val(mb, j)); } }
                pub_set(x, "metadata", if fl & 64 != 0 && arr_len(ma) > 0 { otag(ma) } else { nul() });
                arr_push(accs, otag(x));
            }
        }
        c = tys[c].sup;
    }
    if fl & 128 != 0 && !tys[t].is_static && tys[t].init >= 0 && mets[tys[t].init].npar > 0 { pub_set(tr, "constructor", otag(param_array(tys[t].init))); }
    otag(o)
}
fn uri_in_parents(s0: i64, ns: i64) -> bool { var s = s0; while s >= 0 { for i in tys[s].ntr { let r = trs[tys[s].tr0 + i]; if r.ns == ns && r.kind == T_METHOD { return true; } } s = tys[s].sup; } false }
