// Sunset Paradise — shader MSL, identique à la version macOS
// (main.swift), à un seul détail près : `touchActive` remplace `pad`
// et coupe la loupe quand aucun doigt ne touche l'écran.

#include <metal_stdlib>
using namespace metal;

struct Uniforms {
    float2 res;
    float  time;
    float  touchActive; // 1 pendant le contact au doigt, 0 sinon
    float2 touch;       // position du doigt en 0..1, y vers le haut
};

struct VOut {
    float4 pos [[position]];
    float2 uv;
};

vertex VOut vmain(uint vid [[vertex_id]]) {
    float2 p = float2(float((vid << 1) & 2), float(vid & 2));
    VOut o;
    o.pos = float4(p * 2.0 - 1.0, 0.0, 1.0);
    o.uv = p; // 0..1 sur l'écran, y vers le haut
    return o;
}

// ---------- Palette Sunset Paradise : 9 stops, interpolation Hermite ----------

constant float3 PAL[9] = {
    float3(0.04, 0.02, 0.14), // #0A0324 nuit
    float3(0.42, 0.00, 0.88), // #6B00E0 violet profond
    float3(0.00, 0.55, 1.00), // #008CFF bleu piscine
    float3(1.00, 0.38, 0.04), // #FF610A braise
    float3(0.78, 0.95, 0.12), // #C7F21F lime acide
    float3(1.00, 0.18, 0.52), // #FF2D85 rose motel
    float3(0.18, 0.92, 0.40), // #2DEA66 menthe chimique
    float3(0.85, 0.00, 1.00), // #D900FF magenta
    float3(0.04, 0.02, 0.14)  // retour nuit
};

float3 palette(float t) {
    t = fract(t) * 8.0;
    int i = int(t);
    float f = t - float(i);
    f = f * f * (3.0 - 2.0 * f); // Hermite
    return mix(PAL[i], PAL[i + 1], f);
}

// ---------- Bruit ----------

float hash21(float2 p) {
    p = fract(p * float2(123.34, 345.45));
    p += dot(p, p + 34.345);
    return fract(p.x * p.y);
}

