# RetroMi Ambilight

Real-time dynamic border glow for retro games — replaces static bezels with a Philips Ambilight-style effect.

## What it does

Instead of displaying a static PNG bezel around the game, the Ambilight shader reads the edge pixels of the game in real-time, blurs them with spatial spread, and projects a smooth glow onto the borders. The effect reacts dynamically to gameplay — explosions glow orange, water levels glow blue, dark dungeons dim the borders.

### Why it beats static bezels

- **Dynamic** — glow follows the game action in real-time
- **Auto aspect-ratio** — detects 4:3, 16:9, vertical TATE mode automatically
- **Corner blending** — smooth radial transitions where edges meet (no ugly seams)
- **Breathing effect** — subtle brightness oscillation that feels alive
- **Zero config** — works out-of-the-box, no per-game setup needed
- **8 texture fetches per border pixel** — only the two nearest edges are sampled; heavy math runs in the vertex shader (FP32 on Mali-400)

## Compatibility

Works with any RetroArch setup that supports GLSL shaders:

| Platform | Status |
|----------|--------|
| RetroPie (Raspberry Pi, SmartPi, etc.) | Tested |
| RetroArch standalone (Linux) | Tested |
| RetroArch (macOS) | Compatible |
| RetroArch Flatpak / Snap | Compatible |
| Lakka | Compatible |
| Batocera | Compatible |

| GPU | OpenGL | Status |
|-----|--------|--------|
| Mali-400 MP2 (SmartPi One, Allwinner H3) | GLES 2.0 | Primary target — compile + link validated on device (Mesa lima) |
| Mali-G31 (SmartPi 4) | GLES 3.2 / Vulkan 1.1 | Compatible |
| Any GPU with GLSL support | GLES 2.0+ | Should work |

## Required RetroArch setting

Set **Settings > Video > Scaling > Aspect Ratio** to **Full**, and disable **Integer Scale**.

RetroArch normally letterboxes the game itself and only hands the shader the game area — with a 4:3 aspect there would be no border left to glow on. With **Full**, the shader receives the whole screen, places the game (4:3 by default, see `AMBI_ASPECT`) and draws the glow on the borders itself.

## Installation

### One-liner (auto-detect)

```bash
git clone https://github.com/Yumi-Lab/retromi-ambilight.git && cd retromi-ambilight && ./install.sh
```

### Custom path

```bash
./install.sh /path/to/your/retroarch/shaders
```

### Manual

```bash
cp -r shaders/ /opt/retropie/configs/all/retroarch/shaders/retromi-ambilight/
```

Then in RetroArch: **Quick Menu > Shaders > Load Shader Preset** > browse to `retromi-ambilight/` > pick a preset.

To auto-load: after loading, go to **Shaders > Save > Save Game/Core/Directory Preset**.

## Presets

| Preset | Vibe | Best for |
|--------|------|----------|
| `ambilight.glslp` | Balanced default | Everything |
| `ambilight-arcade-neon.glslp` | Punchy, saturated, neon-lit | Arcade, fighters, shmups |
| `ambilight-living-room.glslp` | Warm, diffuse, nostalgic | SNES, Genesis, platformers |
| `ambilight-cinematic.glslp` | Deep, subtle, immersive | RPGs, adventure, slow games |
| `ambilight-hypnotic.glslp` | Vivid, strong breathing, trippy | Party mode, demos, psychedelic |

## Parameters

All presets share the same shader with different parameter values:

| Parameter | Default | Range | Description |
|-----------|---------|-------|-------------|
| `AMBI_BRIGHTNESS` | 0.75 | 0.0–1.5 | Overall glow intensity |
| `AMBI_FALLOFF` | 2.5 | 0.5–6.0 | How fast the glow fades from the game edge |
| `AMBI_SPREAD` | 0.08 | 0.01–0.20 | How deep into the game to sample (wider = smoother) |
| `AMBI_CORNER_RADIUS` | 0.6 | 0.0–1.0 | How smooth the corner transitions are |
| `AMBI_BREATHING` | 0.03 | 0.0–0.10 | Breathing oscillation amplitude |
| `AMBI_BREATHING_SPEED` | 1.0 | 0.2–3.0 | Breathing oscillation speed |
| `AMBI_SATURATION` | 1.2 | 0.5–2.0 | Color saturation boost for the glow |
| `AMBI_ASPECT` | 1.3333 | 0.0–3.0 | Game aspect ratio (1.3333 = 4:3, 0 = auto from core pixel size, 0.75 = vertical TATE) |
| `AMBI_GAME_ZOOM` | 0.0 | 0.0–1.0 | Shrink the game uniformly to enlarge the glow area (0 = off) |

## How it works

1. **Game area placement** — margins computed from `AMBI_ASPECT` (or `InputSize`) vs `OutputSize`, in the vertex shader
2. **Vertex-shader precomputation** — margins, the screen→texture affine transform and the breathing factor are computed per-vertex, where Mali-400 runs FP32 (its fragment processors are FP16-only)
3. **Sample the two nearest edges** — 4-tap blurred strip per edge, 8 fetches per border pixel, clamped inside the frame content (never samples the POT padding)
4. **Rounded-rect distance field** — corners blend both edges smoothly, no seams, no per-corner branches
5. **Falloff + vignette + breathing + saturation boost** on the final glow

Single-pass, strict RetroArch GLSL spec (`VertexCoord`/`TexCoord` attributes, `InputSize` vs `TextureSize` handled correctly, `FrameCount` as `int`), GLES 2.0 compatible. Validated with glslang (ES 1.00 + GLSL 110) and compiled/linked on a real Allwinner H3 / Mali-400 (Mesa lima).

## License

GPL-3.0 — Same as RetroMi.
