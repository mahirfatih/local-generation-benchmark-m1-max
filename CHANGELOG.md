# Changelog

All notable changes to this repository are recorded here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project uses
date-based snapshots rather than semver releases.

## [2026-12-08]

### Fixed — two model sizes, and two blind spots in the gate

- **CogVideoX q8 was 15 GB in five tables and 16 GB in the data; Wan2.2 was 17 GB
  in five and 16.9 GB in the data.** The total was right within rounding
  (144.2 against 145.1), so gate step 13 passed: it compared each table's sum with
  that document's own sentence, never a row with the profile it names. Both errors
  nearly cancelled, which is exactly how a size error hides. Every row is now
  compared against `profiles/*.json`, and the totals read ~145 GB.
- **`scripts/checks/` was missing from two indexes.** `check-naming.py` existed,
  gate step 1b called it, and `scripts/README.md` — the index of its own directory
  — never named it. Step 12c only ever globbed `*.md`, so it saw documents and not
  directories. It now checks both, and it immediately found `render/` missing too.

### Removed — every mention of oMLX

- **oMLX removed from every document it was not earning its place in.** It appeared
  38 times across 24 files, wrapped around the opening paragraph, an entire
  comparison table in `COMPARISON.md`, and a sentence in the header of every
  generated evidence page. None of it belonged here: this repository measures
  image and video generation and nothing else. The gate never caught it because no
  step asks whether a sentence is about the right project.
- **The opening paragraph now says what the repository is** — fourteen models
  across two layers, each timed end to end — instead of introducing a text server
  first.
- **The evidence-page header changed at its source.** That sentence was emitted by
  `image-benchmark.py` and `video-benchmark.py`, so the scripts and their eleven
  committed pages were corrected together; editing only the pages would have
  restored the sentence on the next run.

### Fixed — the machine was described from memory, and wrong

- **The READMEs said macOS 26.7.2 (25G332); the machine runs 27.2.1 (26B131).**
  Neither the gate nor four hand-audits caught it, because nothing compares a
  system fact with the system. The version was written down once and copied
  forward through every edit since.
- **The hardware table now names the whole machine.** It had machine, chip,
  memory and OS; it gains the bandwidth (400 GB/s), the disk, the Python and
  MLX versions, and the `mlx-gen`, `torch` and `transformers` versions that
  actually produced the numbers. A timing is only as good as the machine under
  it, and half that machine was missing.
- **`ENVIRONMENT.md` gains the same table at its top.** It documented the stack
  from Metal upward and never said whose Metal it was.

### Added — every profile says whether it runs on CPU or GPU

- **The question had no answer in the repository.** All fourteen profiles run
  entirely on the GPU — the three tools are MLX programs and `mx.default_device()`
  returns `Device(gpu, 0)` — but that was a fact about three external tools,
  inferred rather than recorded, and nothing said it. Every profile now carries
  `"device": "gpu"`, and [`PROFILES.md`](docs/reference/PROFILES.md) has a section
  with the full table, why there is no CPU mode to switch to, and what does run on
  the CPU (tokenisation, I/O, PNG encoding, `ffprobe` — not a model).
- **Gate step 4d enforces it.** A profile with no device, or one that declares
  `gpu` while its `invoke` passes a device flag, is a finding — verified by adding
  `--device` to Bonsai's template and watching it fail. The gate's own step count
  moved 23 → 24, and step 12f caught both READMEs still saying 23.
