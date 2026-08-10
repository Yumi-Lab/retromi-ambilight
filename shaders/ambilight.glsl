// RetroMi Ambilight v3 — RetroArch GLSL shader (GLES 2.0 / Mali-400)
// Dynamic border glow that replaces static bezels.
//
// v3 fixes vs v2 (why v2 never displayed anything):
//   - RetroArch binds vertex attributes by NAME: VertexCoord / TexCoord.
//     v2 used a_position / a_texcoord -> attributes never bound -> no output.
//   - InputSize is the real frame size; TextureSize is the POT-padded texture.
//     v2 mixed them up -> wrong aspect + sampled padding garbage.
//   - FrameCount is set by RetroArch with glUniform1i -> must be declared int.
//   - All uniform-only math (margins, transforms, breathing) moved to the
//     vertex shader: Mali-400 GP runs FP32, its pixel processors are FP16-only.
//   - 8 texture fetches per border pixel (was 16): only the two nearest edges
//     are sampled; corners blend via a rounded-rect distance field.
//
// Requires RetroArch aspect ratio "Full" (Settings > Video > Scaling) so the
// shader receives the whole screen and draws the borders itself.

// ── Parameters ──────────────────────────────────────────
#pragma parameter AMBI_BRIGHTNESS "Glow Brightness" 0.75 0.0 1.5 0.05
#pragma parameter AMBI_FALLOFF "Glow Falloff" 2.5 0.5 6.0 0.1
#pragma parameter AMBI_SPREAD "Glow Spread" 0.08 0.01 0.20 0.01
#pragma parameter AMBI_CORNER_RADIUS "Corner Smoothness" 0.6 0.0 1.0 0.05
#pragma parameter AMBI_BREATHING "Breathing Amount" 0.03 0.0 0.10 0.005
#pragma parameter AMBI_BREATHING_SPEED "Breathing Speed" 1.0 0.2 3.0 0.1
#pragma parameter AMBI_SATURATION "Glow Saturation Boost" 1.2 0.5 2.0 0.05
#pragma parameter AMBI_ASPECT "Game Aspect (0 = auto, 1.33 = 4:3)" 1.3333 0.0 3.0 0.0533
#pragma parameter AMBI_GAME_ZOOM "Game Zoom Override" 0.0 0.0 1.0 0.01

#if defined(VERTEX)

#if __VERSION__ >= 130
#define COMPAT_VARYING out
#define COMPAT_ATTRIBUTE in
#else
#define COMPAT_VARYING varying
#define COMPAT_ATTRIBUTE attribute
#endif

#ifdef GL_ES
#define COMPAT_PRECISION mediump
#else
#define COMPAT_PRECISION
#endif

COMPAT_ATTRIBUTE vec4 VertexCoord;
COMPAT_ATTRIBUTE vec4 TexCoord;

COMPAT_VARYING COMPAT_PRECISION vec2 v_screen;   // 0..1 across the viewport
COMPAT_VARYING COMPAT_PRECISION vec2 v_gameUV;   // texture coords of the remapped game
COMPAT_VARYING COMPAT_PRECISION vec4 v_margins;  // xy = margins, zw = 1/margins
COMPAT_VARYING COMPAT_PRECISION vec4 v_toTex;    // screen->texture affine: t = p*xy + zw
COMPAT_VARYING COMPAT_PRECISION vec4 v_bounds;   // xy = lo, zw = hi clamp in texture space
COMPAT_VARYING COMPAT_PRECISION float v_breath;  // breathing factor, FP32-computed

uniform mat4 MVPMatrix;
uniform COMPAT_PRECISION vec2 TextureSize;
uniform COMPAT_PRECISION vec2 InputSize;
uniform COMPAT_PRECISION vec2 OutputSize;
uniform int FrameCount;

#ifdef PARAMETER_UNIFORM
uniform COMPAT_PRECISION float AMBI_ASPECT;
uniform COMPAT_PRECISION float AMBI_GAME_ZOOM;
uniform COMPAT_PRECISION float AMBI_BREATHING;
uniform COMPAT_PRECISION float AMBI_BREATHING_SPEED;
#else
#define AMBI_ASPECT 1.3333
#define AMBI_GAME_ZOOM 0.0
#define AMBI_BREATHING 0.03
#define AMBI_BREATHING_SPEED 1.0
#endif

void main() {
    gl_Position = MVPMatrix * VertexCoord;

    // TexCoord spans [0, InputSize/TextureSize] over the quad -> rescale to [0,1]
    vec2 screen = TexCoord.xy * TextureSize / InputSize;
    v_screen = screen;

    // ── Game area margins (uniform-only math, FP32 on the GP) ──
    float gameRatio = (AMBI_ASPECT > 0.05) ? AMBI_ASPECT : InputSize.x / InputSize.y;
    float outRatio = OutputSize.x / OutputSize.y;

    vec2 m = vec2(0.0);
    if (gameRatio < outRatio)
        m.x = (1.0 - gameRatio / outRatio) * 0.5;  // pillarbox
    else if (gameRatio > outRatio)
        m.y = (1.0 - outRatio / gameRatio) * 0.5;  // letterbox / TATE

    // Uniform shrink that preserves aspect (0 = off)
    float shrink = 1.0 - AMBI_GAME_ZOOM * 0.3;
    m = vec2(0.5) - (vec2(0.5) - m) * shrink;

    // Minimum border so the glow always exists
    m = max(m, vec2(0.02));
    v_margins = vec4(m, 1.0 / m);

    // ── Affine screen -> game-texture transform ──
    // Game content occupies [0, InputSize/TextureSize] of the texture.
    vec2 texScale = InputSize / TextureSize;
    vec2 scale = texScale / (vec2(1.0) - 2.0 * m);
    vec2 offs = -m * scale;
    v_toTex = vec4(scale, offs);
    v_gameUV = screen * scale + offs;

    // Half-texel inset keeps bilinear taps out of the POT padding
    vec2 halfTexel = 0.5 / TextureSize;
    v_bounds = vec4(halfTexel, texScale - halfTexel);

    // ── Breathing (FP32 sin, wrapped to keep precision over long sessions) ──
    float speed = max(AMBI_BREATHING_SPEED, 0.01);
    float period = 314.159265 / speed;               // frames per 2*pi
    float angle = mod(float(FrameCount), period) * speed * 0.02;
    v_breath = 1.0 + AMBI_BREATHING * sin(angle);
}

