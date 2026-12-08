#!/usr/bin/env bash
#
# Every check this repository has that needs no model and no network.
#
#     ./test/test.sh              # everything
#     ./test/test.sh --fast       # skip the full py_compile sweep
#
# Python 3 standard library only, no install step. A benchmark repository's
# checks should be runnable by anybody who opened a pull request.

set -euo pipefail

cd "$(dirname "$0")/.."

FAST=0
for arg in "$@"; do
    case "$arg" in
        --fast) FAST=1 ;;
        -h|--help) sed -n '2,8p' "$0"; exit 0 ;;
        *) echo "unknown option: $arg" >&2; exit 2 ;;
    esac
done

step() { printf '\n\033[1m== %s\033[0m\n' "$1"; }

step "1. Python syntax"
if [ "$FAST" -eq 0 ]; then
    python3 -m py_compile scripts/*/*.py
fi
python3 - <<'PY'
import ast, pathlib, sys
bad = 0
for p in pathlib.Path("scripts").rglob("*.py"):
    try:
        ast.parse(p.read_text())
    except SyntaxError as e:
        print(f"{p}: {e}")
        bad += 1
sys.exit(1 if bad else 0)
PY
echo "scripts parse"

step "1b. Naming — source and data files are kebab-case"
python3 scripts/checks/check-naming.py

step "1c. Naming — the guide's id-to-repository table matches the profiles"
python3 - <<'PY'
import json, pathlib, re, sys

# The naming guide states a rule and then instantiates it: every profile id, the
# weight repository it names, and what the id drops. A table nobody re-reads
# goes stale on the next profile, so this step makes it fail instead. It checks
# both directions - a row that names no profile, a profile with no row - and
# that each row's repository is the one the profile actually records.
#
# The check must fail when it can see nothing, not pass quietly. Three guards
# keep that true: the profile set may not be empty (two files parsed and both
# came back blank would make every later comparison vacuous); the table must
# reach MIN_ROWS (a renamed column, a table moved out of this file, or a row
# whose repository lost its backticks matches nothing, and an empty row set
# would otherwise only ever report the "profile has no row" side); and ids are
# collected as a list so a duplicated row is reported instead of being
# overwritten by dict().

MIN_ROWS = 14  # one per profile; raising this is the point of adding a profile

ids = {}
for path in ("profiles/mflux-profiles.json", "profiles/video-profiles.json"):
    gens = json.loads(pathlib.Path(path).read_text())["generation_profiles"]
    for key, prof in gens.items():
        ids[key] = prof["model"]
if not ids:
    print("no profiles parsed: step 1c cannot check anything")
    sys.exit(1)

guide = pathlib.Path("docs/guides/NAMING.md").read_text()
table = re.search(r"^\| Id \| Weight repository \|.*?\n((?:\|.*\n)+)", guide, re.M)
if not table:
    print("NAMING.md: no 'Id | Weight repository' table found")
    sys.exit(1)
pairs = re.findall(r"^\| `([a-z0-9][^`]*)` \| `([^`]+)` \|", table.group(1), re.M)
rows = dict(pairs)

problems = []
seen = set()
for pid, _repo in pairs:
    if pid in seen:
        problems.append(f"{pid}: listed twice in the table")
    seen.add(pid)
if len(pairs) < MIN_ROWS:
    problems.append(
        f"the table yields {len(pairs)} row(s), fewer than the {MIN_ROWS} expected - "
        "the column order or the backticks around the repository changed"
    )
for pid, repo in rows.items():
    if pid not in ids:
        problems.append(f"{pid}: named in NAMING.md but is not a profile")
    elif ids[pid] != repo:
        problems.append(f"{pid}: NAMING.md says {repo}, the profile records {ids[pid]}")
for pid in ids:
    if pid not in rows:
        problems.append(f"{pid}: a profile with no row in NAMING.md")

if problems:
    print("\n".join(problems))
    sys.exit(1)
print(f"{len(rows)} profile ids in NAMING.md match {len(ids)} profiles and their repositories")
PY

step "2. Image prompts — every one is complete and the ids are unique"
python3 - <<'PY'
import json, pathlib
d = json.loads(pathlib.Path("data/image-prompts.json").read_text())
prompts = d["prompts"]
ids = [p["id"] for p in prompts]
assert len(ids) == len(set(ids)), "duplicate image prompt ids"
for p in prompts:
    assert p.get("prompt"), f"{p['id']} has no prompt text"
    assert p.get("category") in d["categories"], f"{p['id']} has an unknown category"
print(f"{len(prompts)} image prompts, {len(d['categories'])} categories")
PY

step "3. Video prompts — every one is complete and the categories are declared"
python3 - <<'PY'
import json, pathlib
d = json.loads(pathlib.Path("data/video-prompts.json").read_text())
prompts = d["prompts"]
ids = [p["id"] for p in prompts]
assert len(ids) == len(set(ids)), "duplicate video prompt ids"
for p in prompts:
    assert p.get("prompt"), f"{p['id']} has no prompt text"
    assert p.get("category") in d["categories"], f"{p['id']} has an unknown category"
print(f"{len(prompts)} video prompts, {len(d['categories'])} categories")
PY

step "4. Profiles — every generation profile names a licence and its settings"
python3 - <<'PY'
import json, pathlib
for name, path in (("image", "profiles/mflux-profiles.json"),
                   ("video", "profiles/video-profiles.json")):
    d = json.loads(pathlib.Path(path).read_text())
    gens = d["generation_profiles"]
    assert gens, f"{path} has no generation profiles"
    for key, prof in gens.items():
        assert prof.get("license"), f"{key} has no licence"
        assert prof.get("settings"), f"{key} has no settings block"
        # image profiles name a CLI; video profiles carry the full argv
        assert prof.get("cli") or prof.get("invoke"), f"{key} has no command"
    print(f"{name}: {len(gens)} profiles, each with a licence, settings and a command")
PY

step "4d. Profiles — every profile states its device, and no invoke contradicts it"
python3 - <<'PY'

import json, pathlib, sys

# "Which models run on CPU?" had no answer in the repository. Every one of them
# runs on the GPU — MLX defaults to it and no CLI here takes a device flag — but
# that was a fact about three external tools, inferred rather than recorded, and
# a profile file that does not say it leaves the reader to guess.
#
# The field is required on every profile, and an invoke template that carries a
# device flag which disagrees with it is a finding: the day a profile gains
# `--device cpu` without changing its declared device, the file would be lying.

DEVICE_FLAGS = ("--device", "--cpu", "--gpu", "-d")
problems, seen, declared = [], 0, []
for source in ("profiles/mflux-profiles.json", "profiles/video-profiles.json"):
    for key, prof in json.loads(pathlib.Path(source).read_text())["generation_profiles"].items():
        seen += 1
        device = prof.get("device")
        if device not in ("gpu", "cpu"):
            problems.append(f"{key}: device is {device!r}, expected 'gpu' or 'cpu'")
            continue
        declared.append((key, device, prof.get("model")))
        invoke = prof.get("invoke") or []
        for arg in invoke:
            if str(arg) in DEVICE_FLAGS and device != "cpu":
                problems.append(f"{key}: declares device={device} but its invoke passes {arg}")

# A step that matches nothing passes on nothing.
if seen < 14:
    problems.append(f"only {seen} profiles read; expected 14")

# The table that answers "which models run on the GPU?" has to be in both
# READMEs, not only in PROFILES.md: the question is asked at the front page, and
# a one-line "see PROFILES" is not an answer to "why are they all GPU?".
docs = {
    "README.md": "What runs on the GPU",
    "README.tr.md": "Neyin nerede çalıştığı",
}
for name, marker in docs.items():
    text = pathlib.Path(name).read_text()
    if marker not in text:
        problems.append(f"{name}: no GPU/CPU section ({marker!r} missing)")
        continue
    section = text.split(marker, 1)[1][:4000]
    absent = [name_ for name_, _d, _m in declared if name_ not in section]
    if absent:
        problems.append(f"{name}: GPU section does not name {len(absent)} profile(s): {', '.join(absent[:3])}")

if problems:
    print("\n".join(problems))
    sys.exit(1)
print(f"all {seen} profiles declare a device, none contradicts its invoke, "
      f"and both READMEs name every one of them under GPU")
PY

step "4b. Profiles — a source link names the profile's own model"
python3 - <<'PY'
import json, pathlib
# A profile's `sources[0]` is the checkpoint it was benchmarked on, so it must
# be that profile's model — not the sibling quant's. The q4 CogVideoX profile
# shipped the q8 URL: both repos exist, both are valid links, and a reader
# following the row lands on a different precision than the one measured.
# Step 11 cannot see this, because it reads the HF links out of README.md.
for path in ("profiles/mflux-profiles.json", "profiles/video-profiles.json"):
    gens = json.loads(pathlib.Path(path).read_text())["generation_profiles"]
    for key, prof in gens.items():
        model = prof.get("model")
        sources = prof.get("sources", [])
        assert sources, f"{key} has no sources"
        if not model or "/" not in model:
            continue
        assert any(s.rstrip("/").endswith(model) for s in sources), (
            f"{key}: no source links to its own model {model}\n"
            + "\n".join(f"    {s}" for s in sources)
        )
    print(f"{path}: every profile links to its own model")
PY

step "4c. Profiles — sources are links, and the base model has a Hugging Face one"
python3 - <<'PY'
import json, pathlib
# A model row is only complete if a reader can follow it to the weights *and* to
# the base model the licence comes from. The base link is the one that goes
# missing: adding a quant is a copy-paste, and the new profile inherits the base
# id in `base_model` without the URL in `sources`, so the licence claim has no
# page behind it. Non-Hugging-Face sources are allowed — the mlx-gen profiles
# carry the runner's GitHub link — but the base model has to be a HF page.
# Checked offline: that the URLs resolve is a release-time check, not something
# a gate with no network can prove.
for path in ("profiles/mflux-profiles.json", "profiles/video-profiles.json"):
    gens = json.loads(pathlib.Path(path).read_text())["generation_profiles"]
    for key, prof in gens.items():
        sources = prof.get("sources", [])
        bad = [s for s in sources if not s.startswith("https://")]
        assert not bad, f"{key}: source is not a link: {bad}"
        hf = [s for s in sources if s.startswith("https://huggingface.co/")]
        base = prof.get("base_model", "")
        if "/" in base:
            assert any(s.rstrip("/").endswith(base) for s in hf), (
                f"{key}: no Hugging Face source links to its base model {base}"
            )
    print(f"{path}: every source is a link and every base model has a HF page")
PY

step "5. Evidence — every clip and image named in the evidence pages exists"
python3 - <<'PY'
import pathlib, re, sys
pages = list(pathlib.Path("evidence").glob("*.md"))
missing = []
for page in pages:
    for target in re.findall(r"!\[[^\]]*\]\(([^)]+)\)", page.read_text()):
        if target.startswith(("http://", "https://")):
            continue
        if not (page.parent / target).exists():
            missing.append(f"{page}: {target}")
for m in missing:
    print(m)
sys.exit(1 if missing else 0)
print(f"every embedded asset in {len(pages)} evidence pages resolves")
PY

step "6. Licences — downloadable is not the same as usable"
python3 - <<'PY'
import json, pathlib
text = pathlib.Path("docs/reference/LICENSES.md").read_text()
for needle in ("FLUX Kommunity License", "CogVideoX", "Apache-2.0"):
    assert needle in text, f"licences doc no longer mentions: {needle}"

# Every profile needs a row here, not just the gated ones. The table was written
# when five models were measured and stayed at five while seven more were added:
# `anima-turbo-q8` is non-commercial outright, with no revenue threshold and no
# registration path, and it appeared in no licence table at all. A reader who
# opened only this page could have shipped it, so the check is coverage, not
# keywords.
#
# It reads the first cell of each table row, not the file: the model id also
# appears in the source list at the bottom, so a plain substring test passes on a
# document whose table has lost the row — which is how the first version of this
# check failed to notice the row it was written for.
rows = {
    line.split("|")[1].strip().strip("`")
    for line in text.splitlines()
    if line.startswith("|")
}
checked = 0
for path in ("profiles/mflux-profiles.json", "profiles/video-profiles.json"):
    for key, prof in json.loads(pathlib.Path(path).read_text())["generation_profiles"].items():
        model = prof["model"]
        assert model in rows, f"{key}: no licence row for {model} in LICENSES.md"
        checked += 1
print(f"licences documented; all {checked} profiles have a row, the conditional ones are flagged")
PY

step "7. Image harness — the mflux command and the PNG reader agree"
python3 scripts/measure/image-benchmark.py --selftest

step "8. Video harness — the runner command and the ffprobe reader agree"
python3 scripts/measure/video-benchmark.py --selftest

step "9. Reference data — relative paths, and the headline figures match it"
python3 - <<'PY'
import json, pathlib, re, statistics, sys

rows = {}
for f in sorted(pathlib.Path("reference").glob("*.json")):
    d = json.loads(f.read_text())
    rows[f.name] = d

bad = []

# 1. A committed result must not carry a machine-specific absolute path. The
#    files move (this repository was split out of another one) and a frozen
#    /Users/<someone>/... path is broken the moment they do.
for name, d in rows.items():
    for row in d["rows"]:
        for key in ("images", "videos"):
            for item in row.get(key, []):
                for field in ("image", "video"):
                    v = item.get(field, "")
                    if v.startswith("/"):
                        bad.append(f"{name}: {item.get('id')} {field} is absolute: {v}")

# 2. The s/img and s/clip figures the documents quote must be derivable from the
#    raw data, and under the same definition the documents state: s/img is the
#    mean with the first (model-load) image dropped, s/clip the mean of all.
#
#    The tolerance is 0.05 s, not 0.5: the documents round to one decimal, so
#    0.05 is the widest a correct rounding can be off. A looser bound hid a real
#    error — flux3 was published as 180.4 while the data gives 180.55 — because
#    the drift fit inside it. A figure that does not round to the stated one is
#    a wrong figure, not a rounding difference.
TOLERANCE = 0.05


def image_mean(name):
    ts = [i["seconds"] for i in rows[name]["rows"][0]["images"]]
    return statistics.mean(ts[1:])

def clip_mean(name):
    ts = [v["seconds"] for v in rows[name]["rows"][0]["videos"]]
    return statistics.mean(ts)

checks = [
    ("image-benchmark.json", image_mean, 24.0),
    ("image-benchmark-flux3.json", image_mean, 180.6),
    ("image-benchmark-klein-q4.json", image_mean, 23.0),
    ("image-benchmark-qwen.json", image_mean, 124.9),
    ("image-benchmark-ernie.json", image_mean, 123.5),
    ("image-benchmark-anima.json", image_mean, 36.4),
    ("image-benchmark-klein-base.json", image_mean, 97.1),
    ("image-benchmark-zimage.json", image_mean, 95.8),
    ("image-benchmark-bonsai.json", image_mean, 28.4),
    ("video-benchmark.json", clip_mean, 255.6),
]
for name, fn, claimed in checks:
    got = fn(name)
    if abs(got - claimed) > TOLERANCE:
        bad.append(f"{name}: documents say {claimed} s, data gives {got:.3f} s")

# 3. A headline figure written in the prose has to be one the data produces.
#
#    The table rows are checked above, but the same number also lives in
#    sentences, table headings and code comments — "23.0 s buys a still", "the
#    24.0 s/image profile" — and those are the copies a person reads as current
#    fact while the table beside them is right. Three of them survived a
#    re-measurement precisely because this step only looked at tables.
#
#    What makes a figure a headline claim, and not an honest derived one:
#      - an explicit per-unit marker — `N.N s/img`, `N.N s/clip`, `N.N s/image`;
#      - the comparison sentence's bare `N.N s buys a still`, which is the image
#        headline restated;
#      - a bare `N.N s` that neither names a unit nor is that sentence is not a
#        claim about a run at all — a clip's length in seconds, a step cost
#        (`N.N s/step`) and a range bound (`22.5–25.7 s`) all look like this and
#        all move with the run rather than restating it, so they are skipped.
#
#    CHANGELOG.md and the dated `evidence/*-YYYY-MM-DD.md` run reports are
#    skipped: they record what the figures were on their date, and a later
#    re-measurement supersedes their numbers without making the record wrong.
#    Everywhere else a superseded figure has to say so on its own line.
known = {
    "klein-q8": 24.0, "klein-q4": 23.0, "anima-turbo-q8": 36.4,
    "z-image-turbo-q4": 95.8, "klein-base-q8": 97.1,
    "ernie-image-turbo-q8": 123.5, "qwen-image-4bit": 124.9,
    "flux3-klein-q8": 180.6,
    "iris-turbo-q8": 24.1, "boogu-turbo-q8": 160.8,
    "bonsai-image-ternary-2bit": 28.4,
    "cogvideox-fun-1.5-5b-inp-q4": 247.7, "wan22-ti2v-5b-q8": 255.6,
    "cogvideox-fun-1.5-5b-inp-q8": 262.1,
}
# A line that keeps an old figure on purpose says so; then it is history, not a
# claim. Kept deliberately short so a figure cannot be excused by accident.
HISTORY_MARKERS = ("earlier", "older", "eski", "used to", "was ", "previously", "once ")

DOCS = [p for p in pathlib.Path(".").rglob("*.md")
        if ".git" not in p.parts
        and "evidence/images" not in str(p)
        and p.name != "CHANGELOG.md"
        and not re.search(r"-\d{4}-\d{2}-\d{2}\.md$", p.name)]
# An explicit per-unit figure, the "buys a still" restatement of the image
# headline, or a parenthesised figure right after a model name — `(23.0 s)`,
# which is how a table heading names each model's seconds. Nothing else: a bare
# `N.N s` in a sentence is a clip length or a derived cost.
HEADLINE = re.compile(
    r"\b(\d{1,3}\.\d)\s*(?:s/(?:img|clip|image)\b)"
    r"|(?<![\d.–-])(\d{1,3}\.\d)\s+s\s+buys\s+a\s+still\b"
    r"|\((\d{1,3}\.\d)\s+s\)"
)

for path in DOCS:
    for lineno, line in enumerate(path.read_text().splitlines(), 1):
        if any(marker in line for marker in HISTORY_MARKERS):
            continue
        for m in HEADLINE.finditer(line):
            value = float(m.group(1) or m.group(2) or m.group(3))
            if any(abs(value - v) <= TOLERANCE for v in known.values()):
                continue
            bad.append(
                f"{path}:{lineno}: {m.group(0).strip()!r} is not one of the "
                f"measured figures: {line.strip()[:90]}"
            )

if bad:
    print("\n".join(bad))
    sys.exit(1)
print("paths are repo-relative; every s/img and s/clip figure matches the committed data")
PY

printf '\n\033[1;32mAll checks passed.\033[0m\n'

step "10. Mermaid — every diagram is closed and renders"
python3 - <<'PY'
import pathlib, re, sys
blocks = []
for p in pathlib.Path(".").rglob("*.md"):
    if ".git" in p.parts:
        continue
    text = p.read_text()
    for m in re.finditer(r"```mermaid\n(.*?)```", text, re.S):
        blocks.append((str(p), m.group(1)))
if not blocks:
    print("no mermaid blocks found")
    sys.exit(0)
bad = 0
for path, body in blocks:
    # structure: non-empty, balanced subgraph/end
    if not body.strip():
        print(f"{path}: empty mermaid block")
        bad += 1
        continue
    depth = 0
    for line in body.splitlines():
        t = line.strip()
        if t.startswith("subgraph"):
            depth += 1
        elif t == "end":
            depth -= 1
            if depth < 0:
                depth = 0
    if depth != 0:
        print(f"{path}: unbalanced subgraph/end (depth {depth})")
        bad += 1
        continue
    # An xychart with a different number of bars than axis labels renders
    # without complaint and puts a value under the wrong model. That is the one
    # failure a real render cannot catch, because the picture it draws is valid
    # and simply says something untrue.
    bars = re.search(r"^\s*bar \[([^\]]*)\]", body, re.M)
    if bars:
        values = [v for v in bars.group(1).split(",") if v.strip()]
        axis = re.search(r"^\s*x-axis \[([^\]]*)\]", body, re.M)
        if axis:
            labels = [v for v in axis.group(1).split(",") if v.strip()]
            if len(values) != len(labels):
                print(f"{path}: xychart has {len(values)} bars and {len(labels)} x-axis labels")
                bad += 1
        try:
            for v in values:
                float(v.strip().strip('"'))
        except ValueError:
            print(f"{path}: a bar is not a number: {bars.group(1)}")
            bad += 1
# The two READMEs are editions of one page, so a diagram in one and not the
# other is a reader in that language getting a shorter page. It happened twice:
# both bar charts were missing from the Turkish page, and then the architecture
# flowchart, while the decision flowchart had been translated all along.
def diagrams(path):
    text = pathlib.Path(path).read_text() if pathlib.Path(path).exists() else ""
    return text.count("```mermaid")

en, tr = diagrams("README.md"), diagrams("README.tr.md")
if en != tr:
    print(f"README.md has {en} mermaid diagrams, README.tr.md has {tr}")
    bad += 1

print(f"{len(blocks)} mermaid blocks checked for structure and bar/label counts")
sys.exit(1 if bad else 0)
PY
# render check, only if mmdc and a browser are available
CHROME=""
for c in /Applications/Chromium.app/Contents/MacOS/Chromium \
         /Applications/Google\ Chrome.app/Contents/MacOS/Google\ Chrome; do
    if [ -x "$c" ]; then CHROME="$c"; break; fi
done
if command -v mmdc >/dev/null 2>&1 && [ -n "$CHROME" ]; then
    tmpdir="$(mktemp -d)"
    trap 'rm -rf "$tmpdir"' EXIT
    i=0
    fail=0
    # shellcheck disable=SC2013
    for f in $(grep -rl '```mermaid' --include='*.md' . | grep -v .git); do
        python3 - "$f" "$tmpdir" <<'PY'
import re, pathlib, sys
src, outdir = sys.argv[1], sys.argv[2]
text = pathlib.Path(src).read_text()
for idx, m in enumerate(re.finditer(r"```mermaid\n(.*?)```", text, re.S)):
    pathlib.Path(f"{outdir}/{idx}.mmd").write_text(m.group(1))
PY
        for mmd in "$tmpdir"/*.mmd; do
            [ -e "$mmd" ] || continue
            i=$((i+1))
            if ! PUPPETEER_EXECUTABLE_PATH="$CHROME" mmdc -i "$mmd" -o "$tmpdir/out-$i.svg" >/dev/null 2>&1; then
                echo "render failed: $f (block $i)"
                fail=1
            fi
        done
    done
    rm -rf "$tmpdir"
    trap - EXIT
    if [ "$fail" -ne 0 ]; then
        echo "mermaid render FAILED"
        exit 1
    fi
    echo "all mermaid blocks render with mmdc"
else
    echo "mmdc or a browser not found; structure check only"
fi

step "11. Model map — files, PNGs, and HF links agree"
python3 - <<'PY'
import json, pathlib, re, struct
root = pathlib.Path(".")
base = root / "docs" / "diagrams" / "model-map"
for name in ["model-map.html", "model-map-dark.png", "model-map-light.png", "README.md"]:
    assert (base / name).exists(), f"missing {name}"
html = (base / "model-map.html").read_text()
for png_name in ["model-map-dark.png", "model-map-light.png"]:
    data = (base / png_name).read_bytes()
    w, h = struct.unpack(">II", data[16:24])
    assert w == 2000, f"{png_name}: width {w} != 2000"
    assert 1000 < h < 8000, f"{png_name}: height {h} out of range"
# every HF URL published in the profiles must appear in the poster
urls = set()
readme = (root / "README.md").read_text()
for line in readme.splitlines():
    if "[HF](" in line:
        urls.update(re.findall(r"https://huggingface\.co/[A-Za-z0-9._/-]+", line))
assert urls, "no HF URLs found in profiles"
missing = [u for u in urls if u not in html]
assert not missing, f"HF URLs missing from poster: {missing}"
assert "<script src" not in html and "<link rel=\"stylesheet\"" not in html, "external resource found"
print(f"model map OK · {len(urls)} HF links agree · PNG 2000 px")
PY

step "12. Every profile appears in every document that lists models"
python3 - <<'PY'
import json, pathlib, sys

# A profile is added once and copied into many places: the two READMEs, the
# comparison page, the model map. Fixing one copy and stopping has shipped a
# model the page answering "which model" did not mention — Qwen Image was added
# to the Models table but left out of the summary table of both READMEs and both
# tables of the comparison page, and each gap was found separately.
#
# The check is a search, not a memory. A document names a model by whichever
# handle reads best there: the profile key (`klein-q8`), the model id
# (`mflux-community/flux2-klein-4b-mflux-q8`), or a human name (`FLUX.2 klein 4B`).
# A profile counts as present when the document carries any of them, so this does
# not force one spelling on every page — it fails only when a model is genuinely
# absent.
profiles = {}
for source in ("profiles/mflux-profiles.json", "profiles/video-profiles.json"):
    doc = json.loads(pathlib.Path(source).read_text())
    for key, prof in doc["generation_profiles"].items():
        profiles[key] = {h for h in (key, prof.get("model"), prof.get("base_model")) if h}

# Documents whose job is to enumerate the models. Deliberately not every markdown
# file: an evidence page is one run's record and names only what that run
# measured, and profiles/README.md explains the file format without listing
# models — neither is a gap.
LISTING_DOCS = [
    "README.md",
    "README.tr.md",
    "docs/reference/COMPARISON.md",
    "docs/reference/PROFILES.md",
    "docs/diagrams/model-map/model-map.html",
]

# A human name cannot be derived from the profile, so the ones a document uses are
# declared here. The poster reads best with "Qwen Image", not "qwen-image-4bit";
# without this the check would report it missing a model it plainly draws. A page
# also drops the owner prefix and the quant suffix — `CogVideoX-Fun-V1.5-5b-InP`
# for `dgrauet/CogVideoX-Fun-V1.5-5b-InP-mlx-q8` — so each spelling a page actually
# carries belongs on its line, or the check reports a model the page does list.
DISPLAY_NAMES = {
    "klein-q8": ["FLUX.2 klein 4B", "flux2-klein-4b"],
    "klein-q4": ["FLUX.2 klein 4B", "FLUX.2-klein-4B"],
    "z-image-turbo-q4": ["Z-Image Turbo", "z-image-turbo"],
    "flux3-klein-q8": ["FLUX 3 Image Klein", "flux-3-image-klein-base"],
    "qwen-image-4bit": ["Qwen Image", "qwen-image"],
    "ernie-image-turbo-q8": ["ERNIE Image Turbo", "ernie-image-turbo"],
    "anima-turbo-q8": ["Anima Turbo", "anima-turbo"],
    "klein-base-q8": ["FLUX.2 klein 4B Base", "FLUX.2-klein-base-4B", "flux2-klein-base-4b", "flux-2-klein-base-4b"],
    "bonsai-image-ternary-2bit": ["Bonsai Image 4B", "bonsai-image-ternary"],
    "bonsai-image-ternary-2bit": ["Bonsai Image 4B", "bonsai-image-ternary"],
    "iris-turbo-q8": ["Iris 3B Turbo", "Iris-3B", "iris-3b"],
    "boogu-turbo-q8": ["Boogu Image", "Boogu-Image"],
    "cogvideox-fun-1.5-5b-inp-q8": ["CogVideoX-Fun 5B", "CogVideoX-Fun-V1.5-5b-InP"],
    "cogvideox-fun-1.5-5b-inp-q4": ["CogVideoX-Fun 5B", "CogVideoX-Fun-V1.5-5b-InP"],
    "wan22-ti2v-5b-q8": ["Wan2.2 TI2V 5B", "Wan2.2-TI2V-5B"],
}

bad = []
for name in LISTING_DOCS:
    text = pathlib.Path(name).read_text()
    missing = []
    for key, handles in sorted(profiles.items()):
        probe = set(handles) | set(DISPLAY_NAMES.get(key, []))
        if not any(h in text for h in probe):
            missing.append(key)
    if missing:
        bad.append(f"{name} does not name: {', '.join(missing)}")

if bad:
    print("\n".join(bad))
    print("Add the model to the document, or add its human name to DISPLAY_NAMES")
    print("above if that page names it differently.")
    sys.exit(1)
print(f"{len(profiles)} profiles named in all {len(LISTING_DOCS)} listing documents")
PY

step "12a. Summary tables — every measured profile has a row in both READMEs"
python3 - <<'PY'

import json, pathlib, re, sys

# Step 12 asks whether a document names a model *anywhere*. That is enough to
# catch a model missing from a page, but not a model missing from the summary
# table at the top of it: English README listed Iris-3B Turbo and Boogu Image
# Turbo in the Models table, the image table, the prose and the mermaid chart,
# so step 12 passed while the first table a reader sees stopped at eight rows
# and the Turkish translation had all ten. This step reads the summary table
# itself, row by row, and requires every image and video profile to have one.

# Which table is the summary? The first one whose header names the layer column.
HEADERS = (r"^\|\s*Layer\s*\|", r"^\|\s*Katman\s*\|")

# A row's model cell is the third one. Each spelling a row may use for a profile
# is declared, because a summary table reads best with a human name and the id
# alone cannot produce it.
LABELS = {
    "klein-q4": ["FLUX.2 klein 4B (q4)", "FLUX.2-klein-4B (q4)"],
    "klein-q8": ["FLUX.2 klein 4B (q8)", "flux2-klein-4b (q8)"],
    "klein-base-q8": ["FLUX.2 klein 4B Base (q8)", "FLUX.2-klein-base-4B (q8)"],
    "iris-turbo-q8": ["Iris-3B Turbo (q8)", "Iris 3B Turbo (q8)", "iris-3b-turbo-mflux-q8"],
    "anima-turbo-q8": ["Anima Turbo (q8)", "anima-turbo-mflux-q8"],
    "z-image-turbo-q4": ["Z-Image Turbo (q4)", "z-image-turbo-mflux-q4"],
    "ernie-image-turbo-q8": ["ERNIE Image Turbo (q8)", "ernie-image-turbo-8bit"],
    "qwen-image-4bit": ["Qwen Image (mixed q4/q8)", "qwen-image-4bit"],
    "boogu-turbo-q8": ["Boogu Image Turbo (q8)", "boogu-image-turbo-mflux-q8"],
    "bonsai-image-ternary-2bit": ["Bonsai Image 4B (ternary 2-bit)", "prism-ml/bonsai-image-ternary-4B-mlx-2bit"],
    "flux3-klein-q8": ["FLUX 3 Image Klein", "flux-3-image-klein-base"],
    "cogvideox-fun-1.5-5b-inp-q4": ["CogVideoX-Fun V1.5 5B (int4)", "CogVideoX-Fun V1.5 5B (q4)"],
    "cogvideox-fun-1.5-5b-inp-q8": ["CogVideoX-Fun V1.5 5B (int8)", "CogVideoX-Fun V1.5 5B (q8)"],
    "wan22-ti2v-5b-q8": ["Wan2.2 TI2V 5B (int8)", "Wan2.2-TI2V-5B (int8)"],
}

# Every profile the summary must carry. Nothing is excluded any more: Bonsai was
# the last hold-out, and it produced images once mlx-gen 0.41.1 shipped the
# initializer fix (issue #22). A new exclusion here needs a reason in the comment
# above it, because a silently skipped profile is a table that lies by omission.
SKIP = set()

profiles = set()
for source in ("profiles/mflux-profiles.json", "profiles/video-profiles.json"):
    doc = json.loads(pathlib.Path(source).read_text())
    profiles |= set(doc["generation_profiles"])
required = sorted(profiles - SKIP)


def summary_cells(path):
    lines = pathlib.Path(path).read_text().splitlines()
    start = None
    for i, line in enumerate(lines):
        if any(re.match(h, line) for h in HEADERS):
            start = i
            break
    if start is None:
        return None
    cells = []
    for line in lines[start + 2:]:
        if not line.startswith("|"):
            break
        parts = [c.strip() for c in line.strip().strip("|").split("|")]
        if len(parts) >= 3:
            cells.append(parts[2])
    return cells


bad = []
for name in ("README.md", "README.tr.md"):
    cells = summary_cells(name)
    if cells is None:
        bad.append(f"{name}: no summary table whose header names the layer column")
        continue
    for key in required:
        probes = LABELS.get(key)
        if not probes:
            bad.append(f"{key}: has no LABELS entry, so its summary row cannot be checked")
            continue
        if not any(probe in cells for probe in probes):
            bad.append(f"{name}: summary table has no row for {key} (expected one of {probes})")

if bad:
    print("\n".join(bad))
    print("Add the missing row to the summary table, or the spelling the row uses to LABELS.")
    sys.exit(1)
print(f"both summary tables carry all {len(required)} measured profiles")
PY

step "12b. Programme notes — SECURITY.md names every restricted licence, the map README quotes every time"
python3 - <<'PY'

import json, pathlib, sys

# Two documents describe models without being in step 12's LISTING_DOCS, and both
# drifted: SECURITY.md still said "Two are capped or gated" while Anima Turbo —
# non-commercial outright — had been measured for months, and the model map's
# README walked through every timing except the two newest. This step covers the
# claims both make, against the data rather than against a memory.

PERMISSIVE = {"apache-2.0", "mit"}

# The prose names a model by architecture, never by profile key, so each restricted
# profile declares the short form the document uses.
# Matched on the bullet heading ("**Anima Turbo** —"), not on a bare word: an
# earlier version accepted "Anima" anywhere, so "See the Anima case" in a
# neighbouring sentence kept the check green after the bullet was deleted.
SHORT = {
    "anima-turbo-q8": ["**Anima Turbo**"],
    "flux3-klein-q8": ["**FLUX 3 Image Klein**", "**FLUX 3**"],
    "cogvideox-fun-1.5-5b-inp-q8": ["**CogVideoX-Fun**", "**CogVideoX"],
    "cogvideox-fun-1.5-5b-inp-q4": ["**CogVideoX-Fun**", "**CogVideoX"],
}

problems = []

restricted = {}
for source in ("profiles/mflux-profiles.json", "profiles/video-profiles.json"):
    for key, prof in json.loads(pathlib.Path(source).read_text())["generation_profiles"].items():
        lic = (prof.get("license") or "").strip()
        if lic and lic not in PERMISSIVE:
            restricted[key] = (lic, prof)

security = pathlib.Path("SECURITY.md").read_text()
for key in sorted(restricted):
    lic, prof = restricted[key]
    handles = [h for h in (prof.get("model"), prof.get("base_model")) if h]
    if not any(h in security for h in handles + SHORT.get(key, [])):
        problems.append(f"SECURITY.md does not name {key} ({lic})")

# The model map's README walks through every image timing the poster draws. A
# figure is the steady-state mean, the rule the READMEs use: drop the first image.
timings = {}
for ref in sorted(pathlib.Path("reference").glob("image-benchmark*.json")):
    for row in json.loads(ref.read_text()).get("rows", []):
        prof = row.get("profile")
        secs = [i["seconds"] for i in row.get("images", []) if i.get("ok")]
        if prof and len(secs) > 1:
            timings[prof] = round(sum(secs[1:]) / len(secs[1:]), 1)

map_readme = pathlib.Path("docs/diagrams/model-map/README.md").read_text()
for key, secs in sorted(timings.items()):
    if f"{secs} s" not in map_readme:
        problems.append(f"model-map/README.md does not quote {key}'s {secs} s")

if problems:
    print("\n".join(problems))
    sys.exit(1)
print(f"SECURITY.md names all {len(restricted)} restricted profiles; "
      f"model-map/README.md quotes all {len(timings)} measured image times")
PY

step "12c. Index pages — every index names every document in the directory it indexes"
python3 - <<'PY'

import pathlib, sys

# Every index page says "what is in here right now" and then lists the files. The
# list goes stale the moment a file is added and nobody re-reads the index:
# docs/reference/README.md named three of the four documents in its own directory
# since ENVIRONMENT.md was written, and nothing noticed because no step reads an
# index. This checks both directions for the three directories that have an index.

# (index page, directory it indexes, files that are the index itself or not docs)
# scripts/ was missing from this list, and that is where the staleness actually
# was: scripts/checks/check-naming.py existed, gate step 1b called it, and
# scripts/README.md — the index of its own directory — never mentioned it. An
# index that lists two of its three directories reads as complete.
INDEXES = [
    ("docs/README.md", "docs/reference", {"README.md"}),
    ("docs/README.md", "docs/guides", {"README.md"}),
    ("test/README.md", "test", {"README.md"}),
    ("scripts/README.md", "scripts", {"README.md", "lint.sh"}),
    ("data/README.md", "data", {"README.md"}),
    ("docs/README.md", "docs", {"README.md"}),
]

problems = []
for index, directory, skip in INDEXES:
    folder = pathlib.Path(directory)
    if not folder.is_dir():
        problems.append(f"{directory}: directory does not exist")
        continue
    listing = pathlib.Path(index).read_text()
    for doc in sorted(folder.glob("*.md")):
        if doc.name in skip:
            continue
        if doc.name not in listing:
            problems.append(f"{index} never names {doc}")
    # Directories count too. glob("*.md") only ever saw documents, so
    # scripts/checks/ sat unmentioned by the index of its own parent while this
    # step reported success - the index was the thing that had gone stale, and
    # the check was blind to the shape the staleness took.
    for sub in sorted(p for p in folder.iterdir() if p.is_dir()):
        if sub.name.startswith((".", "__")):
            continue
        if f"{sub.name}/" not in listing:
            problems.append(f"{index} never names the {sub.name}/ directory")

# docs/reference/README.md is an index of its own directory, so it must list every
# sibling by name — the check above points at docs/README.md, which is the parent
# index and was correct while the child one was not.
ref_index = pathlib.Path("docs/reference/README.md")
if ref_index.exists():
    text = ref_index.read_text()
    for doc in sorted(ref_index.parent.glob("*.md")):
        if doc.name == ref_index.name:
            continue
        if doc.name not in text:
            problems.append(f"docs/reference/README.md never names {doc.name}")

if problems:
    print("\n".join(problems))
    print("Add the document to the index, or drop the claim that the index is current.")
    sys.exit(1)
print("every index page names every document in the directory it indexes")
PY

step "12d. Size claims — smallest/largest package claims match the on-disk numbers"
python3 - <<'PY'

import json, pathlib, re, sys

# A size claim - "smallest package", "largest image package" - is a statement
# about the profiles/*.json numbers, and the smallest one was wrong in six
# documents: Anima Turbo was called the smallest on disk in prose and on the
# poster, while Bonsai Image is 3.6 GB against Anima's 4.0 GB. That was once
# rescued by scoping the claim to "smallest *measurable*", because Bonsai had no
# timing row. It has one now, so the scoped phrase is itself the stale claim this
# step catches - a scope that was honest while a profile could not run stops being
# honest the moment it does.
#
# The step is symmetric. It reads every smallest/largest claim in the prose and
# the poster and compares the figure beside it with the data, so the day a new
# profile exceeds Boogu's 20.3 GB or drops below Anima's 4.0 GB, the sentence
# that disagrees with the JSON fails instead of quietly going stale.
#
# A claim's scope has to be read from its own sentence, because the largest and
# smallest answers differ by scope:
#   - "measurable" / "ölçülebilir"  -> profiles that have a timing row
#   - "image" / "görsel"            -> image profiles only
#   - no qualifier                  -> every profile, image and video

img = json.loads(pathlib.Path("profiles/mflux-profiles.json").read_text())["generation_profiles"]
vid = json.loads(pathlib.Path("profiles/video-profiles.json").read_text())["generation_profiles"]
everything = {**img, **vid}

# Which image profiles have a timing row at all?
measured = set()
for ref in pathlib.Path("reference").glob("image-benchmark*.json"):
    for row in json.loads(ref.read_text()).get("rows", []):
        if any(i.get("ok") for i in row.get("images", [])):
            measured.add(row["profile"])


def sized(pool):
    return [(v["on_disk_gb"], k) for k, v in pool.items() if "on_disk_gb" in v]


# name -> (profile pool, smallest, largest), one entry per scope a claim can take
SCOPES = {
    "measurable": (sized({k: v for k, v in img.items() if k in measured})),
    "image": sized(img),
    "overall": sized(everything),
}
table = {}
for label, pool in SCOPES.items():
    if not pool:
        print(f"no sizes for the {label} scope: step 12d cannot check anything")
        sys.exit(1)
    table[label] = (min(pool), max(pool))

# A document states the size in GB next to the word, and that figure is what gets
# compared. Files that make size claims: the two READMEs, the licence-hygiene
# page, the three reference pages, the map README, and the poster itself.
DOCS = ["README.md", "README.tr.md", "SECURITY.md", "docs/reference/COMPARISON.md",
        "docs/reference/LICENSES.md", "docs/reference/PROFILES.md",
        "docs/diagrams/model-map/README.md", "docs/diagrams/model-map/model-map.html"]

# A floor on how many claims the step must find, so that a pattern that stops
# matching fails instead of reporting success over an empty set. It was nine, and
# it is seven because two claims were retired on purpose rather than lost: the
# "smallest measurable package" sentence in COMPARISON.md and LICENSES.md described
# Anima, whose smallest-ness only held while Bonsai had no timing row. Once Bonsai
# was measured the sentence was wrong, and deleting it is the fix - not a pattern
# that stopped matching. Raising this number is part of adding a size claim;
# lowering it needs a note here saying which claim went and why.
MIN_CLAIMS = 7

# The figure is often bolded — "here at **20.3 GB**" — so the pattern has to step
# over the emphasis markers. Without this the regex matched nothing, and the step
# passed on an empty set: the exact failure the step exists to prevent.
FIGURE = r"\*{0,2}(\d+[.,]\d)\s*GB"
SMALLEST = re.compile(r"(?:smallest|en küçük)[^.]{0,90}?" + FIGURE, re.I)
LARGEST = re.compile(r"(?:largest|biggest|en büyük)[^.]{0,90}?" + FIGURE, re.I)

problems = []
seen = 0
for name in DOCS:
    # Prose wraps, so a claim and its figure can sit on different lines. Collapse
    # the newlines before matching, or a wrapped claim passes unnoticed.
    text = " ".join(pathlib.Path(name).read_text().split())
    for kind, pattern in (("smallest", SMALLEST), ("largest", LARGEST)):
        for m in pattern.finditer(text):
            seen += 1
            size = float(m.group(1).replace(",", "."))
            span = text[max(0, m.start() - 120):m.end() + 20].lower()
            if "measurable" in span or "ölçülebilir" in span:
                scope = "measurable"
            elif "image" in span or "görsel" in span:
                scope = "image"
            else:
                scope = "overall"
            target = table[scope][0 if kind == "smallest" else 1]
            if abs(size - target[0]) > 0.05:
                qualifier = "" if scope == "overall" else f" {scope}"
                problems.append(
                    f"{name}: says {size} GB is the {kind}{qualifier} package, "
                    f"but the {kind} is {target[0]} GB ({target[1]})"
                )

# A step that matches nothing passes on nothing. The first version of this one
# did exactly that: every figure in the prose is bolded, "**20.3 GB**", and the
# pattern stopped at the asterisks, so all nine claims went unseen while the step
# reported success. If the counting side ever drops to zero, fail loudly.
if seen < MIN_CLAIMS:
    print(f"only {seen} size claim(s) matched, fewer than the {MIN_CLAIMS} expected - "
          "the wording or the markdown changed under the pattern")
    sys.exit(1)

if problems:
    print("\n".join(problems))
    print("Fix the figure, or scope the claim - 'measurable' for profiles with a"
          " timing row, 'image'/'görsel' for the image set only - if that is what"
          " the sentence means.")
    sys.exit(1)
print(f"smallest: {table['measurable'][0][0]} GB measurable ({table['measurable'][0][1]}), "
      f"{table['overall'][0][0]} GB overall ({table['overall'][0][1]}); "
      f"largest: {table['image'][1][0]} GB image ({table['image'][1][1]}), "
      f"{table['overall'][1][0]} GB overall ({table['overall'][1][1]})")
PY

step "12e. CHANGELOG — an open section records this session, not last month"

python3 - <<'PY'
"""A CHANGELOG drifts in three ways, and all three end with a reader misled.

- An entry goes into a section that is already closed. [Unreleased] is what
  changed *since* the last snapshot; an entry dated before that snapshot
  belongs in it. Keep a Changelog says the same thing: a release moves the
  entries out and starts Unreleased empty again.
- A snapshot keeps the name this file promised it would not use: semver.
- The file numbers its sections and nothing verifies the numbering, so the
  next snapshot can be added above the previous one or with a date that has
  already been used.
"""
import datetime
import pathlib
import re
import sys

text = pathlib.Path("CHANGELOG.md").read_text()
sections = list(re.finditer(r"^## \[(.+?)\]\s*$", text, re.M))
if not sections:
    print("CHANGELOG.md has no '## [section]' heading at all")
    sys.exit(1)

MIN_SECTIONS = 2
if len(sections) < MIN_SECTIONS:
    print(f"only {len(sections)} section heading(s), fewer than the {MIN_SECTIONS} expected - "
          "the headings changed shape under the pattern")
    sys.exit(1)

problems = []
dates = []
for i, m in enumerate(sections):
    name = m.group(1).strip()
    end = sections[i + 1].start() if i + 1 < len(sections) else len(text)
    body = text[m.end():end]
    if name.lower() == "unreleased":
        continue
    try:
        day = datetime.date.fromisoformat(name)
    except ValueError:
        problems.append(f"section [{name}] is neither 'Unreleased' nor an ISO date - "
                        "this file records date-based snapshots, not semver releases")
        continue
    dates.append((day, name))
    if day > datetime.date.today():
        problems.append(f"[{name}] is in the future - a changelog records what "
                        "happened, and a date ahead of today makes the newest "
                        "snapshot unreviewable")

# Newest first is how the file reads; dates must also be unique.
for (a, an), (b, bn) in zip(dates, dates[1:]):
    if b >= a:
        problems.append(f"[{bn}] is not older than [{an}] - snapshots read newest first "
                        "and one date is one snapshot")

# An [Unreleased] entry that predates the newest snapshot is in the wrong section.
# One snapshot is enough to check this, which is why there is no ">= 2" guard:
# the first version had one, and it quietly disabled the whole check, because
# today there is exactly one dated snapshot.
if dates:
    last = dates[0][0]
    unreleased = next((m for m in sections if m.group(1).strip().lower() == "unreleased"), None)
    if unreleased:
        end = sections[sections.index(unreleased) + 1].start() if len(sections) > 1 else len(text)
        open_body = text[unreleased.end():end]
        stale = []
        for h in re.finditer(r"\b([0-9a-f]{7})\b", open_body):
            sha = h.group(1)
            try:
                import subprocess
                out = subprocess.run(["git", "log", "-1", "--format=%ad", "--date=short", sha, "--"],
                                     capture_output=True, text=True, timeout=10)
            except Exception:
                continue
            stamp = out.stdout.strip()
            if out.returncode != 0 or not stamp:
                continue
            try:
                when = datetime.date.fromisoformat(stamp)
            except ValueError:
                continue
            if when <= last:
                stale.append(f"{sha} ({stamp})")
        if stale:
            problems.append(
                "[Unreleased] cites " + ", ".join(stale) + f", which predate the [{last.isoformat()}] "
                "snapshot - an entry in the open section is something that changed after it, so "
                "either move the entry down or date the snapshot that contains it")

if problems:
    print("\n".join(problems))
    sys.exit(1)
print(f"{len(sections)} sections, newest snapshot [{dates[0][1]}], open section clean")
PY

step "12f. The gate count in the prose is the number of steps in this file"

python3 - <<'PY'
"""A gate that grows while the documents keep describing the old one.

Adding a check means editing test/test.sh and, in the same commit, any sentence
that states how many checks there are. Nothing else notices if the second half
is forgotten: the suite still passes, and a reader is told the gate covers less
than it does. The count is read from this file rather than typed, so the only
thing that can be wrong is the prose.
"""
import pathlib
import re
import sys

sh = pathlib.Path("test/test.sh").read_text()
UNITS = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight",
         "nine", "ten", "eleven", "twelve", "thirteen", "fourteen", "fifteen",
         "sixteen", "seventeen", "eighteen", "nineteen"]
TENS = {2: "twenty", 3: "thirty", 4: "forty", 5: "fifty", 6: "sixty",
        7: "seventy", 8: "eighty", 9: "ninety"}
# Reading the sentence needs the reverse direction: word -> number.
NUMBER_WORDS = {w: n for n, w in enumerate(UNITS)}
NUMBER_WORDS.update({w: n * 10 for n, w in TENS.items()})


def spell(n):
    if n < 20:
        return UNITS[n]
    if n < 100:
        tens, unit = divmod(n, 10)
        return TENS[tens] + ("-" + UNITS[unit] if unit else "")
    raise ValueError(n)


steps = re.findall(r'^step "([^"]+)"', sh, re.M)
if not steps:
    print("no 'step' calls found in test/test.sh - the pattern or the file changed")
    sys.exit(1)

MIN_STEPS = 20
if len(steps) < MIN_STEPS:
    print(f"only {len(steps)} steps found, fewer than the {MIN_STEPS} expected - "
          "the step headings changed shape under the pattern")
    sys.exit(1)

total = len(steps)
# The numbered steps (1..N) and the lettered sub-steps (1b, 12d, ...).
numbered = [s for s in steps if re.match(r"^\d+\.", s)]
sub = [s for s in steps if re.match(r"^\d+[a-z]\.", s)]
if len(numbered) + len(sub) != total:
    print("a step heading is neither 'N.' nor 'Na.': "
          + ", ".join(s.split(".")[0] for s in steps
                      if not re.match(r"^\d+[a-z]?\.", s)))
    sys.exit(1)

problems = []
for name in ("README.md", "README.tr.md"):
    # Prose wraps, so the phrase and its number can sit on different lines.
    text = " ".join(pathlib.Path(name).read_text().split())

    # Both sentences put the count in the four words before the phrase — "the
    # gate runs **twenty-one named checks**", "Kapı **21 isimli kontrol**ten
    # oluşur" — and the bold is not a usable delimiter, since the English one
    # bolds the whole phrase while the Turkish one closes on "kontrol". So read
    # the nearest number-like token instead of matching a shape.
    phrase = re.search(r"\b(?:named checks?|isimli kontrol)", text, re.I)
    if not phrase:
        problems.append(f"{name}: no '... named checks' sentence found, so the count is "
                        f"unstated and cannot be checked (this file has {total})")
        continue

    got = None
    for token in list(reversed(text[:phrase.start()].split()[-4:])) + text[phrase.end():].split()[:2]:
        # "twenty-one" arrives as "**twenty-one"; 21 arrives as "21".
        bare = re.sub(r"[^A-Za-z0-9\-]", "", token).lower()
        if bare.isdigit():
            got = int(bare)
        elif bare in NUMBER_WORDS:
            got = NUMBER_WORDS[bare]
        elif "-" in bare:
            tens, _, unit = bare.partition("-")
            if tens in NUMBER_WORDS and unit in NUMBER_WORDS:
                got = NUMBER_WORDS[tens] + NUMBER_WORDS[unit]
        if got is not None:
            break

    if got is None:
        problems.append(f"{name}: the sentence beside 'named checks' states no number")
    elif got != total:
        problems.append(f"{name}: says {got} named checks, this file has {total}")

if problems:
    print("\n".join(problems))
    sys.exit(1)
print(f"{total} steps ({len(numbered)} numbered + {len(sub)} sub-steps), both READMEs agree")
PY

step "13. Model inventory — the disk total claims add up"
python3 - <<'PY'
import json, pathlib, re, sys

# A model table and the sentence under it are two statements of one total, and
# they drift apart: both READMEs said ~96 GB while their own twelve rows summed
# to 115.9, and ENVIRONMENT.md said 68 GB and called it "the same total the
# README states". Two wrong numbers agreeing looked like a source; only du
# settled it. So the sum of each table is now checked against the number the
# document claims, and the documents against each other.
ROW = re.compile(r"^\| `[^`]+` \| (\d+(?:\.\d+)?) GB \|")

DOCS = [
    ("README.md", r"\*\*Total on disk:\*\* ~(\d+) GB"),
    ("README.tr.md", r"\*\*Diskte toplam:\*\* ~(\d+) GB"),
    ("docs/reference/ENVIRONMENT.md", r"Roughly (\d+) GB"),
]

bad, claimed = [], {}
for name, pattern in DOCS:
    text = pathlib.Path(name).read_text()
    rows = [float(m.group(1)) for line in text.splitlines() if (m := ROW.match(line))]
    total = re.search(pattern, text)
    if not rows:
        bad.append(f"{name}: no model rows matched the table shape")
        continue
    if not total:
        bad.append(f"{name}: no total sentence matched")
        continue
    stated = int(total.group(1))
    claimed[name] = stated
    if abs(sum(rows) - stated) > 1:
        bad.append(f"{name}: {len(rows)} rows sum to {sum(rows):.1f} GB, the text says ~{stated} GB")

# The totals can agree while the rows underneath them disagree: ENVIRONMENT.md
# said CogVideoX q8 was 15 GB and Wan 17 GB while profiles/*.json said 16 and
# 16.9, and the two errors nearly cancelled - 144.2 against 145.1, one rounding
# away from looking correct. Every model table row is now checked against the
# profile it names, so a single wrong size fails on its own row instead of hiding
# inside a total.
profiles_by_model = {}
for source in ("profiles/mflux-profiles.json", "profiles/video-profiles.json"):
    for key, prof in json.loads(pathlib.Path(source).read_text())["generation_profiles"].items():
        if "on_disk_gb" in prof:
            profiles_by_model[prof["model"]] = (prof["on_disk_gb"], key)

for name, _pattern in DOCS:
    text = pathlib.Path(name).read_text()
    for line in text.splitlines():
        m = ROW.match(line)
        if not m:
            continue
        model = re.match(r"\| `([^`]+)`", line).group(1)
        if model not in profiles_by_model:
            continue  # a model the profile set does not carry; not this step's business
        stated = float(m.group(1))
        actual, key = profiles_by_model[model]
        if abs(stated - actual) > 0.05:
            bad.append(f"{name}: {key} is {actual} GB in profiles/, the table says {stated} GB")

# The three documents describe one inventory. If they disagree with each other,
# one of them is describing a repository that no longer exists.
if len(set(claimed.values())) > 1:
    detail = ", ".join(f"{k} ~{v} GB" for k, v in claimed.items())
    bad.append(f"the documents disagree on the total: {detail}")

if bad:
    print("\n".join(bad))
    sys.exit(1)
print(f"three totals agree at ~{list(claimed.values())[0]} GB and match their tables")
PY
