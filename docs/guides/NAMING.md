# Naming conventions

One rule for file names, and each language's own standard for the names inside
the file. This document says what the rule is and where it deliberately gives
way — so a name that looks wrong can be checked against a written decision
rather than a guess.

## File names — scripts and data

Every script and data file is named in **kebab-case**: lowercase letters and
digits, words separated by a single hyphen.

```text
image-benchmark.py     video-benchmark.py
check-naming.py        export-model-catalog.py
profiles/mflux-profiles.json
```

| Applies to | Extensions |
| :--- | :--- |
| Python | `.py` |
| JavaScript | `.mjs` · `.js` |
| Shell | `.sh` |
| Data | `.json` |

The name is everything before the final extension, so `scripts/measure/image-benchmark.py`
is one kebab-case name and `scripts/lint.sh` is another. A dotted stem is allowed
where the extension is already meaningful, so `settings.example.json` passes.

**Markdown is deliberately out of scope.** Documents here are named in
`UPPERCASE` — `README.md`, `CHANGELOG.md`, `PROFILES.md`, `COMPARISON.md` — which
is the convention a reader recognises before opening the folder, and which
kebab-case would destroy. The list is therefore the same one
[`scripts/checks/check-naming.py`](../../scripts/checks/check-naming.py) walks:
its `EXT` tuple is `.py`, `.mjs`, `.js`, `.sh`, `.json`, and no `.md` file can fail
gate step 1b.

**Why kebab-case.** The tooling is Python and shell under one `scripts/` tree, and
the repository keeps *one* file-name rule for all of it rather than one per
language. The cost is stated plainly: [PEP 8](https://peps.python.org/pep-0008/)
prefers `lowercase_with_underscores` for a Python *module*, and a hyphen is not
legal in an importable module name. None of these files is imported — each is
run as a program — so the deviation costs nothing here, and one rule is easier
to remember than two.

## File names — everything else

Kebab-case is the rule for scripts and data only. Everything else follows a
convention the repository does not own:

| Thing | Convention | Owner |
| :--- | :--- | :--- |
| Python packages / modules | `snake_case` | PEP 8 |
| Environment variables | `UPPER_SNAKE_CASE` | POSIX |
| JSON keys | `snake_case` | this repository |
| Profile ids | `kebab-case`, a short handle for the model — see [Profile ids](#profile-ids) | this repository |
| Git branches | `type/short-description` (`feat/`, `fix/`, `docs/`) | Conventional Commits |

## Profile ids

A profile id is the handle used on the command line (`--profile klein-q8`), in
the reference JSON, and in every evidence file name. It is kebab-case and shares
its spelling with the profile's `name` field, but it is **not** a copy of the
weight repository: the id names the model *as measured here*, so it drops the
publisher, the storage backend and the runner's suffix, which are already fixed by
the file the profile lives in.

Image profiles, then video. Every one of the fourteen is listed, because the
table is checked against `profiles/*.json` (see below) and a partial table would
be a table that passes while missing a row.

| Id | Weight repository | What the id drops |
| :--- | :--- | :--- |
| `klein-q4` | `Runpod/FLUX.2-klein-4B-mflux-4bit` | publisher, `FLUX.2-`, `4B`, `mflux` |
| `klein-q8` | `mflux-community/flux2-klein-4b-mflux-q8` | publisher, `flux2`, `mflux` |
| `klein-base-q8` | `mflux-community/flux-2-klein-base-4b-mflux-q8` | publisher, `flux-2-`, `4b`, `mflux` |
| `anima-turbo-q8` | `mflux-community/anima-turbo-mflux-q8` | publisher, `mflux` |
| `z-image-turbo-q4` | `mflux-community/z-image-turbo-mflux-q4` | publisher, `mflux` |
| `iris-turbo-q8` | `mflux-community/iris-3b-turbo-mflux-q8` | publisher, `3b`, `mflux` |
| `boogu-turbo-q8` | `mflux-community/boogu-image-turbo-mflux-q8` | publisher, `image`, `mflux` |
| `flux3-klein-q8` | `mflux-community/flux-3-image-klein-base-mflux-q8` | publisher, `image`, `base`, `mflux` |
| `ernie-image-turbo-q8` | `AbstractFramework/ernie-image-turbo-8bit` | publisher, `8bit` |
| `qwen-image-4bit` | `AbstractFramework/qwen-image-4bit` | publisher |
| `bonsai-image-ternary-2bit` | `prism-ml/bonsai-image-ternary-4B-mlx-2bit` | publisher, `4B`, `mlx` — the id names the quantisation, not the parameter count |
| `cogvideox-fun-1.5-5b-inp-q4` | `dgrauet/CogVideoX-Fun-V1.5-5b-InP-mlx-q4` | publisher, `mlx` |
| `cogvideox-fun-1.5-5b-inp-q8` | `dgrauet/CogVideoX-Fun-V1.5-5b-InP-mlx-q8` | publisher, `mlx` |
| `wan22-ti2v-5b-q8` | `AbstractFramework/wan2.2-ti2v-5b-diffusers-8bit` | publisher, `diffusers`, `8bit` |

The quantisation suffix (`-q8`, `-q4`, `-2bit`) is kept, because it is the axis
that differs between two profiles of the same model — `klein-q4` and `klein-q8`,
`cogvideox-fun-1.5-5b-inp-q4` and `cogvideox-fun-1.5-5b-inp-q8` — and a figure is
only meaningful against the precision it was measured at. Everything else is
dropped, which is why an id is shorter than the repository it names and must be
grepped for, not derived.

The id is stable across later renames of the upstream model: `reference/*.json`
and the committed outputs record it, so renaming it would break every link into
them.

## Evidence file names

Evidence files are named `<profile-id>--<prompt-id>.<ext>`:

```text
evidence/images/klein-q8--photoreal-market.png
evidence/images/iris-turbo-q8--text-poster.png
evidence/videos/cogvideox-fun-1.5-5b-inp-q8--motion-horse-gallop.gif
```

The double hyphen separates the profile from the prompt; a single hyphen separates
words inside either half. Because a kebab-case profile id already contains single
hyphens and never a double one, the `--` is unambiguous: it is the only boundary
in the name. That is what keeps the directory greppable by either axis —
`ls evidence/images/iris-turbo-q8--*` is one run's outputs, and
`*--text-poster.png` is one prompt across every model.

Both halves must already exist elsewhere in the repository: the profile half is a
key in `profiles/*.json`, and the prompt half is an `id` in `data/*-prompts.json`.
This is what gate step 5 relies on. It walks the `![](...)` targets in the
evidence pages and refuses any that does not resolve on disk, so a render that was
written under one id and linked under another fails there rather than in review.
The step is one-directional — it catches a missing file, not a stray one — which is
why an unreferenced `_1` file is allowed to sit in the same directory.

**The one exception: `_1`.** The sixteen superseded `klein-q4` and `klein-q8`
outputs from the guidance fix sit beside the current ones as
`<profile-id>--<prompt-id>_1.png`. The `_1` suffix marks a run that was kept for
comparison but is no longer the evidence for any figure: those files carry their
prompt's id and are **not** counted in the 80 PNGs the READMEs publish, and no
evidence page links to them. Only the name is retained; the numbers in them are
superseded in `reference/`.

## What is deliberately not enforced

- **Python module names** inside `scripts/` are not importable; they are run as
  programs. `import image_benchmark` is not a supported use.
- **Markdown headings** follow title case in English and sentence case in
  Turkish, per the surrounding document's language.
- **Commit subjects** follow Conventional Commits, not kebab-case.
