// Writing PNG files, with stored (uncompressed) blocks.
import std;
import os;
import raster;

fn crc(b: const u8[:], c0: u32) -> u32 {
    var c = c0;
    for x in b { c ^= x; for k in 8 { c = if c & 1 != 0 { 0xEDB88320 ^ c >> 1 } else { c >> 1 }; } }
    c
}
fn chunk(o: u8[>..]&, kind: const u8[:], b: const u8[:]) {
    fn w32(o: u8[>..]&, n: i64) { for s in [24, 16, 8, 0] { o.push((n >> s) as! u8); } }
    w32(o, b.len);
    let at_ = o.len;
    o.append(kind);
    o.append(b);
    w32(o, crc(o[at_..], 0xFFFFFFFF) ^ 0xFFFFFFFF);
}
fn wrap_png(o: u8[>..]&, z: const u8[:], w: i64, h: i64, kind: u8) {
    o.append([0x89, 'P', 'N', 'G', 13, 10, 26, 10]);
    var t: u8[>..] = [];
    for n in [w, h] { for k in [24, 16, 8, 0] { t.push((n >> k) as! u8); } }
    t.append([8, kind, 0, 0, 0]);
    chunk(o, "IHDR", t);
    chunk(o, "IDAT", z);
    chunk(o, "IEND", "");
}
fn write_png(path: const u8[:], s: Surf) -> bool {
    var raw_: u8[>..] = [];
    for y in s.h { raw_.push(0); for x in s.w { let c = fb[s.off + y * s.w + x]; raw_.push((c >> 16) as! u8); raw_.push((c >> 8) as! u8); raw_.push(c as! u8); } }
    var z: u8[>..] = [0x78, 1];
    var p = 0;
    while p < raw_.len {
        let n = min(65535, raw_.len - p);
        z.push(if p + n == raw_.len { 1 } else { 0 });
        z.push(n as! u8); z.push((n >> 8) as! u8); z.push(~(n as! u8)); z.push(~((n >> 8) as! u8));
        z.append(raw_[p..p + n]);
        p += n;
    }
    var a: u32 = 1; var b: u32 = 0;
    for x in raw_ { a = (a + x) % 65521; b = (b + a) % 65521; }
    for k in [8, 0] { z.push((b >> k) as! u8); }
    for k in [8, 0] { z.push((a >> k) as! u8); }
    var o: u8[>..] = [];
    wrap_png(o, z, s.w, s.h, 2);
    write_file(path, o)
}
