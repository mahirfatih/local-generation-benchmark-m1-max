# profiles

The settings each generation layer runs with — the machine-readable source of
the tables in [`../docs/reference/PROFILES.md`](../docs/reference/PROFILES.md).

These describe models executed on Apple's [MLX](https://github.com/ml-explore/mlx)
framework by [mflux](https://github.com/filipstrand/mflux),
[mlx-gen](https://github.com/lpalbou/mlx-gen) and
[VideoX-Fun-mlx](https://github.com/dgrauet/VideoX-Fun-mlx). A profile is a run
recipe, not a model: it names the weights, the size, the steps and the sampling
settings that the harness and the CLI both read.

| File | Layer | Tool |
| :--- | :--- | :--- |
| [`mflux-profiles.json`](mflux-profiles.json) | Image | [`mflux`](https://github.com/filipstrand/mflux) for most; [`mlx-gen`](https://github.com/lpalbou/mlx-gen) for `bonsai-image-ternary-2bit`, `ernie-image-turbo-q8` and `qwen-image-4bit` |
| [`video-profiles.json`](video-profiles.json) | Video | [`VideoX-Fun-mlx`](https://github.com/dgrauet/VideoX-Fun-mlx), [`mlx-gen`](https://github.com/lpalbou/mlx-gen) |

**These are generation profiles, and only generation profiles.** Each entry drives
one diffusion or video CLI on this machine; none of them describes a text model.

## Shape

Every entry under `generation_profiles` carries:

- `model` / `base_model` — the quantised id and what it derives from
- `license` and `license_note` — the terms, read from the HF card
- `settings` — width, height, steps, guidance, seed, frames, compute precision
- a run command: `cli` for an image profile that runs an mflux console script
  (a single `mflux-generate-*`), or `invoke` for a profile that carries the full
  argv — every video profile, and the mlx-gen image profiles
  (`bonsai-image-ternary-2bit`, `ernie-image-turbo-q8`, `qwen-image-4bit`). An
  mlx-gen profile also names `"runner": "mlx-gen"` and has no `mflux_base_model`
  or `--compute-precision`, because those belong to mflux, not to it.

`test/test.sh` step 4 fails if a profile has no licence, no settings or no
command.

## Adding a profile

Copy the nearest existing one, change the model and the settings, and state why
each value was chosen — the doc's "why" column is not decoration. A profile with
no committed run behind it cannot appear in the comparison tables; say so on its
row instead of inventing a figure, as `bonsai-image-ternary-2bit` does while the
upstream bug stands.