- **The answer is on the front page, with its "why".** The first version of this
  put the table only in `PROFILES.md` and left a one-line "see PROFILES" in the
  README, which answers *what* and not *why*. Both READMEs now carry the table
  under **Neyin nerede çalıştığı / What runs on the GPU**, inside the Environment
  section: why it is all fourteen (MLX defaults to the GPU and no CLI here has a
  device flag), what does reach the CPU (tokenisation, timing, PNG encoding,
  `ffprobe` — not a model's share), and why Bonsai's text-encoder offload is a
  memory decision rather than a CPU path. Step 4d fails if either README loses the
  section or stops naming a profile inside it.

### Added — the documentation says which question each page answers

- **`docs/README.md` is a map, not a list.** It now separates the folders by the
  question they answer (`reference/` = which model, `guides/` = how do I work on
  this, `diagrams/` = what does it look like), marks which files are written and
  which are **generated** by a named script, and opens with a four-row "if you
  want to… read this" table. It also said "How the two documents differ" over
  four documents, which was true when it was written.
- **`CONTRIBUTING.md` states the documentation language.** Every technical
  document is English; `README.tr.md` is the one exception and is a full edition
  rather than a summary, which is why steps 12a and 12f read both files and a
  profile missing from one fails the build. Quoting Turkish is distinguished from
  writing in it.
- **`SECURITY.md` has a scope table.** A benchmark repository cannot be attacked,
  but it can be wrong in ways that look authoritative: a licence misread, a
  figure that does not trace to a run, a model named that was never measured.
  Saying that out loud is more useful than implying a threat model it does not
  have.

### Added — a bar chart cannot point at the wrong model

- **Step 10 counts bars against axis labels.** An `xychart-beta` with 11 values
  and 10 labels renders perfectly and puts a value under the wrong model name.
  `mmdc` cannot see it: the picture is valid, it just says something untrue.
  The step now compares the counts and refuses a bar that is not a number, and it
  was verified by deleting one bar and watching it fail. Taken from the
  `mermaid-structure` check in a sibling project, which counts shapes for the same
  reason; that project cannot render at all, where this one renders every block.

### Added — Bonsai Image is measured, and the tables stop excluding it

- **`bonsai-image-ternary-2bit` has a timing row.** It was the last profile the
  summary tables left out, because on stock `mlx-gen 0.38.0` it failed before the
  first step: `BonsaiImageInitializer` never built `compiled_predict_cache`, which
  the inherited `Flux2Klein.generate_image` reads. `mlx-gen 0.40.4` fixes it —
  `BonsaiImageInitializer.init` now delegates to `Flux2Initializer._init_config`,
  as [PR #31](https://github.com/lpalbou/mlx-gen/pull/31) describes it, "Bonsai now
  starts from the same state as FLUX.2 Klein" — and the profile was measured on
  `mlx-gen 0.41.1`, a released wheel, with **no local patch**:
  **28.4 s/img** (7.1 s/step, 4 steps), 8/8 prompts, all 1024×1024, eight distinct
  hashes. Cold first image 28.7 s. Data in
  [`reference/image-benchmark-bonsai.json`](reference/image-benchmark-bonsai.json),
  run report in
  [`evidence/image-benchmark-bonsai-2026-12-08.md`](evidence/image-benchmark-bonsai-2026-12-08.md).
  The issue's earlier patched-0.38.0 run measured 30.19 s; only the stock number
  is quoted here. The fix landed in **0.40.4**, not 0.41.1: 0.41.1 is simply the
  version installed when the measurement ran, and the two are worth keeping apart
  so the next reader does not think a single release both fixed and was tested.
- **The diagnostic section in `PROFILES.md` is kept as history.** The reasoning —
  why `super().__init__()` would load the wrong weights, and why one field was
  missing rather than a whole initializer — is what the upstream fix followed, so
  it stays, headed as resolved.

### Changed — claims that were true only while Bonsai could not run

- **"The smallest measurable package" is now Bonsai (3.6 GB), not Anima (4.0 GB)**
  in `README.md`, `README.tr.md`, `SECURITY.md`, `COMPARISON.md`,
  `LICENSES.md` and the model-map README. The phrase was honest only for as long
  as Bonsai carried no timing row; measuring it made the sentence wrong. Two
  claims were deleted rather than rewritten where the smallest-ness was not the
  point of the sentence — Anima's licence is, and `SECURITY.md` now says 4.0 GB is
  "among the smallest" and keeps the licence in focus.
- **The gate no longer skips a profile.** `SKIP` is empty in step 12a, step 12b
  quotes every measured image time (11, not 10), and `test.sh` has `LABELS`
  entries for Bonsai in both tables. Step 12d's floor drops from nine size claims
  to seven because two were retired on purpose, and the comment beside it says so.
- **The charts and counts move with it.** The mermaid bar chart gains a
  `bonsai-image` bar at 28.4 s and the spread becomes 7.9×; both READMEs, the
  evidence index and the repository trees say **88 PNGs** (eleven models × eight
  prompts) rather than 80.

## [2026-12-06]

### Added — three gate steps, because four documents had drifted

- **`12a` reads the summary table row by row.** Step 12 asks whether a document
  names a model *anywhere*, which is how the English README kept a model in the
  prose, the per-image table and the mermaid chart while the first table — the
  one a reader opens — was missing the row. `12a` requires every measured profile
  to have a row in both READMEs' summary tables, and excludes Bonsai, which has
  never produced an image.
- **`12b` covers the two documents no other step reads.** `SECURITY.md` must
  name every profile whose licence is not `apache-2.0` or MIT, matched on its
  bullet heading rather than a bare word; and the model-map README must quote
  every measured image timing.
- **`1c` checks the naming guide's profile-id table** against
  [`profiles/`](profiles/) in both directions. It fails when it can see nothing
  — an empty profile set, a table that no longer parses, fewer than 14 rows, or a
  duplicated id — because a table check that matches nothing passes on nothing.
- **`12d` checks every size claim in the prose and the poster** against the
  profile JSON, in both directions. The scope comes from the sentence:
  `measurable`/`ölçülebilir` compares against image profiles that have a timing
  row (4.0 GB, `anima-turbo-q8`), `image`/`görsel` against the image set (20.3 GB,
  `boogu-turbo-q8`), and an unqualified claim against every profile including
  video (3.6 GB, `bonsai-image-ternary-2bit`). It reads Turkish as well as
  English, and counts what it matched: below nine claims it fails rather than
  reporting success over an empty set.
- **`12e` keeps the CHANGELOG honest.** This file records date-based snapshots,
  so it fails when a section is named like a semver release, when two snapshots
  carry the same date or sit newest-last, and when an `[Unreleased]` entry cites
  a commit older than the newest snapshot — which is what happened here, where
  four entries written on 2026-12-06 described work from 2026-11-30.
- **`12f` keeps the gate count in the prose equal to the gate.** The number of
  steps is read out of [`test/test.sh`](test/test.sh), and both READMEs must
  state it; adding a check without updating the sentence that counts them now
  fails.

### Fixed — documents that had drifted from the models they describe

- **The English README's summary table had lost two rows.** Iris-3B Turbo and
  Boogu Image Turbo were in the Models table, the per-image table, the prose and
  the mermaid chart, while the summary stopped at eight image rows against the
  Turkish one's ten. Both rows are back, in `s/img` order.
- **The Turkish README had no Contributing section** — the one structural
  difference between the two: 14 sections against 15, with a contents table that
  went straight from Links to Notes. Katkı is now section 12.
- **`SECURITY.md` said "Two are capped or gated" and named FLUX 3 and
  CogVideoX.** Anima Turbo is non-commercial outright — the one model here you
  cannot ship at any revenue — and had been measured since `87604ea` without
  reaching the licence-hygiene page. Now four, with Anima first.
- **The model map's README quoted eight of the ten timings** and called the range
  an 8× spread. It now gives 24.1 s for Iris-3B Turbo and 160.8 s for Boogu, and
  the 7.8× spread the poster's own label computes (23.0 s against 180.6 s).
- **`docs/reference/README.md` did not index `ENVIRONMENT.md`**, which is the one
  gap `12c` exists for. Both poster PNGs were re-rendered from the corrected HTML
  (2000×6690).

### Fixed — the smallest package is Bonsai at 3.6 GB, not Anima at 4.0 GB

- **Six documents called Anima Turbo the smallest package on disk**, including
  the poster itself. Bonsai Image was added to the profiles (`f3491cc`) before
  Anima was measured (`87604ea`), so the claim was wrong from the day it was
  written. The pages affected were `README.md`, `README.tr.md`, `SECURITY.md`,
  `COMPARISON.md`, `LICENSES.md` and the model-map README.
- **The claim is now "smallest measurable package".** Bonsai is downloaded and
  listed, so it stays in the inventory — but it has never produced an image and
  carries no timing row, because it does not run on stock `mlx-gen 0.38.0` (see
  the Bonsai entry under [2026-11-27]). Anima is the smallest profile that has
  been timed, so every claim now says *measurable*, and the poster names the
  excluded model rather than leaving it implicit.
- **`klein-q4` is "the smaller of the pair", not "the smallest on disk".** Three
  sentences called it the smallest at 4.3 GB while making a point about its 8-bit
  sibling; that is what they meant. The `LICENSES.md` heading moved from "the
  smallest file is the one you cannot ship" to "the cheapest file", which is the
  property that makes the point.

## [2026-11-27]

### Added — two non-FLUX image models measured: Iris-3B Turbo and Boogu Image Turbo

- **`iris-turbo-q8`** — `mflux-community/iris-3b-turbo-mflux-q8`, Apache-2.0,
  8.0 GB. A 3B **pixel-space** model: no VAE, no latent, the transformer predicts
  RGB. 4-step distilled, so `--steps`, `--guidance` and `--negative-prompt` are
  ignored by mflux and the profile carries no guidance. Measured **24.1 s/img**
  over eight prompts at 1024×1024 (23.6–24.9 s), seed 42, run 2026-11-27. Data in
  [`reference/image-benchmark-iris.json`](reference/image-benchmark-iris.json),
  page in [`evidence/image-benchmark-iris-2026-11-27.md`](evidence/image-benchmark-iris-2026-11-27.md).
- **`boogu-turbo-q8`** — `mflux-community/boogu-image-turbo-mflux-q8`, Apache-2.0,
  **20.3 GB**, the largest image package here. 10B, DMD-distilled; mflux's port
  notes 4 steps only holds up to about 768 px, so 1024×1024 is measured at **8
  steps**. Measured **160.8 s/img** (151.8–169.7 s) at 20.1 s/step, run
  2026-11-27. Data in
  [`reference/image-benchmark-boogu.json`](reference/image-benchmark-boogu.json).
- Both are `mflux-generate-*` profiles, so the harness needed no new argv rule:
  neither CLI has `--compute-precision`, and the harness only passes flags a
  profile records. The two models were added to every listing document, the
  licence table, both disk totals (`~116` → `~144 GB`), the model map (HTML and
  both PNGs) and the `known` figures in `test/test.sh`.
- **New gate step 4c keeps the base-model link.** A profile's `sources` must now
  carry a Hugging Face page for its `base_model`, not just its own weights: a new
  quant is a copy-paste, and the base URL is what goes missing while the licence
  claim still cites it. Sources may be non-HF (the mlx-gen profiles link the
  runner's GitHub), and the step is offline — resolution of the URLs is checked
  by hand at release time.

### Fixed — stale output counts and the gate's step list

- **The output badge, the directory tree and the model-map card still said 64
  PNGs** after Iris and Boogu brought the current set to 80 (ten models × eight
  prompts, plus 18 clips). All three now say 80; the card's total goes from 82 to
  98. The sixteen superseded `*_1.png` files are not counted, matching the
  convention the card used before. Both poster PNGs were re-rendered.
- **`test/README.md` listed thirteen steps while the gate runs sixteen named
  checks.** Added the `1b`, `4b` and `4c` rows — `4c` being the new base-model
  link check — and made both READMEs state the count explicitly instead of
  calling it "fourteen steps".
- **`PROFILES.md` gained copy-paste commands for the two new profiles**, with
  the missing guidance and precision flags called out rather than silently
  omitted.

### Fixed — Bonsai Image's missing cache field identified and verified locally

- **`bonsai-image-ternary-2bit` failure traced to one missing field.** On stock
  `mlx-gen 0.38.0`, `BonsaiImage` used its own initializer, so
  `compiled_predict_cache` was never built while the inherited generation path
  read it, raising `AttributeError` before the first step. Calling
  `super().__init__()` would load standard FLUX.2 Klein components instead of
  Bonsai's packed transformer; constructing `CompiledPredictCache()` in
  `BonsaiImageInitializer._init_config` fixed it. A local patch produced 8/8
  images at 1024×1024, and the diagnosis and run are in
  [mlx-gen issue #22](https://github.com/lpalbou/mlx-gen/issues/22). No timing
  or evidence row changed here: the fix is upstream and not yet in a released
  wheel, so the profile stays **known-broken** until it can be measured on the
  stock stack.

### Added — the gate checks licence coverage and that the disk totals add up

- **Step 6 is now coverage, not keywords.** It asserted that `LICENSES.md` still
  contained three licence names; it did, while the table listed 5 of 12 profiles.
  `anima-turbo-q8` is non-commercial outright — no revenue threshold, no
  registration path — and had no row at all, so a reader who opened only that page
  could have shipped it. Every profile's model id must now appear as a table row,
  read from the first cell rather than the file body: a substring test passes on
  the source list at the bottom, which is how the first version of this check
  missed the row it was written for.
- **Step 13 sums every model table and compares it with the total beneath it.**
  Both READMEs claimed `~96 GB` while their twelve rows summed to 115.9 GB, and
  `ENVIRONMENT.md` claimed 68 GB and called it "the same total the README states".
  Two documents agreeing made the wrong number look sourced; only `du` settled it
  at 115.8 GB. The step also fails when the three documents disagree with each
  other, so one of them cannot drift into describing a repository that no longer
  exists.

### Added — the gate catches a stale figure written in prose, not only in a table

- **Step 9 now reads the sentences and the headings, not just the table rows.** A
  re-measurement updated the tables and the surrounding prose but left the
  superseded klein numbers in three places that read as current fact: the poster
  comparison's heading, its own caption, and the `klein-q8` argv comment. Every
  one was a figure the data no longer produces, and none was a table row, which
  is why the step missed all three and a person found them instead.
- A figure with a unit (`N.N s/img`, `N.N s/clip`), the image headline restated
  (`N.N s buys a still`) or a per-model figure in parentheses — `(23.0 s)`, how a
  table heading names it — must be one of the measured values. A clip's length in
  seconds, a per-step cost and a range bound are derived numbers and are left
  alone, and a line that keeps an old figure on purpose passes by saying so. The
  CHANGELOG and the dated `evidence/` run reports are exempt: they record what the
  figures were on their date, and a later re-measurement supersedes their numbers
  without making the record wrong.
- `z-image-turbo-q4` at **95.8 s** was also added to the recomputed set; it had
  never been checked.

### Fixed — the harness dropped `guidance_scale`, and the two klein figures were re-measured

- **`build_argv` never passed `--guidance`.** It read steps, seed and precision
  from the profile but not the guidance scale, so every mflux run used the tool's
  own default (**3.5**) whatever the profile said. Two runs of `klein-q8` at seed
  42 differing only in `--guidance 1.0` wrote different PNGs (`646ce7ff…` against
  `8d6765ade…`), which is how it was found. The field now reaches the command
  line, and `--selftest` names the two profiles added below.
- **`klein-q8` and `klein-q4` were re-measured** because of it; they are the only
  two rows affected (every other profile either carries no `guidance_scale` or
  runs through an `invoke` template that already substituted `{guidance}`).
  - `klein-q8`: **22.5 → 24.0 s/img** (5.6 → 6.0 s/step).
  - `klein-q4`: **23.8 → 23.0 s/img** (5.9 → 5.7 s/step).
  - **The order between them flipped**, and that is the honest reading: a ~5 % gap
    on one machine is run-to-run noise, so the two quantisations are presented as
    a **tie** and every table that ranked them was corrected. The decision they
    support is unchanged — pick on disk and memory, where the 4-bit wins by
    3.7 GB — but the "q8 is the fastest, q4 is slower" claim is gone from
    `README.md`, `README.tr.md`, `COMPARISON.md`, `PROFILES.md`, the poster and
    its README. The superseded figures are named where the change would otherwise
    look like an erratum. Gate pins and both evidence pages were regenerated from
    the new raw data.

### Added — two more mflux image profiles, measured

- **`anima-turbo-q8` and `klein-base-q8`** join
  [`profiles/mflux-profiles.json`](profiles/mflux-profiles.json), and the harness
  now passes a profile's `guidance_scale` on the command line.
  - `anima-turbo-q8` is **Anima Turbo**, a 4.0 GB community Q8 conversion by
    MFlux-Community (upstream `circlestone-labs/Anima`, **non-commercial
    licence**). **Benchmarked** over the same 8 prompts at **1024×1024**: **36.4
    s/img**, 4.6 s/step, 8 steps —
    [`reference/image-benchmark-anima.json`](reference/image-benchmark-anima.json)
    and [`evidence/image-benchmark-anima.md`](evidence/image-benchmark-anima.md).
    The smallest package in the set and the cheapest step, but third-fastest
    image, not first.
  - `klein-base-q8` is the distilled `klein-q8`'s **non-distilled twin**
    (`black-forest-labs/FLUX.2-klein-base-4B`, Apache-2.0, same 4B, same MLX
    8-bit layout). It runs **20 steps against the distilled model's 4** and
    measured **97.1 s/img**, 4.9 s/step —
    [`reference/image-benchmark-klein-base.json`](reference/image-benchmark-klein-base.json)
    and [`evidence/image-benchmark-klein-base.md`](evidence/image-benchmark-klein-base.md).
    Its per-step cost is *lower* than its sibling's (4.9 s against 5.6 s), so the
    4.3× per-image gap is the schedule, not the architecture.
- **The image harness now passes `--guidance`.** `build_argv` read steps, seed
  and precision from the profile but dropped `guidance_scale`, so every mflux run
  used the tool default (3.5) whatever the profile said. Two runs of `klein-q8` at
  seed 42 differing only in `--guidance 1.0` wrote different PNGs
  (`646ce7ff…` against `8d6765ade…`), which is how it was found. The flag now
  reaches the command line, and `--selftest` names the two new profiles.

### Added — three mlx-gen image profiles, and a source image for Wan

- **`bonsai-image-ternary-2bit`, `ernie-image-turbo-q8` and `qwen-image-4bit`**
  join [`profiles/mflux-profiles.json`](profiles/mflux-profiles.json). They are
  image models, so they live in the image file, but they run through **`mlx-gen`**,
  not mflux — each carries its own `invoke` and an explicit
  `"runner": "mlx-gen"`, and none takes `--base-model` or `--compute-precision`.
  - `qwen-image-4bit` is Qwen-Image in the MLX mixed q4/q8 saved-weight layout —
    the transformer at 4-bit, the text encoder and VAE at 8-bit. **Benchmarked**
    over the full 8-prompt set at **1024×1024**: **124.9 s/img**, 13.8 s/step, 9
    steps, all
    8 images written and verified —
    [`reference/image-benchmark-qwen.json`](reference/image-benchmark-qwen.json) and
    [`evidence/image-benchmark-qwen.md`](evidence/image-benchmark-qwen.md).
  - `ernie-image-turbo-q8` is ERNIE-Image-Turbo in the MLX 8-bit saved-weight
    layout. **Benchmarked** over the full 8-prompt set at **1024×1024**: **123.5
    s/img**, 15.4 s/step, 8 steps, all 8 images written and verified —
    [`reference/image-benchmark-ernie.json`](reference/image-benchmark-ernie.json)
    and [`evidence/image-benchmark-ernie.md`](evidence/image-benchmark-ernie.md).
  - **`bonsai-image-ternary-2bit` does not run** on `mlx-gen 0.38.0`: the Bonsai
    model's own initializer never builds `compiled_predict_cache`, which the
    `Flux2Klein` generation path it inherits then reads, so every run raises
    `AttributeError` before the first step. The profile is correct — the fault is
    upstream, reported as
    [mlx-gen issue #22](https://github.com/lpalbou/mlx-gen/issues/22) — and the row
    is kept as **known-broken** rather than removed, so the fix can be verified
    against a real run when it lands.
- **`wan22-ti2v-5b-q8` takes a first frame.** Its `invoke` gains
  `--image {image}` and the profile sets `"accepts_input_image": true`, so a caller
  with an image can animate a still; without one the flag resolves away and the run
  stays text-to-video. The CogVideoX profiles get no such flag — `quick_infer.py`
  has no `--image`.

### Changed — the video prompt set grew from four prompts to six

- **Two prompts added**: `scene-sunset-ocean` (scene) and `motion-snowy-fox`
  (motion), in [`data/video-prompts.json`](data/video-prompts.json). The video
  benchmark now runs three profiles over six prompts, and every `s/clip` figure
  moved with it: CogVideoX int8 **266.1 → 262.1 s**, int4 **256.3 → 247.7 s**,
  Wan2.2 **285.9 → 255.6 s**. All 18 clips are committed in
  [`evidence/videos/`](evidence/videos/) and the regenerated page is
  [`evidence/video-benchmark-2026-11-12.md`](evidence/video-benchmark-2026-11-12.md).
- **Wan2.2's per-clip time is the most prompt-dependent of the three.** On the
  same six prompts it spans 233.7–299.8 s — the two added prompts cost ~64 s more
  than the four originals — where CogVideoX spans under 17 s. The mean is still
  the published figure, but the range is stated beside it.

### Fixed — the CogVideoX `--frames` rule, and a quality caveat for the q4

- **`--frames` must be `1 mod 4`, and 5 is not a ceiling.** The `--frames` notes
  in [`docs/reference/PROFILES.md`](docs/reference/PROFILES.md) and
  [`evidence/video-benchmark-2026-11-12.md`](evidence/video-benchmark-2026-11-12.md)
  said the model "tops out at 5 frames". It does not: the pipeline decodes
  `(F-1)//4*4+1` frames, so `--frames 13` decodes to **13**, and `--frames 9`,
  `17` and `25` are the values that abort — not because they are odd but because
  they miss the `1 mod 4` slot. `--frames 5` remains the profile's value as the
  cheapest usable one.
- **The q4 is 4% faster and more prompt- and seed-sensitive — and so is the q8.**
  The q4 row said "identical output"; the timing is identical in shape but the
  picture is not. On a snowy-fox prompt at seed 42 the q4 resolved to green
  dither with a red shape, a q4 sunset at another seed was coherent, and the q8
  produced that same dither on the fox prompt at seed 42 — so the failure tracks
  the prompt/seed pair, not the weight file. The video page and `PROFILES.md` now
  say a fast q4 row is a compute measurement, and the file is the only proof of
  quality.
- **The q4 and q8 snowy-fox clips are committed as evidence**, in
  `evidence/videos/cogvideox-fun-1.5-5b-inp-{q4,q8}--snowy-fox-s42`, outside the
  timed tables because the prompt is not in `data/video-prompts.json`. They are
  the proof for the pairing above: on this prompt at seed 42 both quantisations
  produced the same dither.

### Added — the 4-bit klein, a fourth image profile

- **`klein-q4`** — FLUX.2 klein 4B (`black-forest-labs/FLUX.2-klein-4B`), MLX 4-bit
  via `Runpod/FLUX.2-klein-4B-mflux-4bit`, the 4-step distilled 4B model one
  quantisation step below `klein-q8`. **Apache-2.0**. Eight prompts, **23.8 s/img**
  (`s/img`: mean of the seven steady-state images, the first dropped for model load).
  It is the smallest profile on disk (4.3 GB) and **not** the fastest: at 23.8 s it
  is **+1.3 s (+5.8 %)** behind the 8-bit sibling, because the checkpoint ships its
  own 4-bit weights that are dequantised on the fly, so the saving is disk and
  memory rather than compute. The profile needs no `--compute-precision` flag. Data
  in `reference/image-benchmark-klein-q4.json`; evidence in
  `evidence/image-benchmark-klein-q4-2026-11-17.md`.

### Added — Z-Image Turbo, a third image profile

- **`z-image-turbo-q4`** — Z-Image Turbo (`Tongyi-MAI/Z-Image-Turbo`), MLX 4-bit via
  `mflux-community/z-image-turbo-mflux-q4`, a 9-step distilled 6B DiT, **Apache-2.0**.
  Eight prompts, **95.8 s/img** (`s/img`: mean of the seven steady-state images, the
  first dropped). It lands between the two FLUX models — ~4.3× slower than `klein-q8`
  (22.5 s) and ~1.9× faster than `flux3-klein-q8` (180.6 s). Profile in
  `profiles/mflux-profiles.json`; data in `reference/image-benchmark-zimage.json`;
  evidence in `evidence/image-benchmark-zimage-2026-11-14.md`.
- **A correction it surfaced:** the documented `--compute-precision float16` no longer
  exists in mflux 0.38.0 (shipped by `mlx-gen` 0.38.0). The new profile carries **no**
  precision flag; the two FLUX profiles retain the value from the run that produced
  their figures, but a fresh run on the current venv fails on that flag until it is
  dropped. Noted in `docs/reference/PROFILES.md` and `profiles/mflux-profiles.json`.

### Fixed — the FLUX 3 average, and a tolerance that let it drift

- **The published `s/img` for FLUX 3 was 180.4 s; the data gives 180.55.** The
  eight runs are 191.0 (the first, which pays model load), then 180.36, 180.42,
  180.41, 180.57, 180.12, 180.47, 181.52 — mean **180.55 s**, which rounds to
  **180.6**, not 180.4. The number had been carried since before the last run
  landed and was never recomputed. Corrected in `README.md`, `README.tr.md`,
  `docs/reference/COMPARISON.md` and `docs/reference/PROFILES.md`.
- **`test/test.sh` step 9 compared with a 0.5 s tolerance, which is why the
  error survived.** The documents round to one decimal, so the widest a correct
  figure can be off is 0.05 s; the test now uses that bound, and names the data
  value to three decimals when it fails. The old tolerance would also have
  accepted 180.5 and 180.0 for the same run.

### Fixed — the video average, frozen paths, and a guard that watched the wrong repository

- **The published `s/clip` was one sample, not the mean.** The four CogVideoX
  clips are 265.17, 267.19, 266.27, 265.96 s — mean **266.15**, median 266.12.
  The documents said **265.9**, which was the last one rounded, presented as the
  model's typical time. Corrected to **266.1**, with the 265.2–267.2 s spread
  stated beside it.
- **The averaged values are now defined, not implied.** `s/img` is the mean of
  the steady-state images with the first (the one that pays model load) left out;
  `s/clip` is the mean of all four clips. The rule is written where the numbers
  are, in `README.md`, `docs/reference/COMPARISON.md` and
  `docs/reference/PROFILES.md`.
- **Committed results pointed at a tree that no longer exists.** Every image in
  `reference/image-benchmark*.json` named its file as an absolute path under
  `~/Sites/omlx-m1-max-benchmark/` — the repository this one was split out of.
  The harnesses now write paths **relative to the repository root**, the
  committed files are repaired back to `evidence/images/...`, and `test/test.sh`
  step 9 fails on an absolute path.
- **The GPU guard watched the wrong repository.** `image-benchmark.py`'s
  busy-check listed the text benchmark's scripts and called them "oMLX benchmark
  processes", while omitting its own sibling `video-benchmark.py`, `mlxgen`,
  `quick_infer.py` and `mflux-generate` — so an image run would happily start
  next to a video run, the one thing the guard exists to prevent. Both harnesses
  now watch every GPU layer (text, image, video).

### Added — the repository is a proper public repository, not a file drop

- `CHANGELOG.md` (this file), `CONTRIBUTING.md`, `CODE_OF_CONDUCT.md`,
  `SECURITY.md` and `README.tr.md`.
- `.github/workflows/ci.yml` — the offline gate and the full lint run, manual
  only, because a benchmark's numbers come from a specific machine.
- `scripts/lint.sh` — ruff, shellcheck, actionlint, yamllint and
  markdownlint-cli2 at pinned versions, run identically by hand and by CI.
- `.editorconfig`, `.yamllint`, `pyproject.toml` — the whitespace and lint rules
  the rest of the tree already followed.
- A `README.md` in every directory that holds files: `data/`, `profiles/`,
  `reference/`, `evidence/`, `docs/`, `docs/reference/`, `scripts/`,
  `scripts/measure/`, `scripts/release/` and `test/`.

### Added — the split from the text benchmark

- This repository is the generation half of the local-MLX benchmark: **images**
  (mflux) and **video** (VideoX-Fun-mlx), with their harnesses, prompt sets,
  profiles, machine-readable results and the committed outputs — **16 images and
  4 clips** (the image count has since grown to 24 as models were added; the video
  count is unchanged).
- oMLX serves text and only text; it cannot run either layer, which is why the
  two repositories are apart. The text benchmark is
  [`mahirfatih/omlx-m1-max-benchmark`](https://github.com/mahirfatih/omlx-m1-max-benchmark).

### Added — the video run

- `CogVideoX-Fun-V1.5-5b-InP` (int8) through VideoX-Fun-mlx: four clips, 5 frames
  each at 672×384, ~266 s per clip, model load included, every clip verified with
  `ffprobe`.
- `--frames` is not linear and **5 is this model's ceiling**: 4 → 1 frame, 8 → the
  same 5 as 5, an odd count raises a reshape error. The runner's own
  `Saved N frames` line is unreliable; the harness counts with `ffprobe`.

### Added — the image run

- `flux2-klein-4b-mflux-q8` (`klein-q8`): 8 prompts, ~22.5 s per 1024×1024 image
  at 4 steps.
- `flux-3-image-klein-base-mflux-q8` (`flux3-klein-q8`): 8 prompts, ~180 s per
  image at 16 steps. **klein-q8 wins by 8×.**

### Added — the licence reading

- `docs/reference/LICENSES.md` records what each model's own card says, because
  "downloadable" and "commercially usable" are not the same thing:
  - **FLUX 3 Image Klein** — the FLUX Kommunity License v1.0, not Apache-2.0;
    commercial output use capped at **US$5M** revenue.
  - **CogVideoX-Fun** — the quant is tagged `apache-2.0`, but its base model is
    under **The CogVideoX License** (academic free, commercial
    registration-gated). Do not trust the tag.
