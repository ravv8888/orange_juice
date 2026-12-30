// What is left of the ActionScript 3 library.
import std;
import vm;
import display;
import avm2;
import nat_core;
import stage2;
import disp2;
import e4x;
import text2;
import bmp2;
import geom3;
import gc2;
import shade2;
import dialog;
fn bind_rest() { bind_xml(); bind_enum<NatText>(6, nat_text); bind_enum<NatBmp>(7, nat_bmp); bind_enum<NatGeom>(8, nat_geom); bind_enum<NatShade>(10, nat_shade); bind_enum<NatDialog>(11, nat_dialog); }
recursive fn native_rest(m: i64, k: i64, this: V, b: i64, n: i64, me: i64) -> V {
    match m { 5 => native_xml(k, this, b, n), 6 => native_text(k, this, b, n), 7 => native_bmp(k, this, b, n), 8 => native_geom(k, this, b, n), 9 => native_bag(k, this, b, me), 10 => native_shade(k, this, b, n), 11 => native_dialog(k, this, b), _ => un() }
}
fn alloc_rest(o: i64, t: i64, k: i64) { if k == O_MATRIX3D { m4s.push(ident4()); obs[o].a = (m4s.len - 1) as! i32; return; } if k == O_XML { obs[o].a = new_xt(X_TEXT, a_empty, -1) as! i32; } else if k == O_XMLLIST { obs[o].a = new_al(0, un()) as! i32; obs[o].b = -1; obs[o].c = -1; } else { alloc_text(o, t, k); } }
