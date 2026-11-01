<h1 align="center">XS-Racing</h1>

<p align="center">Street racing for <strong>QBox</strong> and <strong>QBCore</strong>: a racing app on the phone, a track studio anyone can build in, community events, championships and brackets, sprint, circuit and drag races, buy-ins, ranked seasons and crews.</p>

<p align="center">
  <a href="https://github.com/XyraL/XS-Racing/releases"><img src="https://img.shields.io/github/v/release/XyraL/XS-Racing?style=flat-square&color=2ea8ff&label=release" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/framework-QBox%20%7C%20QBCore-55dcff?style=flat-square" alt="framework">
  <img src="https://img.shields.io/badge/price-free-30d158?style=flat-square" alt="price">
  <a href="https://xyralscripts.dev/docs-xs-racing"><img src="https://img.shields.io/badge/docs-xyralscripts.dev-a889ff?style=flat-square" alt="docs"></a>
  <a href="https://discord.gg/XRURAw4TM2"><img src="https://img.shields.io/badge/support-discord-5865F2?style=flat-square" alt="support"></a>
</p>

<p align="center">
  <a href="https://xyralscripts.dev/xs-racing">Website</a> &nbsp;·&nbsp;
  <a href="https://xyralscripts.dev/docs-xs-racing">Setup guide</a> &nbsp;·&nbsp;
  <a href="https://github.com/XyraL/XS-Racing/releases">Releases</a> &nbsp;·&nbsp;
  <a href="https://discord.gg/XRURAw4TM2">Discord</a>
</p>

---

## What it is

Racers carry a tablet with the XS-Racing board on it, where street runs get
posted. Buy-ins are held until the race ends, official events sit on the same
board, and everyone goes by a handle that sticks with them on the ladder.
Racers lock the tablet with a PIN when they pick their handle, and it asks for
it every time it opens.

Host a race, set the buy-in and the class, and anyone with a tablet can join.
Get to the start, the cars snap into their grid slots, the lights count down,
and you race through real GTA checkpoints. Finish on the podium and take your
share of the pot.

## The racing app

XS-Racing puts an app on the phone, and `/racing` opens it full screen for
anyone without a supported phone. It's where everyone else lives:

- **Home**: the track of the week, races taking entries right now, what's
  coming up and the championships that are running
- **Tracks**: every published track, searchable, with tags, ratings, run
  counts and the record. Save the ones you like
- **Track pages**: the route on the map, the climb, the leaderboard, a
  practice run, GPS to the start, and a button to host an event on it
- **Events**: a calendar of races people have booked. Sign up, and when entries
  open you get a heads-up on your phone. Check in from the app
- **Cups**: championships and brackets, with the standings, the bracket, the
  prize pool and a check-in button when your race is up
- **Me**: your name, your stats, your tracks, your events and recent races

No tablet and no PIN for any of it. The tablet is still the way into street
races, crews and the ladder.

## Race types

- **Sprint**: point to point, start to finish
- **Circuit**: laps, with a best lap and a live gap to your own best
- **Drag**: two lanes on a Christmas tree. Reaction time, 60 ft, 330 ft, 1/8
  and 1/4 mile times, trap speed, and a timeslip at the end. Jump the green
  and it's a red light

## Street and official

**Street races** are hosted by anyone with a tablet. Cops can't host or join
them, and every street race has a chance of tipping off the police a little
after the start.

**Private runs** stay off the board. The host gets a code to hand out, and
only people who type it in can see the run or get in. Staff can still see them and call
them off. A street run nobody starts is called off after 30 minutes and
everyone gets their buy-in back.

**Official events** are scheduled by admins or a race org job. Entries open a
while before the start, everyone on the server gets a heads-up and a map blip,
and a sponsor prize goes into the pot.

## The track studio

Open it from the app, the tablet, or `/racebuilder` as an admin.

- **Real map**: your track on the satellite map as you build, with a blueprint
  view next to it and the climb drawn underneath
- **Route**: grid, start, checkpoints and finish. Place them with a fly camera
  or drop them where you're standing
- **Build the grid for me**: lines up to 16 cars behind the start, staggered
- **Snap to the road**: moves gates onto the middle of the road and turns them
  to match
- **Alternate gates**: a second gate racers can take instead, for shortcuts
  and split routes
- **Pit lanes** on circuits: a way in, a way out, a speed limit, and boxes
  where stopping for a few seconds fixes the car
- **200 props** in 12 groups: cones, barriers, tyre walls, start and finish
  gantries, flags, ramps and jumps, stunt track pieces, neon gates, lights,
  grandstands, pit gear and scenery. Search them, tilt them, settle them on the
  ground
- **Kits**: a start area, a finish line, a cone chicane, a grandstand and more,
  placed in one go
- **Line the route**: lays barriers, cones or tyre walls along both edges of
  the route, following each gate's width
- **Edit in the world**: fly around, aim at anything, grab it, move it, copy
  it or delete it
- **Select and move**: click things on the map, shift-click props to pick
  several, nudge, turn, copy, mirror to the other side of the route
- **Undo and redo** for everything
- **Test drive** before you publish
- **Drafts**: save half-built tracks. Only you see a draft until you publish it

Any racer can build. They can only edit their own, they test drive in their own
car, their props have to sit near their route, and the map buttons mark the
spot on the GPS instead of teleporting. Staff verify tracks before they can be
ranked.

## Sharing tracks

- **Publish** a track and it shows up in the app for everyone
- **Ratings**: one to five stars, from racers who have raced it
- **Saves, run counts and trending**: the most raced tracks this week float up
- **Featured**: staff pick a track of the week for the top of the home page
- **Cover photo**: frame a shot in game and it goes on the track's card
- **Remix**: copy someone's track into your drafts and make it your own. The
  original is credited, and authors can switch remixing off
