# 🛰️ HOUSTON — the Liberty admin system for Qbox

One resource, three faces, all in the Liberty99 glass/neon theme:

- **Admin menu** — press **INSERT** (staff only). Players, search, tools, staff
  management, bans, logs. Simple enough for a 10-year-old, checked.
- **Sky chat** — press **T**. Every message shows the sender's Discord avatar,
  in-game name and permanent city ID. System lines are color-coded:
  🟢 joins · ⛔ bans (red) · 🔵 unbans (blue) · 👢 kicks (orange).
- **Notifications** — glass toasts confirming every action you take.
  `exports.houston:Notify({kind, title, message})` from any resource.

## City IDs
Every player who flies in gets a permanent numeric ID (`houston_players.id`,
starts at #100) tied to their license — it never changes, ever. `/id` shows yours.
Every command targets that ID.

## Commands
| Command | Perm | What |
|---|---|---|
| `/nc` | noclip | fly through everything |
| `/dv` | deletevehicle | delete current/closest vehicle |
| `/wall` | walls | see name · ID · gang · staff rank over heads |
| `/god [id]` | god | revive/heal yourself or a player |
| `/tpto <id>` | tpto | teleport to a player |
| `/tptome <id>` | tptome | bring a player (Admin 1–2 are immune) |
| `/godarea <ft>` | godarea | revive everyone in range |
| `/dvarea <ft>` | deletearea | delete empty vehicles in range |
| `/mute <id>` / `/mutearea <ft>` | mute | voice + chat mute |
| `/dvo` | deleteobject | delete spawned objects, 20ft, whitelist-safe |
| `/tpway` | tpway | teleport to your map waypoint |
| `/kick <id> <reason>` | kick | kick + floating shame marker where they stood |
| `/ban <id> <reason>` | Admin ≤3 | hacker · culture · crashout · whitelist (7d) |
| `/unban <id>` | Admin ≤2 | lift a ban |
| `/jump` | Admin ≤2 | super jump |
| `/ney <id>` | Admin ≤2 | make them fall over |
| `/warn <id> <reason>` | any staff | staff warning (menu adds medal clips) |
| **H** | any staff | grab / release the nearest player |

## Levels
- **Admin 1** — the Owner only (hardcoded identifiers in `config.lua`). Everything.
- **Admin 2** — everything + jump/ney/unban, cannot be teleported or kicked.
- **Admin 3** — base perms + `/ban`.
- **Admin 4** — only the base perms ticked in the staff editor.

Teams (Tickets/Gangs/Legal/Entertainment/Anti-Chaos) and roles
(Member/Lead/ADM/Manager/Director) are labels; power comes from the level + perm
checkboxes. All of it is edited in the menu's **Staff** tab (Owner only).

## Discord logging
Set `houston:discordToken` + `houston:logGuild` convars (see `houston.cfg`, which
is **never** committed). On boot Houston finds-or-creates
`#houston-bans/kicks/warnings/commands/connections/staff-changes/sky-chat`
in the logs guild and mirrors every staff action + chat line there. No Railway,
no separate bot process — the game server talks to Discord directly. If the
token/guild is missing it degrades safely and just logs to MySQL.

## Install (Qbox)
1. Drop `[houston]` into `resources/`.
2. `exec houston.cfg` + `ensure [houston]` in server.cfg (after `[ox]`/`[qbx]`).
3. Remove `ensure chat` and disable `qbx_chat_theme` (Houston replaces them),
   and set `qbx:motd ""`.
4. Tables auto-create; `HOUSTON.sql` is the HeidiSQL mirror if you prefer manual.

Depends on: ox_lib, oxmysql, qbx_core, ox_inventory, qbx_medical, pma-voice.
