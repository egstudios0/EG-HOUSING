-- Tables of eg-housing. You do not have to import this: the script makes the tables itself when it starts.
-- owner, tenant and citizenid hold the citizenid (qb) or the identifier (ESX) of a character.

-- Every home. area, door, spot, garages and auction are JSON. loan: what is left to pay, loan_week: every week. status: draft or live
CREATE TABLE IF NOT EXISTS eg_housing_homes (
    id INT NOT NULL AUTO_INCREMENT,
    label VARCHAR(60) NOT NULL,
    zone VARCHAR(12) NOT NULL DEFAULT 'other',
    interior TINYINT UNSIGNED NOT NULL,
    status VARCHAR(8) NOT NULL DEFAULT 'draft',
    area TEXT NULL,
    door VARCHAR(120) NOT NULL,
    spot VARCHAR(120) NOT NULL,
    garages TEXT NULL,
    price INT NOT NULL,
    rent INT NOT NULL,
    for_sale TINYINT(1) NOT NULL DEFAULT 0,
    for_rent TINYINT(1) NOT NULL DEFAULT 0,
    owner VARCHAR(60) NULL,
    owned_at INT UNSIGNED NOT NULL DEFAULT 0,
    agent VARCHAR(60) NULL,
    locked TINYINT(1) NOT NULL DEFAULT 1,
    broken TINYINT(1) NOT NULL DEFAULT 0,
    internet TINYINT(1) NOT NULL DEFAULT 1,
    missed TINYINT UNSIGNED NOT NULL DEFAULT 0,
    starter TINYINT(1) NOT NULL DEFAULT 0,
    loan INT NOT NULL DEFAULT 0,
    loan_week INT NOT NULL DEFAULT 0,
    auction TEXT NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY owner (owner)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Leases. free_until: first bill day that counts. ends_at: set when one side gave notice
CREATE TABLE IF NOT EXISTS eg_housing_leases (
    home INT NOT NULL,
    tenant VARCHAR(60) NOT NULL,
    weekly INT NOT NULL,
    deposit INT NOT NULL DEFAULT 0,
    missed TINYINT UNSIGNED NOT NULL DEFAULT 0,
    since INT UNSIGNED NOT NULL,
    free_until INT UNSIGNED NOT NULL DEFAULT 0,
    ends_at INT UNSIGNED NULL,
    PRIMARY KEY (home),
    KEY tenant (tenant),
    CONSTRAINT eg_housing_leases_home FOREIGN KEY (home) REFERENCES eg_housing_homes (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Keys given to other people
CREATE TABLE IF NOT EXISTS eg_housing_keys (
    home INT NOT NULL,
    citizenid VARCHAR(60) NOT NULL,
    name VARCHAR(100) NOT NULL DEFAULT '',
    storage TINYINT(1) NOT NULL DEFAULT 0,
    furnish TINYINT(1) NOT NULL DEFAULT 0,
    garage TINYINT(1) NOT NULL DEFAULT 0,
    share TINYINT UNSIGNED NOT NULL DEFAULT 0,
    PRIMARY KEY (home, citizenid),
    CONSTRAINT eg_housing_keys_home FOREIGN KEY (home) REFERENCES eg_housing_homes (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Furniture. x, y, z are measured from the corner of the home. h, rx, ry: turn and lean. placed 0: waits in the home's storage. yard 1: stands in the garden, measured from the door. home NULL: kept by the city until expires
CREATE TABLE IF NOT EXISTS eg_housing_items (
    id INT NOT NULL AUTO_INCREMENT,
    home INT NULL,
    owner VARCHAR(60) NOT NULL,
    model VARCHAR(60) NOT NULL,
    x FLOAT NOT NULL DEFAULT 0,
    y FLOAT NOT NULL DEFAULT 0,
    z FLOAT NOT NULL DEFAULT 0,
    h FLOAT NOT NULL DEFAULT 0,
    rx FLOAT NOT NULL DEFAULT 0,
    ry FLOAT NOT NULL DEFAULT 0,
    placed TINYINT(1) NOT NULL DEFAULT 1,
    yard TINYINT(1) NOT NULL DEFAULT 0,
    power TINYINT(1) NOT NULL DEFAULT 1,
    code VARCHAR(80) NULL,
    paid INT NOT NULL DEFAULT 0,
    bought_at INT UNSIGNED NOT NULL,
    expires INT UNSIGNED NULL,
    PRIMARY KEY (id),
    KEY home (home),
    KEY owner (owner),
    CONSTRAINT eg_housing_items_home FOREIGN KEY (home) REFERENCES eg_housing_homes (id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Pictures of listings
CREATE TABLE IF NOT EXISTS eg_housing_photos (
    home INT NOT NULL,
    image MEDIUMTEXT NOT NULL,
    PRIMARY KEY (home),
    CONSTRAINT eg_housing_photos_home FOREIGN KEY (home) REFERENCES eg_housing_homes (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Lights, cleanliness, security, scores and letters of a home, JSON
CREATE TABLE IF NOT EXISTS eg_housing_state (
    home INT NOT NULL,
    data MEDIUMTEXT NOT NULL,
    PRIMARY KEY (home),
    CONSTRAINT eg_housing_state_home FOREIGN KEY (home) REFERENCES eg_housing_homes (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Furniture on its way. due: when it stands at the door
CREATE TABLE IF NOT EXISTS eg_housing_orders (
    id INT NOT NULL AUTO_INCREMENT,
    home INT NOT NULL,
    owner VARCHAR(60) NOT NULL,
    model VARCHAR(60) NOT NULL,
    paid INT NOT NULL DEFAULT 0,
    due INT UNSIGNED NOT NULL,
    PRIMARY KEY (id),
    CONSTRAINT eg_housing_orders_home FOREIGN KEY (home) REFERENCES eg_housing_homes (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Weekly bills. paid 0 is a debt. detail is JSON
CREATE TABLE IF NOT EXISTS eg_housing_bills (
    id INT NOT NULL AUTO_INCREMENT,
    home INT NOT NULL,
    citizenid VARCHAR(60) NOT NULL,
    kind VARCHAR(10) NOT NULL,
    amount INT NOT NULL,
    paid TINYINT(1) NOT NULL DEFAULT 0,
    detail TEXT NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY person (citizenid, paid),
    KEY home (home),
    CONSTRAINT eg_housing_bills_home FOREIGN KEY (home) REFERENCES eg_housing_homes (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Who did what, for disputes
CREATE TABLE IF NOT EXISTS eg_housing_log (
    id INT NOT NULL AUTO_INCREMENT,
    home INT NOT NULL,
    citizenid VARCHAR(60) NOT NULL,
    action VARCHAR(20) NOT NULL,
    amount INT NOT NULL DEFAULT 0,
    detail VARCHAR(255) NOT NULL DEFAULT '',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY home (home)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
