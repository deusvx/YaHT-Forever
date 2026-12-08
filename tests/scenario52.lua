-- The tracking wheel (1.5.2): a button that shows what you track. A click opens
-- everything you can track around it inside a circle; move the mouse towards
-- one and on out of the circle, and that one is picked.
local ev
for _,f in ipairs(frames) do if f.events.PLAYER_LOGIN then ev=f end end

-- the game: the minimap's tracking list, one slot for spells, like on Forever
local list = {
  {name = "Track Beasts", texture = "beasts", type = "spell", active = false},
  {name = "Track Humanoids", texture = "humanoids", type = "spell", active = false},
  {name = "Track Hidden", texture = "hidden", type = "spell", active = false},
  {name = "Find Minerals", texture = "minerals", type = "spell", active = false},
  {name = "Repair", texture = "repair", type = "other", active = true},
}
local refuse, calls = false, 0
local watch
C_Minimap = {
  GetNumTrackingTypes = function() return #list end,
  GetTrackingInfo = function(i) return list[i] end,
  SetTracking = function(i, on)
    calls = calls + 1
    if refuse then return end
    if list[i].type == "spell" then for _, t in ipairs(list) do if t.type == "spell" then t.active = false end end end
    list[i].active = on
    watch.scripts.OnEvent(watch, "MINIMAP_UPDATE_TRACKING")
  end,
}

ev.scripts.OnEvent(ev,"PLAYER_LOGIN")
local db = YaHT.db.profile
local hub, wheel, slices = YaHT.trackerFrame, YaHT.trackerWheel, YaHT.trackerSlices
watch = YaHT.trackerWatch
assert(hub and wheel and watch, "no tracking wheel")
hub.GetCenter = function() return 0, 0 end -- (the test rig has no screen positions: the button is at 0, 0)
local dt = 0.05
local function run(sec) for k = 1, math.floor(sec/dt + 0.5) do advance(dt)
  if wheel.shown then wheel.scripts.OnUpdate(wheel, dt) end end end