float noise2(float2 p) {
    float2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + float2(1.0, 0.0));
    float c = hash21(i + float2(0.0, 1.0));
    float d = hash21(i + float2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(float2 p) {
    float v = 0.0, a = 0.5;
    float2x2 m = float2x2(float2(0.8, 0.6), float2(-0.6, 0.8));
    for (int i = 0; i < 5; i++) {
        v += a * noise2(p);
        p = m * p * 2.03;
        a *= 0.5;
    }
    return v;
}

// ---------- Silhouettes : palmiers ----------

float sdSeg(float2 p, float2 a, float2 b) {
    float2 pa = p - a, ba = b - a;
    float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
    return length(pa - ba * h);
}

float palmDist(float2 p, float2 base, float h, float lean, float t) {
    float sway = sin(t * 0.7 + base.x * 11.0) * 0.018;
    float d = 1e3;
    // tronc : 4 segments courbés, épaisseur qui s'affine
    float2 prev = base;
    for (int i = 1; i <= 4; i++) {
        float s = float(i) * 0.25;
        float2 pt = base + float2((lean + sway) * s * s, h * s);
        d = min(d, sdSeg(p, prev, pt) - mix(0.011, 0.0045, s));
        prev = pt;
    }
    float2 top = prev;
    // 7 palmes en éventail, qui retombent
    for (int k = 0; k < 7; k++) {
        float a0 = mix(-0.25, 3.39, float(k) / 6.0) + sway * 3.0;
        float2 dir = normalize(float2(cos(a0), sin(a0) * 0.45 + 0.35));
        float2 fp = top;
        float len = h * 0.36;
        float w = 0.0075;
        for (int j = 0; j < 3; j++) {
            float2 np = fp + dir * len;
            d = min(d, sdSeg(p, fp, np) - w);
            fp = np;
            dir = normalize(dir + float2(0.0, -0.85));
            len *= 0.75;
            w *= 0.62;
        }
    }
    return d;
}

float treeMask(float2 p, float t) {
    float d = min(palmDist(p, float2(-0.62, -0.10), 0.34,  0.10, t),
                  palmDist(p, float2( 0.58, -0.10), 0.26, -0.09, t));
    return 1.0 - smoothstep(0.0, 0.0035, d);
}

// ---------- Ciel psyché + soleil ----------

constant float HORIZON = -0.08;
constant float2 SUN = float2(0.16, -0.025);

float3 skyAndSun(float2 p, float t) {
    // fluide : fbm en domain warping, coloré par la palette
    float2 q = p * float2(1.0, 1.35);
    float w1 = fbm(q * 2.3 + float2(t * 0.05, -t * 0.015));
    float w2 = fbm(q * 2.3 + 2.6 * float2(w1, w1 * 0.7) - float2(t * 0.03, 0.0));
    float k = w2 * 0.9 + p.y * 0.4 + t * 0.01;
    float3 col = palette(k);
    // la nuit reprend ses droits vers le zénith
    col = mix(col, PAL[0], smoothstep(0.12, 0.55, p.y) * 0.75);

    // soleil bas, orange -> rose vers le haut
    float sd = length(p - SUN);
    float3 sunCol = mix(float3(1.0, 0.38, 0.04), float3(1.0, 0.18, 0.52),
                        clamp((p.y - SUN.y) * 6.0 + 0.5, 0.0, 1.0));
    float disc = smoothstep(0.075, 0.071, sd);
    // stries discrètes sur la moitié basse du disque
    float cut = 0.5 + 0.5 * sin(p.y * 140.0 - t * 0.8);
    float cutMask = smoothstep(0.02, -0.04, p.y - SUN.y);
    disc *= mix(1.0, smoothstep(0.35, 0.65, cut), cutMask * 0.85);
    col = mix(col, sunCol * 1.25, disc);

    // bloom chaud
    float glow = exp(-sd * 7.0) * 0.6 + exp(-sd * 2.5) * 0.30;
    col += sunCol * glow;
    return col;
}

// ---------- Scène ----------

float3 sceneColor(float2 uv, float aspect, float t, float2 touch, float touchActive) {
    float2 p = float2((uv.x - 0.5) * aspect, uv.y - 0.5);
    // loupe douce autour du doigt : on échantillonne la scène un peu plus
    // près du point de contact, avec un falloff gaussien. touchActive
    // coupe l'effet net dès que le doigt est levé.
    float2 dm = p - touch;
    p -= dm * 0.10 * exp(-dot(dm, dm) * 14.0) * touchActive;
    float3 col;

    if (p.y > HORIZON) {
        col = skyAndSun(p, t);
    } else {
        // eau / asphalte mouillé : reflet distordu du ciel
        float depth = HORIZON - p.y;
        float rip = fbm(float2(p.x * 6.0, p.y * 30.0 - t * 0.9)) - 0.5;
        float2 rp = float2(p.x + rip * 0.15 * depth,
                           2.0 * HORIZON - p.y + rip * 0.05 * depth);
        col = skyAndSun(rp, t);
        col *= mix(0.9, 0.25, smoothstep(0.0, 0.45, depth));
        col = mix(col, PAL[0], smoothstep(0.0, 0.5, depth) * 0.6);
        // palmiers reflétés, plus sombres
        col = mix(col, float3(0.02, 0.01, 0.08), treeMask(rp, t) * 0.7);
        // traînée spéculaire sous le soleil
        float streak = exp(-abs(p.x - SUN.x) * 9.0) * exp(-depth * 3.5);
        col += float3(1.0, 0.35, 0.15) * streak * (0.45 + 0.5 * rip);
    }

    // palmiers au premier plan
    col = mix(col, float3(0.016, 0.008, 0.06), treeMask(p, t));
    return col;
}

// ---------- Post : lens + film ----------

fragment float4 fmain(VOut in [[stage_in]],
                      constant Uniforms &u [[buffer(0)]]) {
    float t = u.time;
    float aspect = u.res.x / u.res.y;
    float2 pc = in.uv - 0.5;

    // doigt ramené dans le même espace centré que la scène
    float2 touch = float2((u.touch.x - 0.5) * aspect, u.touch.y - 0.5);

    // aberration chromatique, plus forte sur les bords
    float ab = 0.0035 * (0.3 + dot(pc, pc) * 4.0);
    float2 dir = pc * ab;
    float3 col;
    col.r = sceneColor(in.uv - dir, aspect, t, touch, u.touchActive).r;
    col.g = sceneColor(in.uv,       aspect, t, touch, u.touchActive).g;
    col.b = sceneColor(in.uv + dir, aspect, t, touch, u.touchActive).b;

    // flicker d'exposition très léger
    col *= 1.0 + (noise2(float2(t * 7.0, 3.7)) - 0.5) * 0.05;

    // courbe filmique douce
    col = 1.0 - exp(-col * 1.6);

    // vignette
    float vig = 1.0 - smoothstep(0.35, 0.95, length(pc * float2(1.0, 1.15))) * 0.55;
    col *= vig;

    // grain analogique, plus présent dans les ombres
    float g = hash21(in.pos.xy + float2(fract(t * 13.7) * 791.0, fract(t * 7.3) * 913.0)) - 0.5;
    float luma = dot(col, float3(0.299, 0.587, 0.114));
    col += g * 0.055 * (0.35 + 0.65 * (1.0 - luma));

    col = pow(max(col, 0.0), float3(0.95));
    return float4(col, 1.0);
}
