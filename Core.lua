-- ============================================================
-- MilestoneKeys - Core.lua
-- Tracks enemy forces % in an active M+ run and fires
-- player-defined milestone alerts.
-- ============================================================

local ADDON_NAME = "MilestoneKeys"
local MK = LibStub("AceAddon-3.0"):NewAddon(ADDON_NAME, "AceEvent-3.0")

-- Shared look (Libs/IcehunterTheme-1.0). The options window, HUD and alert banner paint
-- themselves through this; it reads as "auto" until the saved profile loads.
MK.skin = LibStub("IcehunterTheme-1.0"):NewSkin(ADDON_NAME, {
    get = function() return MK.db and MK.db.profile.theme end,
    set = function(choice) MK.db.profile.theme = choice end,
})

-- -------------------------------------------------------
-- Default saved variable schema
-- -------------------------------------------------------
local DB_DEFAULTS = {
    profile = {
        -- milestones is not here: see LoadMilestones
        dungeonProfiles = {},  -- [challengeMapID] = { milestones = {...} }
        alertSound  = "alarm",
        chatOutput  = true,
        frameAlerts = true,
        rerollReminder = {
            enabled = true,
            sound   = true,
        },
        options = {
            minimapEnabled     = true,
            perDungeonProfiles = false,
            partySync          = false,
            predictiveAlerts   = false,
            forcesDisplayMode  = "pct_0",  -- pct_0, pct_1, pct_2, nominal
            showHUD            = true,
            panelOpacity       = 1.0,
        },
        minimapPos      = {},  -- LibDBIcon writes position here
        alertFramePos   = nil, -- { point, x, y } saved when locked; nil = centered
        alertFrameAlpha = 1.0,
        hudFramePos     = nil, -- { point, x, y }
        hudFrameAlpha   = 0.8,
        hudLocked       = false,
        uiState         = {},  -- options window: top, left, width, height
        theme           = "auto",  -- auto, ice, frost, hc, cs
    },
}

-- The list a new profile starts with.
-- Each entry: { threshold=number, label=string, alertType=string, enabled=bool }
local DEFAULT_MILESTONES = {
    { threshold = 20,  label = "20% Forces",   alertType = "sound_chat", enabled = true },
    { threshold = 40,  label = "40% Forces",   alertType = "sound_chat", enabled = true },
    { threshold = 60,  label = "60% Forces",   alertType = "sound_chat", enabled = true },
    { threshold = 80,  label = "80% Forces",   alertType = "sound_chat", enabled = true },
    { threshold = 100, label = "100% Forces!", alertType = "sound_chat", enabled = true },
}

-- True for an untouched copy of one of the entries above.
local function IsPlainDefault(ms)
    for _, d in ipairs(DEFAULT_MILESTONES) do
        if ms.threshold == d.threshold and ms.label == d.label
            and ms.alertType == d.alertType and ms.enabled == d.enabled then
            return true
        end
    end
    return false
end

