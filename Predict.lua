-- ============================================================
-- MilestoneKeys - Predict.lua
-- MDT route integration and in-run predictive alerts.
--
-- UI section: shown at config-open time if MDT is loaded.
-- Predictive mode: on SCENARIO_CRITERIA_UPDATE, looks ahead
-- through remaining MDT pulls and warns when the next pull
-- will cross a milestone threshold.
--
-- MDT storage (confirmed from MDT source):
--   MDT.mapInfo[dungeonIdx].mapID           = WoW challengeMapID
--   MDT.dungeonTotalCount[dungeonIdx].normal = total forces for the dungeon
--   MDT:GetDB().presets[dungeonIdx][presetIdx].text
--   MDT:GetDB().presets[dungeonIdx][presetIdx].value.pulls
--   pulls[pullIdx][enemyIdx] = { cloneIdx, ... }
--   MDT.dungeonEnemies[dungeonIdx][enemyIdx].count = forces per kill
-- ============================================================

function MK_Predict_Init(MK)
    -- No startup work needed; everything is lazy / event-driven.
end

-- -------------------------------------------------------
-- MDT helpers
-- -------------------------------------------------------
local function GetMDT()
    return _G["MDT"]
end

-- MDT.mapInfo[dungeonIdx].mapID == WoW's challengeMapID.
local function GetMDTDungeonIdx(challengeMapID)
    local MDT = GetMDT()
    if not MDT or not challengeMapID then return nil end
    local mapInfo = MDT.mapInfo
    if not mapInfo then return nil end
    for idx, info in pairs(mapInfo) do
        if type(info) == "table" and info.mapID == challengeMapID then
            return idx
        end
    end
    return nil
end

