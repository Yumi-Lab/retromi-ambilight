// RetroMi Ambilight Shader — GLES 2.0 compatible (Mali-400)
// Real-time dynamic border glow that replaces static bezels.
// Reads edge pixels from the game, blurs them, projects onto borders.

// ── Parameters (configurable via .glslp) ──────────────────
#pragma parameter AMBI_GAME_SIZE "Game Area Size" 0.85 0.5 1.0 0.01
#pragma parameter AMBI_BLUR_RADIUS "Blur Radius" 8.0 1.0 20.0 1.0
#pragma parameter AMBI_BRIGHTNESS "Glow Brightness" 0.7 0.0 1.5 0.05
#pragma parameter AMBI_FALLOFF "Glow Falloff" 2.0 0.5 5.0 0.1
#pragma parameter AMBI_EDGE_SAMPLES "Edge Samples" 16.0 4.0 32.0 1.0

#if defined(VERTEX)

// ── Vertex Shader ─────────────────────────────────────────
attribute vec4 a_position;
attribute vec2 a_texcoord;
varying vec2 v_texcoord;

uniform mat4 MVPMatrix;

void main() {
    gl_Position = MVPMatrix * a_position;
    v_texcoord = a_texcoord;
}

#elif defined(FRAGMENT)

// ── Fragment Shader ───────────────────────────────────────
#ifdef GL_ES
precision mediump float;
#endif

varying vec2 v_texcoord;
uniform sampler2D Texture;
uniform vec2 TextureSize;
uniform vec2 OutputSize;

#ifdef PARAMETER_UNIFORM
uniform float AMBI_GAME_SIZE;
uniform float AMBI_BLUR_RADIUS;
uniform float AMBI_BRIGHTNESS;
uniform float AMBI_FALLOFF;
uniform float AMBI_EDGE_SAMPLES;
#else
#define AMBI_GAME_SIZE 0.85
#define AMBI_BLUR_RADIUS 8.0
#define AMBI_BRIGHTNESS 0.7
#define AMBI_FALLOFF 2.0
#define AMBI_EDGE_SAMPLES 16.0
#endif

// ── Helpers ───────────────────────────────────────────────

// Sample average color from a strip of the game edge
vec3 sampleEdge(float pos, int edge) {
    // edge: 0=top, 1=bottom, 2=left, 3=right
    vec3 color = vec3(0.0);
    float samples = AMBI_EDGE_SAMPLES;
    float halfMargin = (1.0 - AMBI_GAME_SIZE) * 0.5;

    for (float i = 0.0; i < 32.0; i += 1.0) {
        if (i >= samples) break;
        float t = (i + 0.5) / samples;

        vec2 uv;
        if (edge == 0) {
            // Top edge — sample along top row of game
            uv = vec2(t, halfMargin + 0.005);
        } else if (edge == 1) {
            // Bottom edge — sample along bottom row of game
            uv = vec2(t, 1.0 - halfMargin - 0.005);
        } else if (edge == 2) {
            // Left edge — sample along left column of game
            uv = vec2(halfMargin + 0.005, t);
        } else {
            // Right edge — sample along right column of game
            uv = vec2(1.0 - halfMargin - 0.005, t);
        }

        color += texture2D(Texture, uv).rgb;
    }

    return color / samples;
}

