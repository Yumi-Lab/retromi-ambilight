# RetroMi Ambilight

Real-time dynamic border glow for retro games — replaces static bezels with a Philips Ambilight-style effect.

## What it does

Instead of displaying a static PNG bezel around the game, the Ambilight shader reads the edge pixels of the game in real-time, applies a gaussian blur, and projects the result onto the black borders. The effect reacts dynamically to the game action — explosions glow orange, water levels glow blue, etc.

## Compatibility

| GPU | OpenGL | Status |
|-----|--------|--------|
| Mali-400 MP2 (SmartPi One) | GLES 2.0 | Primary target |
| Mali-G31 (SmartPi 4) | GLES 3.2 / Vulkan 1.1 | Future |

## Shader files

- `shaders/ambilight.glslp` — RetroArch preset file
- `shaders/ambilight.glsl` — Main vertex+fragment shader (GLES 2.0 compatible)

## Installation

Copy to your RetroArch shader directory:

```bash
cp -r shaders/ /opt/retropie/configs/all/retroarch/shaders/
```

Then in RetroArch: Quick Menu → Shaders → Load Shader Preset → `ambilight.glslp`

## Configuration

Edit `ambilight.glslp` parameters:

| Parameter | Default | Description |
|-----------|---------|-------------|
| `AMBI_BLUR_RADIUS` | `8.0` | Blur intensity (higher = more spread) |
| `AMBI_BRIGHTNESS` | `0.7` | Glow brightness (0.0–1.0) |
| `AMBI_EDGE_SAMPLES` | `16` | Pixels sampled from each edge |
| `AMBI_FALLOFF` | `2.0` | How quickly the glow fades |
| `AMBI_GAME_SIZE` | `0.85` | Game area size (0.0–1.0 of screen) |

## How it works

1. **Sample edges** — Read the outermost N pixels from each side of the game image
2. **Average colors** — Compute dominant color per edge segment
3. **Gaussian blur** — Apply a 2-pass blur on the edge colors (horizontal + vertical)
4. **Composite** — Blend the blurred edge glow onto the border area with falloff

All processing happens on the GPU via a single-pass fragment shader (Mali-400 compatible).

## License

GPL-3.0 — Same as RetroMi.
