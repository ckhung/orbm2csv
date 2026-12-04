PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS model (
    model_id TEXT PRIMARY KEY CHECK (instr(model_id, '/') > 1),
    name TEXT NOT NULL,
    first_seen TEXT NOT NULL,
    last_seen TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS provider (
    provider_id TEXT PRIMARY KEY,
    country TEXT CHECK (country IS NULL OR (length(country) = 3 AND country = upper(country))),
    confidence REAL CHECK (confidence IS NULL OR (confidence >= 0 AND confidence <= 1)),
    country_notes TEXT
);

CREATE TABLE IF NOT EXISTS general (
    model_id TEXT NOT NULL REFERENCES model(model_id),
    variant TEXT NOT NULL,
    name TEXT NOT NULL,
    is_representative INTEGER NOT NULL DEFAULT 0 CHECK (is_representative IN (0, 1)),
    aa_intel REAL, aa_code REAL, aa_agent REAL, aa_finance REAL, aa_strategy REAL,
    aa_legal REAL, aa_health REAL, aa_engineering REAL, aa_economics REAL,
    aa_cyber REAL, aa_openness REAL, aa_multilingual REAL, aa_decision REAL,
    aa_prompt_mtok REAL, aa_completion_mtok REAL,
    PRIMARY KEY (model_id, variant)
);

CREATE TABLE IF NOT EXISTS general_metric (
    model_id TEXT NOT NULL,
    variant TEXT NOT NULL,
    benchmark TEXT NOT NULL,
    metric TEXT NOT NULL,
    value REAL NOT NULL,
    PRIMARY KEY (model_id, variant, benchmark, metric),
    FOREIGN KEY (model_id, variant) REFERENCES general(model_id, variant) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS design_config (
    model_id TEXT NOT NULL REFERENCES model(model_id),
    config TEXT NOT NULL,
    name TEXT NOT NULL,
    prompt_mtok REAL,
    completion_mtok REAL,
    tournaments INTEGER,
    is_representative INTEGER NOT NULL DEFAULT 0 CHECK (is_representative IN (0, 1)),
    PRIMARY KEY (model_id, config)
);

CREATE TABLE IF NOT EXISTS design (
    model_id TEXT NOT NULL,
    config TEXT NOT NULL,
    category TEXT NOT NULL,
    elo REAL,
    win_rate REAL,
    avg_generation_time_ms REAL,
    tournaments INTEGER,
    PRIMARY KEY (model_id, config, category),
    FOREIGN KEY (model_id, config) REFERENCES design_config(model_id, config) ON DELETE CASCADE
);

PRAGMA user_version = 1;
