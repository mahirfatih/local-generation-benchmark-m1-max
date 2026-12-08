# Documentation

A map of the documents in this repository. The top-level
[`README.md`](../README.md) is the quick tour; start here when you want the
detail behind a figure, a setting or a licence reading. Each folder answers one
question — read the one that matches what you are doing.

This repository tries out and measures **image and video models running on
Apple's MLX framework**, through [mflux](https://github.com/filipstrand/mflux),
[mlx-gen](https://github.com/lpalbou/mlx-gen) and
[VideoX-Fun-mlx](https://github.com/dgrauet/VideoX-Fun-mlx).

## How the folders are organised

| Folder | The question it answers | Written or generated |
| :--- | :--- | :--- |
| [`reference/`](reference) | Which model, at what settings, under which licence, on what machine | written |
| [`guides/`](guides) | How do I work on this repository | written |
| [`diagrams/`](diagrams) | What does the whole thing look like, at a glance | **generated** from `model-map.html` |

A file marked **generated** is an output: editing it by hand is lost on the next
run, and each one is named with the script that rebuilds it.

## Start here

Every number in this repository comes from a run, and every run has a file. These
are the three ways in:

| If you want to… | Read |
| :--- | :--- |
| pick a model for a job | [`reference/COMPARISON.md`](reference/COMPARISON.md) |
| reproduce a run | [`reference/PROFILES.md`](reference/PROFILES.md) |
| ship an output commercially | [`reference/LICENSES.md`](reference/LICENSES.md) |
| understand what it ran on | [`reference/ENVIRONMENT.md`](reference/ENVIRONMENT.md) |

## Reference — what is in it right now

| Document | The question it answers |
| :--- | :--- |
| [`COMPARISON.md`](reference/COMPARISON.md) | Which layer, which model, for what — both layers on one page, every figure traced. |
| [`PROFILES.md`](reference/PROFILES.md) | What settings each layer runs with, why each value, and the exact commands to reproduce a run. |
| [`LICENSES.md`](reference/LICENSES.md) | What may be done with each model's output — "downloadable" is not "commercially usable". |
| [`ENVIRONMENT.md`](reference/ENVIRONMENT.md) | What it all ran on: the stack from Metal to the harness, a clean-macOS install, which binary each profile calls, and the four failures that look like something else. |

### How COMPARISON and PROFILES differ

- **COMPARISON.md** is the answer to a choice: it puts image and video side by
  side and says which to reach for. It is short and every row points at the run
  it came from.
- **PROFILES.md** is the answer to "how was it run": it carries the tables of
  settings, the reasoning, and the copy-pasteable commands, including the two
  traps already hit here (`quick_infer.py`'s default model path, and the uneven
  CogVideoX download).

## Guides — how do I work on this repository

| Document | The question it answers |
| :--- | :--- |
| [`NAMING.md`](guides/NAMING.md) | File-name and identifier conventions, and where they deliberately give way. |

## Diagrams — generated

| Document | What it is |
| :--- | :--- |
| [`model-map/model-map.html`](diagrams/model-map/model-map.html) | The model map: which generation model for which job. The interactive original, with a theme toggle. This is the **source**; the two PNGs are its output. |
| `model-map/model-map-light.png` · `model-map-dark.png` | **Generated** from the HTML by [`scripts/render/render-model-map.py`](../scripts/render/render-model-map.py), at 2000 px wide, once per theme. Light is the default. |

If a number in the poster changes, change it in the HTML and re-run the renderer
for both themes — gate step 11 fails if the HTML and the PNGs disagree.

## Where the detail is not

There is no `reference/MODELS.md` and no separate results page here: the model
inventory lives in [`profiles/`](../profiles/) and the runs themselves in
[`evidence/`](../evidence/). Each evidence page is one model, dated, with the
prompt and the seconds for every image or clip it wrote. This repository documents
two generation layers and nothing else.