// Get the ambilight glow color for a border pixel
vec3 getAmbilightColor(vec2 uv) {
    float halfMargin = (1.0 - AMBI_GAME_SIZE) * 0.5;

    // Determine which edge(s) this pixel is closest to
    // and compute distance-based falloff
    float distTop = uv.y;
    float distBottom = 1.0 - uv.y;
    float distLeft = uv.x;
    float distRight = 1.0 - uv.x;

    // Sample position along the edge (normalized 0-1)
    float hPos = uv.x;  // horizontal position for top/bottom
    float vPos = uv.y;  // vertical position for left/right

    // Sample colors from nearest edges with position-aware sampling
    vec3 topColor = vec3(0.0);
    vec3 bottomColor = vec3(0.0);
    vec3 leftColor = vec3(0.0);
    vec3 rightColor = vec3(0.0);

    // Position-aware edge sampling (sample nearby region, not whole edge)
    float sampleWidth = AMBI_BLUR_RADIUS / AMBI_EDGE_SAMPLES;

    // Top edge sampling at horizontal position
    for (float i = -4.0; i <= 4.0; i += 1.0) {
        float sampleX = clamp(hPos + i * sampleWidth * 0.02, 0.01, 0.99);
        topColor += texture2D(Texture, vec2(sampleX, halfMargin + 0.002)).rgb;
    }
    topColor /= 9.0;

    // Bottom edge
    for (float i = -4.0; i <= 4.0; i += 1.0) {
        float sampleX = clamp(hPos + i * sampleWidth * 0.02, 0.01, 0.99);
        bottomColor += texture2D(Texture, vec2(sampleX, 1.0 - halfMargin - 0.002)).rgb;
    }
    bottomColor /= 9.0;

    // Left edge
    for (float i = -4.0; i <= 4.0; i += 1.0) {
        float sampleY = clamp(vPos + i * sampleWidth * 0.02, 0.01, 0.99);
        leftColor += texture2D(Texture, vec2(halfMargin + 0.002, sampleY)).rgb;
    }
    leftColor /= 9.0;

    // Right edge
    for (float i = -4.0; i <= 4.0; i += 1.0) {
        float sampleY = clamp(vPos + i * sampleWidth * 0.02, 0.01, 0.99);
        rightColor += texture2D(Texture, vec2(1.0 - halfMargin - 0.002, sampleY)).rgb;
    }
    rightColor /= 9.0;

    // Blend based on proximity to each edge with smooth falloff
    float falloff = AMBI_FALLOFF;
    float wTop = pow(1.0 - smoothstep(0.0, halfMargin, distTop), falloff);
    float wBottom = pow(1.0 - smoothstep(0.0, halfMargin, distBottom), falloff);
    float wLeft = pow(1.0 - smoothstep(0.0, halfMargin, distLeft), falloff);
    float wRight = pow(1.0 - smoothstep(0.0, halfMargin, distRight), falloff);

    float totalWeight = wTop + wBottom + wLeft + wRight + 0.001;

    vec3 glowColor = (topColor * wTop + bottomColor * wBottom +
                       leftColor * wLeft + rightColor * wRight) / totalWeight;

    // Apply brightness
    glowColor *= AMBI_BRIGHTNESS;

    // Compute overall distance from game area for fade
    float dFromGame = 0.0;
    if (uv.x < halfMargin) dFromGame = max(dFromGame, (halfMargin - uv.x) / halfMargin);
    if (uv.x > 1.0 - halfMargin) dFromGame = max(dFromGame, (uv.x - (1.0 - halfMargin)) / halfMargin);
    if (uv.y < halfMargin) dFromGame = max(dFromGame, (halfMargin - uv.y) / halfMargin);
    if (uv.y > 1.0 - halfMargin) dFromGame = max(dFromGame, (uv.y - (1.0 - halfMargin)) / halfMargin);

    // Fade glow toward screen edges (dimmer at corners/far edges)
    float edgeFade = 1.0 - dFromGame * 0.3;

    return glowColor * edgeFade;
}

void main() {
    vec2 uv = v_texcoord;
    float halfMargin = (1.0 - AMBI_GAME_SIZE) * 0.5;

    // Check if we're inside the game area
    bool inGame = uv.x >= halfMargin && uv.x <= (1.0 - halfMargin) &&
                  uv.y >= halfMargin && uv.y <= (1.0 - halfMargin);

    if (inGame) {
        // Inside game: pass through the original game image
        // Remap UV to fill the game area
        vec2 gameUV = (uv - vec2(halfMargin)) / AMBI_GAME_SIZE;
        gl_FragColor = texture2D(Texture, gameUV);
    } else {
        // Outside game: render ambilight glow
        vec3 glow = getAmbilightColor(uv);

        // Add subtle vignette to corners
        float cornerDist = length(uv - vec2(0.5)) * 1.4;
        float vignette = 1.0 - cornerDist * cornerDist * 0.5;
        glow *= vignette;

        gl_FragColor = vec4(glow, 1.0);
    }
}

#endif
