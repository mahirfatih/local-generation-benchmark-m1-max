# test

The offline gate. Everything here runs with Python 3 standard library only, no
model, no download and no network.

```bash
./test/test.sh
./test/test.sh --fast
```

## Every step, and what it proves

| Step | Checks | Catches |
| :--- | :--- | :--- |
| 1 | `py_compile` / `ast.parse` over `scripts/` | a syntax error |
| 1b | [`../scripts/checks/check-naming.py`](../scripts/checks/check-naming.py) | a source or data file that is not kebab-case |
| 1c | the profile-id table in [`../docs/guides/NAMING.md`](../docs/guides/NAMING.md), against `profiles/*.json` | a naming guide that names a profile that does not exist, points an id at the wrong repository, or has no row for a profile that was just added — and a table that reorganised under the checker, or an empty profile set, which would otherwise let the step pass by seeing nothing |
| 2 | [`../data/image-prompts.json`](../data/image-prompts.json) | a duplicate id, an empty prompt, an undeclared category |
| 3 | [`../data/video-prompts.json`](../data/video-prompts.json) | the same, for video |
| 4 | [`../profiles/`](../profiles/) | a profile with no licence, no settings or no command |
| 4b | a profile's `sources` link to its own model | a quant row pointing at the sibling precision instead of the weights it measured |
| 4c | a Hugging Face page for every `base_model` | a licence claim whose base weights have no page behind them |
| 4d | every profile's `device` field, against its own `invoke` template | a profile that never says whether it runs on CPU or GPU, or one that declares `gpu` while its command line passes a device flag |
| 5 | every `![...](...)` in [`../evidence/`](../evidence/) | a page pointing at an image or clip that is not there |
| 6 | [`../docs/reference/LICENSES.md`](../docs/reference/LICENSES.md) | the licence warning being dropped, so a gated model looks open — or a profile with no licence row at all |
| 7 | [`image-benchmark.py --selftest`](../scripts/measure/image-benchmark.py) | a command the harness builds that the PNG reader disagrees with |
| 8 | [`video-benchmark.py --selftest`](../scripts/measure/video-benchmark.py) | a command the harness builds that the `ffprobe` reader disagrees with |
| 9 | [`../reference/`](../reference/) | an absolute path in a committed result, or a figure in a sentence, a table heading or a code comment that the data does not support |
| 10 | every mermaid block, and `mmdc` when a renderer is present | an unclosed diagram, one that does not render, or an `xychart` whose bar count and axis labels disagree — a shape a real render accepts and draws wrongly |
| 11 | [`../docs/diagrams/model-map/`](../docs/diagrams/model-map/) | a poster whose PNG is the wrong width, or that is missing a Hugging Face link the tables publish |
| 12 | every document that lists models | a profile that was added to the JSON and forgotten in a README, a translation, or the comparison page |
| 12a | the summary table in each README, row by row, against `profiles/*.json` | a model that the page mentions elsewhere but that is missing from the first table a reader sees — the English README listed eight image rows against the Turkish one's ten |
| 12b | `SECURITY.md` against every non-permissive licence, and the model-map README against every measured image time | a restricted model the licence-hygiene page never names, or a timing the map draws but its README never quotes |
| 12c | each index page against the directory it indexes | an index that calls itself current while listing three of its four documents — `docs/reference/README.md` never named `ENVIRONMENT.md` |
| 12d | every smallest/largest package claim in the prose and the poster, against `profiles/*.json` | a size claim that describes the wrong model — six documents called Anima Turbo the smallest package on disk at 4.0 GB while Bonsai Image is 3.6 GB; and the day a new profile is measured, a sentence that still names the old smallest or largest |
| 12e | [`../CHANGELOG.md`](../CHANGELOG.md) — section names, dates, and the age of `[Unreleased]` entries | a release numbered like semver, two snapshots sharing a date, and an `[Unreleased]` entry that cites a commit older than the newest snapshot — which is how four entries written on 2026-12-06 came to describe work from 2026-11-30 |
| 12f | how many `step` calls [`test.sh`](test.sh) makes, against the count both READMEs state | a gate that grew while the prose still described the old one, which nothing else notices: the suite passes and the reader is told the gate covers less than it does |
| 13 | the model tables and the totals under them | a disk total that no longer equals the sum of the rows it sits under, or two documents claiming different inventories |

