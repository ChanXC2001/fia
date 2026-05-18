-- PITLINE Archive Schema v0
-- Purpose: local-first Formula 1 archive for 2020-present historical data.
-- This file is a planning schema. It is not currently wired into the app target.

PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS schema_migrations (
    version INTEGER PRIMARY KEY,
    name TEXT NOT NULL,
    applied_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS data_sources (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    url TEXT,
    retrieved_at TEXT,
    trust_level TEXT NOT NULL DEFAULT 'reference',
    notes TEXT
);

CREATE TABLE IF NOT EXISTS seasons (
    year INTEGER PRIMARY KEY,
    name TEXT NOT NULL,
    current_round INTEGER,
    completed_rounds INTEGER,
    total_rounds INTEGER,
    phase TEXT NOT NULL,
    source_id TEXT,
    FOREIGN KEY (source_id) REFERENCES data_sources(id)
);

CREATE TABLE IF NOT EXISTS drivers (
    id TEXT PRIMARY KEY,
    permanent_number TEXT,
    code TEXT,
    display_name_zh TEXT NOT NULL,
    display_name_en TEXT NOT NULL,
    given_name TEXT,
    family_name TEXT,
    nationality TEXT,
    country_code TEXT,
    date_of_birth TEXT,
    birth_place TEXT,
    headshot_url TEXT,
    headshot_asset TEXT,
    profile_url TEXT,
    wikipedia_url TEXT,
    source_id TEXT,
    FOREIGN KEY (source_id) REFERENCES data_sources(id)
);

CREATE TABLE IF NOT EXISTS teams (
    id TEXT PRIMARY KEY,
    display_name_zh TEXT NOT NULL,
    display_name_en TEXT NOT NULL,
    full_name TEXT,
    short_name TEXT,
    code TEXT,
    country TEXT,
    country_code TEXT,
    base_location TEXT,
    primary_color TEXT,
    accent_color TEXT,
    logo_url TEXT,
    logo_asset TEXT,
    profile_url TEXT,
    wikipedia_url TEXT,
    source_id TEXT,
    FOREIGN KEY (source_id) REFERENCES data_sources(id)
);

CREATE TABLE IF NOT EXISTS team_season_identities (
    id TEXT PRIMARY KEY,
    team_id TEXT NOT NULL,
    year INTEGER NOT NULL,
    entrant_name TEXT NOT NULL,
    chassis_name TEXT,
    engine_name TEXT,
    team_principal TEXT,
    technical_chief TEXT,
    first_team_entry INTEGER,
    primary_color TEXT,
    accent_color TEXT,
    source_id TEXT,
    UNIQUE (team_id, year),
    FOREIGN KEY (team_id) REFERENCES teams(id),
    FOREIGN KEY (year) REFERENCES seasons(year),
    FOREIGN KEY (source_id) REFERENCES data_sources(id)
);

CREATE TABLE IF NOT EXISTS driver_team_seasons (
    id TEXT PRIMARY KEY,
    driver_id TEXT NOT NULL,
    team_id TEXT NOT NULL,
    year INTEGER NOT NULL,
    round_start INTEGER,
    round_end INTEGER,
    role TEXT NOT NULL DEFAULT 'race',
    car_number TEXT,
    source_id TEXT,
    FOREIGN KEY (driver_id) REFERENCES drivers(id),
    FOREIGN KEY (team_id) REFERENCES teams(id),
    FOREIGN KEY (year) REFERENCES seasons(year),
    FOREIGN KEY (source_id) REFERENCES data_sources(id)
);

CREATE INDEX IF NOT EXISTS idx_driver_team_seasons_driver_year
ON driver_team_seasons(driver_id, year);

CREATE INDEX IF NOT EXISTS idx_driver_team_seasons_team_year
ON driver_team_seasons(team_id, year);

CREATE TABLE IF NOT EXISTS circuits (
    id TEXT PRIMARY KEY,
    display_name_zh TEXT NOT NULL,
    display_name_en TEXT NOT NULL,
    city TEXT,
    country TEXT,
    country_code TEXT,
    latitude REAL,
    longitude REAL,
    length_km REAL,
    corners INTEGER,
    first_grand_prix_year INTEGER,
    race_laps INTEGER,
    race_distance_km REAL,
    lap_record TEXT,
    track_map_path TEXT,
    track_map_asset TEXT,
    track_map_view_box TEXT,
    wikipedia_url TEXT,
    source_id TEXT,
    FOREIGN KEY (source_id) REFERENCES data_sources(id)
);

CREATE TABLE IF NOT EXISTS race_weekends (
    id TEXT PRIMARY KEY,
    year INTEGER NOT NULL,
    round INTEGER NOT NULL,
    circuit_id TEXT NOT NULL,
    meeting_key TEXT,
    grand_prix_name_zh TEXT NOT NULL,
    grand_prix_name_en TEXT NOT NULL,
    country_code TEXT,
    status TEXT NOT NULL,
    weekend_start_at TEXT,
    weekend_end_at TEXT,
    race_start_at TEXT,
    time_zone_identifier TEXT,
    official_url TEXT,
    source_id TEXT,
    UNIQUE (year, round),
    FOREIGN KEY (year) REFERENCES seasons(year),
    FOREIGN KEY (circuit_id) REFERENCES circuits(id),
    FOREIGN KEY (source_id) REFERENCES data_sources(id)
);

CREATE INDEX IF NOT EXISTS idx_race_weekends_year_round
ON race_weekends(year, round);

CREATE INDEX IF NOT EXISTS idx_race_weekends_year_circuit
ON race_weekends(year, circuit_id);

CREATE TABLE IF NOT EXISTS race_sessions (
    id TEXT PRIMARY KEY,
    race_weekend_id TEXT NOT NULL,
    session_key TEXT,
    session_type TEXT NOT NULL,
    display_name_zh TEXT NOT NULL,
    display_name_en TEXT NOT NULL,
    start_at TEXT,
    end_at TEXT,
    time_zone_identifier TEXT,
    status TEXT NOT NULL,
    source_id TEXT,
    FOREIGN KEY (race_weekend_id) REFERENCES race_weekends(id),
    FOREIGN KEY (source_id) REFERENCES data_sources(id)
);

CREATE INDEX IF NOT EXISTS idx_race_sessions_weekend_type
ON race_sessions(race_weekend_id, session_type);

CREATE TABLE IF NOT EXISTS openf1_session_driver_rosters (
    id TEXT PRIMARY KEY,
    race_session_id TEXT NOT NULL,
    race_weekend_id TEXT NOT NULL,
    session_key TEXT NOT NULL,
    meeting_key TEXT,
    driver_number INTEGER NOT NULL,
    name_acronym TEXT,
    full_name TEXT,
    first_name TEXT,
    last_name TEXT,
    broadcast_name TEXT,
    team_name TEXT,
    team_colour TEXT,
    headshot_url TEXT,
    source_id TEXT,
    UNIQUE (session_key, driver_number),
    FOREIGN KEY (race_session_id) REFERENCES race_sessions(id),
    FOREIGN KEY (race_weekend_id) REFERENCES race_weekends(id),
    FOREIGN KEY (source_id) REFERENCES data_sources(id)
);

CREATE INDEX IF NOT EXISTS idx_openf1_driver_rosters_session
ON openf1_session_driver_rosters(session_key, driver_number);

CREATE TABLE IF NOT EXISTS openf1_session_results (
    id TEXT PRIMARY KEY,
    race_session_id TEXT NOT NULL,
    race_weekend_id TEXT NOT NULL,
    session_key TEXT NOT NULL,
    meeting_key TEXT,
    driver_number INTEGER NOT NULL,
    position INTEGER,
    duration TEXT,
    gap_to_leader TEXT,
    laps_completed INTEGER,
    dnf INTEGER NOT NULL DEFAULT 0,
    dns INTEGER NOT NULL DEFAULT 0,
    dsq INTEGER NOT NULL DEFAULT 0,
    source_id TEXT,
    UNIQUE (session_key, driver_number),
    FOREIGN KEY (race_session_id) REFERENCES race_sessions(id),
    FOREIGN KEY (race_weekend_id) REFERENCES race_weekends(id),
    FOREIGN KEY (source_id) REFERENCES data_sources(id)
);

CREATE INDEX IF NOT EXISTS idx_openf1_session_results_session_position
ON openf1_session_results(session_key, position);

CREATE TABLE IF NOT EXISTS openf1_stints (
    id TEXT PRIMARY KEY,
    race_session_id TEXT NOT NULL,
    race_weekend_id TEXT NOT NULL,
    session_key TEXT NOT NULL,
    meeting_key TEXT,
    driver_number INTEGER NOT NULL,
    stint_number INTEGER,
    compound TEXT,
    lap_start INTEGER,
    lap_end INTEGER,
    tyre_age_at_start INTEGER,
    source_id TEXT,
    UNIQUE (session_key, driver_number, stint_number),
    FOREIGN KEY (race_session_id) REFERENCES race_sessions(id),
    FOREIGN KEY (race_weekend_id) REFERENCES race_weekends(id),
    FOREIGN KEY (source_id) REFERENCES data_sources(id)
);

CREATE INDEX IF NOT EXISTS idx_openf1_stints_session_driver
ON openf1_stints(session_key, driver_number, stint_number);

CREATE TABLE IF NOT EXISTS openf1_starting_grids (
    id TEXT PRIMARY KEY,
    race_session_id TEXT NOT NULL,
    race_weekend_id TEXT NOT NULL,
    session_key TEXT NOT NULL,
    meeting_key TEXT,
    driver_number INTEGER NOT NULL,
    position INTEGER,
    source_id TEXT,
    UNIQUE (session_key, driver_number),
    FOREIGN KEY (race_session_id) REFERENCES race_sessions(id),
    FOREIGN KEY (race_weekend_id) REFERENCES race_weekends(id),
    FOREIGN KEY (source_id) REFERENCES data_sources(id)
);

CREATE INDEX IF NOT EXISTS idx_openf1_starting_grids_session_position
ON openf1_starting_grids(session_key, position);

CREATE TABLE IF NOT EXISTS openf1_pit_stops (
    id TEXT PRIMARY KEY,
    race_session_id TEXT NOT NULL,
    race_weekend_id TEXT NOT NULL,
    session_key TEXT NOT NULL,
    meeting_key TEXT,
    event_at TEXT NOT NULL,
    driver_number INTEGER NOT NULL,
    lap_number INTEGER,
    lane_duration REAL,
    stop_duration REAL,
    source_id TEXT,
    FOREIGN KEY (race_session_id) REFERENCES race_sessions(id),
    FOREIGN KEY (race_weekend_id) REFERENCES race_weekends(id),
    FOREIGN KEY (source_id) REFERENCES data_sources(id)
);

CREATE INDEX IF NOT EXISTS idx_openf1_pit_stops_session_time
ON openf1_pit_stops(session_key, event_at);

CREATE TABLE IF NOT EXISTS openf1_overtakes (
    id TEXT PRIMARY KEY,
    race_session_id TEXT NOT NULL,
    race_weekend_id TEXT NOT NULL,
    session_key TEXT NOT NULL,
    meeting_key TEXT,
    event_at TEXT NOT NULL,
    overtaking_driver_number INTEGER NOT NULL,
    overtaken_driver_number INTEGER NOT NULL,
    position INTEGER,
    source_id TEXT,
    FOREIGN KEY (race_session_id) REFERENCES race_sessions(id),
    FOREIGN KEY (race_weekend_id) REFERENCES race_weekends(id),
    FOREIGN KEY (source_id) REFERENCES data_sources(id)
);

CREATE INDEX IF NOT EXISTS idx_openf1_overtakes_session_time
ON openf1_overtakes(session_key, event_at);

CREATE TABLE IF NOT EXISTS openf1_race_control_events (
    id TEXT PRIMARY KEY,
    race_session_id TEXT NOT NULL,
    race_weekend_id TEXT NOT NULL,
    session_key TEXT NOT NULL,
    meeting_key TEXT,
    event_at TEXT NOT NULL,
    category TEXT,
    message TEXT,
    flag TEXT,
    scope TEXT,
    driver_number INTEGER,
    lap_number INTEGER,
    sector INTEGER,
    qualifying_phase TEXT,
    source_id TEXT,
    FOREIGN KEY (race_session_id) REFERENCES race_sessions(id),
    FOREIGN KEY (race_weekend_id) REFERENCES race_weekends(id),
    FOREIGN KEY (source_id) REFERENCES data_sources(id)
);

CREATE INDEX IF NOT EXISTS idx_openf1_race_control_session_time
ON openf1_race_control_events(session_key, event_at);

CREATE TABLE IF NOT EXISTS openf1_weather_samples (
    id TEXT PRIMARY KEY,
    race_session_id TEXT NOT NULL,
    race_weekend_id TEXT NOT NULL,
    session_key TEXT NOT NULL,
    meeting_key TEXT,
    sample_at TEXT NOT NULL,
    air_temperature REAL,
    track_temperature REAL,
    humidity REAL,
    pressure REAL,
    rainfall INTEGER NOT NULL DEFAULT 0,
    wind_direction INTEGER,
    wind_speed REAL,
    source_id TEXT,
    FOREIGN KEY (race_session_id) REFERENCES race_sessions(id),
    FOREIGN KEY (race_weekend_id) REFERENCES race_weekends(id),
    FOREIGN KEY (source_id) REFERENCES data_sources(id)
);

CREATE INDEX IF NOT EXISTS idx_openf1_weather_samples_session_time
ON openf1_weather_samples(session_key, sample_at);

CREATE TABLE IF NOT EXISTS driver_season_standings (
    id TEXT PRIMARY KEY,
    year INTEGER NOT NULL,
    driver_id TEXT NOT NULL,
    position INTEGER NOT NULL,
    points REAL NOT NULL DEFAULT 0,
    wins INTEGER NOT NULL DEFAULT 0,
    podiums INTEGER NOT NULL DEFAULT 0,
    poles INTEGER NOT NULL DEFAULT 0,
    fastest_laps INTEGER NOT NULL DEFAULT 0,
    dnfs INTEGER NOT NULL DEFAULT 0,
    classified_finishes INTEGER,
    source_id TEXT,
    UNIQUE (year, driver_id),
    FOREIGN KEY (year) REFERENCES seasons(year),
    FOREIGN KEY (driver_id) REFERENCES drivers(id),
    FOREIGN KEY (source_id) REFERENCES data_sources(id)
);

CREATE INDEX IF NOT EXISTS idx_driver_standings_year_position
ON driver_season_standings(year, position);

CREATE TABLE IF NOT EXISTS constructor_season_standings (
    id TEXT PRIMARY KEY,
    year INTEGER NOT NULL,
    team_id TEXT NOT NULL,
    position INTEGER NOT NULL,
    points REAL NOT NULL DEFAULT 0,
    wins INTEGER NOT NULL DEFAULT 0,
    podiums INTEGER NOT NULL DEFAULT 0,
    poles INTEGER NOT NULL DEFAULT 0,
    fastest_laps INTEGER NOT NULL DEFAULT 0,
    dnfs INTEGER NOT NULL DEFAULT 0,
    source_id TEXT,
    UNIQUE (year, team_id),
    FOREIGN KEY (year) REFERENCES seasons(year),
    FOREIGN KEY (team_id) REFERENCES teams(id),
    FOREIGN KEY (source_id) REFERENCES data_sources(id)
);

CREATE INDEX IF NOT EXISTS idx_constructor_standings_year_position
ON constructor_season_standings(year, position);

CREATE TABLE IF NOT EXISTS race_results (
    id TEXT PRIMARY KEY,
    race_weekend_id TEXT NOT NULL,
    driver_id TEXT NOT NULL,
    team_id TEXT NOT NULL,
    classified_position INTEGER,
    grid_position INTEGER,
    points REAL NOT NULL DEFAULT 0,
    laps_completed INTEGER,
    status TEXT,
    time_or_gap TEXT,
    fastest_lap_rank INTEGER,
    fastest_lap_time TEXT,
    source_id TEXT,
    FOREIGN KEY (race_weekend_id) REFERENCES race_weekends(id),
    FOREIGN KEY (driver_id) REFERENCES drivers(id),
    FOREIGN KEY (team_id) REFERENCES teams(id),
    FOREIGN KEY (source_id) REFERENCES data_sources(id)
);

CREATE INDEX IF NOT EXISTS idx_race_results_weekend_position
ON race_results(race_weekend_id, classified_position);

CREATE INDEX IF NOT EXISTS idx_race_results_driver
ON race_results(driver_id);

CREATE INDEX IF NOT EXISTS idx_race_results_team
ON race_results(team_id);

CREATE INDEX IF NOT EXISTS idx_race_results_weekend_team
ON race_results(race_weekend_id, team_id);

CREATE TABLE IF NOT EXISTS qualifying_results (
    id TEXT PRIMARY KEY,
    race_weekend_id TEXT NOT NULL,
    driver_id TEXT NOT NULL,
    team_id TEXT NOT NULL,
    position INTEGER,
    q1 TEXT,
    q2 TEXT,
    q3 TEXT,
    source_id TEXT,
    UNIQUE (race_weekend_id, driver_id),
    FOREIGN KEY (race_weekend_id) REFERENCES race_weekends(id),
    FOREIGN KEY (driver_id) REFERENCES drivers(id),
    FOREIGN KEY (team_id) REFERENCES teams(id),
    FOREIGN KEY (source_id) REFERENCES data_sources(id)
);

CREATE INDEX IF NOT EXISTS idx_qualifying_results_driver
ON qualifying_results(driver_id);

CREATE INDEX IF NOT EXISTS idx_qualifying_results_team
ON qualifying_results(team_id);

CREATE TABLE IF NOT EXISTS sprint_results (
    id TEXT PRIMARY KEY,
    race_weekend_id TEXT NOT NULL,
    driver_id TEXT NOT NULL,
    team_id TEXT NOT NULL,
    position INTEGER,
    points REAL NOT NULL DEFAULT 0,
    laps_completed INTEGER,
    status TEXT,
    time_or_gap TEXT,
    source_id TEXT,
    UNIQUE (race_weekend_id, driver_id),
    FOREIGN KEY (race_weekend_id) REFERENCES race_weekends(id),
    FOREIGN KEY (driver_id) REFERENCES drivers(id),
    FOREIGN KEY (team_id) REFERENCES teams(id),
    FOREIGN KEY (source_id) REFERENCES data_sources(id)
);

CREATE INDEX IF NOT EXISTS idx_sprint_results_driver
ON sprint_results(driver_id);

CREATE INDEX IF NOT EXISTS idx_sprint_results_team
ON sprint_results(team_id);

CREATE TABLE IF NOT EXISTS pit_stops (
    id TEXT PRIMARY KEY,
    race_weekend_id TEXT NOT NULL,
    driver_id TEXT NOT NULL,
    lap INTEGER,
    stop_number INTEGER,
    lane_duration_seconds REAL,
    tyre_compound TEXT,
    source_id TEXT,
    FOREIGN KEY (race_weekend_id) REFERENCES race_weekends(id),
    FOREIGN KEY (driver_id) REFERENCES drivers(id),
    FOREIGN KEY (source_id) REFERENCES data_sources(id)
);

CREATE TABLE IF NOT EXISTS api_cache_entries (
    cache_key TEXT PRIMARY KEY,
    source_name TEXT NOT NULL,
    endpoint TEXT NOT NULL,
    query TEXT,
    response_body TEXT NOT NULL,
    fetched_at TEXT NOT NULL,
    expires_at TEXT,
    status_code INTEGER,
    etag TEXT
);

CREATE INDEX IF NOT EXISTS idx_api_cache_entries_expiry
ON api_cache_entries(expires_at);
