# orbm2sql

Import an OpenRouter benchmark JSON snapshot into SQLite, then stream a wide
model summary CSV to standard output. Python uses only the standard library;
`sqlite3` (the command-line tool) is required.

## Quick start

Run from this directory.

The included sample is `benchmarks.json`; substitute
`orbm.json` or another path for a newer snapshot:

```sh
export OPENROUTER_API_KEY=sk-or-v1-3210fed...
curl -H "Authorization: Bearer $OPENROUTER_API_KEY" 'https://openrouter.ai/api/v1/benchmarks' | jq .data > orbm.json
./orbm2sql.py -v benchmarks.json orbm.sqlite
./export.sql orbm.sqlite
```

The first command creates or updates the database. The second prints CSV to
stdout and creates no intermediate file. Redirect it if a file is wanted:

```sh
./export.sql orbm.sqlite > orbm.csv
```

The importer accepts an input path followed by a database path. Use `-` as the
input path to read UTF-8 JSON from stdin:

```sh
curl -s 'https://openrouter.ai/api/v1/benchmarks' |
  python3 orbm2sql.py - orbm.sqlite -v
```

## Database

`schema.sql` initializes schema version 1. Input may be a JSON array or an
object containing a `data` array and optional `meta.as_of`.

- `model`: durable canonical model registry, keyed by `model_id`, with name and
  first/last snapshot timestamps. Model identities are retained when absent
  from later snapshots.
- `provider`: provider ID, ISO 3166-1 alpha-3 country, confidence in `[0, 1]`,
  and `country_notes`. Country fields are not inferred or updated by ingestion;
  country lookup/classification is deferred.
- `general`: one row per `(model_id, variant)`, including Artificial Analysis
  indices/pricing and the selected representative flag. `aa_openness` is the
  existing Artificial Analysis numeric openness index.
- `general_metric`: normalized OpenRouter results, one row per
  `(model_id, variant, benchmark, metric)`. New benchmark metrics need no schema
  change.
- `design_config`: one row per `(model_id, config)` with config-level pricing,
  maximum observed tournament total, and representative flag.
- `design`: one row per `(model_id, config, category)` with Elo, win rate,
  generation latency, and category tournament total.

Prices are source currency units per million tokens. OpenRouter task costs are
not token prices. Missing values remain NULL, not zero.

## Normalization and selection

Canonical IDs retain the existing rules: provider and model components are
lowercased, and recognized terminal date/release suffixes are removed. This can
collapse distinct releases, so retain the raw snapshot for release-sensitive
analysis. Variant/config labels are inferred from display names, not a
standardized configuration taxonomy.

General aggregation, duplicate resolution, OpenRouter latest-timestamp
selection, and representative rankings reuse the existing `general.py`,
`design.py`, and `representative.py` logic. Representative rows are selected,
not averaged. Design Arena selection favors tournament count, then completeness,
mean Elo, latency, baseline-like config, and deterministic tie-breaks. General
selection favors completeness, normalized AA/OpenRouter scores, then a
baseline-like variant. These are heuristics, not unified quality scores.

Each import parses the complete snapshot before writing, preserves model
`first_seen`, updates `last_seen`, keeps provider annotations, and transactionally
replaces benchmark rows and the export view. A failed import leaves existing
benchmark contents intact. Models absent from a later snapshot remain in the
registry and export with empty benchmark cells.

## CSV export

Despite its `.sql` filename, `export.sql` is an executable shell script for
command-line use. It runs the SQLite CLI in headered CSV mode, selects from the
`export` view, and streams directly to stdout. It accepts an optional database
path (default `orbm.sqlite`):

```sh
./export.sql [database] > optional-output.csv
```

The importer rebuilds the `export` view with deterministic column ordering:
wide `or_<benchmark>_<metric>` columns and pivoted
`da_<category>_{elo,win,ms}` columns reflect the current snapshot. The view
returns one row per retained model ID, uses LEFT JOINs, and orders by
`model_id`.

Provider countries can be added manually; imports preserve them:

```sh
sqlite3 orbm.sqlite "UPDATE provider SET country='USA', confidence=0.9, country_notes='Headquarters attribution' WHERE provider_id='openai';"
```

Country is the attributed provider country, not a claim that every model has a
uniform value system.

## Tests

Run the offline integration tests with:

```sh
python3 -m unittest tests.test_orbm2sql -v
```

They cover file and stdin ingestion, normalized tables, wide stdout export,
reruns, preserved provider annotations/history, and rollback on failure.
