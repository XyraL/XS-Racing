-- XS-Racing creates these tables by itself on first start. This file is here if you'd rather import them by hand.

CREATE TABLE IF NOT EXISTS xs_racing_tracks (
    id INT NOT NULL AUTO_INCREMENT,
    name VARCHAR(64) NOT NULL,
    kind VARCHAR(16) NOT NULL DEFAULT 'street',
    type VARCHAR(16) NOT NULL DEFAULT 'sprint',
    data LONGTEXT NOT NULL,
    author VARCHAR(64) NULL,
    author_name VARCHAR(64) NULL,
    verified TINYINT(1) NOT NULL DEFAULT 0,
    races INT NOT NULL DEFAULT 0,
    created_at INT NOT NULL DEFAULT 0,
    updated_at INT NOT NULL DEFAULT 0,
    published TINYINT(1) NOT NULL DEFAULT 1,
    featured TINYINT(1) NOT NULL DEFAULT 0,
    rating_sum INT NOT NULL DEFAULT 0,
    rating_count INT NOT NULL DEFAULT 0,
    favs INT NOT NULL DEFAULT 0,
    cover_at INT NOT NULL DEFAULT 0,
    remix_of INT NULL,
    PRIMARY KEY (id)
);

CREATE TABLE IF NOT EXISTS xs_racing_racers (
    citizenid VARCHAR(64) NOT NULL,
    alias VARCHAR(32) NOT NULL,
    crew INT NULL,
    rating INT NOT NULL DEFAULT 1000,
    peak INT NOT NULL DEFAULT 1000,
    races INT NOT NULL DEFAULT 0,
    wins INT NOT NULL DEFAULT 0,
    podiums INT NOT NULL DEFAULT 0,
    earned INT NOT NULL DEFAULT 0,
    season_races INT NOT NULL DEFAULT 0,
    season_wins INT NOT NULL DEFAULT 0,
    alias_at INT NOT NULL DEFAULT 0,
    created_at INT NOT NULL DEFAULT 0,
    PRIMARY KEY (citizenid),
    UNIQUE KEY xs_racing_alias (alias)
);

CREATE TABLE IF NOT EXISTS xs_racing_results (
    id INT NOT NULL AUTO_INCREMENT,
    race VARCHAR(32) NOT NULL,
    track INT NOT NULL,
    track_name VARCHAR(64) NULL,
    citizenid VARCHAR(64) NOT NULL,
    alias VARCHAR(32) NULL,
    position INT NOT NULL,
    starters INT NOT NULL,
    time_ms INT NULL,
    best_lap INT NULL,
    dnf TINYINT(1) NOT NULL DEFAULT 0,
    payout INT NOT NULL DEFAULT 0,
    rating_delta INT NOT NULL DEFAULT 0,
    ranked TINYINT(1) NOT NULL DEFAULT 0,
    official TINYINT(1) NOT NULL DEFAULT 0,
    type VARCHAR(16) NULL,
    vehicle VARCHAR(64) NULL,
    season INT NOT NULL DEFAULT 1,
    created_at INT NOT NULL DEFAULT 0,
    PRIMARY KEY (id),
    KEY xs_racing_results_cid (citizenid),
    KEY xs_racing_results_track (track)
);

CREATE TABLE IF NOT EXISTS xs_racing_records (
    track INT NOT NULL,
    citizenid VARCHAR(64) NOT NULL,
    alias VARCHAR(32) NULL,
    time_ms INT NOT NULL,
    vehicle VARCHAR(64) NULL,
    class VARCHAR(16) NULL,
    extra LONGTEXT NULL,
    set_at INT NOT NULL DEFAULT 0,
    PRIMARY KEY (track, citizenid)
);

CREATE TABLE IF NOT EXISTS xs_racing_crews (
    id INT NOT NULL AUTO_INCREMENT,
    name VARCHAR(32) NOT NULL,
    tag VARCHAR(8) NOT NULL,
    colour VARCHAR(16) NULL,
    leader VARCHAR(64) NOT NULL,
    points INT NOT NULL DEFAULT 0,
    wins INT NOT NULL DEFAULT 0,
    created_at INT NOT NULL DEFAULT 0,
    PRIMARY KEY (id),
    UNIQUE KEY xs_racing_crew_name (name),
    UNIQUE KEY xs_racing_crew_tag (tag)
);

CREATE TABLE IF NOT EXISTS xs_racing_seasons (
    id INT NOT NULL,
    started_at INT NOT NULL,
    ends_at INT NOT NULL,
    closed TINYINT(1) NOT NULL DEFAULT 0,
    standings LONGTEXT NULL,
    PRIMARY KEY (id)
);

CREATE TABLE IF NOT EXISTS xs_racing_events (
    id INT NOT NULL AUTO_INCREMENT,
    name VARCHAR(64) NOT NULL,
    track INT NOT NULL,
    starts_at INT NOT NULL,
    settings LONGTEXT NOT NULL,
    status VARCHAR(16) NOT NULL DEFAULT 'scheduled',
    created_by VARCHAR(64) NULL,
    created_at INT NOT NULL DEFAULT 0,
    community TINYINT(1) NOT NULL DEFAULT 0,
    host_name VARCHAR(64) NULL,
    description VARCHAR(200) NULL,
    PRIMARY KEY (id)
);

CREATE TABLE IF NOT EXISTS xs_racing_profiles (
    citizenid VARCHAR(64) NOT NULL,
    pin VARCHAR(128) NULL,
    photo VARCHAR(255) NULL,
    photo_data MEDIUMTEXT NULL,
    photo_at INT NOT NULL DEFAULT 0,
    bio VARCHAR(96) NULL,
    accent VARCHAR(16) NULL,
    title VARCHAR(32) NULL,
    titles LONGTEXT NULL,
    car LONGTEXT NULL,
    PRIMARY KEY (citizenid)
);

CREATE TABLE IF NOT EXISTS xs_racing_votes (
    track INT NOT NULL,
    citizenid VARCHAR(64) NOT NULL,
    stars TINYINT NOT NULL,
    created_at INT NOT NULL DEFAULT 0,
    PRIMARY KEY (track, citizenid)
);

CREATE TABLE IF NOT EXISTS xs_racing_favs (
    track INT NOT NULL,
    citizenid VARCHAR(64) NOT NULL,
    created_at INT NOT NULL DEFAULT 0,
    PRIMARY KEY (track, citizenid)
);

CREATE TABLE IF NOT EXISTS xs_racing_covers (
    track INT NOT NULL,
    data MEDIUMTEXT NOT NULL,
    created_at INT NOT NULL DEFAULT 0,
    PRIMARY KEY (track)
);

CREATE TABLE IF NOT EXISTS xs_racing_signups (
    event INT NOT NULL,
    citizenid VARCHAR(64) NOT NULL,
    alias VARCHAR(32) NULL,
    created_at INT NOT NULL DEFAULT 0,
    PRIMARY KEY (event, citizenid)
);

CREATE TABLE IF NOT EXISTS xs_racing_tournaments (
    id INT NOT NULL AUTO_INCREMENT,
    name VARCHAR(64) NOT NULL,
    kind VARCHAR(16) NOT NULL,
    status VARCHAR(16) NOT NULL DEFAULT 'signup',
    settings LONGTEXT NOT NULL,
    state LONGTEXT NULL,
    host VARCHAR(64) NULL,
    host_name VARCHAR(64) NULL,
    official TINYINT(1) NOT NULL DEFAULT 0,
    starts_at INT NOT NULL DEFAULT 0,
    created_at INT NOT NULL DEFAULT 0,
    PRIMARY KEY (id)
);
