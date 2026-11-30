# YaHT Forever – Yet another Hunter Timer

An Auto Shot timer for **WoW Forever** hunters (game version 1.60.x, interface `16001`).
A port of Aviana's classic **YaHT**, rebuilt for Forever's modern client and tuned against real
in-game shot timings. Around the bar it warns you about the deadzone, a resisted Feign Death, the
wrong aspect, and a pet that is low or dead, and it times your procs and your Summon Hawk hawks.

![YaHT Forever in action](extras/media/yaht-in-action.gif)

## Features
**The bar**
- **Accurate swing bar:** reload, then the red "stand still" wind-up, ending as the shot leaves.
  - Uses Forever's own swing data (`PLAYER_SWING`), with a wind-up that scales with ranged haste.
  - Learns your connection's small per-shot delay and smooths out network jitter.
  - Follows the game's 0.5s retry rhythm when you move, so it stays right while kiting.
- **Countdown:** seconds until the shot (or until you must stand still), to one decimal.
- **Glow, sparks and light sweep:** the glow builds as the reload runs out and is full while you
  must stand still. Uses WeakAuras' glow effects (LibCustomGlow) if you have it installed.
- **Ready pulse:** if you're moving when the shot is ready, lines pulse in the middle until you stop.
- **Melee swing line:** a thin line under the bar that fills with your melee swing, gold while
  Raptor Strike is queued.
- **Three looks:** Minimal (just the bar), Clean (the bar with its icons) or Flashy (everything).
  Click one to see it in the live preview, then keep it with one more click.