## Size claims, and what happens when a model is added

Several pages describe a model by its size on disk: the smallest package, the
largest image package. Those sentences are facts about
[`../profiles/`](../profiles/), not prose, so step 12d reads every one of them
and compares the figure beside the words with the JSON.

The answer depends on **which profiles the sentence is talking about**, so a
claim is read in its own scope:

| The sentence says | Compared against | Today |
| :--- | :--- | :--- |
| `measurable` · `ölçülebilir` | image profiles that have a timing row in `../reference/` | 4.0 GB, `anima-turbo-q8` |
| `image` · `görsel` | the image profiles only | largest 20.3 GB, `boogu-turbo-q8` |
| no qualifier | every profile, image and video | smallest 3.6 GB `bonsai-image-ternary-2bit`, largest 20.3 GB `boogu-turbo-q8` |

**When you add a profile**, the step tells you which sentences went stale rather
than letting them drift, so a model added tomorrow cannot silently leave a page
claiming the old smallest or largest. In practice:

- a new profile **bigger than Boogu's 20.3 GB** fails every "largest image
  package" sentence until they name it;
- a new profile **smaller than Bonsai's 3.6 GB with a timing row** fails the
  "smallest measurable package" sentences;
- a profile with **no timing row** is invisible to the `measurable` scope, which
  is deliberate: it keeps an unmeasured profile out of a claim it cannot support.
  Bonsai was the case this existed for — downloaded at 3.6 GB and unable to
  produce an image — and measuring it on `mlx-gen 0.41.1` (fixed in 0.40.4) moved the smallest
  claim onto it, which is the step doing its job rather than a reason to widen
  the scope.

Both scenarios were run against the real step before it landed, by adding a
24.0 GB profile and a 2.0 GB profile with a timing row, and checking that the
step failed with the model named in the message.

## What is deliberately **not** here

The real measurements need a downloaded model and a free GPU, so they are not in
this suite:

- [`../scripts/measure/image-benchmark.py`](../scripts/measure/image-benchmark.py)
  without `--selftest`
- [`../scripts/measure/video-benchmark.py`](../scripts/measure/video-benchmark.py)
  without `--selftest`
- [`../scripts/release/export-video-evidence.py`](../scripts/release/export-video-evidence.py)

They are run by hand on the host, and their outputs are committed under
[`../evidence/`](../evidence/) and [`../reference/`](../reference/). The suite
gates what it can gate offline; it does not pretend to reproduce a GPU.

## The whole suite

The consecutive steps are what CI runs — see
[`../.github/workflows/ci.yml`](../.github/workflows/ci.yml) — so a pull request
that breaks a link or a figure fails before review.

## Keeping the record, and the count

`12e` and `12f` are the two steps that watch the gate watching itself.

**`[Unreleased]` holds what changed since the last snapshot, nothing else.** This
repository does not issue versions, so a dated section is the release: when the
work is done, move its entries under a new `## [YYYY-MM-DD]` heading and leave
the file with no open section. `12e` fails if an `[Unreleased]` entry cites a
commit older than the newest snapshot, because that entry belongs in the
snapshot it was written for. It also rejects semver headings and out-of-order
dates.

**Adding a step means editing one sentence.** `12f` counts the `step` calls in
[`test.sh`](test.sh) and requires both READMEs to state the same number, so a
check cannot be added while the prose keeps advertising the old gate.

## Full lint

`test.sh` is the correctness gate. Whitespace, prose and YAML style are a separate
run: [`../scripts/lint.sh`](../scripts/lint.sh).
