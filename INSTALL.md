# Installation

You need **ox_lib**, **oxmysql**, OneSync, one framework (Qbox, QBCore or ESX) and one inventory (see README).

## 1. Copy the folder
Put `eg-housing` into your `resources` folder. **Do not rename it.**

## 2. Add them to server.cfg
Below your framework, your inventory and your target script:

```cfg
ensure ox_lib
ensure oxmysql
# ... your framework, inventory, target ...
ensure eg-housing
```

## 3. Turn the old housing script off
Two housing scripts get in each other's way. Remove the line of the one you have from `server.cfg`:
`qbx_properties`, `qb-houses`, `qb-apartments`, `esx_property`, `ps-housing`, `qs-housing`.

## 4. Open config.lua
Choose the language. Everything else is on `'auto'` and finds itself.

## 5. Start the server
The tables and the job are made on their own. The console shows one line like this:

```
framework esx | inventory ox_inventory | target ox_target | garage builtin | music xsound | language en
```

If something is missing, the line below it says what to do.

## Then, once in the game
1. `/setjob 1 realestate 2`: makes you a senior agent.
2. `/realestate`: stand in front of any house and build your first home.

## Optional pictures
You do not need these. Without them everything works and the blinds of the windows are down.
- `/homeviews`: takes pictures of the city from the game and shows them behind the windows. About three minutes.
- `/homephotos`: takes store pictures of garden furniture and of pieces you add yourself.

Restart the script afterwards.

## Items
Burglary needs `lockpick`, the kitchen makes `coffee`, `sandwich`, `burger` and `grapejuice`.
Most servers have them. If not, copy them from `install/items/`.

## Music by link
The four songs of the script and direct links always work. For YouTube and SoundCloud install a sound script.
**xsound** is free: https://github.com/Xogy/xsound. Put `ensure xsound` above `ensure eg-housing`, nothing else to do.
Your own radio station: add its site to `music.sites` in `config.lua`.

## Garages
Qbox uses `qbx_garages`. On other servers the built-in garage works at once: drive onto the parking spot and press E,
walk into the garage at the door and press F beside a car to drive it out.

## Something does not work?

| What you see | What to do |
| --- | --- |
| `No framework found` | Move `ensure eg-housing` below your framework |
| `... does not run` | That script is missing above `ensure eg-housing` |
| Texts look like `door.enter` | The language in `config.lua` has no file in `locales/` |
| The home is empty and white | `stream/` was not copied completely, copy the folder again |
| Storage does not open | Your inventory is not in the list, see `bridge/inventory_server.lua` |
| A YouTube link is silent | No sound script runs, or the owner of the video does not allow it to be embedded |
| `The folder must be called eg-housing` | Change the name of the folder back |
