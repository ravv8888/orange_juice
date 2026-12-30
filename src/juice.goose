// The start window of Orange Juice: a glass that waits for a file and fills up
// while the movie loads. The glass is drawn by the graphics card, the words
// under it here.
import std;
import os;
import gfx from "aardappel/goose_gfx@v5";
import swf;
import raster;
import strings;
import edit;
import player;

const JUICE = embed_shader("frag", """
        layout(location = 0) in vec2 uv;
        layout(location = 0) out vec4 result;
        layout(set = 2, binding = 0) uniform sampler2D words;
        layout(set = 3, binding = 0) uniform Look {
            vec4 a;                 // width, height, seconds, how full
            vec4 b;                 // dark, a file hovers, pouring, pixels per point
        };

        float trapezoid(vec2 p, float lo, float hi, float h) {
            vec2 k1 = vec2(hi, h), k2 = vec2(hi - lo, 2.0 * h);
            p.x = abs(p.x);
            vec2 ca = vec2(p.x - min(p.x, p.y < 0.0 ? lo : hi), abs(p.y) - h);
            vec2 cb = p - k1 + k2 * clamp(dot(k1 - p, k2) / dot(k2, k2), 0.0, 1.0);
            float s = cb.x < 0.0 && ca.y < 0.0 ? -1.0 : 1.0;
            return s * sqrt(min(dot(ca, ca), dot(cb, cb)));
        }
        vec2 segment(vec2 p, vec2 a, vec2 b) {  // distance, and how far along
            float t = clamp(dot(p - a, b - a) / dot(b - a, b - a), 0.0, 1.0);
            return vec2(length(p - a - (b - a) * t), t * length(b - a));
        }
        float hash(float n) { return fract(sin(n * 127.1) * 43758.5453); }
        float aa;
        float cover(float d) { return clamp(0.5 - d / aa, 0.0, 1.0); }
        void over(inout vec3 c, vec3 k, float m) { c = mix(c, k, clamp(m, 0.0, 1.0)); }

        void straw(inout vec3 c, vec2 p, float m) {
            vec2 a = vec2(-0.20, -0.60), k = vec2(0.27, 1.02), e = vec2(0.60, 1.17);
            vec2 s = segment(p, a, k), t = segment(p, k, e);
            float d = min(s.x, t.x) - 0.040;
            float along = s.x < t.x ? s.y : t.y + length(k - a);
            vec2 dir = normalize(s.x < t.x ? k - a : e - k);
            vec2 from = s.x < t.x ? p - a : p - k;
            float side = dot(from, vec2(dir.y, -dir.x)) / 0.040;
            float w = abs(fract((along + side * 0.022) / 0.13) - 0.5) * 0.13;
            vec3 col = mix(vec3(0.98, 0.98, 0.97), vec3(0.90, 0.16, 0.20), cover(w - 0.0325));
            col *= 1.0 - 0.28 * smoothstep(0.1, 1.0, side) - 0.06 * smoothstep(-0.4, -1.0, side);
            over(c, col, cover(d) * m);
        }
        void slice(inout vec3 c, vec2 p, float t) {
            vec2 o = vec2(-0.50, 0.76);
            vec2 q = p - o;
            float sway = 0.05 * sin(t * 0.9);
            q = mat2(cos(sway), sin(sway), -sin(sway), cos(sway)) * q;
            float r = length(q);
            // It sits on the rim: a slot from the middle down.
            float slot = max(abs(p.x + 0.533 - (p.y - 0.75) * -0.093) - 0.026, p.y - 0.757);
            float cut = 1.0 - cover(slot);
            float m = cover(r - 0.33) * cut;
            vec3 col = vec3(0.98, 0.50, 0.06);
            col = mix(col, vec3(1.0, 0.92, 0.74), cover(r - 0.297));
            float w = 6.2831853 / 9.0;
            float an = mod(atan(q.y, q.x) + 0.2, w) - w * 0.5;
            vec2 f = r * vec2(cos(an), abs(sin(an)));
            // A wedge with round corners.
            float g = max(r - 0.252, dot(f - vec2(0.062, 0.0), vec2(-sin(w * 0.5), cos(w * 0.5))));
            float grain = 0.5 + 0.5 * sin(an * 46.0 + sin(r * 38.0) * 1.3);
            vec3 pulp = mix(vec3(1.0, 0.56, 0.08), vec3(1.0, 0.71, 0.22), 0.25 + 0.45 * grain * smoothstep(0.05, 0.2, r));
            col = mix(col, pulp, clamp(0.5 - (g - 0.002) / max(aa, 0.012), 0.0, 1.0));
            over(c, vec3(0.45, 0.22, 0.0), 0.16 * cut * (1.0 - smoothstep(0.0, 0.05, r - 0.33)) * smoothstep(-0.04, 0.01, r - 0.33));
            over(c, col, m);
        }

        void main() {
            vec2 size = a.xy, px = uv * size;
            float t = a.z, full = a.w, dark = b.x, near = b.y, pour = b.z, den = b.w;
            vec3 back = mix(vec3(1.0), vec3(0.0), dark);
            vec3 c = back;
            float unit = min(size.x / 2.1, size.y / 3.0) * (1.0 + 0.04 * near);
            aa = 1.4 / unit;
            vec2 p = (px - vec2(size.x * 0.5, size.y * 0.47)) / unit;
            p.y = -p.y;

            // A dashed frame says where a file may land.
            vec2 h = size * 0.5 - 16.0 * den;
            vec2 q = px - size * 0.5;
            vec2 e = abs(q) - h + 20.0 * den;
            float frame = abs(length(max(e, 0.0)) + min(max(e.x, e.y), 0.0) - 20.0 * den) - (1.0 + 0.6 * near) * den;
            float along = q.x + (q.x * q.y < 0.0 ? q.y : -q.y) + near * t * 26.0 * den;
            float dash = smoothstep(0.0, 1.2, (4.5 * den - abs(mod(along, 16.0 * den) - 8.0 * den)));
            over(c, mix(mix(vec3(0.72), vec3(0.36), dark), vec3(1.0, 0.56, 0.06), near), clamp(0.5 - frame, 0.0, 1.0) * dash * (1.0 - min(pour + full * 4.0, 1.0)));

            // What it stands on.
            float ground = length((p - vec2(0.0, -0.775)) / vec2(0.62, 0.055));
            over(c, mix(vec3(0.0), vec3(1.0, 0.62, 0.15), dark), (1.0 - smoothstep(0.25, 1.0, ground)) * mix(0.17, 0.05 + 0.17 * full, dark));

            float outer = trapezoid(p, 0.35, 0.49, 0.70) - 0.05;
            float inner = max(outer + 0.042, -0.655 - p.y);
            // Round the inside's bottom corners.
            vec2 ic = vec2(abs(p.x) - (0.395 - 0.042 + (p.y + 0.75) * 0.0933 - 0.07), -0.585 - p.y);
            if (ic.x > 0.0 && ic.y > 0.0) inner = max(inner, length(ic) - 0.07);

            float some = smoothstep(0.0, 0.05, full);
            float amp = some * (0.014 + 0.020 * pour);
            float level = mix(-0.67, 0.50, full);
            float edge = p.x * p.x * 0.05;           // it climbs the wall a little
            float h1 = level + edge + amp * (sin(p.x * 6.5 + t * 2.7) + 0.5 * sin(p.x * 12.0 - t * 3.9 + 1.0) + 0.25 * sin(p.x * 21.0 + t * 6.1));
            float h2 = level + edge + 0.012 * some + amp * (sin(p.x * 5.5 - t * 2.1 + 2.0) + 0.5 * sin(p.x * 10.0 + t * 3.1));

            over(c, mix(vec3(0.66, 0.82, 0.92), vec3(0.75, 0.88, 1.0), dark), cover(outer) * mix(0.16, 0.09, dark));

            // The stream, behind the straw.
            float jet = abs(p.x - 0.03 - 0.006 * sin(p.y * 9.0 + t * 11.0)) - 0.026 * smoothstep(0.0, 0.5, pour) * (1.0 + 0.18 * sin(p.y * 17.0 + t * 15.0));
            float falling = smoothstep(-0.02, 0.02, pour) * step(h1 - 0.03, p.y);
            float reach = 1.9 - pour * 6.0;          // it comes down from the top
            over(c, mix(vec3(1.0, 0.62, 0.10), vec3(1.0, 0.80, 0.34), smoothstep(0.3, -0.6, (p.x - 0.03) / 0.026)), cover(jet) * falling * step(reach, p.y) * step(0.001, pour));

            straw(c, p, 1.0);

            // The juice.
            float in_glass = cover(inner);
            float wet2 = in_glass * cover(p.y - h2) * some;
            float wet = in_glass * cover(p.y - h1) * some;
            over(c, vec3(1.0, 0.79, 0.34), wet2 * 0.92);
            float depth = clamp((h1 - p.y) / 1.2, 0.0, 1.0);
            vec3 juice = mix(vec3(1.0, 0.68, 0.14), vec3(0.98, 0.47, 0.03), depth);
            juice *= 1.0 - 0.13 * smoothstep(-0.16, 0.0, inner);
            vec3 seen = c;
            straw(seen, p + vec2(0.024, 0.0), 1.0);  // bent by the juice
            over(c, mix(seen, juice, 0.86), wet);
            over(c, vec3(1.0, 0.90, 0.58), wet * (1.0 - smoothstep(0.0, 0.022, h1 - p.y)) * 0.85);
            for (int i = 0; i < 16; i++) {
                float n = float(i);
                float life = fract(hash(n) + t * (0.07 + 0.10 * hash(n + 9.0)) * (1.0 + pour));
                vec2 at = vec2((hash(n + 3.0) - 0.5) * 0.74 + 0.012 * sin(t * 2.0 + n), mix(-0.62, level - 0.02, life));
                float r = 0.008 + 0.014 * hash(n + 5.0);
                float d = length(p - at);
                over(c, vec3(1.0, 0.93, 0.70), wet * some * (0.55 * cover(abs(d - r) - 0.0022) + 0.16 * cover(d - r)) * smoothstep(0.0, 0.1, life));
            }

            // The glass itself.
            vec3 rim = mix(vec3(0.42, 0.56, 0.66), vec3(0.86, 0.93, 1.0), dark);
            float wall = cover(outer) * (1.0 - in_glass);
            over(c, rim, wall * mix(0.34, 0.30, dark));
            over(c, rim, cover(abs(outer) - 0.005) * mix(0.75, 0.70, dark));
            float shine = segment(p, vec2(-0.315, -0.46), vec2(-0.365, 0.24)).x - 0.020;
            over(c, vec3(1.0), cover(shine) * 0.42);
            over(c, vec3(1.0), cover(segment(p, vec2(0.345, -0.40), vec2(0.415, 0.42)).x - 0.007) * 0.35);

            slice(c, p, t);

            vec4 w = texture(words, uv);
            c = c * (1.0 - w.a) + w.rgb;
            result = vec4(c, 1.0);
        }
        """);

