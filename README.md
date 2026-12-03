# orbm2csv

**OpenRouter Benchmarks to CSV**

A small, dependency-free Python 3 toolset for turning a benchmark JSON snapshot into two wide CSV files:

- **General:** Artificial Analysis (AA) model indices plus OpenRouter (OR) benchmark results.
- **Design Arena:** Design Arena (DA) category results, with one row per model configuration.

The scripts use only the Python standard library. They read from standard input and write CSV to standard output, so they fit naturally into shell pipelines.

## Files

The project directory is flat:

| File | Purpose |
|---|---|
| `orbm.json` | Source snapshot used to make the supplied CSVs |
| `common.py` | Shared parsing, name normalization, and CSV-writing functions |
| `general.py` | Builds the AA + OR table |
| `design.py` | Builds the Design Arena table |
| `representative.py` | Selects one representative variant/configuration per model |
| `models-general.csv` | Detailed AA + OR results |
| `models-design.csv` | Detailed Design Arena results |
| `models-general-rep.csv` | One selected General row per `(provider, model)` |
| `models-design-rep.csv` | One selected Design Arena row per `(provider, model)` |
| `workflow.dot` | workflow diagram, in graphviz .dot language |
| `workflow.svg` | workflow diagram, in svg format |
| `README.md` | This documentation |

## Requirements and basic use

Requires Python 3.10 or later. No third-party Python packages are needed.

Run from this directory:

```sh
export OPENROUTER_API_KEY=sk-or-...
curl -H "Authorization: Bearer $OPENROUTER_API_KEY" 'https://openrouter.ai/api/v1/benchmarks' | jq . > orbm.json
python3 general.py < orbm.json > models-general.csv
python3 design.py  < orbm.json > models-design.csv

python3 representative.py < models-general.csv > models-general-rep.csv
python3 representative.py < models-design.csv  > models-design-rep.csv
```

The first two programs consume the JSON snapshot. `representative.py` consumes one of the generated CSV files; it detects which type it received by looking for the `variant` or `config` column.

### Diagnostics and errors

By default, successful runs write no informational messages to stderr. Add `-v` to see counts and selection notes:

```sh
python3 general.py -v < orbm.json > models-general.csv
python3 design.py -v < orbm.json > models-design.csv
python3 representative.py -v < models-general.csv > models-general-rep.csv
```

CSV data always goes to stdout. Diagnostics and errors go to stderr, so they do not corrupt redirected CSV output. Errors produce a non-zero exit status.

## How to read the identifiers

Each detailed table starts with:

- `provider`: source provider namespace, i.e. the part before `/` in `model_permaslug`.
- `model`: the part after `/`, lowercased, with a recognized terminal date suffix removed.
- `variant` in the General table, or `config` in the Design Arena table: a label inferred from differences between source display names.
- `name`: a human-readable display name, with recognized terminal date suffixes removed.

The intended detailed-table key is:

- General: `(provider, model, variant)`
- Design Arena: `(provider, model, config)`

Those compound keys are unique in the supplied snapshot. A plain `(provider, model)` can occur more than once in the detailed tables because one model may have multiple variants or configurations.

### `variant` and `config` are labels, not guaranteed technical specifications

The source data does not provide a consistent, structured configuration schema. The scripts infer labels from display-name suffixes and differences among names belonging to the same normalized model. Recognized labels include terms such as `high`, `low`, `medium`, `max`, `reasoning`, `thinking`, `edit`, and `distilled`. When the names do not expose a recognizable setting, a label is derived from their differing words or defaults to `default`.

Consequently:

- A label such as `high` or `thinking` is useful shorthand, but does not fully describe the inference settings.
- Similar labels across providers do not prove that the configurations are equivalent.
- A generated label can be imperfect when the source display names are inconsistent.
- `variant` and `config` should be treated as source-derived grouping labels, not as a universal taxonomy.

### Date suffix normalization

Recognized terminal date/release suffixes are removed from `model` and `name`. This makes differently dated source identifiers easier to match, but it can also collapse distinct releases onto one normalized `(provider, model)` key. The variant/config label is intended to preserve visible distinctions where the display names expose them; it cannot guarantee that every distinct release remains distinguishable.

