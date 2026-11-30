# YaHT Forever – Auto Shot timer for WoW Forever hunters

![YaHT Forever in action](https://raw.githubusercontent.com/deusvx/YaHT-Forever/main/extras/media/yaht-in-action.gif)

**Know exactly when to stop moving.** YaHT Forever is a lightweight Auto Shot bar built for WoW
Forever's client, tuned against real in-game shot timings, including while kiting. Around the bar
it warns you about the things that get hunters killed: the deadzone, a resisted Feign Death, the
wrong aspect, a pet that is low or dead. It also times your procs and your Summon Hawk hawks.

A port of Aviana's classic **YaHT** (Yet another Hunter Timer). **Original project:** [github.com/Aviana/YaHT](https://github.com/Aviana/YaHT)

## Why it's accurate on Forever
- **Uses the game's own shot signal,** plus a wind-up that scales with your ranged haste.
- **Learns your connection:** it works out the small extra delay between your shots and remembers it.
- **Smooths network jitter:** shots are evenly spaced, but the game's messages aren't. The bar keeps
  a steady rhythm instead of twitching.
- **Kiting-aware:** when moving makes a shot fail, Forever retries every 0.5s. YaHT follows that
  rhythm, so after you stop the red part ends exactly as the arrow leaves.

## Warnings that save you
- **Deadzone and too far:** yellow caution stripes when your target is too close to shoot and too
  far to hit, red arrows pointing you closer when it's out of range. Or have them as text
  ("DEADZONE" / "TOO FAR") with your own wording, or both.
- **Distance to your target:** a small readout like "20-28 yd", green when you can shoot, as a
  number, a ruler of the zones, or one box per range band. (The game gives addons no exact distance; this is the narrowest
  band its range checks allow.)
- **Feign Death resist:** a movable icon with RESIST and a warning sound. It notices a resist in
  a little over a second even when the game shows no "Resisted" message.
- **Aspect badge:** your current aspect next to the bar. Red when a fight starts in Cheetah or Pack,
  and a bigger, bouncing "No aspect" warning when you have none at all.
- **Pet alerts:** small movable text for PET LOW, PET DEAD, NO PET and PET NOT ATTACKING.
- **Lone Wolf look:** playing without a pet? While no pet is out, the bar turns moonlight silver and
  becomes a marksman's scope, with a crosshair that locks on when you have to stand still, and the
  pet warnings go quiet. With a pet out, everything is regular.
- **Ammo counter:** invisible while you have plenty, fades in as you run low, then flashes yellow and
  red with a warning sound.
- **Tracking wheel:** a small button shows what you are tracking. Click it and your tracking spells
  open around it as a pie: move the mouse into the piece you want and on out, and you track it. No
  more digging through the minimap menu.

## Proc and cooldown icons
- **Bestial Wrath:** its 18 seconds in the prime spot over the bar, then its cooldown counting down.
- **Mongoose Bite:** pops in after you dodge, with a gold timer for the window and its cooldown.
- **Raptor Strike:** its icon shows while it is queued for your next melee swing, with a timer
  running down to the swing, then its cooldown.
- **Quick Shots:** with Deadly Aspects talented, shows while the haste lasts.
- **Quick Strikes:** its melee twin, from Aspect of the Beast.
- **Sniper Shot, Rapid Recuperation and Trueshot Aura:** for Marksmanship. Sniper Shot's cooldown
  after you fire it, Rapid Recuperation for the 15 seconds after your Serpent Sting, and a reminder
  that shows only while Trueshot Aura is not on.
- **Rapid Fire and your racial:** show while they last. Your race's active is recognised automatically.
- **Summon Hawk:** each hawk that is out, with its 18 seconds running down and the seconds left. It
  turns red under 6 seconds: time to summon again before you spend the shared cooldown on Arcane
  Shot. One icon per hawk, or one with a count.
- **Sound at seconds left:** on any timed icon or the hawks, set a number of seconds and a warning
  sound plays once when that much time is left. Hawks at 6 seconds, for example.
- **Seconds on the icon:** the time left as a number, on any icon you like.
- **Pick your sounds:** every sound is a choice, with a button to hear it. The game's own gun cocking,
  gunshot, bow and arrow sounds, a blade, a horn, a drum, or the usual ping, alarm and raid warning.
- Place each icon above, left or right of the bar, or drag it anywhere. Give them one shared look
  (size, glow, pulse, sound) or give any icon its own.
- **Round or square:** a round icon sits in a ring that runs down as its timer, a square one has its
  timer line under it. One switch changes every icon.
- **Polished look:** bevelled frames, a soft light and a shadow, if you like it richer. Off to start
  with; one switch for everything.

## The bar
- **Swing bar:** reload, then the red "stand still" wind-up.
- **Countdown:** time to the shot, or to when you must stand still, to one decimal.
- **Glow, sparks and light sweep:** the glow builds as the reload runs out and is full while you must
  stand still; sparks mark the moving edge. Uses **WeakAuras glow effects** if you have WeakAuras.
- **Ready pulse:** moving with the shot ready? Lines pulse in the middle until you stop.
- **Multi-Shot cast line:** Multi-Shot does not leave right away and the game shows no cast bar for
  it. A thin line under the bar fills while it casts, so you see the moment it goes out.
- **Melee swing line:** a thin line under the bar that fills with your melee swing, only while you're
  in melee. Turns gold while Raptor Strike is queued.
- **Three looks:** Minimal (just the bar), Clean (the bar with its icons) or Flashy (everything).
  Click one to see it in the live preview, then keep it with one more click.
- **Cast bar style (Bouk's):** the reload runs down in blue and the stand-still part shows in green,
  with the shot's name and its time on the bar.
- **Melee weaving cues:** arrows beside the bar say Walk in when your bow fires and Walk out when
  your weapon swings. Off to start with.
- **Macros:** 21 hunter macros (PvE, pet, PvP), each made with one click and put on your cursor.
- **Tranquilizing Shot announce** to Say, Party, Raid, Raid Warning, Whisper or a channel.

## An options window that explains itself
- **Live preview:** your bar, icons and warnings, drawn from your settings as you change them.
- **Short pages:** each page shows the few settings that matter, in titled cards; the fine settings
  are one "More options" switch away. A gear beside a switch takes you to that feature's page.
- **Help beside the settings:** point at a setting and the panel on the right says what it does.
- **Search,** a page list on the left, and a Home page with the main switches, each with a small
  picture so you find it at a glance.
- **Exact placement:** X and Y sliders with single-step arrows, type-in values, and an alignment grid.
- **Lock bar** always in reach at the top, a minimap button with a quick menu, profiles, and a reset
  button on every page.

## Lightweight
- Hidden and doing nothing when you're not shooting.
- Well under 1% of a frame when you are, with no memory build-up.
- The options window is only built when you open it, and only runs while it's open.

## Getting started
1. Install, log in. The bar starts unlocked so you can place it.
2. Drag it where you want it, then switch on **Lock bar** at the top of the options (or type **/yaht lock**).
3. **/yaht** opens the options. So does the minimap button.

| Command | |
|---|---|
| `/yaht` | Open or close the options |
| `/yaht lock` / `unlock` | Lock, or unlock to move things and preview every effect |
| `/yaht reset` | Put the bar back in the middle |
| `/yaht grid` | Show or hide the alignment grid |
| `/yaht selftest` | Check that everything works on your client |
| `/yaht debug` / `copy` | Log shot timings and copy them |

## Notes
- WoW Forever only (interface 16001).
- Forever hides some things from addons. Pet health is one: PET LOW still works because the game
  draws it, but it can't play a sound. The combat log is another: Tranquilizing Shot is announced
  when you cast it, and a miss can't be detected.
- Say/Yell announcements from addons only work inside instances, and addon chat is paused during
  boss fights. That's a game rule.
- Languages: English, German, Simplified and Traditional Chinese. Translation fixes are welcome!

**Bug reports:** type `/yaht selftest` and tell me what it says. For timing problems, turn on
`/yaht debug`, play until it happens, then `/yaht copy` and paste the log in a comment.

*Original [YaHT](https://github.com/Aviana/YaHT) by Aviana (public domain). WoW Forever port, improved by Tk Deadeye.*