struct Look { a: float4, b: float4 }

var words = gfx::Texture { 0 };
var words_w = 0; var words_h = 0;
var words_now: u8[>..] = [];                   // what is written in it: both lines and the colours

fn line_width(s: const u8[:], size: f64) -> f64 {
    let k = size / fonts[device_font].em;
    var w = 0.0; var i = 0;
    while i < s.len { let c, n = decode_utf8(s[i..]); i += max(1, n); let g = find_glyph(device_font, c); if g >= 0 { w += glyphs[g].adv as f64 * k; } }
    w
}
fn write_line(s: const u8[:], mid: f64, y: f64, size: f64, color: u32) {
    let k = size / fonts[device_font].em;
    var x = mid - line_width(s, size) / 2.0; var i = 0;
    while i < s.len {
        let c, n = decode_utf8(s[i..]);
        i += max(1, n);
        let g = find_glyph(device_font, c);
        if g < 0 { continue; }
        glyph_segs(g);
        if glyphs[g].n > 0 {
            path_begin();
            path_segs(glyphs[g].seg, glyphs[g].n, -1, 0.0, Mat { a: k, b: 0.0, c: 0.0, d: k, tx: x, ty: y });
            let f = solid(color);
            paint(rasterize(), false, f, f, 0.0, Mat {}, Cx {}, false);
        }
        x += glyphs[g].adv as f64 * k;
    }
}
// The longest beginning of s that fits, with dots if it is cut.
fn fit_line(s: const u8[:], size: f64, room: f64) -> u8[>..] {
    var o: u8[>..] = [];
    o.append(s);
    while o.len > 0 && line_width(o, size) > room {
        if o.len > 3 && ends_with(o, "…") { o.resize(o.len - 3, 0); }
        while o.len > 0 && o[o.len - 1] & 0xC0 == 0x80 { o.pop(); }
        if o.len > 0 { o.pop(); }
        if o.len == 0 { break; }
        o.append("…");
    }
    o
}
fn draw_words(big: const u8[:], small: const u8[:], night: bool, w: i64, h: i64) {
    let key = str(big, "\n", small, "\n", night);
    if words.id != 0 && words_w == w && words_h == h && words_now[..] == key[..] { return; }
    words_now.clear(); words_now.append(key);
    fb_top = 0;
    let s = push_surf(w, h);
    for i in w * h { fb[s.off + i] = 0; }
    set_target(s);
    mask_at = -1;
    let d = gfx::pixel_density() as f64;
    let room = w - 56.0 * d;
    let k = clamp(min(w / 480.0, h / 600.0), 0.6 * d, 1.6 * d);
    let one = fit_line(big, 21.0 * k, room); let two = fit_line(small, 14.0 * k, room);
    write_line(one, w / 2.0, h * 0.855, 21.0 * k, if night { 0xFFF2F2F2 } else { 0xFF262626 });
    write_line(two, w / 2.0, h * 0.855 + 27.0 * k, 14.0 * k, if night { 0xFFA0A0A0 } else { 0xFF6E6E6E });
    if words.id == 0 || words_w != w || words_h != h {
        if words.id != 0 { gfx::release(words); }
        words = gfx::texture2d(w, h, gfx::BGRA8, gfx::SAMPLED);
        words_w = w; words_h = h;
    }
    gfx::update_texture(words, bytes_of(fb[s.off..s.off + w * h]));
}

