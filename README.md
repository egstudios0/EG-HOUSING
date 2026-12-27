# EG-HOUSING

**A free housing and real estate system for FiveM. Agents build homes inside the game. Players buy, rent, furnish and live in them.**

[![EG-HOUSING trailer](docs/cover.jpg)](https://www.youtube.com/watch?v=ZIdC-6ChaSU)

[Watch the trailer](https://www.youtube.com/watch?v=ZIdC-6ChaSU) | [Install](#install) | [Support on Discord](https://discord.com/invite/mhUcjX6zDM)

The rooms in the pictures and the trailer are renders of the script's own interiors and furniture. The menus are the real ones.

## What you get

### Real estate
Being an agent is a job. An agent stands in front of any house on the map, marks the lot, the door and the garage, picks an interior, sets the price and publishes it.

- Sell, rent, auction, sell on weekly loans, give a home away
- Drafts, a portfolio, a team list and commission for every sale
- Weekly bills for power, water, internet and property tax. A home that is never paid gets sealed

| | |
| --- | --- |
| ![Home builder](docs/builder.jpg) | ![Market and auctions](docs/market.jpg) |

### Furniture
- 23 interiors, from a small studio to a penthouse
- Over 500 pieces: our own models plus furniture that is already in the game
- Place it at once or order it and have it delivered to the door
- Move and turn on every axis, magnet, grid, snap to the ground, copy, undo
- 48 wall and floor coverings, ready room sets, saved layouts, garden furniture

| | |
| --- | --- |
| ![Furniture store](docs/store.jpg) | ![Placing furniture](docs/placing.jpg) |

### Life at home
- Music by link: everyone in the home hears the same song
- Light colour and brightness for every room
- Parties, doorbell, letters, darts, an arcade machine, cooking and a fireplace
- Keys for roommates, with separate rights for storage, furniture and garage

### Security and crime
- Alarm, motion sensor, camera, steel door and a hidden compartment
- Burglary with a lockpick, home insurance
- Police need a warrant to raid a home

| | |
| --- | --- |
| ![Walls and floors](docs/coverings.jpg) | ![Security](docs/security.jpg) |

## Requirements

- [ox_lib](https://github.com/overextended/ox_lib)
- [oxmysql](https://github.com/overextended/oxmysql)
- OneSync
- One framework: Qbox, QBCore or ESX Legacy 1.10 or newer
- One inventory: ox_inventory, qb-inventory 2, ps-inventory or qs-inventory

> **Tested on:** Qbox with ox_inventory and ox_target. QBCore and ESX support is written but has not run on a live server yet. If you use one of them, please tell us how it goes.

## Install

1. Download the zip from **Releases** and put `eg-housing` into your `resources` folder. The green Code button gives the folder another name: rename it to `eg-housing`, or the script will not start.
2. Add it to `server.cfg`, below your framework, inventory and target:
   ```cfg
   ensure ox_lib
   ensure oxmysql
   ensure eg-housing
   ```
3. Turn your old housing script off.
4. Open `config.lua` and choose the language: `en`, `tr`, `de`, `es`, `fr` or `pt`.
5. Start the server. The tables and the job are made on their own.

Then in the game: `/setjob 1 realestate 2`, stand in front of a house and type `/realestate`.

The full guide with items, music and a list of common problems is in [INSTALL.md](INSTALL.md) (Turkish: [KURULUM.md](KURULUM.md)).

## Where is what

| Folder or file | What is in it | Do you need it? |
| --- | --- | --- |
| `config.lua` | Language, framework, inventory, target, garage, music, commands | Yes, look at it first |
| `config/` | Prices and rules, one file for each subject | When you want to change the balance |
| `locales/` | All texts | For your own wording or language |
| `data/catalog.lua` | Our own furniture and the room sets | To change prices or add pieces |
| `data/props.lua` | Studio, gaming room, bar, street culture and wall decor | To change prices |
| `data/game_props.lua` | Furniture that is already in the game | To change prices or take pieces out |
| `data/finishes.lua` | Wall and floor coverings | To change prices |
| `bridge/` | Everything that talks to other scripts | To connect your own bank, dispatch, keys, clothes |
| `install/` | Database file and items | Items once, the database makes itself |
| `client/`, `server/`, `html/`, `stream/` | The script | No |

## What it works with

| | Found on its own |
| --- | --- |
| Framework | qbx_core, qb-core, es_extended (ESX Legacy 1.10 or newer) |
| Inventory | ox_inventory, qb-inventory 2, ps-inventory, qs-inventory |
| Target | ox_target, qb-target, or none: then the key E is used |
| Garage | qbx_garages, on every other server the built-in one |
| Music | xsound, mx-surround, evo_sound, msk_sounds, high_3dsounds, or none: direct links only |
| Keys | qbx_vehiclekeys, qb-vehiclekeys, qs-vehiclekeys, wasabi_carlock, cd_garage |
| Clothes | illenium-appearance, qb-clothing, esx_skin |
| Police calls | cd_dispatch, ps-dispatch, qbx_police, qb-policejob, or a message with a mark on the map |
| Bank | Renewed-Banking, qb-banking |
| Weather | Renewed-Weathersync, qb-weathersync, cd_easytime, vSync |

## Commands

| Command | Who | What it does |
| --- | --- | --- |
| `/realestate` | Agent | Build homes, publish drafts, manage the portfolio |
| `/realestate` | Everyone | Homes on the market |
| `/home` | Residents | The menu of the home, inside or at the door |
| `/homeadmin` | Admin | Every home, its people, debts and history |
| `/homephotos [id] [all]` | Admin | Optional: takes store pictures of the game's furniture |
| `/homeviews [id]` | Admin | Optional: takes the pictures behind the windows |

The names are in `config.lua`. Job: `/setjob id realestate 0-2` (0 trainee, 1 agent, 2 senior agent).

## For developers

Server events
- `eg-housing:entered (source, home, bucket)`
- `eg-housing:left (source, home)`

Server exports
- `exports['eg-housing']:getInside(source)` returns the id of the home the player is in
- `exports['eg-housing']:hasWarrant(home)` returns true while a search warrant is valid

## Questions

**Is it really free?** Yes. You do not have to join anything to download it.

**Does YouTube work?** Yes, with a sound script. [xsound](https://github.com/Xogy/xsound) is free. Direct links to a file work without one.

**Can I change the prices?** Yes, everything is in `config/` and `data/`, one file for each subject.

**Can I add my own language?** Copy `locales/en.json`, translate it and set its name in `config.lua`.

## Support

Questions, bugs and ideas: [our Discord](https://discord.com/invite/mhUcjX6zDM). For a bug please send the line that starts with `framework` from your server console, what you did and what you saw.

---

Made by EG Studios. Not affiliated with or endorsed by Rockstar Games or Cfx.re.