#elif defined(FRAGMENT)

#if __VERSION__ >= 130
#define COMPAT_VARYING in
#define COMPAT_TEXTURE texture
out vec4 FragColor;
#else
#define COMPAT_VARYING varying
#define FragColor gl_FragColor
#define COMPAT_TEXTURE texture2D
#endif

#ifdef GL_ES
precision mediump float;
#define COMPAT_PRECISION mediump
#else
#define COMPAT_PRECISION
#endif

COMPAT_VARYING COMPAT_PRECISION vec2 v_screen;
COMPAT_VARYING COMPAT_PRECISION vec2 v_gameUV;
COMPAT_VARYING COMPAT_PRECISION vec4 v_margins;
COMPAT_VARYING COMPAT_PRECISION vec4 v_toTex;
COMPAT_VARYING COMPAT_PRECISION vec4 v_bounds;
COMPAT_VARYING COMPAT_PRECISION float v_breath;

uniform sampler2D Texture;

#ifdef PARAMETER_UNIFORM
uniform COMPAT_PRECISION float AMBI_BRIGHTNESS;
uniform COMPAT_PRECISION float AMBI_FALLOFF;
uniform COMPAT_PRECISION float AMBI_SPREAD;
uniform COMPAT_PRECISION float AMBI_CORNER_RADIUS;
uniform COMPAT_PRECISION float AMBI_SATURATION;
#else
#define AMBI_BRIGHTNESS 0.75
#define AMBI_FALLOFF 2.5
#define AMBI_SPREAD 0.08
#define AMBI_CORNER_RADIUS 0.6
#define AMBI_SATURATION 1.2
#endif

// 4-tap blurred strip along one game edge, clamped inside the content region
vec3 sampleStrip(vec2 c, vec2 sp) {
    vec3 col = COMPAT_TEXTURE(Texture, clamp(c, v_bounds.xy, v_bounds.zw)).rgb * 0.4;
    col += COMPAT_TEXTURE(Texture, clamp(c + sp * 0.35, v_bounds.xy, v_bounds.zw)).rgb * 0.25;
    col += COMPAT_TEXTURE(Texture, clamp(c - sp * 0.35, v_bounds.xy, v_bounds.zw)).rgb * 0.25;
    col += COMPAT_TEXTURE(Texture, clamp(c + sp * 0.8, v_bounds.xy, v_bounds.zw)).rgb * 0.1;
    return col;
}

void main() {
    vec2 uv = v_screen;
    vec2 m = v_margins.xy;

    // Per-axis distance outside the game rect (<= 0 means inside on that axis)
    vec2 dOut = max(m - uv, uv - (vec2(1.0) - m));

    if (max(dOut.x, dOut.y) <= 0.0) {
        // Inside the game: draw the remapped frame, coords precomputed per-vertex
        FragColor = vec4(COMPAT_TEXTURE(Texture, v_gameUV).rgb, 1.0);
        return;
    }

    // ── Border pixel: ambilight glow ──

    // Normalized distance to the game edge, 0 at the game, 1 at the screen edge
    vec2 dn = clamp(max(dOut, vec2(0.0)) * v_margins.zw, 0.0, 1.0);

    // Rounded-rect distance field: corners blend two edges with no seams
    float dBox = max(dn.x, dn.y);
    float dRad = min(length(dn), 1.0);
    float d = mix(dBox, dRad, AMBI_CORNER_RADIUS);

    float falloff = pow(1.0 - d, AMBI_FALLOFF);

    // ── Sample only the two nearest edges (8 fetches total) ──
    float sHalf = AMBI_SPREAD * 0.5;
    float yEdge = (uv.y < 0.5) ? (m.y + sHalf) : (1.0 - m.y - sHalf);
    float xEdge = (uv.x < 0.5) ? (m.x + sHalf) : (1.0 - m.x - sHalf);

    vec2 pH = vec2(clamp(uv.x, m.x, 1.0 - m.x), yEdge);  // along top/bottom edge
    vec2 pV = vec2(xEdge, clamp(uv.y, m.y, 1.0 - m.y));  // along left/right edge

    vec3 colH = sampleStrip(pH * v_toTex.xy + v_toTex.zw,
                            vec2(AMBI_SPREAD * v_toTex.x, 0.0));
    vec3 colV = sampleStrip(pV * v_toTex.xy + v_toTex.zw,
                            vec2(0.0, AMBI_SPREAD * v_toTex.y));

    // Nearer edge dominates; 50/50 on the corner diagonal
    float wH = dn.y / (dn.x + dn.y + 0.001);
    vec3 glow = mix(colV, colH, wH);

    // Saturation boost so the glow pops more than raw game pixels
    float luma = dot(glow, vec3(0.299, 0.587, 0.114));
    glow = mix(vec3(luma), glow, AMBI_SATURATION);

    // Vignette toward the screen edge (d is already radial in corners)
    float vignette = 1.0 - d * 0.35;

    glow *= AMBI_BRIGHTNESS * v_breath * falloff * vignette;
    FragColor = vec4(glow, 1.0);
}

#endif