var glass = gfx::Pipeline { 0 };
var words_sampler = gfx::Sampler { 0 };
var near = 0.0;                                // eased: a file hovers
fn draw_glass(full: f64, pour: f64, big: const u8[:], small: const u8[:], night: bool) {
    let size = gfx::screen_size();
    let w = size.x as i64; let h = size.y as i64;
    if w < 1 || h < 1 { return; }
    draw_words(big, small, night, w, h);
    if glass.id == 0 { glass = gfx::pipeline(COVER, JUICE); words_sampler = gfx::sampler(gfx::NEAREST, gfx::CLAMP); }
    let dt = min(gfx::delta_time(), 0.1);
    near += ((if hover() { 1.0 } else { 0.0 }) - near) * min(1.0, dt * 12.0);
    if gfx::begin_pass(gfx::screen(), gfx::Texture { 0 }, float4 { 0.0, 0.0, 0.0, 1.0 }) {
        gfx::bind(glass);
        gfx::bind_texture(gfx::FRAGMENT, 0, words, words_sampler);
        gfx::uniforms(gfx::FRAGMENT, 0, Look {
            float4 { w as f32, h as f32, gfx::time() as f32, full as f32 },
            float4 { if night { 1.0 } else { 0.0 }, near as f32, pour as f32, max(0.5, gfx::pixel_density()) } });
        gfx::draw(3);
        gfx::end_pass();
    }
}
