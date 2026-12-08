# Image generation — seconds per image

**Date:** 2026-12-08. One `mflux-generate-*` process per prompt, run through [mflux](https://github.com/filipstrand/mflux), which is separate from the oMLX text server. Time is end-to-end wall clock, **model load included** (the CLI is one-shot).

| Model (profile) | Licence | Image | s/img | s/step | Size | OK |
|---|---|---:|---:|---:|---|:---:|
| `prism-ml/bonsai-image-ternary-4B-mlx-2bit` (bonsai-image-ternary-2bit) | apache-2.0 | `photoreal-market` | 28.68 | 7.17 | 1024×1024, 2.0 MB | ✅ |
| `prism-ml/bonsai-image-ternary-4B-mlx-2bit` (bonsai-image-ternary-2bit) | apache-2.0 | `portrait-hands` | 28.72 | 7.18 | 1024×1024, 1.8 MB | ✅ |
| `prism-ml/bonsai-image-ternary-4B-mlx-2bit` (bonsai-image-ternary-2bit) | apache-2.0 | `text-poster` | 28.46 | 7.12 | 1024×1024, 0.2 MB | ✅ |
| `prism-ml/bonsai-image-ternary-4B-mlx-2bit` (bonsai-image-ternary-2bit) | apache-2.0 | `composition-stilllife` | 28.14 | 7.04 | 1024×1024, 1.6 MB | ✅ |
| `prism-ml/bonsai-image-ternary-4B-mlx-2bit` (bonsai-image-ternary-2bit) | apache-2.0 | `stylised-risograph` | 28.37 | 7.09 | 1024×1024, 2.1 MB | ✅ |
| `prism-ml/bonsai-image-ternary-4B-mlx-2bit` (bonsai-image-ternary-2bit) | apache-2.0 | `product-headphones` | 28.19 | 7.05 | 1024×1024, 1.1 MB | ✅ |
| `prism-ml/bonsai-image-ternary-4B-mlx-2bit` (bonsai-image-ternary-2bit) | apache-2.0 | `photoreal-architecture` | 28.32 | 7.08 | 1024×1024, 1.9 MB | ✅ |
| `prism-ml/bonsai-image-ternary-4B-mlx-2bit` (bonsai-image-ternary-2bit) | apache-2.0 | `text-signage` | 28.59 | 7.15 | 1024×1024, 1.7 MB | ✅ |

_s/img is what a person waits for one finished image on this machine. Because each CLI call reloads the model, it is a cold number; the steady-state per-step cost is the `s/step` column._