-- Returns the presets array for a dungeon, or nil if none.
-- MDT exposes its global DB via MDT:GetDB() — it does not use MDT.db.
local function GetDungeonPresets(MDT, dungeonIdx)
    if type(MDT.GetDB) ~= "function" then return nil end
    local db = MDT:GetDB()
    local presets = db.presets and db.presets[dungeonIdx]
    return (presets and #presets > 0) and presets or nil
end

-- Returns the currently selected preset for a dungeon, or nil.
local function GetActivePreset(MDT, dungeonIdx)
    local presets = GetDungeonPresets(MDT, dungeonIdx)
    if not presets then return nil end
    local db  = MDT:GetDB()
    local sel = db.currentPreset
    local idx = (sel and sel[dungeonIdx]) or 1
    return presets[idx]
end

-- Sum forces from pulls 1..upToPull and return as %.
-- pulls[pullIdx][enemyIdx] = { cloneIdx, ... }
local function CalcPullForces(MDT, dungeonIdx, preset, upToPull)
    if not preset or not preset.value or not preset.value.pulls then return nil end
    local pulls   = preset.value.pulls
    local enemies = MDT.dungeonEnemies and MDT.dungeonEnemies[dungeonIdx]
    if not enemies then return nil end
    -- dungeonTotalCount is pre-computed per dungeon; .normal is the live-mode value.
    local totalInfo = MDT.dungeonTotalCount and MDT.dungeonTotalCount[dungeonIdx]
    local total     = totalInfo and totalInfo.normal
    if not total or total == 0 then return nil end

    local count = 0
    local ok = pcall(function()
        for pullIdx = 1, upToPull do
            local pull = pulls[pullIdx]
            if not pull then break end
            for enemyIdx, clones in pairs(pull) do
                -- Pull keys are strings ("1", "5", …); skip non-numeric metadata like "color".
                if tonumber(enemyIdx) and type(clones) == "table" then
                    local enemy = enemies[enemyIdx]
                    if enemy then
                        count = count + (enemy.count or 0) * #clones
                    end
                end
            end
        end
    end)

    if not ok then return nil end
    return (count / total) * 100
end

-- -------------------------------------------------------
-- In-run predictive alerts (called from EvaluateForces)
-- -------------------------------------------------------
local lastWarnedPull = nil

function MK_Predict_OnCriteriaUpdate(MK)
    if not MK.db.profile.options.predictiveAlerts then return end
    local MDT = GetMDT()
    if not MDT then return end

    local mapID = MK:GetChallengeMapID()
    if not mapID then return end
    local dungeonIdx = GetMDTDungeonIdx(mapID)
    if not dungeonIdx then return end

    local preset = GetActivePreset(MDT, dungeonIdx)
    if not preset or not preset.value or not preset.value.pulls then return end

    local currentPct = MK:GetCurrentForcesPercent()
    local milestones = MK:GetActiveDungeonProfile()
    local numPulls   = #preset.value.pulls

    for pullIdx = 1, numPulls do
        local pctAfter = CalcPullForces(MDT, dungeonIdx, preset, pullIdx)
        if pctAfter and pctAfter > currentPct then
            if lastWarnedPull ~= pullIdx then
                for _, ms in ipairs(milestones) do
                    if ms.enabled and currentPct < ms.threshold and pctAfter >= ms.threshold then
                        print(string.format(
                            "|cffF5B80E[MilestoneKeys]|r Next pull will push you past |cff00FF96%d%%|r",
                            ms.threshold
                        ))
                        lastWarnedPull = pullIdx
                        break
                    end
                end
            end
            break
        end
    end
end

-- -------------------------------------------------------
-- UI section (called from UI.lua: the Milestones page)
-- finishTyping saves anything half-typed in the milestone list.
-- -------------------------------------------------------
function MK_Predict_BuildUI(MK, page, getSelectedMapID, finishTyping)
    local skin = MK.skin
    local pickedRoute, pickedFor        -- the route picked, and the dungeon it belongs to
    local selectedPull = 1

    local function NoMDT() return GetMDT() == nil end

    -- Saved routes for the dungeon being edited: { index=, name= }
    local function Routes()
        local MDT, mapID = GetMDT(), getSelectedMapID()
        local dungeonIdx = MDT and GetMDTDungeonIdx(mapID)
        local routes = {}
        for i, p in ipairs(dungeonIdx and GetDungeonPresets(MDT, dungeonIdx) or {}) do
            if p.text ~= "<New Route>" then
                routes[#routes + 1] = { index = i, name = p.text or ("Route " .. i) }
            end
        end
        return routes
    end

    -- The route in use: the one picked, or the dungeon's first.
    local function CurrentRoute()
        local routes = Routes()
        if pickedFor == getSelectedMapID() then
            for _, route in ipairs(routes) do
                if route.index == pickedRoute then return route end
            end
        end
        return routes[1]
    end

    local function Calculate()
        local MDT, mapID = GetMDT(), getSelectedMapID()
        if not mapID then
            print("|cffF5B80E[MilestoneKeys]|r Select a dungeon profile first.")
            return
        end
        local dungeonIdx = GetMDTDungeonIdx(mapID)
        if not dungeonIdx then
            print("|cffF5B80E[MilestoneKeys]|r This dungeon has no MDT data.")
            return
        end
        local route   = CurrentRoute()
        local presets = GetDungeonPresets(MDT, dungeonIdx)
        local preset  = route and presets and presets[route.index]
        if not preset then
            print("|cffF5B80E[MilestoneKeys]|r No route selected or route data missing.")
            return
        end
        local pct = CalcPullForces(MDT, dungeonIdx, preset, selectedPull)
        if not pct then
            print("|cffF5B80E[MilestoneKeys]|r Could not calculate forces — check MDT route data.")
            return
        end
        local threshold = math.max(1, math.min(100, math.floor(pct + 0.5)))
        local label     = string.format("Pull %d (~%d%%)", selectedPull, threshold)
        if MK:AddMilestone(threshold, label, "sound_chat", mapID) then
            print(string.format("|cffF5B80E[MilestoneKeys]|r Added: |cff00FF96%s|r", label))
            page:Refresh()
        else
            print(string.format(
                "|cffF5B80E[MilestoneKeys]|r Milestone at |cff00FF96%d%%|r already exists.",
                threshold
            ))
        end
    end

    page:Section("MDT route import")
    page:Text("Install MDT (Mythic Dungeon Tools) to enable route import.").hidden = function() return not NoMDT() end

    page:Control({
        label = "Saved route",
        controls = { function(f)
            return skin:CreateDropdown(f, {
                name = "MilestoneKeysRouteDropdown", width = 260,
                text = function()
                    if not getSelectedMapID() then return "Pick a dungeon profile above" end
                    local route = CurrentRoute()
                    return route and route.name or "No saved routes here"
                end,
                menu = function(menu)
                    local routes = Routes()
                    if #routes == 0 then
                        menu:Title(getSelectedMapID() and "No saved MDT routes for this dungeon"
                            or "Pick a dungeon profile above first")
                    end
                    for _, route in ipairs(routes) do
                        menu:Radio(route.name,
                            function()
                                local current = CurrentRoute()
                                return current ~= nil and current.index == route.index
                            end,
                            function()
                                pickedRoute, pickedFor = route.index, getSelectedMapID()
                                page:Refresh()
                            end)
                    end
                end,
            })
        end },
    }).hidden = NoMDT

    page:Control({
        label = "Up to pull", help = "Adds a milestone at the forces % you will have after this pull.",
        controls = {
            function(f)
                return skin:CreateButton(f, {
                    text = "Calculate and add", name = "MilestoneKeysCalculateButton",
                    onClick = function()
                        finishTyping()
                        Calculate()
                    end,
                })
            end,
            function(f)
                return skin:CreateInput(f, {
                    name = "MilestoneKeysPullInput", width = 52, numeric = true, maxLetters = 3, justify = "CENTER",
                    commitOnBlur = true,
                    get = function() return selectedPull end,
                    -- Counts as typed, so the button works without pressing Enter first.
                    onChange = function(text) selectedPull = math.max(1, tonumber(text) or 1) end,
                    onCommit = function(_, box) box:Sync() end,
                })
            end,
        },
    }).hidden = NoMDT
end
