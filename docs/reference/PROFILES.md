# Profiles — how each generation layer is configured

This repository runs **two** generation layers, each with its own tool and its own
profile file. Keeping the layers in separate files is deliberate: image and video
take different flags, different sizes and different output formats, and one file
holding both would have to guess which of them a setting belongs to.

| Layer | Tool | Profile file |
| :--- | :--- | :--- |
| Image | [`mflux`](https://github.com/filipstrand/mflux) | [`profiles/mflux-profiles.json`](../../profiles/mflux-profiles.json) |
| Video | [`VideoX-Fun-mlx`](https://github.com/dgrauet/VideoX-Fun-mlx), [`mlx-gen`](https://github.com/lpalbou/mlx-gen) | [`profiles/video-profiles.json`](../../profiles/video-profiles.json) |

See [`COMPARISON.md`](COMPARISON.md) for how the two layers compare.

## What runs on the GPU, and what does not

**Every model in this repository runs entirely on the GPU. None of them offers a
CPU mode, and none of these runs used one.** The ten profiles split by which tool
drives them, not by which processor they use.

| Profiles | Tool | Device |
| :--- | :--- | :--- |
| `klein-q4`, `klein-q8`, `klein-base-q8`, `flux3-klein-q8`, `z-image-turbo-q4`, `anima-turbo-q8`, `iris-turbo-q8`, `boogu-turbo-q8` | mflux | GPU |
| `bonsai-image-ternary-2bit`, `ernie-image-turbo-q8`, `qwen-image-4bit`, `wan22-ti2v-5b-q8` | mlx-gen | GPU |
| `cogvideox-fun-1.5-5b-inp-q8`, `cogvideox-fun-1.5-5b-inp-q4` | VideoX-Fun-mlx | GPU |

**Why this is the whole answer, and not a shortcut.** All three tools are MLX
programs, and MLX defaults to the GPU on Apple Silicon: `mx.default_device()`
returns `Device(gpu, 0)` on this machine. No profile passes `--device` or any
equivalent, because no CLI here has one — checked against every `invoke` template
in `profiles/`, where no device flag appears.

**The one thing that leaves the GPU is memory, not work.** `bonsai-image-ternary-2bit`
offloads its 4-bit text encoder **after** prompt encoding, so the denoising loop
keeps only the transformer and VAE resident. That is a residency decision about
unified memory, not a move to the CPU: the encoder ran on the GPU when it ran.

**What the CPU does, which is not a model.** Prompt tokenisation, the timeline and
file I/O, PNG encoding and `ffprobe` all sit outside MLX. The seconds in this
repository are the model's, not the harness's.

## Image generation — a separate layer (mflux)

The image models are run by
[`mflux`](https://github.com/filipstrand/mflux), a native-MLX diffusion tool, so their
settings live in their own file,
[`profiles/mflux-profiles.json`](../../profiles/mflux-profiles.json).

| Setting | `klein-q8` | `anima-turbo-q8` | `klein-base-q8` | `z-image-turbo-q4` | `flux3-klein-q8` | `iris-turbo-q8` | `boogu-turbo-q8` |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Model | `mflux-community/flux2-klein-4b-mflux-q8` | `mflux-community/anima-turbo-mflux-q8` | `mflux-community/flux-2-klein-base-4b-mflux-q8` | `mflux-community/z-image-turbo-mflux-q4` | `mflux-community/flux-3-image-klein-base-mflux-q8` | `mflux-community/iris-3b-turbo-mflux-q8` | `mflux-community/boogu-image-turbo-mflux-q8` |
| Base model | `black-forest-labs/FLUX.2-klein-4B` | `circlestone-labs/Anima` | `black-forest-labs/FLUX.2-klein-base-4B` | `Tongyi-MAI/Z-Image-Turbo` | `black-forest-labs/flux-3-image-klein-base` | `speridlabs/iris-3b` | `Boogu/Boogu-Image-0.1-Turbo` |
| CLI | `mflux-generate-flux2` | `mflux-generate-anima` | `mflux-generate-flux2` | `mflux-generate-z-image-turbo` | `mflux-generate-flux3` | `mflux-generate-iris` | `mflux-generate-boogu` |
| Quantization | MLX affine, 8-bit | MLX affine, 8-bit | MLX affine, 8-bit | MLX affine, 4-bit | MLX affine, 8-bit (modified) | MLX affine, 8-bit | MLX affine, 8-bit |
| Width × height | 1024 × 1024 | 1024 × 1024 | 1024 × 1024 | 1024 × 1024 | 1024 × 1024 | 1024 × 1024 | 1024 × 1024 |
| Steps | 4 | 8 | **20** | 9 | 16 | 4 | **8** |
| Guidance scale | 1.0 | 1.0 | 1.0 | — (tool default) | — (none; distilled) | — (none; distilled, ignored) | — (none; distilled, ignored) |
| Seed | 42 | 42 | 42 | 42 | 42 | 42 | 42 |
| Compute precision | `float16` | — (not set) | `float16` | — (flag absent in mflux 0.38.0) | `float16` | — (no flag on this CLI) | — (no flag on this CLI) |
| On disk | 8.0 GB | **4.0 GB** | 8.6 GB | 5.5 GB | 9.2 GB | 8.0 GB | **20.3 GB** |
| Licence | Apache-2.0 | **Circlestone non-commercial** | Apache-2.0 | Apache-2.0 | **FLUX Kommunity License** | Apache-2.0 | Apache-2.0 |

**`klein-q8`** — the quantization is 8-bit MLX affine across the text encoder,
transformer and VAE, stored in the weights (no `--quantize` flag). The 4 steps and
guidance 1.0 are the distilled-sampling values from the [FLUX.2 \[klein\] model
card](https://huggingface.co/black-forest-labs/FLUX.2-klein-4B); width, height
and seed are fixed so a run is reproducible. It inherits Apache-2.0 from the base
model. It measured **24.0 s/img** over eight prompts, 22.5–25.7 s, run 2026-11-21
(re-measured — the first run used mflux's default guidance 3.5 rather than the
profile's 1.0); data in
[`reference/image-benchmark.json`](../../reference/image-benchmark.json). Read it
against `klein-q4` as a pair, not as a ranking.

**`flux3-klein-q8`** — FLUX 3 Image Klein is a 5.6B transformer with a Qwen3-VL-4B
text encoder; the distilled checkpoint runs **16 steps with no guidance**, and
`--guidance` is ignored on it. The uploader modified the MLX build: the transformer
is 8-bit and the **text encoder is truncated to layers 0–31** and quantized to
8-bit — worth remembering when reading a quality difference. Its licence is the
[FLUX Kommunity License v1.0](https://huggingface.co/black-forest-labs/flux-3-image-klein-base/blob/main/LICENSE.md),
**not** Apache-2.0; the output rules (including the US$5M revenue line) are in
[`LICENSES.md`](LICENSES.md).

**`z-image-turbo-q4`** — Z-Image Turbo is a distilled 6B single-stream DiT (Tongyi
Lab / Alibaba) that reaches quality in **9 steps**; the MLX build is 4-bit affine
across the text encoder, transformer and VAE, stored in the weights. Apache-2.0
inherited from the base model, so it is the profile to reach for when FLUX 3's
[FLUX Kommunity License](https://huggingface.co/black-forest-labs/flux-3-image-klein-base/blob/main/LICENSE.md)
rules it out. It measured **95.8 s/img** — between klein and FLUX 3.

**`klein-q4`** — the same FLUX.2 klein 4B as `klein-q8`, with the weights
quantized one step further: `mlx-affine` 4-bit across the text encoder, transformer
and VAE, stored in the checkpoint (no `--quantize` flag), on
`Runpod/FLUX.2-klein-4B-mflux-4bit`. Apache-2.0. It is the smaller of the two
klein quantisations on disk (4.3 GB) and it measured **23.0 s/img**, against the 8-bit sibling's **24.0
s** — but treat the two as a **tie**: on the previous run of the same pair the
8-bit was 1.3 s ahead. A ~5 % gap between two quantisations of one 4B model on one
machine is run-to-run noise, and the order changed between rounds. Choose on disk
and memory, where the 4-bit does win: the checkpoint ships its own 4-bit weights
that are dequantised on the fly, so the saving is storage, not compute. Because
the weights carry the level, the
profile needs no `--compute-precision` flag. Eight prompts, 22.6–24.4 s, run
2026-11-21 (re-measured: the first run of this profile used mflux's default
guidance 3.5 rather than the profile's 1.0); data in
[`reference/image-benchmark-klein-q4.json`](../../reference/image-benchmark-klein-q4.json).

**`anima-turbo-q8`** — Anima Turbo, a **4.0 GB** community Q8 conversion by
MFlux-Community of [circlestone-labs/Anima](https://huggingface.co/circlestone-labs/Anima).
It is the cheapest per step in the image set (**4.6 s/step**), but at
**8 steps** it still measured **36.4 s/img** — third fastest,
not first, because a small file is not the same as a short wait. Its licence is
the **circlestone-labs non-commercial licence**, *not* Apache-2.0: check
[`LICENSES.md`](LICENSES.md) before using an output commercially. Eight prompts,
35.9–37.5 s, run 2026-11-21; data in
[`reference/image-benchmark-anima.json`](../../reference/image-benchmark-anima.json).

**`klein-base-q8`** — the distilled `klein-q8`'s non-distilled twin:
`black-forest-labs/FLUX.2-klein-base-4B` rather than `FLUX.2-klein-4B`, same 4B
size, same Apache-2.0, same MLX 8-bit layout. The profile differs in one place
that decides its figure: **20 steps against the distilled model's 4**. It measured
**97.1 s/img** — 4.3× the distilled sibling — but its **s/step is *lower*, 4.9
against 5.6**, so the gap is the schedule and not a slower architecture. Read the
two rows together; the base model looks slow for the wrong reason otherwise.
Width, height, guidance and seed match `klein-q8` so the comparison holds. Eight
prompts, 94.96–107.76 s, run 2026-11-21; data in
[`reference/image-benchmark-klein-base.json`](../../reference/image-benchmark-klein-base.json).

Both FLUX profiles run **float16 compute** (`--compute-precision float16`): the
Apple M1 family has no native bfloat16, and MLX's matmul and attention kernels are
fastest in float16 there. mflux measured FLUX.2 klein 4B (q4) at 6.8 → 5.0 s/step
(−22%) with the flag. **Z-Image Turbo's profile carries no compute precision:** the
mflux build in the documented venv (`mlx-gen` 0.38.0) no longer accepts
`--compute-precision`, so the harness passes no precision flag for this profile. The
two FLUX profiles keep the `float16` value from the run that produced their figures.

**`iris-turbo-q8`** — Iris-3B Turbo from Speridlabs, a 3B model that generates in
**pixel space**: there is no VAE and no latent, so the package holds a text encoder
and a transformer only and the transformer predicts RGB directly. That is the one
architecture in this table that is not a latent diffusion model. The Turbo
checkpoint is distilled to **4 steps**, and on it mflux ignores `--steps`,
`--guidance` and `--negative-prompt` (it warns when they are passed), so the profile
carries no guidance and the harness passes none. It measured **24.1 s/img** over
eight prompts, 23.6–24.9 s, run 2026-11-27 — inside the klein pair's own
run-to-run noise, on a different design. The CLI has no `--compute-precision` flag,
so none is recorded. Eight prompts, seed 42, 1024×1024; data in
[`reference/image-benchmark-iris.json`](../../reference/image-benchmark-iris.json).

**`boogu-turbo-q8`** — Boogu Image 0.1 Turbo, a **10B** model distilled with
decoupled DMD, and the largest image package in this repository at **20.3 GB**.
Guidance is distilled into the checkpoint, so `--guidance` and `--negative-prompt`
are accepted and ignored. The step count is the resolution's: mflux's own port notes
that **4 steps is enough up to about 768 px**, and that **1024×1024 wants 8**, which
is what this profile records. It measured **160.8 s/img** over eight prompts,
151.8–169.7 s, run 2026-11-27 — the second-slowest image row, ahead only of FLUX 3,
at **20.1 s/step**. The per-step cost is the parameter count, not the schedule.
Eight prompts, seed 42, 1024×1024; data in
[`reference/image-benchmark-boogu.json`](../../reference/image-benchmark-boogu.json).

## Image generation through mlx-gen (not mflux)

Three image models ship in
[`profiles/mflux-profiles.json`](../../profiles/mflux-profiles.json) — the file
groups *image* models, not mflux ones — but run through
[`mlx-gen`](https://github.com/lpalbou/mlx-gen)'s `mlxgen` console script, with
their own `invoke` argv. `qwen-image-4bit` is now **benchmarked** over the same 8
prompts: **124.9 s/img** (13.8 s/step, 9 steps) at **1024×1024**, the same size the
mflux rows render, so its image time is directly comparable to theirs — and it
lands between Z-Image Turbo and FLUX 3. `ernie-image-turbo-q8` is **benchmarked**
too: **123.5 s/img** (15.4 s/step, 8 steps) at **1024×1024**, and it lands just
above Z-Image Turbo. `bonsai-image-ternary-2bit` is **benchmarked** as well:
**28.4 s/img** (7.1 s/step, 4 steps) at **1024×1024** on `mlx-gen 0.41.1`
(the fix landed in **0.40.4**) — the
smallest measured package here, and the second fastest per image after klein.

| Setting | `bonsai-image-ternary-2bit` | `ernie-image-turbo-q8` | `qwen-image-4bit` |
| :--- | ---: | ---: | ---: |
| Model | `prism-ml/bonsai-image-ternary-4B-mlx-2bit` | `AbstractFramework/ernie-image-turbo-8bit` | `AbstractFramework/qwen-image-4bit` |
| Base model | `prism-ml/bonsai-image-ternary-4B-unpacked` | `baidu/ERNIE-Image-Turbo` | `Qwen/Qwen-Image` |
| CLI | `mlxgen` | `mlxgen` | `mlxgen` |
| Quantization | ternary 1.58-bit g128 (transformer); 4-bit text encoder | MLX affine, 8-bit | MLX mixed q4/q8 |
| Width × height | 1024 × 1024 | 1024 × 1024 | 1024 × 1024 |
| Steps | 4 | 8 | 9 |
| Guidance scale | 1.0 | 1.0 | 1.0 |
| Seed | 42 | 42 | 42 |
| On-disk | 3.6 GB | 11.5 GB | 16.2 GB |
| Licence | Apache-2.0 | Apache-2.0 | Apache-2.0 |

A size in this table is a profile **setting**, and it is not a limit of the model.
`qwen-image-4bit` was benchmarked at **1024×1024** — the same size the mflux rows
render — and `Qwen/Qwen-Image` itself is trained for far more: its own card's
`aspect_ratios` puts the square at **1328×1328** (and `16:9` at 1664×928), so
1024 here is a measurement setting rather than a ceiling.
`ernie-image-turbo-q8` was benchmarked at **1024×1024** as well, so all three
measured mlx-gen settings match the mflux rows — including
`bonsai-image-ternary-2bit`, which stayed unmeasured only while it did not run.

**Two sizes are not two measurements.** A profile setting and a benchmark result
are different things, and one column holding both is how a size nobody rendered
reads like a size somebody measured. Where a row carries a size but no `s/img`,
that size is the profile's request and nothing was produced at it.

**`bonsai-image-ternary-2bit`** — Bonsai Image 4B is a **ternary** (1.58-bit, one
scale per 128-weight group) deployment of the FLUX.2 Klein 4B architecture
(`model_index.json` → `Flux2KleinPipeline`), 4 steps at guidance 1.0 with a
FlowMatch-Euler sampler (shift 3.0), no CFG. The 3.88 GB payload includes a 4-bit
text encoder that is offloaded after prompt encoding, so the denoising loop keeps
only the compact transformer and VAE resident. Source:
[`prism-ml/bonsai-image-ternary-4B-mlx-2bit`](https://huggingface.co/prism-ml/bonsai-image-ternary-4B-mlx-2bit).

**`ernie-image-turbo-q8`** — ERNIE-Image-Turbo, MLX 8-bit weights in the
mlx-gen saved-weight layout (not a Diffusers `from_pretrained` checkpoint). The
uploader's own example runs **8 steps at guidance 1**. Source:
[`AbstractFramework/ernie-image-turbo-8bit`](https://huggingface.co/AbstractFramework/ernie-image-turbo-8bit).

**`qwen-image-4bit`** — Qwen-Image, MLX **mixed q4/q8** weights in the same
saved-weight layout (the transformer is 4-bit; the uploader keeps the sensitive
text encoder and VAE at 8-bit). It is the same family as the
`qwen-image-edit-*` packages already on disk, but a **text-to-image** checkpoint
rather than an editor. Source:
[`AbstractFramework/qwen-image-4bit`](https://huggingface.co/AbstractFramework/qwen-image-4bit).

None of the three accepts `--base-model` or `--compute-precision`: the `mlxgen`
CLI has neither flag, which is why each carries an explicit `invoke` template
instead of falling back to the generic mflux argv.

**`bonsai-image-ternary-2bit` did not run on a stock `mlx-gen 0.38.0`, and runs from 0.40.4.**
The rest of this section is the diagnosis that led to the upstream fix, kept
because the reasoning is what a reader needs to judge the fix. On 0.38.0 a
generation failed before the first step:

```text
AttributeError: 'BonsaiImage' object has no attribute 'compiled_predict_cache'
```

**Why it fails.** `BonsaiImage(Flux2Klein)` calls `nn.Module.__init__` and its own
`BonsaiImageInitializer`, not `Flux2Klein.__init__`. The
`compiled_predict_cache` field is created only by `Flux2Initializer.init`, which
that path never reaches, while the inherited `Flux2Klein.generate_image` reads
it. The other four fields that `Flux2Initializer._init_config` sets
(`prompt_cache`, `model_config`, `callbacks`, `tiling_config`) are already set by
`BonsaiImageInitializer`, so one field is missing, not a whole initializer. The
profile here is correct and the fault is upstream, reported as
[mlx-gen issue #22](https://github.com/lpalbou/mlx-gen/issues/22).

**Why `super().__init__()` is not the fix.** `Flux2Klein.__init__` would run
`Flux2Initializer.init`, loading standard FLUX.2 Klein weights and a standard
`Flux2Transformer`. Bonsai needs its own packed `Flux2KleinFastTransformer`,
4-bit Qwen3 text encoder and VAE definition. The minimal, targeted fix is to
build the one missing field in Bonsai's initializer:

```python
# src/mflux/models/bonsai_image/bonsai_image_initializer.py
from mflux.utils.compiled_predict_cache import CompiledPredictCache

    @staticmethod
    def _init_config(model, model_config: ModelConfig) -> None:
        model.prompt_cache = {}
        model.compiled_predict_cache = CompiledPredictCache()
        model.model_config = model_config
        model.callbacks = CallbackRegistry()
        model.tiling_config = None
```

**The upstream fix is not that patch, but it has the same shape.** In `mlx-gen
0.40.4`, `BonsaiImageInitializer.init` calls `Flux2Initializer._init_config(model,
model_config)` directly instead of rebuilding the five fields itself, so the
shared config — `compiled_predict_cache` included — comes from one place. No
local patch is involved.

**Verification.** Measured on the released wheel, with the venv clean of any
patch: a smoke run wrote a valid 1024×1024 PNG, then the full 8-prompt set wrote
**8/8** images, all 1024×1024, all eight SHA-256 hashes distinct, no
`AttributeError`. Steady state (first image dropped) **28.4 s/img** at **7.1
s/step**; the cold first image 28.7 s. Data in
[`reference/image-benchmark-bonsai.json`](../../reference/image-benchmark-bonsai.json),
table in [`evidence/image-benchmark-bonsai-2026-12-08.md`](../../evidence/image-benchmark-bonsai-2026-12-08.md).
The earlier patched 0.38.0 run reported in the issue measured 30.19 s/img; the
released fix is **~6% faster**, and this repository quotes only the stock number.

`ernie-image-turbo-q8` and `qwen-image-4bit` were each benchmarked over the full
8-prompt set on the same machine. ERNIE: **123.5 s/img** and **15.4 s/step** at
**1024×1024**, 8 steps, all 8 images written and verified
(`reference/image-benchmark-ernie.json`,
[`evidence/image-benchmark-ernie.md`](../../evidence/image-benchmark-ernie.md)).
Qwen: **124.9 s/img** and **13.8 s/step** at **1024×1024**, 9 steps, all 8 images
written and verified (`reference/image-benchmark-qwen.json`,
[`evidence/image-benchmark-qwen.md`](../../evidence/image-benchmark-qwen.md)).
ERNIE's per-prompt spread is under a second (123.18–123.91 s), where Qwen's is
wider (116.51–131.69 s).

## Video profiles

Video is a **third layer** with its own runners and its own file,
[`profiles/video-profiles.json`](../../profiles/video-profiles.json). mflux does not
generate video: [**mlx-gen**](https://github.com/lpalbou/mlx-gen) runs
Wan2.2, and [**VideoX-Fun-mlx**](https://github.com/dgrauet/VideoX-Fun-mlx) runs
CogVideoX-Fun.

| Setting | `wan22-ti2v-5b-q8` | `cogvideox-fun-1.5-5b-inp-q8` |
| :--- | ---: | ---: |
| Model (as the runner resolves it) | `AbstractFramework/wan2.2-ti2v-5b-diffusers-8bit` | `dgrauet/CogVideoX-Fun-V1.5-5b-InP-mlx-q8` |
| Base model | `Wan-AI/Wan2.2-TI2V-5B-Diffusers` | `alibaba-pai/CogVideoX-Fun-V1.5-5b-InP` |
| Runner | `mlxgen generate` | `python scripts/quick_infer.py` |
| Quantization | mixed q8 / BF16 | int8 (transformer block linears) |
| Width × height | 480 × 832 | 672 × 384 |
| Frames | 25 | 5 |
| fps | 16 | — (GIF) |
| Steps | 20 | 50 |
| Guidance | 5 | 6.0 |
| Seed | 42 | 42 |
| Output | `.mp4` | animated `.gif` |
| Licence | Apache-2.0 | **The CogVideoX License** |

`cogvideox-fun-1.5-5b-inp-q4` is not a third column because it runs **the same
settings as the q8**: 672×384, 5 frames, 50 steps, guidance 6.0, seed 42. Only the
weight file differs (13 GB against 15 GB, 247.7 s/clip against 262.1 s).

**`wan22-ti2v-5b-q8`** — Wan2.2 TI2V-5B is a 5B MoE video model with a Wan2.2-VAE
(16×16×4 compression), supporting text- and image-to-video up to 720P@24fps. The
canvas, frame count and step count here are a **conservative baseline for a 64 GB
machine** with `--low-ram`, deliberately smaller than the uploader's validation
profile (1280×704, 17 frames, 20 steps on 128 GB, which peaked near 104 GiB). The
licence is Apache-2.0, inherited from the base model.

Its `invoke` carries `--image {image}` and the profile sets
`accepts_input_image: true`, so a caller that has a first frame can pass it; a
caller with no image resolves the placeholder to nothing and the flag goes with
it, leaving a text-to-video run. Wan is the **only** video profile that takes an
image — `quick_infer.py` has no `--image`, so the CogVideoX profiles stay
text-to-video.

The weights that were measured are `AbstractFramework/wan2.2-ti2v-5b-diffusers-8bit`
(the `model` the profile resolves to); the **base model** they quantise is
upstream `Wan-AI/Wan2.2-TI2V-5B-Diffusers`, and the two are never the same file
on disk. This is not cosmetic: mlx-gen resolves a model from an alias, a Hugging
Face repo id, **or a local directory**. The local-directory form needs the family
hint:
`mlxgen capabilities --model ~/models/AbstractFramework/wan2.2-ti2v-5b-diffusers-8bit --family wan`
reports `wan.text-video`, so routing works. What that does not prove is that the
8-bit quantisation in that folder loads — the uploader's scheme and mlx-gen's
expectations may differ, and only a real run settles it. The Hugging Face cache copy
(`models--Wan-AI--Wan2.2-TI2V-5B-Diffusers`) is incomplete and should be ignored.

**`cogvideox-fun-1.5-5b-inp-q8`** — CogVideoX-Fun V1.5 5B is a diffusers-style DiT
ported to MLX; `quick_infer.py` writes an animated GIF and has its own defaults (used
here: 672×384, 5 frames, 50 steps, guidance 6.0). Its licence is **not** the
`apache-2.0` tag on the quant: the base model is under **The CogVideoX License**
(academic free, commercial registration-gated) — see [`LICENSES.md`](LICENSES.md).
The runner *code* (VideoX-Fun-mlx) is Apache-2.0; the *weights* are not.

A q4 quantisation of the same port (`cogvideox-fun-1.5-5b-inp-q4`, 13 GB) runs
at 247.7 s/clip against q8's 262.1 s (about 5.5% faster) at identical output
settings (672×384, 5 frames, 3.125 fps) — the only change is the weight file. The
q4 download is missing `spiece.model`; it is byte-identical to q8's tokenizer, so
copying that file (773 KB) completes it.

**The q4 is cheaper and more prompt- and seed-sensitive, and the q8 shares the
failure mode.** The timing tables above compare wall clock, not quality, and a
look at the files says they differ: on a snowy-fox prompt at seed 42 the q4 clip
resolved to green dither with a red shape, a q4 sunset at another seed was
coherent, and the q8 itself produced the same dither on that fox prompt at seed
42. So the failure tracks the prompt/seed pair rather than the weight file —
neither quant is "the same output" as the other across seeds, and a clip that
plays is not the same as a clip that shows the prompt. The timing row says which
is faster; only opening the file says which is usable.

A real run of either profile needs its runner installed and its model downloaded;
`scripts/measure/video-benchmark.py` refuses to start while any other GPU job is
active, and reads the finished clip's size, frame count, frame rate and duration
back with **ffprobe** rather than trusting the runner's log.

### `--frames` is not linear

Measured on `cogvideox-fun-1.5-5b-inp-q8`, and worth knowing before you tune it.
The pipeline decodes `(F-1)//4*4+1` frames, so the GIF is nine times out of ten
not the number you asked for, and a value the transformer cannot reshape aborts
the run:

| `--frames` | Frames in the written GIF | Note |
| ---: | ---: | :--- |
| 4 | **1** | Not four. The VAE's temporal compression collapses it. |
| 5 | **5** | The profile's value — and the cheapest usable one. |
| 6 | **5** | Same output as 5; the extra frames are not in the file. |
| 8 | **5** | Same as 5 too. |
| 13 | **13** | More frames *are* available: 13 decodes to 13. |
| 9 | — | `ValueError: [reshape] ...` |
| 17 | — | `ValueError: [reshape] ...` |
| 25 | — | `ValueError: [reshape] ...` |

Three consequences. **`--frames` must be `1 mod 4`** — 1, 5, 9, 13, … — because
the patch size is 2 and `frames // 2` has to divide evenly into the latent grid;
the odd values 9, 17 and 25 are rejected not for being odd but because they land
on the wrong slot. **`--frames 5` is the cheapest value that yields a usable
clip**, which is why the profile ships it; 13 gives a longer clip for more
compute, and this is not a ceiling. And **the runner's own `Saved N frames` log
line is unreliable** — it counts the decoded array, so `--frames 8` logs "Saved 8
frames" while the file holds 5. The harness counts with `ffprobe`, not that line.

## Running these yourself

The tables above describe the settings; these are the commands. Two tools, one GPU
— **never run two generation jobs at once**. The video harness checks this itself
(it refuses to start next to another GPU job), but if you are typing by hand, that
is on you.

### Image — mflux

The CLI is one-shot: it loads the model, generates, writes the PNG, exits. The
first image therefore includes model load and runs slower (~28 s for klein-q8),
which is why every `s/img` figure is the mean of the steady-state images with the
first left out. Output size is whatever `--height`/`--width` say.

```bash
# klein-q8 — the 24.0 s/image profile. Steps and guidance come from the model card.
mflux-generate-flux2 \
  --model mflux-community/flux2-klein-4b-mflux-q8 \
  --base-model flux2-klein-4b \
  --prompt "Photorealistic rainy-night street market in Istanbul, wet cobblestones" \
  --width 1024 --height 1024 --steps 4 --guidance 1.0 --seed 42 \
  --compute-precision float16 \
  --output market.png
```

```bash
# flux3-klein-q8 — the 180.6 s/image profile. Distilled: 16 steps, no guidance.
mflux-generate-flux3 \
  --model mflux-community/flux-3-image-klein-base-mflux-q8 \
  --base-model flux3-klein-base \
  --prompt "Minimalist swiss-style poster with the exact headline \"LOCAL FIRST\"" \
  --width 1024 --height 1024 --steps 16 --seed 42 \
  --compute-precision float16 \
  --output poster.png
```

`--guidance` is ignored on the FLUX 3 distilled checkpoint — passing it does
nothing rather than erroring, which is worth knowing before you tune it.

```bash
# z-image-turbo-q4 — the 95.8 s/image profile. Distilled: 9 steps, tool-default guidance.
mflux-generate-z-image-turbo \
  --model mflux-community/z-image-turbo-mflux-q4 \
  --base-model z-image-turbo \
  --prompt "Studio product shot of matte-black over-ear headphones on a seamless light-grey backdrop" \
  --width 1024 --height 1024 --steps 9 --seed 42 \
  --output headphones.png
```

```bash
# iris-turbo-q8 — the 24.1 s/image profile. Pixel-space, 4-step distilled: no VAE, no guidance.
mflux-generate-iris \
  --model mflux-community/iris-3b-turbo-mflux-q8 \
  --base-model iris-3b \
  --prompt "Minimalist swiss-style poster with the exact headline \"LOCAL FIRST\"" \
  --width 1024 --height 1024 --steps 4 --seed 42 \
  --output poster.png
```

On this checkpoint `--guidance`, `--steps` and `--negative-prompt` are ignored
(the CLI warns), and `--compute-precision` does not exist on `mflux-generate-iris`.

```bash
# boogu-turbo-q8 — the 160.8 s/image profile. 10B, DMD-distilled, 8 steps at 1024×1024.
mflux-generate-boogu \
  --model mflux-community/boogu-image-turbo-mflux-q8 \
  --base-model boogu-image-turbo \
  --prompt "Photorealistic rainy-night street market in Istanbul, wet cobblestones" \
  --width 1024 --height 1024 --steps 8 --seed 42 \
  --output market.png
```

The eight steps belong to the resolution: the port notes four is enough up to
about 768 px. Guidance is distilled in, so `--guidance` and `--negative-prompt`
are accepted and ignored; this CLI has no `--compute-precision` either.

To run the whole eight-prompt suite instead of one prompt:

```bash
python3 scripts/measure/image-benchmark.py --profile z-image-turbo-q4 --out-dir ~/Desktop/out
```

### Video — mlx-gen and VideoX-Fun-mlx

```bash
# wan22-ti2v-5b-q8 — the venv is not on PATH by default.
export PATH="$HOME/Sites/.mlxgen-venv/bin:$PATH"
mlxgen download --model Wan-AI/Wan2.2-TI2V-5B-Diffusers   # once
mlxgen generate \
  --model Wan-AI/Wan2.2-TI2V-5B-Diffusers \
  --prompt "a cup of coffee steaming on a windowsill, morning light" \
  --width 480 --height 832 --frames 25 --fps 16 \
  --steps 20 --guidance 5 --seed 42 \
  --low-ram --output clip.mp4
```

```bash
# cogvideox-fun-1.5-5b-inp-q8 — the runner writes a GIF, not an mp4.
python3 ~/Sites/VideoX-Fun-mlx/scripts/quick_infer.py \
  --model-path ~/Sites/VideoX-Fun-mlx/models/cogvideox-fun-q8 \
  --prompt "a cup of coffee steaming on a windowsill, morning light" \
  --width 672 --height 384 --frames 5 --steps 50 \
  --guidance-scale 6.0 --seed 42 \
  --output clip.gif
```

Two traps, both already hit here:

- `quick_infer.py`'s `--model-path` defaults to the uploader's own machine
  (`/Users/dgrauet/Work/...`). Always pass your own downloaded path.
- The CogVideoX weights download **very unevenly**. `huggingface_hub` with
  `HF_HUB_ENABLE_HF_TRANSFER=1` measured **0.40 MB/s** for this repo and stalled;
  plain `curl -C -` against the resolve endpoint measured **7.7 MB/s**, 19× faster,
  and resumed cleanly. If a large video download looks stuck, switch to curl.

To run the whole six-prompt video suite instead of one prompt:

```bash
python3 scripts/measure/video-benchmark.py \
  --profile cogvideox-fun-1.5-5b-inp-q8 \
  --repo ~/Sites/VideoX-Fun-mlx \
  --model ~/Sites/VideoX-Fun-mlx/models/cogvideox-fun-q8 \
  --out-dir /tmp/videorun --json-out /tmp/videorun/results.json
```
