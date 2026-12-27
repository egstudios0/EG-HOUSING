-- Resting, cooking and parties.
return {
    -- ===== Life =====
    rest = { bed = 4, health = 2, bath = 12 },  -- stress taken away and health given every 10 seconds in bed, stress of one bath
    climate = 45,               -- weekly price of the air conditioning. People rest better with it
    -- What can be cooked. item and needs: items of ox_inventory, cost: cash for the groceries
    dishes = {
        { item = 'coffee', cost = 2, time = 5000 },
        { item = 'sandwich', cost = 6, time = 7000 },
        { item = 'burger', cost = 9, time = 10000 },
        { item = 'grapejuice', needs = { 'grape', 3 }, time = 6000 },
    },
    party = { hours = 3, guests = 5, quiet = 20 }, -- how long the door stays open. With this many people for this many minutes at night the neighbours call the police
    flame = 0.1,                -- size of the fire in a fireplace. It is only an effect, nothing in the home can burn
}
