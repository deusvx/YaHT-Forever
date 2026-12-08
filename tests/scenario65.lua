-- Plainsrunning (Tauren, Forever): always on, not pressed. The racial icon shows it with its stacks while
-- you have it, out of a fight. Asked for on CurseForge ("Tauren racial ability Plainsrunning doesn't work/shown").
local race = "Tauren"
UnitRace = function() return race == "Tauren" and "Tauren" or "Night Elf", race end
local buffs, fighting = {}, false
C_UnitAuras = C_UnitAuras or {}
C_UnitAuras.GetAuraDataByIndex = function(unit, i) return buffs[i] end
InCombatLockdown = function() return fighting end

local ev
for _,f in ipairs(frames) do if f.events.PLAYER_LOGIN then ev=f end end
ev.scripts.OnEvent(ev,"PLAYER_LOGIN")
local db = YaHT.db.profile
local r, w = YaHT.racialFrame, YaHT.plainsWatch
assert(r and w, "no racial icon or no Plainsrunning watcher")
db.lock = true YaHT:ApplySettings()
local dt = 0.05
local function run(sec) for k = 1, math.floor(sec/dt + 0.5) do advance(dt)
  for _, f in ipairs({w, r}) do if f.shown then f.scripts.OnUpdate(f, dt) end end end end
local function tell(event, ...) w.scripts.OnEvent(w, event, ...) end

tell("PLAYER_ENTERING_WORLD") run(0.5)
assert(not r.proc, "nothing while you stand still without it")
-- you start running: the buff comes, with its stacks
buffs = {{name = "Battle Shout", spellId = 1}, {name = "Plainsrunning", spellId = 990001, applications = 2, icon = "plains"}}
tell("UNIT_AURA", "player") run(0.3)
assert(r.proc and r.shown, "Plainsrunning on you should show on the racial icon")
assert(r.icon.tex == "plains", "its own picture: "..tostring(r.icon.tex))
assert(r.stacks and r.stacks.shown and r.stacks.txt == "2", "with its stacks: "..tostring(r.stacks and r.stacks.txt))
buffs[2].applications = 5 tell("UNIT_AURA", "player") run(0.3)
assert(r.stacks.txt == "5" and r.proc, "the stacks follow")
run(30) assert(r.proc, "it stays for as long as you have it")
-- it has no time of its own: "Show seconds left" must not print a number for it (it showed 10000000)
db.racialnumbers = true YaHT:ApplySettings() run(0.5)
assert(not r.cdText.shown and not r.numShown, "no seconds for what has no time: "..tostring(r.cdText.txt))
assert(r.stacks.shown and r.stacks.txt == "5", "the stacks stay, in the middle")
-- a hidden buff among yours does not stop it being found; no error
buffs = {SECRET, {name = SECRET, spellId = SECRET}, {name = "Plainsrunning", spellId = 990001, applications = 6, icon = "plains"}}
tell("UNIT_AURA", "player") run(0.3) assert(r.proc and r.stacks.txt == "6")
-- a fight: it does not work there (and buffs are hidden): gone
fighting = true tell("PLAYER_REGEN_DISABLED") run(0.5)
assert(not r.proc, "in a fight the icon goes")
fighting = false buffs = {} tell("PLAYER_REGEN_ENABLED") run(0.5) assert(not r.proc)
-- back to running
buffs = {{name = "Plainsrunning", spellId = 990001, applications = 1, icon = "plains"}}
tell("UNIT_AURA", "player") run(0.3) assert(r.proc and r.stacks.txt == "1")
-- you stop: the buff goes, the icon goes
buffs = {} tell("UNIT_AURA", "player") run(0.3) assert(not r.proc, "no buff, no icon")
run(1) assert(not r.shown, "and it fades away")
-- the Racial switch off: nothing
buffs = {{name = "Plainsrunning", spellId = 990001, applications = 3, icon = "plains"}}
db.racial = false YaHT:ApplySettings() tell("UNIT_AURA", "player") run(0.3) assert(not r.proc, "switched off")
db.racial = true YaHT:ApplySettings() run(0.3) assert(r.proc, "switched on again: it shows")
-- another race: never
race = "NightElf" tell("PLAYER_ENTERING_WORLD") run(0.3) assert(not r.proc, "only for a Tauren")
assert((YaHT.errorCount or 0) == 0, tostring(YaHT.lastError))
print("OK65")