-- Up to 1.2.0 the list above was an AceDB default. AceDB leaves out of the saved file
-- whatever equals the default at the same position, and fills it back in at login, so
-- deleting a default brought others back, often as duplicates. The list is now saved whole.
--
-- This rebuilds a list saved the old way: put back what AceDB left out, then drop the
-- entries that can only be there because of the bug. Anything the player made or changed
-- stays, and so does a returned default that can't be told apart from one they kept.
local function RebuildMilestones(saved)
    local list, last = {}, 0
    for i in pairs(saved) do last = math.max(last, i) end
    for i = 1, math.max(last, #DEFAULT_MILESTONES) do
        local ms = {}
        for k, v in pairs(DEFAULT_MILESTONES[i] or {}) do ms[k] = v end
        for k, v in pairs(saved[i] or {}) do ms[k] = v end
        list[i] = ms
    end

    -- Another milestone at the same %: true if one is on, false if there are only ones
    -- turned off (dropping this one would silence that %), nil if there is none.
    local function Covered(threshold, skip)
        local found = false
        for i, ms in ipairs(list) do
            if i ~= skip and ms.threshold == threshold then
                if ms.enabled then return true end
                found = true
            end
        end
        if found then return false end
        return nil
    end

    -- The addon keeps the list sorted with no % twice. So when the first entry past the
    -- saved ones isn't higher than all of them, the list really ended there.
    local highest = 0
    for i = 1, last do highest = math.max(highest, list[i].threshold) end
    if last > 0 and list[last + 1] and list[last + 1].threshold <= highest then
        for i = #list, last + 1, -1 do
            if Covered(list[i].threshold, i) ~= false then table.remove(list, i) end
        end
    end

    -- Duplicates that a later edit sorted into the list.
    for i = #list, 1, -1 do
        if IsPlainDefault(list[i]) and Covered(list[i].threshold, i) then table.remove(list, i) end
    end
    table.sort(list, function(a, b) return a.threshold < b.threshold end)
    return list
end

local function LoadMilestones(profile)
    local saved = profile.milestones
    local whole = profile.milestonesSavedWhole and saved ~= nil
    if whole then
        -- An older version run in between saves the old way again: gaps or missing fields.
        local count = 0
        for _, ms in pairs(saved) do
            count = count + 1
            if not ms.threshold or not ms.label or not ms.alertType or ms.enabled == nil then whole = false end
        end
        if count ~= #saved then whole = false end
    end
    if not whole then profile.milestones = RebuildMilestones(saved or {}) end
    profile.milestonesSavedWhole = true
end

-- -------------------------------------------------------
-- Internal state  (reset on every key start)
-- -------------------------------------------------------
local State = {
    active               = false,
    keystoneLevel        = 0,
    activeChallengeMapID = nil,
    forcesIndex          = nil,
    triggered            = {},
    lastPct              = 0,
    lastQuantity         = 0,
    lastTotal            = 0,
}

-- -------------------------------------------------------
-- Addon lifecycle
-- -------------------------------------------------------
function MK:OnInitialize()
    self.db = LibStub("AceDB-3.0"):New("MilestoneKeysDB", DB_DEFAULTS, true)
    LoadMilestones(self.db.profile)
    self.skin:Apply()
    MK_UI_Init(self)
    MK_Minimap_Init(self)
    MK_Sync_Init(self)
    MK_Predict_Init(self)
    MK_HUD_Init(self)
end

function MK:OnEnable()
    self:RegisterEvent("CHALLENGE_MODE_START")
    self:RegisterEvent("CHALLENGE_MODE_COMPLETED")
    self:RegisterEvent("CHALLENGE_MODE_RESET")
    self:RegisterEvent("SCENARIO_CRITERIA_UPDATE")
    self:RegisterEvent("PLAYER_ENTERING_WORLD")
    -- PLAYER_ENTERING_WORLD handles both fresh login and /reload-during-run
end

-- -------------------------------------------------------
-- Event handlers
-- -------------------------------------------------------
function MK:PLAYER_ENTERING_WORLD()
    if C_ChallengeMode.IsChallengeModeActive() then
        self:InitRun()
    elseif State.active then
        -- Key was abandoned or group disbanded; CHALLENGE_MODE_RESET may not fire
        -- cleanly in all cases (e.g. removed from group), so clean up here too.
        State.active               = false
        State.activeChallengeMapID = nil
        wipe(State.triggered)
        State.lastPct = 0
        MK_HUD_OnRunEnd()
    end
end

function MK:CHALLENGE_MODE_START()
    self:InitRun()
end

function MK:CHALLENGE_MODE_COMPLETED()
    State.active = false
    MK_HUD_OnRunEnd()

    -- Bag keystone item updates slightly after this event fires; wait for it
    -- to settle before reading C_MythicPlus.GetOwnedKeystone*() again.
    C_Timer.After(2, function()
        MK:EvaluateRerollReminder()
    end)
end

function MK:CHALLENGE_MODE_RESET()
    State.active               = false
    State.activeChallengeMapID = nil
    wipe(State.triggered)
    State.lastPct = 0
    MK_HUD_OnRunEnd()
    self.db.profile.rerollSnapshot = nil
end

function MK:SCENARIO_CRITERIA_UPDATE()
    if not State.active then return end
    self:EvaluateForces()
end

-- -------------------------------------------------------
-- Run initialisation
-- -------------------------------------------------------
function MK:InitRun()
    local level = C_ChallengeMode.GetActiveKeystoneInfo()
    State.active               = true
    State.keystoneLevel        = type(level) == "number" and level or 0
    State.activeChallengeMapID = C_ChallengeMode.GetActiveChallengeMapID()
    State.forcesIndex          = self:DetectForcesIndex()

    wipe(State.triggered)
    State.lastPct = 0
    self.sessionManualDungeonOverride = false
    self:CaptureRerollSnapshot()

    if State.forcesIndex then
        self:EvaluateForces()
    end
    MK_HUD_OnRunStart()
end

-- -------------------------------------------------------
-- Keystone reroll reminder
--
-- Lindormi offers to reroll the player's own keystone after a timed run,
-- but only if the completed key belonged to someone else and its level
-- was >= the level of the key currently in the player's bags. See
-- docs/API-NOTES.md for the snapshot/ownership detection rationale.
-- -------------------------------------------------------
function MK:CaptureRerollSnapshot()
    local level = C_MythicPlus.GetOwnedKeystoneLevel()
    local mapID = C_MythicPlus.GetOwnedKeystoneChallengeMapID()

    if level and mapID then
        self.db.profile.rerollSnapshot = {
            level       = level,
            mapID       = mapID,
            activeMapID = C_ChallengeMode.GetActiveChallengeMapID(),
        }
    else
        self.db.profile.rerollSnapshot = nil
    end
end

function MK:EvaluateRerollReminder()
    local snap = self.db.profile.rerollSnapshot
    if not snap then return end

    -- One-shot: whatever the outcome, this snapshot has now been evaluated.
    self.db.profile.rerollSnapshot = nil

    if not snap.activeMapID or snap.activeMapID ~= C_ChallengeMode.GetActiveChallengeMapID() then
        return
    end

    local opts = self.db.profile.rerollReminder
    if not opts or not opts.enabled then return end

    local info = C_ChallengeMode.GetChallengeCompletionInfo()
    if not info or not info.onTime or info.practiceRun then return end

    -- Re-read the owned key. If it moved from the snapshot, the completed
    -- key was the player's own (it just got upgraded) -- no reroll offer.
    local ownedLevel = C_MythicPlus.GetOwnedKeystoneLevel()
    local ownedMapID = C_MythicPlus.GetOwnedKeystoneChallengeMapID()
    if ownedLevel ~= snap.level or ownedMapID ~= snap.mapID then
        return
    end

    if info.level < snap.level then return end

    local completedName = C_ChallengeMode.GetMapUIInfo(snap.activeMapID)
    local ownedName     = C_ChallengeMode.GetMapUIInfo(snap.mapID)

    MK_ShowRerollReminder(string.format(
        "Timed +%d %s. You can reroll your +%d %s at Lindormi before you leave.",
        info.level, completedName or "dungeon",
        snap.level, ownedName or "your key"
    ))
end

-- -------------------------------------------------------
-- Scenario API wrappers: TWW uses C_ScenarioInfo,
-- older clients use C_Scenario.
-- -------------------------------------------------------
local function GetCriteriaInfo(index)
    if C_ScenarioInfo and C_ScenarioInfo.GetCriteriaInfo then
        return C_ScenarioInfo.GetCriteriaInfo(index)
    elseif C_Scenario and C_Scenario.GetCriteriaInfo then
        return C_Scenario.GetCriteriaInfo(index)
    end
    return nil
end

local function GetStepInfo()
    if C_ScenarioInfo and C_ScenarioInfo.GetStepInfo then
        return C_ScenarioInfo.GetStepInfo()
    elseif C_Scenario and C_Scenario.GetStepInfo then
        return C_Scenario.GetStepInfo()
    end
    return nil, nil, 0
end

-- In TWW/Midnight the forces slot is the one criteria where
-- isWeightedProgress=true; boss-kill slots use criteriaType=165
-- with isWeightedProgress=false.  The old flags & 0x80 check no
-- longer applies — all flags are 0 in the current API.
function MK:DetectForcesIndex()
    local _, _, numCriteria = GetStepInfo()
    if not numCriteria or numCriteria == 0 then return nil end

    for i = 1, numCriteria do
        local info = GetCriteriaInfo(i)
        if info and info.isWeightedProgress then
            return i
        end
    end

    return nil
end

-- -------------------------------------------------------
-- Core evaluation loop
-- -------------------------------------------------------
function MK:EvaluateForces()
    local idx = State.forcesIndex
    if not idx then
        State.forcesIndex = self:DetectForcesIndex()
        idx = State.forcesIndex
        if not idx then return end
    end

    local info = GetCriteriaInfo(idx)
    if not info then return end

    -- TWW scenario API layout for the isWeightedProgress (forces) slot:
    --   quantity       = integer percent 0-100 (low precision)
    --   totalQuantity  = total enemies needed for 100%
    --   quantityString = "<rawKills>%" — raw kill count with a misleading "%" suffix;
    --                    this is NOT a percentage string; parse the leading digits only
    local pct, rawKills
    if info.isWeightedProgress then
        if info.quantityString then
            rawKills = tonumber(info.quantityString:match("(%d+)"))
        end
        if rawKills and info.totalQuantity and info.totalQuantity > 0 then
            pct = (rawKills / info.totalQuantity) * 100
        else
            pct = info.quantity or 0
        end
    else
        return
    end
    if pct > 100 then pct = 100 end
    if pct < 0   then pct = 0   end

    local qty = rawKills or math.floor(pct + 0.5)
    local tot = info.totalQuantity

    State.lastPct      = pct
    State.lastQuantity = qty
    State.lastTotal    = tot

    local milestones = self:GetActiveDungeonProfile()

    for i, milestone in ipairs(milestones) do
        if milestone.enabled
            and not State.triggered[i]
            and pct >= milestone.threshold
        then
            State.triggered[i] = true
            MK_TriggerAlert(milestone, pct, State.keystoneLevel, qty, tot)
            MK_Sync_Broadcast(milestone)
            MK_HUD_OnMilestoneTriggered(i)
        end
    end

    MK_Predict_OnCriteriaUpdate(self)
end

-- -------------------------------------------------------
-- Dungeon profile resolution
-- -------------------------------------------------------
function MK:GetActiveDungeonProfile()
    local opts = self.db.profile.options
    if opts.perDungeonProfiles and State.activeChallengeMapID then
        local dp = self.db.profile.dungeonProfiles[State.activeChallengeMapID]
        if dp and dp.milestones and #dp.milestones > 0 then
            return dp.milestones
        end
    end
    return self.db.profile.milestones
end

function MK:GetDungeonMilestones(mapID)
    local dp = self.db.profile.dungeonProfiles
    if not dp[mapID] then
        dp[mapID] = { milestones = {} }
    end
    return dp[mapID].milestones
end

-- -------------------------------------------------------
-- Public helpers
-- -------------------------------------------------------
function MK:GetCurrentForcesPercent()
    return State.lastPct
end

function MK:GetCurrentForcesInfo()
    return State.lastPct, State.lastQuantity, State.lastTotal
end

function MK:IsRunActive()
    return State.active
end

function MK:GetKeystoneLevel()
    return State.keystoneLevel
end

function MK:GetChallengeMapID()
    return State.activeChallengeMapID
end

function MK:GetCurrentDungeonContext()
    -- Priority 1: Active M+ key in progress
    local activeMapID = C_ChallengeMode.GetActiveChallengeMapID()
    if activeMapID then
        return activeMapID, "active_key"
    end

    -- Priority 2: Inside an instance that is a valid M+ dungeon.
    -- Match by instance ID first: since patch 11.2.0 GetMapUIInfo returns the instance
    -- map ID as its sixth value (name, id, timeLimit, texture, bg, mapID), the same
    -- number GetInstanceInfo returns as its eighth. Name comparison is kept only as a
    -- fallback, because names with punctuation can differ between the two APIs.
    local inInstance, instanceType = IsInInstance()
    if inInstance and instanceType == "party" then
        local instanceName, _, _, _, _, _, _, instanceID = GetInstanceInfo()
        if instanceName or instanceID then
            local ok, challengeMaps = pcall(function() return C_ChallengeMode.GetMapTable() end)
            if ok and challengeMaps then
                local nameMatch
                for _, challengeMapID in ipairs(challengeMaps) do
                    local ok2, dungeonName, _, _, _, _, dungeonInstanceID = pcall(function()
                        return C_ChallengeMode.GetMapUIInfo(challengeMapID)
                    end)
                    if ok2 then
                        if instanceID and dungeonInstanceID and dungeonInstanceID == instanceID then
                            return challengeMapID, "in_instance"
                        end
                        if not nameMatch and instanceName and dungeonName == instanceName then
                            nameMatch = challengeMapID
                        end
                    end
                end
                if nameMatch then
                    return nameMatch, "in_instance"
                end
            end
        end
    end

    return nil, nil
end

function MK:IsMilestoneTriggeredByThreshold(threshold)
    local milestones = self:GetActiveDungeonProfile()
    for i, ms in ipairs(milestones) do
        if ms.threshold == threshold and State.triggered[i] then
            return true
        end
    end
    return false
end

-- -------------------------------------------------------
-- Milestone CRUD  (mapID=nil → global profile)
-- -------------------------------------------------------
function MK:GetMilestones(mapID)
    if mapID then
        return self:GetDungeonMilestones(mapID)
    end
    return self.db.profile.milestones
end

function MK:AddMilestone(threshold, label, alertType, mapID)
    local list = self:GetMilestones(mapID)
    for _, ms in ipairs(list) do
        if ms.threshold == threshold then return false end
    end
    table.insert(list, {
        threshold = threshold,
        label     = label,
        alertType = alertType or "sound_chat",
        enabled   = true,
    })
    self:SortMilestones(mapID)
    return true
end

function MK:RemoveMilestone(index, mapID)
    table.remove(self:GetMilestones(mapID), index)
end

function MK:UpdateMilestone(index, key, value, mapID)
    local list = self:GetMilestones(mapID)
    if list[index] then
        list[index][key] = value
    end
end

function MK:SortMilestones(mapID)
    table.sort(self:GetMilestones(mapID), function(a, b)
        return a.threshold < b.threshold
    end)
end

-- -------------------------------------------------------
-- Forces formatting  (single source of truth)
-- -------------------------------------------------------
function MK_FormatForces(pct, quantity, total)
    local MK_   = _G["MilestoneKeys"]
    local mode  = MK_.db.profile.options.forcesDisplayMode or "pct_1"
    if mode == "nominal" then
        local q = quantity or math.floor(pct)
        local t = total or 100
        return string.format("%d/%d forces", q, t)
    elseif mode == "pct_0" then
        return string.format("%.0f%% forces", pct)
    elseif mode == "pct_2" then
        return string.format("%.2f%% forces", pct)
    else  -- pct_1
        return string.format("%.1f%% forces", pct)
    end
end

-- Expose the addon object globally so UI/Alerts/Sync/Predict can reference it
_G["MilestoneKeys"] = MK