- **Tags**: city, mountain, coastal, technical and more, so people can find it

## Community events and championships

- **Events**: any racer can book a race on a published track, up to two weeks
  ahead. Pick the track, the time, the entry fee, the class and how many cars.
  People sign up, signed-up racers keep their spot, and the host starts it.
  These are legal races: no police alert, and the money moves through the bank
- **Championships**: points over several rounds on different tracks. Everyone
  races every round, 25 points for a win
- **Brackets**: head to head, seeded by rating, winner goes through. If your
  opponent doesn't show, you get a walkover
- **Prizes**: entry fees and any sponsor money go into a pool, split between
  the top three. The winner gets a champion title for their card. Anyone
  offline when it ends gets paid when they next open the app

## Your identity

- **Photo**: paste an image link, or take a snapshot in game and the tablet
  crops it for you. It shows on the board, the ladder and the results
- **Titles**: earn them by winning, holding records, running drags and more.
  Season champions get their own. Pick the one you want to show
- **Tagline and colour**: a line under your name and the colour of your card
- **Signature ride**: pin the car you're driving. Your card shows its class,
  your best time in it and how many runs and wins it has

## Stakes

- **Buy-ins**: entries go into the pot and the pot is split by finishing place
- **Ranked**: a rating that moves with every ranked race, five ranks from
  Rookie to Legend, and a ladder for the season
- **Seasons**: every 28 days the season closes, the top racers and crews are
  kept on the board, and ratings move part of the way back to the start
- **Crews**: start a crew with a name, a tag and colours. Ranked results earn
  the crew season points
- **Records**: the best times on every track, with your own best next to them

## Requirements

- `ox_lib`
- `oxmysql`
- `qbx_core` or `qb-core`

## Install

1. Drop the `XS-Racing` folder into your `resources`.
2. Add `ensure XS-Racing` to your `server.cfg`, after ox_lib, oxmysql and your
   framework.
3. Add the racing tablet (item `racing_laptop`) to your inventory. The entries are in `items/`, and
   the image is in `inventory_images/`.
4. Grant the builder ace:
   ```
   add_ace group.admin xs.racing.admin allow
   ```
5. Go in game, type `/racebuilder` and build your first track.

No SQL to import. The tables create themselves on first start.

Set `Config.Laptop.requireItem = false` and `/race` opens the laptop for
everyone, no item needed. The console says which way it is set when the
script starts.

Set `Config.Laptop.pin = false` to turn the laptop PIN off.

## Settings

Everything is in `config.lua`:

- `Config.Laptop`: the item, the command and the PIN
- `Config.Profile`: photo hosts, snapshots, colours and the titles racers can earn
- `Config.Official`: the race org job, event announcements and the event name
- `Config.Street`: cop jobs and the chance of a police alert
- `Config.Hub`: the racing app, its command and whether it goes on the phone
- `Config.Tracks`: who can build, how many tracks each racer can own, limits
- `Config.Discover`: tags, ratings, remixes, trending and cover photos
- `Config.Events`: community events, how many each racer can host, how far ahead
- `Config.Tournaments`: who can create them, points, prize split, check-in time
- `Config.Studio`: undo steps, snapping, the line-the-route defaults
- `Config.Kits`: the ready-made prop groups
- `Config.Race`: racers, laps, start delays, grid snapping, ghosting, timers
- `Config.BuyIn` and `Config.Payout`: buy-in limits and how the pot is split
- `Config.Ranked` and `Config.Seasons`: rating, ranks and season length
- `Config.Crews`: crew size, cost and points
- `Config.Classes`: the car classes a race can be locked to (Sports, Muscle, Super, Motorcycles and more), built from GTA's own vehicle classes
- `Config.Drag`: the tree, stage time and units
- `Config.Props`: the prop library. Add any object model

## Commands

| Command | Who | What |
| ------- | --- | ---- |
| `/racing` | everyone | Open the racing app full screen. |
| `/race` | racers | Open the tablet. |
| `/leaverace` | racers | Leave the race you're in. |
| `/racebuilder` | admin | Build and edit tracks. |
| `/racepin [id or name]` | admin | Wipe a racer's tablet PIN so they can set a new one. |

## Works with

Found on their own. The script runs without any of them.

- **Police alerts**: XS-Dispatch, ps-dispatch, qs-dispatch, cd_dispatch,
  core_dispatch, rcore_dispatch and linden_outlawalert. Without one, cops get
  a notification and a blip
- **Inventory**: ox_inventory, qb-inventory, qs-inventory, ps-inventory and
  any inventory that uses QBCore items
- **Phones** for the racing app: XS-Phone (2.2.0 or newer), lb-phone, qs-smartphone-pro,
  qs-smartphone, gksphone, okokPhone and yseries. Notifications also go to
  npwd, high-phone, roadphone, 17mov_Phone and qb-phone. Without a phone,
  `/racing` opens the app on screen
- **Snapshots** for racer photos and track covers: screenshot-basic. Without
  it, racers paste a photo link instead
- **Vehicle keys** for the builder's test car: qbx_vehiclekeys,
  Renewed-Vehiclekeys, wasabi_carlock, mk_vehiclekeys, jaksam's vehicles_keys,
  qs-vehiclekeys, qb-vehiclekeys, cd_garage and okokGarage

## Exports

```lua
-- server
exports['XS-Racing']:IsRacing(source)  -- boolean
exports['XS-Racing']:GetRace(source)   -- the race they're in, or nil
exports['XS-Racing']:GetRacer(source)  -- racer name, rating, rank and stats

-- client
exports['XS-Racing']:openHub()         -- open the racing app full screen
exports['XS-Racing']:useLaptop()       -- open the tablet
```

## License

See [LICENSE](LICENSE).