For careful release-level work, retain the original source JSON and inspect the raw `model_permaslug` values before treating a normalized key as proof of identical model weights.

## General table: `models-general.csv`

This table combines two sources. Column prefixes identify the source:

- `aa_`: Artificial Analysis
- `or_`: OpenRouter

### Artificial Analysis (`aa_`)

The index columns are copied from the snapshot; they are not recalculated:

| Column | Meaning |
|---|---|
| `aa_intel` | Intelligence index |
| `aa_code` | Coding index |
| `aa_agent` | Agentic index |
| `aa_finance` | Finance and accounting index |
| `aa_strategy` | Strategy and operations index |
| `aa_legal` | Legal index |
| `aa_health` | Healthcare and medical index |
| `aa_engineering` | Engineering index |
| `aa_economics` | Economics index |
| `aa_cyber` | Cyber index |
| `aa_openness` | Openness index |
| `aa_multilingual` | Multilingual index |
| `aa_decision` | Decision index |
| `aa_prompt_mtok` | Prompt price per million tokens |
| `aa_completion_mtok` | Completion price per million tokens |

AA prices are multiplied by 1,000,000. For example, an input price of `0.000016` is written as `16`. The value is in the source currency unit; the snapshot does not establish a currency symbol in this CSV.

### OpenRouter (`or_`)

OpenRouter columns encode benchmark and metric. Common forms are:

- `or_<benchmark>_<metric>`: primary benchmark score
- `or_<benchmark>_sd`: source `accuracy_stddev`
- `or_<benchmark>_cost_task`: average cost per task
- `or_<benchmark>_tasks`: total tasks
- `or_<benchmark>_latency_ms`: average latency per task, in milliseconds

Examples:

- `or_gpqa_acc`
- `or_browsecomp_acc`
- `or_widesearch_f1_item`
- `or_tau_airline_acc`

The score uses `accuracy` when present, otherwise `primary_score`. The suffix reflects `primary_metric`: for example, `accuracy` becomes `acc`, and `f1_by_item` becomes `f1_item`. A non-accuracy metric is therefore not silently relabeled as accuracy.

Known benchmark names are abbreviated (for example, `gpqa_diamond` becomes `gpqa`, and `search_browsecomp` becomes `browsecomp`). Other names are normalized to lowercase underscore-separated text. The columns present depend on the benchmarks in the input snapshot.

OpenRouter's per-task costs are **not** multiplied by 1,000,000. They are not token prices and should not be confused with the `_mtok` columns.

### How General rows are assembled

Artificial Analysis records are grouped by normalized `(provider, model, variant)`. If multiple AA records land on the same compound key, the script retains the record with:

1. The greatest number of non-empty AA index and pricing fields.
2. On a tie, the highest arithmetic mean of its available AA index values.
3. On a further tie, the lexicographically greatest display name.

OpenRouter records are associated with AA variants using matching raw model slugs or recognized release-date codes where possible. If there is no unambiguous match, labels are inferred from OpenRouter display names. For each compound key and each output metric, the value with the latest `last_run_timestamp` is retained.

This means an output row can contain AA measurements and OR measurements selected by different source-specific rules. The script does not calculate a combined score.

**Caveat:** date normalization and inferred variant mapping are heuristics. If the source uses inconsistent display names or release suffixes, an OpenRouter result can be assigned to a separate inferred variant rather than the intended AA variant. Use the verbose diagnostics and inspect the original JSON when a particular model/variant mapping matters.

## Design Arena table: `models-design.csv`

The Design Arena table has one row per `(provider, model, config)`. Each category has three columns:

- `da_<category>_elo`: Elo rating; not a percentage
- `da_<category>_win`: win rate, on the source's 0–100 scale in this snapshot
- `da_<category>_ms`: average generation time, in milliseconds

