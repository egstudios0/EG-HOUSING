-- What homes, rent, bills, loans and auctions cost. Based on about $4,500 an hour from a legal job.
return {
    -- ===== Prices =====
    -- Based on about $4,500 an hour from a legal job.
    -- price = area (m2) * meter * zone * class + garages * garage
    price = {
        meter = 2600,
        garage = 12000,
        haggle = 0.15,          -- agents can move the price this much in both directions
        round = 100,
        class = { economy = 0.85, standard = 1.0, luxury = 1.35 },
    },
    zones = {                   -- by the game's zone names, 'other' is used for the rest
        CHIL = 1.6, RGLEN = 1.6, VINE = 1.6, WVINE = 1.5, ROCKF = 1.5, RICHM = 1.5, BHAMCA = 1.5, CHU = 1.4, PALHIGH = 1.4,
        VESP = 1.25, VCANA = 1.25, BEACH = 1.25, DELPE = 1.25, DELBE = 1.25, MORN = 1.25, PBLUFF = 1.25, HAWICK = 1.15, ALTA = 1.1, DTVINE = 1.1, BURTON = 1.2,
        MIRR = 1.0, KOREAT = 1.0, EAST_V = 0.95, DOWNT = 1.1, PBOX = 1.1, SKID = 0.75, TEXTI = 0.95, LEGSQU = 1.1,
        DAVIS = 0.7, STRAW = 0.7, CHAMH = 0.7, RANCHO = 0.7, LMESA = 0.7, MURRI = 0.7, EBURO = 0.65, CYPRE = 0.65, BANNING = 0.65,
        SANDY = 0.55, DESRT = 0.55, GRAPES = 0.6, HARMO = 0.55, PALETO = 0.6, PROCOB = 0.65, SLAB = 0.45,
        other = 0.9,
    },

    -- ===== Buying and renting =====
    limit = 2,                  -- homes one character can own
    rentals = 1,                -- homes one character can rent
    dues = 0.05,                -- title fee when a player sells a home
    cooldown = 3,               -- days before a bought home can be sold again
    rent = { rate = 0.04, tax = 0.10, notice = 7, min = 0.02, max = 0.08 }, -- weekly rate of the price, tax on a landlord's income, days of notice, limits for landlords
    visit = 5,                  -- minutes a visitor can look around a home on the market
    keys = 6,                   -- people a resident can give a key to

    -- ===== Bills =====
    week = { day = 7, hour = 20 }, -- charged once a week in real time. 1 = Sunday, 7 = Saturday. The server's own clock
    grace = 3,                  -- days: people who moved in later than this are not charged on the first bill day
    bills = {
        tax = 0.006,            -- of the price, paid by the owner
        power = 60, water = 60, internet = 80, -- fixed part. Power grows with the furniture, see data/catalog.lua
        drugLamp = 180,         -- a grow lamp of la_drugs
        washer = 15,            -- water of a washing machine
    },
    unpaid = { power = 2, seal = 3, sale = 5, rent = 2 }, -- weeks: no power, door sealed, home sold by the city, tenant evicted
    recover = 0.5,              -- part of the price the owner gets when the city sells the home, the debt is taken from it
    suspicious = 1000,          -- weekly power bill that is reported to the police, false to turn off

    -- ===== Money =====
    loan = { down = 0.20, weeks = 12, fee = 0.05 }, -- homes of the city can be paid weekly. false to turn off
    auction = { hours = 48, start = 0.40, step = 0.05 }, -- homes the city took back are auctioned. false: they go to the market
}
