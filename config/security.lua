-- Alarms, burglary, insurance, the hidden compartment and the police.
return {
    -- ===== Security =====
    -- Prices of the upgrades. alarm: owner and police hear of a burglary at once while it is on. sensor: notices people inside even when the alarm is off. steel: picking the lock takes twice as long. camera: writes down who came, can be watched. hide: a hidden compartment behind any storage furniture. store: half as much room again in the storage and in safes
    guard = { alarm = 10000, sensor = 12000, steel = 18000, camera = 25000, hide = 8000, store = 9000 },
    locks = 500,                -- new locks, all given keys stop working
    insurance = { week = 200, pays = 600 }, -- weekly price, and what it pays for every kind of thing that was stolen
    hide = { slots = 10, weight = 20000, find = 0.35 }, -- find: chance that an officer finds it, once for every raid

    -- police: officers on duty needed. days: a home is safe this long after a burglary. tool: item of ox_inventory, breaks: chance to lose it after a mistake
    -- time, search, safe: milliseconds. stay: seconds the door stays open. kinds: different things that can be taken from one home, most: of one kind. witness: chance that a neighbour calls. siren: seconds
    robbery = { police = 2, days = 7, tool = 'lockpick', breaks = 0.5, time = 12000, search = 9000, safe = 45000, stay = 420, kinds = 3, most = 10, witness = 0.35, sensor = 10, siren = 40 },

    -- ===== Police =====
    police = { jobs = { 'police', 'sheriff', 'bcso', 'sasp', 'lspd', 'state' }, warrant = 2, officers = 2, hours = 2, time = 9000, repair = 750 }, -- jobs: names of your police jobs (qbx and qb also count every job of the type leo). warrant and the rest: lowest grade that signs a warrant, officers at the door, hours it is valid, time to break the door
}