- **Cast bar style (Bouk's):** the reload runs down in blue and the stand-still part shows in
  green, with the shot's name and its time on the bar.
- **Melee weaving cues:** arrows beside the bar say Walk in when your bow fires and Walk out when
  your weapon swings. Off to start with.
- **Lone Wolf look:** for hunters who play without a pet. While no pet is out, the bar turns
  moonlight silver and becomes a marksman's scope, with a crosshair that locks on when you have
  to stand still. Pet warnings go quiet. With a pet out, everything is regular.

**Warnings**
- **Deadzone and too far:** yellow caution stripes in the deadzone, red arrows when out of range,
  or as text with your own wording, or both.
- **Distance to your target:** a band of yards ("20-28 yd"), green when you can shoot, as a number,
  a ruler of the zones, or one box per range band.
- **Feign Death resist:** a movable icon with RESIST and a warning sound. It reads the game's
  "Resisted" message, and when there is none it notices from the mob's threat list in a little
  over a second.
- **Aspect badge:** your current aspect next to the bar; red in a fight in Cheetah or Pack, and a
  bigger, bouncing "No aspect" warning when you have none.
- **Pet alerts:** movable text for PET LOW, PET DEAD, NO PET and PET NOT ATTACKING.
- **Ammo counter:** hidden while you have plenty, fades in as ammo runs down, then flashes yellow
  and red with a warning sound.
- **Tracking wheel:** a small button shows what you are tracking. Click it and your tracking
  spells open around it as a pie: move the mouse into a piece and on out, and you track it.

**Proc and cooldown icons**
- **Bestial Wrath** (its 18 seconds, then its cooldown), **Mongoose Bite** (with its cooldown),
  **Quick Shots**, **Quick Strikes**, **Rapid Fire** and your **racial**.
- **Raptor Strike:** its icon shows while it is queued for your next melee swing, with a timer
  running down to the swing, then its cooldown.
- **Marksmanship:** Sniper Shot's cooldown after you fire it, Rapid Recuperation for the 15 seconds
  after your Serpent Sting, and a Trueshot Aura reminder that shows only while the aura is not on.
- **Multi-Shot cast line:** a thin line under the bar that fills while Multi-Shot casts.
- **Sound at seconds left** and **seconds on the icon** for any timed icon and the hawks.
- **Pick your sounds:** every sound is a choice, with a button to hear it: the game's own gun
  cocking, gunshot, bow and arrow sounds, a blade, a horn, a drum, or a ping, alarm or raid warning.
- **Summon Hawk:** each hawk that is out, with its 18 seconds running down. It turns red under 6
  seconds, when it is time to summon again before you spend the shared cooldown on Arcane Shot.
  One icon per hawk, or one with a count.
- Above, left or right of the bar, in its top corners, or anywhere; one shared look, or its own
  look per icon.
- **Round or square:** a round icon sits in a ring that runs down as its timer, a square one has
  its timer line under it. One switch changes every icon.
- **Polished look:** bevelled frames, a soft light and a shadow, if you like it richer. Off to
  start with; one switch for everything.

**Options**
- YaHT's own options window: pages on the left, a live preview and a help panel on the right,
  search, a Home page with the main switches (each with a small picture and a gear that opens its
  page), short pages in titled cards with the fine settings under "More options", exact X / Y
  placement with an alignment grid.
- A minimap button with a quick menu, profiles, and a reset button on every page.
- **Macros:** 21 hunter macros (PvE, pet, PvP), each made with one click and put on your cursor.
- **Colors by code:** every color has a box for its code, like #FF00FF.
- **Tranquilizing Shot announce** to Say, Party, Raid, Raid Warning, Whisper or a channel.

Lightweight: hidden and idle when you're not shooting; well under 1% of a frame when you are.
English, German, Simplified and Traditional Chinese.

## Install
1. Unzip so you end up with `World of Warcraft/_forever_/Interface/AddOns/YaHT/YaHT.toc`.
   The folder must be named exactly `YaHT`.
2. Restart the game and enable **YaHT Forever** in the AddOns list.
3. On first login the bar is unlocked (preview mode). Drag it where you want it, then switch on
   **Lock bar** at the top of the options, or type `/yaht lock`.

## Commands
| Command | What it does |
|---|---|
| `/yaht` | Open or close the options (also the minimap button, and Settings → AddOns) |
| `/yaht lock` / `/yaht unlock` | Lock the bar, or unlock it to move things and preview every effect |
| `/yaht reset` | Move the bar back to the middle of the screen |
| `/yaht grid` | Show or hide the alignment grid |
| `/yaht minimap` | Show or hide the minimap button |
| `/yaht selftest` | Check in the game that everything works, and save a report |
| `/yaht record` | Show the newest lines of the record (pet and aspect warnings, problems) |
| `/yaht ammo` / `/yaht pet` / `/yaht hawk` / `/yaht buffs` / `/yaht track` | Show what YaHT sees of your ammo, pet, hawks, buffs or tracking |
| `/yaht feign` | Play the Feign Death resist alert once |
| `/yaht debug` | Print shot timings after every Auto Shot |
| `/yaht copy` / `/yaht clear` | Copy the debug log (Ctrl+C), or empty it |
| `/yaht classic` | Open the old options window |
| `/yaht help` | List the commands |

## How the timing works on Forever
- `PLAYER_SWING` gives the exact swing time each shot. The wind-up is
  `0.5s × current speed ÷ weapon base speed`.
- Auto Shot keeps firing during Aimed Shot casts on Forever. If Blizzard changes that back, there's
  a **Casts hold Auto Shot** switch on the Timing page.
- Shots are evenly spaced, but the message about each one arrives up to about 0.1s early or late.
  The bar keeps a steady rhythm instead of jumping with every message.
- If a shot attempt fails (you were moving), the game retries every 0.5s. After you stop, the
  wind-up starts at the next retry moment.
- Extra shot requests the game rejects while a wind-up is already running are ignored.
- Your per-shot delay is learned per character (one saved number). Timing page → **Relearn timing**
  starts over.

## Notes
- Forever hides some things from addons. Pet health is one: PET LOW still works because the game
  draws it, but it can't play a sound. Your own buffs are hidden in a fight, so Quick Shots is
  recognised from your shot speed and the aspect badge remembers the last aspect it saw.
- Forever blocks addons from the combat log, so Tranquilizing Shot is announced on cast; a miss
  can't be detected.
- Say/Yell/Channel announcements from addons only work inside instances, and addon chat is paused
  during boss fights. YaHT skips those quietly.
- If the game says the addon is out of date, check your interface number with
  `/dump select(4, GetBuildInfo())` and put it on the `## Interface:` line of `YaHT.toc`.

## Credits & license
- Original YaHT by **Aviana**: https://github.com/Aviana/YaHT (public domain, see `LICENSE`).
- WoW Forever port and improvements by **Tk Deadeye**.
- Timing research helped by WeaponSwingTimer-SixxFix's Forever branch.
- Bundled Ace3 libraries © Ace3 Development Team (see `libs/Ace3-LICENSE.txt`).
