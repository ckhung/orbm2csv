PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS model (
    model_id TEXT PRIMARY KEY CHECK (instr(model_id, '/') > 1),
    name TEXT NOT NULL,
    first_seen TEXT NOT NULL,
    last_seen TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS organization (
    org_id TEXT PRIMARY KEY,
    organization TEXT NOT NULL,
    control_entity TEXT,
    control_country TEXT CHECK (control_country IS NULL OR (length(control_country) = 3 AND control_country = upper(control_country))),
    operating_country TEXT CHECK (operating_country IS NULL OR (length(operating_country) = 3 AND operating_country = upper(operating_country))),
    country_basis TEXT,
    evidence_status INTEGER CHECK (evidence_status IS NULL OR evidence_status IN (1, 2, 3)),
    notes TEXT
);

CREATE TABLE IF NOT EXISTS provider (
    provider_id TEXT PRIMARY KEY,
    org_id TEXT REFERENCES organization(org_id),
    mapping_status INTEGER CHECK (mapping_status IS NULL OR mapping_status IN (1, 2, 3)),
    affiliation_source_url TEXT,
    notes TEXT
);

CREATE INDEX IF NOT EXISTS provider_org_idx ON provider(org_id);

CREATE TABLE IF NOT EXISTS evidence (
    evidence_id INTEGER PRIMARY KEY,
    org_id TEXT REFERENCES organization(org_id),
    evidence_type TEXT NOT NULL
      CHECK (evidence_type IN ('affiliation', 'country', 'control', 'context')),
    source_kind TEXT NOT NULL
      CHECK (source_kind IN ('primary', 'secondary', 'directory')),
    source_title TEXT,
    source_url TEXT NOT NULL,
    supporting_excerpt TEXT,
    checked_on TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS evidence_org_idx ON evidence(org_id);

CREATE VIEW IF NOT EXISTS provider_affiliation AS
SELECT p.provider_id, p.org_id, o.organization, o.control_entity,
       o.control_country, o.operating_country, o.country_basis,
       p.mapping_status, o.evidence_status,
       p.affiliation_source_url,
       o.notes AS organization_notes, p.notes AS provider_notes
FROM provider AS p
LEFT JOIN organization AS o USING (org_id);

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

PRAGMA user_version = 3;