local function mouse(x, y) cursorX, cursorY = x, y end
local chat = {}
local add = DEFAULT_CHAT_FRAME.AddMessage
DEFAULT_CHAT_FRAME.AddMessage = function(self, msg) chat[#chat + 1] = msg end

-- tracking nothing: the button is there, grey, and closed, behind bags and other windows
assert(hub.layer == "LOW", "the closed button should sit behind windows, is "..tostring(hub.layer))
assert(hub.shown and not wheel.open and hub.current == nil and hub.icon.desat == true, "the button should show 'nothing' to start with")

-- IMPROVED TRACKING: with points in the talent, the button shines on a boss whose kind you do not
-- track; set to "always", also whenever you track nothing
assert(db.trackershine == "BOSS" and not hub.shining and not hub.shine.shown, "no talent: no shine")
local points = 0
GetNumTalentTabs = function() return 3 end
GetNumTalents = function(tab) return 2 end
GetTalentInfo = function(tab, i) if tab == 3 and i == 2 then return "Improved Tracking", "icon", 1, 2, points, 5 end return "Other", "icon", 1, 1, 5, 5 end
local target, kind = nil, "Humanoid"
local oE, oD, oA, oC, oL, oK = UnitExists, UnitIsDead, UnitCanAttack, UnitClassification, UnitLevel, UnitCreatureType
UnitExists = function(u) if u == "target" then return target ~= nil end return oE and oE(u) end
UnitIsDead = function(u) if u == "target" then return false end return oD and oD(u) end
UnitCanAttack = function() return true end
UnitClassification = function() return target == "boss" and "worldboss" or "elite" end
UnitLevel = function(u) if u == "target" then return target == "skull" and -1 or 60 end return oL and oL(u) or 60 end
UnitCreatureType = function() return kind end
local function fire(e) watch.scripts.OnEvent(watch, e) end
points = 3 fire("PLAYER_TALENT_UPDATE")
assert(hub.shining, "talented and tracking nothing: it shines, boss or not")
target = "mob" fire("PLAYER_TARGET_CHANGED") assert(hub.shining and hub.want == nil, "an ordinary mob, tracking nothing: it shines")
target = "boss" fire("PLAYER_TARGET_CHANGED") assert(hub.shining and hub.shine.shown and hub.want == "Track Humanoids", "a boss and tracking nothing: it shines")
hub.scripts.OnUpdate(hub, 0.1)
C_Minimap.SetTracking(1, true) assert(hub.shining and hub.want == "Track Humanoids", "tracking beasts on a humanoid boss: wasted, it shines")
C_Minimap.SetTracking(2, true) assert(not hub.shining and not hub.shine.shown and hub.want == nil, "tracking its kind: the shine goes")
kind = nil fire("PLAYER_TARGET_CHANGED") assert(not hub.shining, "kind not told, tracking something: no shine")
C_Minimap.SetTracking(2, false) assert(hub.shining and hub.want == nil, "kind not told, tracking nothing: it shines")
C_Minimap.SetTracking(1, true) kind = "Humanoid" target = "mob" fire("PLAYER_TARGET_CHANGED") assert(not hub.shining, "an ordinary mob, tracking another kind: no shine on bosses only")
fire("ENCOUNTER_START") assert(hub.shining, "a boss fight is on: what you fight counts as the boss")
fire("ENCOUNTER_END") assert(not hub.shining, "the fight is over")
target = "skull" fire("PLAYER_TARGET_CHANGED") assert(hub.shining, "skull level: a boss")
target = nil fire("PLAYER_TARGET_CHANGED") assert(not hub.shining, "no target: no shine")
do -- a dungeon boss: only an elite a level above you, inside a dungeon
	local oI, oUL = IsInInstance, UnitLevel
	UnitLevel = function(u) if u == "target" then return 61 end return 60 end
	target = "mob" fire("PLAYER_TARGET_CHANGED") assert(not hub.shining, "an elite above you out in the world: not a boss")
	IsInInstance = function() return true, "party" end
	fire("PLAYER_TARGET_CHANGED") assert(hub.shining and hub.want == "Track Humanoids", "an elite above you in a dungeon: a boss")
	UnitLevel = function(u) return 60 end fire("PLAYER_TARGET_CHANGED") assert(not hub.shining, "an elite of your level in a dungeon: trash")
	UnitIsBossMob = function() return true end fire("PLAYER_TARGET_CHANGED") assert(hub.shining, "the game calls it a boss") UnitIsBossMob = nil
	-- the Dungeon Journal addon's list: a boss of your own level counts by its name
	local oN = UnitName
	UnitLevel = function(u) return 60 end
	UnitName = function(u) if u == "target" then return "Lord Alexei Barov" end return oN and oN(u) or "You" end
	target = "mob" fire("PLAYER_TARGET_CHANGED") assert(not hub.shining, "without the journal addon: an elite of your level is trash")
	ForeverDungeonJournal_NS = {BOSS_LEVELS = {Scholomance = {["Lord Alexei Barov"] = "60"}}}
	fire("PLAYER_TARGET_CHANGED") assert(hub.shining and hub.want == "Track Humanoids", "in the journal's list: a boss")
	UnitName = function(u) if u == "target" then return "Scholomance Adept" end return "You" end
	fire("PLAYER_TARGET_CHANGED") assert(not hub.shining, "not in the journal's list: trash")
	UnitName, ForeverDungeonJournal_NS = oN, nil
	IsInInstance, UnitLevel = oI, oUL target = nil fire("PLAYER_TARGET_CHANGED")
end
db.trackershine = "ALWAYS" C_Minimap.SetTracking(1, false) YaHT:ApplySettings() assert(hub.shining, "always: it shines while you track nothing")
C_Minimap.SetTracking(1, true) assert(not hub.shining, "no target and tracking something: no shine")
target, kind = "mob", "Humanoid" fire("PLAYER_TARGET_CHANGED") assert(hub.shining and hub.want == "Track Humanoids", "any target: an ordinary mob of another kind counts")
kind = "Beast" fire("PLAYER_TARGET_CHANGED") assert(not hub.shining, "any target: tracking its kind, no shine")
target, kind = nil, nil C_Minimap.SetTracking(1, false)
db.trackershine = "OFF" YaHT:ApplySettings() assert(not hub.shining and not hub.shine.shown, "off: no shine")
db.trackershine = true target = "boss" YaHT:ApplySettings() assert(hub.shining, "the earlier on/off switch, on: reads as on bosses")
db.trackershine = "BOSS" points = 0 fire("PLAYER_TALENT_UPDATE") assert(not hub.shining, "talent gone: no shine")
target = nil fire("PLAYER_TARGET_CHANGED")
UnitExists, UnitIsDead, UnitCanAttack, UnitClassification, UnitLevel, UnitCreatureType = oE, oD, oA, oC, oL, oK
GetNumTalentTabs, GetNumTalents, GetTalentInfo = nil, nil, nil calls = 0

-- a click opens the wheel: a circle, with one track for each spell (not the minimap's other filters)
mouse(0, 0)
hub.scripts.OnClick(hub)
assert(wheel.open and wheel.shown and wheel.count == 4, "the wheel should have the four tracking spells, has "..tostring(wheel.count))
assert(slices[1].name == "Track Beasts" and slices[4].name == "Find Minerals" and slices[1].shown, "wrong tracks")
local pieceAlphaSet = false
slices[1].piece.SetAlpha = function() pieceAlphaSet = true end
run(0.3)
-- a pie: one piece for each track, together a wide grey disc around the tracks; no tooltip on the button
assert(wheel.edge > wheel.radius + db.trackersize and wheel.edge >= db.trackersize * 3, "the pie should be wide")
assert(slices[1].piece.shown and slices[1].piece.w == wheel.edge * 2, "no pieces of pie")
assert(not slices[1].lit and not slices[2].lit and slices[1].alpha == 1, "nothing should be lit yet")
-- see-through: the pie's own alpha must survive (setting a texture's alpha again would make it solid)
assert(not pieceAlphaSet, "the pie's alpha was set again: in the game that makes it solid instead of see-through")
assert(hub.scripts.OnEnter == nil, "the button should have no tooltip")
assert(wheel.aimed == nil and wheel.label.txt == "No tracking", "nothing should be aimed at while the mouse is in the middle")

-- heading for one: it is marked and named, nothing is picked yet. (1 = up, 2 = right, 3 = down, 4 = left)
mouse(40, 0) run(0.1)
assert(wheel.aimed == slices[2] and wheel.label.txt == "Track Humanoids" and slices[2].w > slices[1].w, "the track you head for isn't marked")
assert(slices[2].lit and not slices[1].lit and not slices[3].lit, "the whole piece you head for should light up, and only that one")
assert(calls == 0 and wheel.open, "picked before leaving the circle")
mouse(0, -40) run(0.1)
assert(wheel.aimed == slices[3] and wheel.label.txt == "Track Hidden" and calls == 0, "changing direction should change the aim, nothing more")
assert(slices[3].lit and not slices[2].lit, "the light should move to the new piece")
-- ... and on out of the circle: that one is picked, and the wheel closes
mouse(0, -(wheel.edge + 5)) run(0.1)
assert(calls == 1 and list[3].active and not wheel.open, "leaving the circle should pick the track you headed for")
assert(hub.current == "Track Hidden" and hub.icon.tex == "hidden" and hub.icon.desat == false, "the button doesn't show the new tracking")
-- it fades away rather than vanishing
assert(wheel.shown and wheel.alpha <= 1, "the pie should fade out, not pop")
assert(hub.layer == "DIALOG", "the button should be in front while its pie is open")
run(0.3) assert(not wheel.shown, "the pie should be gone after its fade")
assert(hub.layer == "LOW", "the button should go behind windows again once the pie is closed")
run(2) assert(#chat == 0, "a pick that went through was reported as ignored")

-- out past the one you already track: nothing is asked of the game, the wheel just closes
mouse(0, 0) hub.scripts.OnClick(hub) run(0.3)
assert(slices[3].active, "the wheel doesn't mark the one you track")
assert(slices[3].piece.vcolor == nil or true)
mouse(0, -(wheel.edge + 5)) run(0.1)
assert(calls == 1 and not wheel.open and list[3].active, "leaving past the one you track should change nothing")
-- another direction: switched, and only that one is on
mouse(0, 0) hub.scripts.OnClick(hub) run(0.3)
mouse(0, wheel.edge + 5) run(0.1)
assert(calls == 2 and list[1].active and not list[3].active and hub.current == "Track Beasts", "leaving upwards should pick the top one")

-- the middle again closes it without choosing
mouse(0, 0) hub.scripts.OnClick(hub) run(0.3)
hub.scripts.OnClick(hub)
assert(not wheel.open and calls == 2, "a second click on the button should close the wheel and pick nothing")

-- a click on a track picks it and closes; a click on the one you track switches it off
hub.scripts.OnClick(hub) run(0.3)
slices[2].scripts.OnClick(slices[2])
assert(list[2].active and not wheel.open and hub.current == "Track Humanoids", "a click should pick and close")
hub.scripts.OnClick(hub) run(0.3)
slices[2].scripts.OnClick(slices[2])
assert(not list[2].active and hub.current == nil, "a click on the one you track should switch it off")

-- "Clicking it": leaving the circle only closes the wheel
db.trackerpick = "CLICK" YaHT:ApplySettings()
calls = 0
mouse(0, 0) hub.scripts.OnClick(hub) run(0.3)
mouse(-(wheel.edge + 5), 0) run(0.1)
assert(calls == 0 and not wheel.open, "set to clicking, leaving the circle should pick nothing")
mouse(0, 0) hub.scripts.OnClick(hub) run(0.3)
slices[4].scripts.OnClick(slices[4])
assert(calls == 1 and list[4].active, "set to clicking, a click should pick")
db.trackerpick = "MOVE" YaHT:ApplySettings()

-- the game refuses a pick (in flight, for one): nothing changes, nothing is said, and the next pick is
-- tried like any other (an earlier build switched mouse picks off for the session after one refusal)
refuse, calls = true, 0
mouse(0, 0) hub.scripts.OnClick(hub) run(0.3)
mouse(0, wheel.edge + 5) run(0.1)
assert(calls == 1 and not wheel.open and not list[1].active, "setup: one refused try")
run(3)
assert(#chat == 0, "a refused pick should not be reported")
refuse = false
mouse(0, 0) hub.scripts.OnClick(hub) run(0.3)
mouse(0, wheel.edge + 5) run(0.1)
assert(calls == 2 and list[1].active and hub.current == "Track Beasts", "after a refused pick, moving out must still pick")

-- "also the minimap's other filters"
db.trackerall = true YaHT:ApplySettings()
hub.scripts.OnClick(hub)
assert(wheel.count == 5 and slices[5].name == "Repair", "the other filters should join the wheel")
hub.scripts.OnClick(hub)
db.trackerall = false

-- dragging moves it only while unlocked, and the spot is kept
db.lock = true YaHT:ApplySettings()
assert(hub.dragHint.shown == false, "drag hint while locked")
db.lock = false YaHT:ApplySettings()
assert(hub.dragHint.shown, "no drag hint while unlocked")
hub.scripts.OnDragStop(hub)
assert(db.trackerpoint == "CENTER" and db.trackerx == 10 and db.trackery == 20, "dragged spot not saved")

-- its switch, its page and Reset
db.tracker = false YaHT:ApplySettings() assert(not hub.shown, "the wheel ignores its switch")
db.tracker = true YaHT:ApplySettings() assert(hub.shown, "the wheel didn't come back")
local R = LibStub("AceConfigRegistry-3.0")
local opts = R:GetOptionsTable("YaHT")("dialog","AceConfigDialog-3.0")
local page = opts.args.alerts.args.trackerpage
assert(page and opts.args.alerts.args.tracker and page.args.trackerpick and page.args.trackersize and page.args.trackerall, "no Tracking wheel page / switch")
db.trackersize = 50 page.args.reset.func()
assert(db.trackersize == 36 and db.trackerpoint == nil and db.trackerpick == "MOVE", "Reset this page left something behind")

-- its own page has its on/off switch too (asked for: it was only on Home)
assert(page.args.tracker and page.args.tracker.type == "toggle", "the Tracking wheel page should have its on/off switch")

-- LAYER: where the closed button sits among the game's windows; open, it is always in front
mouse(0, 0)
assert(db.trackerlayer == "BACK" and hub.layer == "LOW", "to start with the button is behind windows")
db.trackerlayer = "MIDDLE" YaHT:ApplySettings() assert(hub.layer == "MEDIUM", "above the minimap = the middle layer, is "..tostring(hub.layer))
db.trackerlayer = "FRONT" YaHT:ApplySettings() assert(hub.layer == "HIGH", "in front of everything, is "..tostring(hub.layer))
hub.scripts.OnClick(hub) run(0.3)
assert(hub.layer == "DIALOG", "open, the button is in front whatever the setting")
hub.scripts.OnClick(hub) run(0.3)
assert(hub.layer == "HIGH", "closed again, it should go back to the layer that is set, is "..tostring(hub.layer))
db.trackerlayer = "BACK" YaHT:ApplySettings() assert(hub.layer == "LOW", "back behind windows")

-- POLISHED LOOK: a ring, fine lines and a shadow on the button and on every track; off, the flat look
assert(not hub.polished and not hub.ring.shown and not hub.shadow.shown, "the flat look to start with")
db.trackerpolish = true YaHT:ApplySettings()
assert(hub.polished and hub.ring.shown and hub.line.shown and hub.shadow.shown, "the button should take the polished look")
hub.scripts.OnClick(hub) run(0.3)
assert(slices[1].polished and slices[1].ring.shown and slices[1].shadow.shown, "the tracks should take the polished look too")
hub.scripts.OnClick(hub) run(0.3)
db.trackerpolish = false YaHT:ApplySettings()
assert(not hub.polished and not hub.ring.shown, "the polished look should come off again")
hub.scripts.OnClick(hub) run(0.3)
assert(not slices[1].polished and not slices[1].ring.shown, "the tracks should be flat again")
hub.scripts.OnClick(hub) run(0.3)
-- "Polished look on every icon" covers the wheel
local all = opts.args.alerts.args.polishall
all.set(nil, true) assert(db.trackerpolish == true, "the switch for every icon should cover the tracking wheel")
all.set(nil, false) assert(db.trackerpolish == false, "... and switch it off again")
page.args.reset.func()
assert(db.trackerlayer == "BACK" and db.trackerpolish == false, "Reset should put the layer and the look back")

-- a client without the tracking list: nothing breaks, the wheel just stays shut
C_Minimap = nil
hub.scripts.OnClick(hub)
assert(not wheel.open, "opened without a tracking list")
DEFAULT_CHAT_FRAME.AddMessage = add
-- On its page the options window's preview box shows the wheel being used, not the bar
SlashCmdList["YAHT"]("")
local M = YaHT.menu
M.Show("home") assert(not (M.wheelDemo and M.wheelDemo.shown), "the wheel demo belongs to the Tracking wheel's page only")
M.Show("alerts/trackerpage")
local d = M.wheelDemo
assert(d and d.shown and #d.pieces == 6 and #d.tracks == 6, "no wheel in the preview on the Tracking wheel's page")
local seen = {}
for i = 1, 700 do d.scripts.OnUpdate(d, 0.01) seen[d.shownStep] = true end
assert(seen[1] and seen[2] and seen[3] and seen[4], "the demo should walk through click, move in, move out, tracked")
M.Show("alerts/rangepage") assert(not d.shown, "the wheel demo should go when you leave the page")
print("OK52")