For example, `da_website_elo`, `da_website_win`, and `da_website_ms` describe the website category. Category names are normalized to lowercase underscore-separated text. The supplied snapshot includes `3d`, `asciiart`, `audiorealism`, `codecategories`, `dataviz`, `gamedev`, `graphicdesign`, `image`, `imageediting`, `logo`, `svg`, `text_to_speech`, `uicomponent`, and `website`.

Other columns:

- `da_prompt_mtok`, `da_completion_mtok`: source prompt/completion prices multiplied by 1,000,000.
- `da_tournaments`: the maximum tournament total observed among the selected category records for that model/config. It is not a sum across categories and is not a category-specific sample count.

### Duplicate Design Arena records

The source may contain more than one record for the same normalized `(provider, model, config, category)`. There is no per-record timestamp in these records. The script selects one record using this order:

1. Most non-empty values among Elo, win rate, generation time, tournament total, and prompt/completion pricing.
2. Highest Elo.
3. Highest win rate.
4. Lowest generation time.
5. Highest tournament total.
6. Lexicographically greatest display name.

The chosen Elo, win rate, and generation time remain together from the same source record; the script does not independently maximize each field.

Model/config-level pricing is selected separately. When multiple price observations conflict, the script prefers the record with the latest recognized release suffix, then the larger tournament total, then a deterministic raw-slug/value ordering. This is a tie-breaking heuristic, not a timestamp-based latest-price guarantee.

## Representative tables

`representative.py` reduces a detailed table to one row per `(provider, model)`. It does not average or synthesize benchmark measurements: it copies one existing row.

### General representative selection

Rows are ranked in this order:

1. Most non-empty data fields, excluding identity/name columns.
2. Highest mean of available AA indices and OpenRouter primary scores. OpenRouter `acc` and `f1_item` scores are multiplied by 100 for this comparison so they are roughly on the same numeric scale as the AA indices. Prices, costs, task counts, standard deviations, and latency are not part of this score.
3. Preference for a baseline-like label, in this order: `default`, `none`, `non_reasoning`, `standard`, `medium`, `low`, `high`, `max`, `xhigh`.
4. Lexicographic label as a deterministic final tie-break.

**Caveat:** this is a practical ranking heuristic, not a principled measure of overall model quality. AA indices and OR scores may use different scales and evaluation methods; multiplying OR scores by 100 does not make the measures statistically equivalent. Completeness takes priority over performance, so a more fully populated row can beat a higher-scoring but sparse variant. The selected variant is not necessarily the provider's default or the most commonly used setting.

### Design Arena representative selection

Rows are ranked in this order:

1. Highest `da_tournaments`.
2. Most non-empty data fields, excluding identity/name columns.
3. Highest mean of available category Elo ratings.
4. Lowest mean of available category generation times.
5. Preference for a baseline-like config using the same label order as above.
6. Lexicographic config as a deterministic final tie-break.

Here `da_tournaments` is used as a rough proxy for how much tournament activity the configuration has. It does **not** measure the number of users choosing that configuration, nor does it prove that it is the provider's default. It is a max-over-categories field, so it may be driven by one category.

### What the representative files are good for

They are convenient for:

- Joining the two source families at model level.
- Building compact model comparison tables.
- Finding models represented in both datasets.
- Exploratory filtering and sorting without first deciding how to handle multiple variants/configurations.

They are less suitable for:

- Comparing a specific inference setting, such as `high` versus `none`.
- Studying the effect of reasoning mode, image-edit mode, or distillation.
- Reconstructing a provider's exact default settings.
- Making causal claims that a particular configuration explains a score difference.

For those tasks, use the detailed tables and filter on `variant` or `config`.

## Join the two representative tables with Miller

