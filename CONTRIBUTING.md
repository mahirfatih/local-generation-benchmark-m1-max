# Contributing

Thanks for your interest! This repository is primarily a benchmark snapshot, but
corrections and additional data points are welcome.

## Reporting a measurement

If you run either layer on different hardware, please include:

- Chip, RAM, macOS version
- The tool and its version (`mflux`, `VideoX-Fun-mlx` or `mlx-gen`)
- The model id and quantization
- The prompt and the per-run settings (size, steps, guidance, seed)
- The raw `--json-out` file, and the output itself

Open an issue or a pull request with the generated Markdown page under
`evidence/` and the JSON under `reference/`.

**A number without its output is not accepted.** The whole point of this
repository is that an image or a clip can be looked at, so a timing claim must
arrive with the file it timed.

## Pull requests

1. Fork the repository and create a topic branch.
2. Keep changes focused and reproducible.
3. Update `README.md` if you add or change results.
4. Run `./test/test.sh` before you push; it must pass. It needs no model and no
   network: syntax and naming, prompt sets, profiles, evidence links, licences,
   both harness selftests, the reference figures recomputed from the JSON and
   every model size against `profiles/*.json`, the Mermaid diagrams and their
   bar/label counts, the model map's files, PNGs and Hugging Face links, that
   every profile is named in every document that lists models, and that every
   index names every document and directory beside it.
5. Do **not** commit API keys, tokens or other secrets.

## A table of measured things is ordered by the measurement

When a page lists runs with their seconds, the rows go **fastest first** — images
as one block, clips as another, because the two units are not comparable and the
second block restarts at the top of its own scale. A row left where it was
inserted is how a model measured at 30 s ended up below one at 96 s on three
pages, and how a model re-measured at 512×512 kept its old 30 s row next to
1024×1024 neighbours: the number was right and the placement told a different
story.

The same list is written in more than one place — `README.md`, `README.tr.md`,
`docs/reference/COMPARISON.md`, the model map — so fix the order everywhere the
table appears. Search for the number to find them; `test/test.sh` step 12 catches a
model that is missing, not one that is merely out of order.

**A figure is written in more than one place too, and step 9 catches a stale
copy.** The same second also lives in a sentence, a table heading or a code
comment, where it reads as current fact long after the table beside it was
updated. A figure with a unit (`N.N s/img`, `N.N s/clip`), the image headline
restated (`N.N s buys a still`) or a per-model figure in parentheses — `(23.0 s)`,
how a table heading names it — must match the data; a line that keeps an old
figure on purpose must say it is old. The CHANGELOG and the dated `evidence/`
run reports are exempt, because they record what the figures were on their date.

**A number that was never measured must not look like one that was.** A profile
setting is not a result. Every profile here has now been measured, so this rule has
no live example — but it had one: `bonsai-image-ternary-2bit` named 1024×1024 for
months while producing no frame, so its row carried no `s/img`. If a profile ever
stops running again, keep the size and mark it unmeasured, and say which is which
**in the table itself**, not only in the prose around it — and when
two rows were measured at different sizes **or step counts**, say why they differ,
or the reader cannot tell a cheap model from a cheap measurement. `klein-base-q8`
is measured at **20 steps** against its distilled sibling's 4, so its `s/img` is
4.3× the sibling's while its `s/step` is *lower*; a table that shows only the two
per-image figures makes the base model look slow for the wrong reason.

## Which layer does my change belong to?

- **Images or video** — here.
- **Text, tokens per second, coding, hallucination, red-team** — a separate
  repository. Nothing text-related belongs in this one: no image or clip timing
  here comes from a text model, and mixing the two units into one table would
  make both unreadable.

## This repository is the source; the app is a consumer

The macOS app
[`mahirfatih/mlx-media-studio`](https://github.com/mahirfatih/mlx-media-studio)
ships the models this repository measures. The split is deliberate and it has a
direction:

| Repository | Local path | GitHub |
| :--- | :--- | :--- |
| This benchmark | `~/Sites/local-generation-benchmark-m1-max` | [`mahirfatih/local-generation-benchmark-m1-max`](https://github.com/mahirfatih/local-generation-benchmark-m1-max) |
| The app | `~/Sites/mlx-media-studio` | [`mahirfatih/mlx-media-studio`](https://github.com/mahirfatih/mlx-media-studio) |

Both are checked out **side by side under `~/Sites/`**, and the app's exporter
reads this checkout by default, so a model added here reaches the app by being
here and the app re-running its exporter.

**The measurement lives here. The app carries the result.**

| Thing | Lives here | The app's copy |
| :--- | :--- | :--- |
| `profiles/mflux-profiles.json`, `profiles/video-profiles.json` — argv, steps, seed, size, licence | **yes** | generated into `model-catalog.json` |
| `data/image-prompts.json`, `data/video-prompts.json` — the prompt sets | **yes** | none |
| `reference/image-benchmark.json` and its siblings — the raw seconds | **yes** | none; the app reads the figure its exporter derives |
| `evidence/` — the pages and the output images | **yes** | none |

So: **do not add app-side artifacts here, and do not let a copy of these files
live in the app.** A second copy is a copy that drifts — one did, and it fell to
3 of 7 image profiles, so a wrong path in the app's exporter quietly wrote a
catalog missing four models. The app now fails loudly instead of falling back.
If a change of yours needs to reach the app, it reaches it by being here and the
app re-running its exporter; never by hand-editing `model-catalog.json` there.

## Documentation language

Every technical document here is written in **English** — `README.md`, everything
under `docs/`, this file, `SECURITY.md`, `profiles/README.md`,
`scripts/README.md`, `test/README.md`, `evidence/README.md` and `CHANGELOG.md`.

**The one exception is [`README.tr.md`](README.tr.md)**, a full Turkish edition of
the front page. It is not a summary and it is not a link: it is the same content,
and gate step 12a and 12f read both files, so the two tables cannot drift apart
— a profile measured in one and missing from the other fails the build. Adding a
model means adding its row to both.

Quoting Turkish is not the same as writing in it. A Turkish model name, a Turkish
prompt, or a Turkish sentence quoted as evidence stays exactly as it was written,
because translating it would change the thing being measured. Those quotations
are always fine; a Turkish *paragraph* in an English document is not.

## Code style

- Python scripts should stay dependency-free (standard library only). The
  harnesses drive an external CLI; they do not import the model.
- Use clear, commented code and keep output human-readable.
- A new harness must have a `--selftest` that runs offline, and `test/test.sh`
  must call it.