[Miller (`mlr`)](https://miller.readthedocs.io/) is a command-line tool for working with CSV and other structured data. The representative tables have unique `(provider, model)` keys, so this join does not create the many-to-many expansion possible with the detailed tables.

### Inner join: only models present in both sources

```sh
mlr --csv join -j provider,model \
  --lp gen_ --rp da_ \
  -f models-general-rep.csv \
  models-design-rep.csv \
  > models-joined.csv
```

The General table is the left file (`-f`); the Design Arena table is the streamed right file. `--lp` and `--rp` prefix non-key columns so the two `name` columns and the variant/config fields remain distinguishable. The output keeps the shared `provider,model` key and includes `gen_variant`, `gen_name`, `da_config`, and `da_name`.

For the supplied snapshot, the representative tables contain:

- 291 General model keys
- 172 Design Arena model keys
- 126 keys present in both
- 337 distinct keys in their union

The default Miller join is an inner join, so the command above produces 126 paired rows.

### Full outer join: keep models found in either source

```sh
mlr --csv join --ul --ur -j provider,model \
  --lp gen_ --rp da_ \
  -f models-general-rep.csv \
  models-design-rep.csv \
  > models-joined-all.csv
```

`--ul --ur` also emits unpaired rows from both sides. For the supplied snapshot, the full outer join contains 337 model keys: 126 paired, 165 General-only, and 46 Design-Arena-only.

### Interpreting joined rows

A paired row is useful as a **model-level juxtaposition**: it places AA/OR measurements beside Design Arena measurements for the same normalized provider/model key.

It does **not** mean that the two source rows describe the same configuration:

- `gen_variant` and `da_config` are selected independently by different algorithms.
- Their labels are inferred separately from source display names; matching words do not establish equivalent settings.
- A General representative may be `max` while the Design Arena representative is `none`, or vice versa.
- The two datasets evaluate different tasks and modalities. Their scores are not directly comparable or combinable into one overall score.
- The representative algorithms favor completeness/performance (General) and tournament count (Design Arena); neither guarantees the provider's default configuration.

An unpaired row means only that the normalized model key is absent from the other dataset in this snapshot. It does not mean zero performance or a failed evaluation. Empty metric cells likewise mean missing/not reported, not zero.

Finally, the join key has had terminal date suffixes removed. Treat a match as a useful normalized-name association, not definitive proof that the underlying source records refer to identical dated model releases. For release-sensitive analysis, inspect the raw JSON identifiers and detailed tables.

## Other useful command-line operations

Examples assume Miller 6 and run from this directory.

Show the 20 highest GPQA scores, omitting missing values:

```sh
mlr --csv \
  filter '$or_gpqa_acc != ""' then \
  sort -nr or_gpqa_acc then \
  cut -f provider,model,variant,name,or_gpqa_acc then \
  head -n 20 \
  models-general.csv
```

Show all variants of a particular provider/model:

```sh
mlr --csv filter '$provider == "openai" && $model == "gpt-5.2"' \
  models-general.csv
```

Rank Design Arena models by website Elo:

```sh
mlr --csv \
  filter '$da_website_elo != ""' then \
  sort -nr da_website_elo then \
  cut -f provider,model,config,name,da_website_elo,da_website_win,da_website_ms then \
  head -n 20 \
  models-design.csv
```

Inspect interactively:

```sh
visidata models-general.csv
visidata models-design.csv
```

## Missing values, types, and interpretation

- Empty CSV cells mean missing, unavailable, or unreported; they are not zero.
- A model absent from a benchmark/category was not represented in that result set; absence is not a low score.
- CSV does not carry a formal type schema. Import score, count, latency, and price columns as numeric; keep `provider`, `model`, `variant`, `config`, and `name` as text.
- Timestamps are not emitted as columns. The snapshot-level `meta.as_of` is shown by `-v` when present.
- AA indices, OR benchmark scores, and DA Elo/win/latency statistics have different definitions and should not be treated as interchangeable.
- Columns ending `_mtok` are source currency units per million tokens. OR `_cost_task` fields are per-task costs and are not scaled.
- A price/performance comparison is meaningful only when the pricing basis, model variant, task, and evaluation conditions are sufficiently aligned.

## Reproducibility

The CSVs in this directory were generated from `orbm.json` using the scripts above. To refresh the outputs after replacing the JSON snapshot, rerun both generators and then rerun `representative.py` on each detailed CSV.

Use `-v` to see snapshot metadata, row/column counts, input source counts, duplicate-resolution counts, and representative-selection summaries. Row counts and available columns can change when the source snapshot changes.
