-- ============================================================
-- MilestoneKeys - UI.lua
-- Options window, built from the shared Icehunter controls
-- (Libs/IcehunterTheme-1.0).
-- Opens via /mk  or  /milestonekeys
-- ============================================================

-- Alert-type helpers: encode/decode independent sound/chat/frame flags as a
-- plain substring string so all combinations are backward-compatible.
local function ParseAlertFlags(aType)
    aType = aType or "sound_chat"
    return {
        sound = aType:find("sound", 1, true) ~= nil,
        chat  = aType:find("chat",  1, true) ~= nil,
        frame = aType:find("frame", 1, true) ~= nil,
    }
end

local function FlagsToAlertType(flags)
    local parts = {}
    if flags.sound then table.insert(parts, "sound") end
    if flags.chat  then table.insert(parts, "chat")  end
    if flags.frame then table.insert(parts, "frame") end
    return #parts > 0 and table.concat(parts, "_") or "none"
end

-- -------------------------------------------------------
-- Called from Core.lua:OnInitialize
-- -------------------------------------------------------
function MK_UI_Init(MK)

    -- ── Slash commands ──────────────────────────────────
    SLASH_MILESTONEKEYS1 = "/mk"
    SLASH_MILESTONEKEYS2 = "/milestonekeys"
    SlashCmdList["MILESTONEKEYS"] = function(arg)
        local cmd, rest = arg:match("^(%S*)%s*(.-)$")
        if cmd == "test" then
            local kLevel = MK:GetKeystoneLevel()
            MK_TriggerAlert(
                { label = "Test Alert", alertType = "sound_chat_frame", isTest = true },
                42.7,
                kLevel > 0 and kLevel or 10
            )
        elseif cmd == "reroll" and rest == "test" then
            MK_ShowRerollReminder("Timed +12 Ara-Kara. You can reroll your +11 Priory at Lindormi before you leave.", true)
        elseif cmd == "" then
            MK_UI_Toggle(MK)
        else
            print("|cffF5B80E[MilestoneKeys]|r Unknown command '|cffFFFFFF" .. arg .. "|r'. Use |cffFFFFFF/mk test|r, |cffFFFFFF/mk reroll test|r, or |cffFFFFFF/mk|r.")
        end
    end
end

-- -------------------------------------------------------
-- Options window
-- -------------------------------------------------------
local WIDTH, HEIGHT = 820, 620
local MIN_WIDTH, MIN_HEIGHT = 700, 450

local Panel         = nil   -- created on first open, then reused
local selectedMapID = nil   -- nil = global profile
local contextReason = nil   -- why selectedMapID was picked: "active_key", "in_instance"

local function Percent(value)
    return string.format("%d%%", value * 100 + 0.5)
end

-- ── Saved position and size (top, left, width, height) ──
local function SavePlacement(MK)
    local state = MK.db.profile.uiState
    state.top, state.left      = Panel:GetTop(), Panel:GetLeft()
    state.width, state.height  = Panel:GetWidth(), Panel:GetHeight()
end

local function ApplyPlacement(MK)
    local state = MK.db.profile.uiState
    local screenW, screenH = GetScreenWidth(), GetScreenHeight()
    local w = math.max(MIN_WIDTH, state.width or WIDTH)
    local h = math.max(MIN_HEIGHT, state.height or HEIGHT)
    -- Off-screen safety: forget a saved position that would land off-screen.
    if state.left and state.top and (state.left > screenW or state.top - h > screenH
        or state.left + w < 0 or state.top < 0) then
        state.left, state.top = nil, nil
    end
    Panel:SetSize(w, h)
    Panel:ClearAllPoints()
    if state.left and state.top then
        Panel:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", state.left, state.top)
    else
        Panel:SetPoint("CENTER")
    end
end

-- -------------------------------------------------------
-- Milestone list: one row per milestone.
-- Rows are reused, and hold the milestone itself rather than its index, because
-- editing a threshold re-sorts the list.
-- -------------------------------------------------------
local ALERTS = {
    { key = "sound", text = "Sound", tip = "Play the alert sound" },
    { key = "chat",  text = "Chat",  tip = "Print a line in chat" },
    { key = "frame", text = "Frame", tip = "Show the on-screen banner" },
}

local function CreateMilestoneList(MK, page)
    local skin = MK.skin
    local f    = CreateFrame("Frame", nil, page.frame)
    local rows = {}
    local list = {}

    local empty = skin:Text(f, "body", "textMuted")
    empty:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -4)

    -- Clicking a button leaves the caret in a text box, so save what was typed there
    -- before anything that moves the rows.
    function list.FinishTyping()
        for _, row in ipairs(rows) do
            if row.threshold:HasFocus() then row.threshold:ClearFocus() end
            if row.label:HasFocus() then row.label:ClearFocus() end
        end
    end

    local function SetThreshold(ms, text)
        local num = math.floor(tonumber(text) or 0)
        if num < 1 or num > 100 or num == ms.threshold then return end
        for _, other in ipairs(MK:GetMilestones(selectedMapID)) do
            if other.threshold == num then return end
        end
        ms.threshold = num
        MK:SortMilestones(selectedMapID)
    end

    local function SetAlerts(row, sound, chat, frame)
        row.ms.alertType = FlagsToAlertType({ sound = sound, chat = chat, frame = frame })
        row:Sync()
    end

    local function CreateRow()
        local row = CreateFrame("Frame", nil, f)
        skin:Box(row, 8, { fill = "surface", border = "border" })

        row.enabled = skin:CreateChip(row, {
            tooltip = "Use this milestone",
            onToggle = function(on) row.ms.enabled = on end,
        })
        row.threshold = skin:CreateInput(row, {
            width = 46, numeric = true, maxLetters = 3, justify = "CENTER", commitOnBlur = true,
            get = function() return row.ms and row.ms.threshold or "" end,
            onCommit = function(text)
                SetThreshold(row.ms, text)
                page:Refresh()
            end,
        })
        row.percent = skin:Text(row, "body", "textMuted")
        row.percent:SetText("%")
        row.label = skin:CreateInput(row, {
            commitOnBlur = true,
            get = function() return row.ms and row.ms.label or "" end,
            onCommit = function(text) row.ms.label = text end,
        })

        row.chips = {}
        for i, alert in ipairs(ALERTS) do
            row.chips[i] = skin:CreateChip(row, {
                text = alert.text, tooltip = alert.tip,
                onToggle = function() SetAlerts(row, row.chips[1].on, row.chips[2].on, row.chips[3].on) end,
            })
        end
        row.all = skin:CreateButton(row, {
            text = "All", height = 26, tooltip = "Turn on all three alerts",
            onClick = function() SetAlerts(row, true, true, true) end,
        })
        row.none = skin:CreateButton(row, {
            text = "None", height = 26, tooltip = "Turn off all three alerts",
            onClick = function() SetAlerts(row, false, false, false) end,
        })
        row.delete = skin:CreateButton(row, {
            icon = "cross", height = 26, iconSize = 10, tooltip = "Delete this milestone",
            onClick = function()
                list.FinishTyping()
                for i, ms in ipairs(MK:GetMilestones(selectedMapID)) do
                    if ms == row.ms then
                        MK:RemoveMilestone(i, selectedMapID)
                        break
                    end
                end
                page:Refresh()
            end,
        })

        function row.Sync()
            local flags = ParseAlertFlags(row.ms.alertType)
            row.enabled:SetOn(row.ms.enabled)
            row.threshold:Sync()
            row.label:Sync()
            for i, alert in ipairs(ALERTS) do row.chips[i]:SetOn(flags[alert.key]) end
        end

        -- One line, or two when the window is narrow or the text is large.
        function row.Layout(_, width)
            local pad, gap = 10, 6
            local percentWidth = row.percent:GetUnboundedStringWidth()
            local alerts = row.all:GetWidth() + gap + row.none:GetWidth()
            for _, chip in ipairs(row.chips) do alerts = alerts + chip:GetWidth() + gap end
            local fixed = pad * 2 + row.enabled:GetWidth() + 8 + row.threshold:GetWidth() + 4 + percentWidth
                + 10 + 8 + row.delete:GetWidth()
            local oneLine = width - fixed - alerts - 10 >= 130
            local line = math.max(row.threshold:GetHeight(), row.enabled:GetHeight(), 26)
            local height = oneLine and (line + 14) or (line * 2 + 22)
            local first = -(7 + line / 2)
            local second = oneLine and first or -(15 + line * 1.5)

            local function Place(frame, x, y)
                frame:ClearAllPoints()
                frame:SetPoint("LEFT", row, "TOPLEFT", x, y)
                return x + frame:GetWidth()
            end
            local x = Place(row.enabled, pad, first) + 8
            local indent = x
            x = Place(row.threshold, x, first) + 4
            row.percent:ClearAllPoints()
            row.percent:SetPoint("LEFT", row, "TOPLEFT", x, first)
            x = x + percentWidth + 10
            row.label:SetWidth(width - fixed - (oneLine and (alerts + 10) or 0))
            x = Place(row.label, x, first) + 10
            if not oneLine then x = indent end
            for _, chip in ipairs(row.chips) do x = Place(chip, x, second) + gap end
            x = Place(row.all, x, second) + gap
            Place(row.none, x, second)
            row.delete:ClearAllPoints()
            row.delete:SetPoint("RIGHT", row, "TOPRIGHT", -pad, first)
            row:SetSize(width, height)
            return height
        end
        return row
    end

    page:Add({
        frame = f, rows = rows, gap = 10,
        Refresh = function()
            local milestones = MK:GetMilestones(selectedMapID)
            for i, ms in ipairs(milestones) do
                rows[i] = rows[i] or CreateRow()
                rows[i].ms = ms
                rows[i]:Sync()
            end
            for i, row in ipairs(rows) do row:SetShown(i <= #milestones) end
            empty:SetShown(#milestones == 0)
            empty:SetText(selectedMapID and "No milestones for this dungeon yet. Add one below."
                or "No milestones yet. Add one below.")
            list.count = #milestones
        end,
        Layout = function(_, width)
            empty:SetWidth(width)
            if (list.count or 0) == 0 then return empty:GetStringHeight() + 8 end
            local y = 0
            for i = 1, list.count do
                rows[i]:ClearAllPoints()
                rows[i]:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -y)
                y = y + rows[i]:Layout(width) + 6
            end
            return y - 6
        end,
    })
    return list
end

-- -------------------------------------------------------
-- Pages
-- -------------------------------------------------------
local function BuildMilestonesPage(MK, page)
    local skin = MK.skin
    local list

    local function DungeonName(mapID)
        return mapID and (C_ChallengeMode.GetMapUIInfo(mapID) or "Dungeon " .. mapID) or "Global (all dungeons)"
    end
    local function SelectProfile(mapID)
        list.FinishTyping()
        MK.sessionManualDungeonOverride = true
        contextReason = nil
        selectedMapID = mapID
        page:Refresh()
    end

    page:Section("Profile")
    page:Control({
        label = "Editing profile for",
        controls = { function(f)
            return skin:CreateDropdown(f, {
                name = "MilestoneKeysProfileDropdown", width = 260,
                text = function() return DungeonName(selectedMapID) end,
                menu = function(menu)
                    menu:Radio(DungeonName(nil), function() return selectedMapID == nil end,
                        function() SelectProfile(nil) end)
                    local ok, maps = pcall(function() return C_ChallengeMode.GetMapTable() end)
                    if not ok or type(maps) ~= "table" then return end
                    for _, mapID in ipairs(maps) do
                        local name = C_ChallengeMode.GetMapUIInfo(mapID)
                        if name then
                            menu:Radio(name, function() return selectedMapID == mapID end,
                                function() SelectProfile(mapID) end)
                        end
                    end
                end,
            })
        end },
    })
    local context = page:Text(function()
        return contextReason == "active_key" and "This is your current key."
            or "This is the dungeon you are in."
    end, "text")
    context.hidden = function() return not contextReason end
    local unused = page:Text("Per-dungeon profiles are off, so your keys use the Global list. "
        .. "Turn them on under Behavior to use this one.")
    unused.hidden = function() return not selectedMapID or MK.db.profile.options.perDungeonProfiles end

    page:Section("Milestones", "Set the forces %, the name, and how each one alerts you.")
    list = CreateMilestoneList(MK, page)

    -- ── Add a milestone ─────────────────────────────────
    local newThreshold, newLabel = 50, "My Milestone"
    page:Section("Add milestone")
    page:Slider({
        label = "Forces", name = "MilestoneKeysNewThreshold", min = 1, max = 100, step = 1, input = true, suffix = "%",
        get = function() return newThreshold end,
        set = function(value) newThreshold = value end,
    })
    page:Control({
        label = "Name",
        controls = {
            function(f)
                return skin:CreateButton(f, {
                    text = "Add milestone", name = "MilestoneKeysAddButton",
                    onClick = function()
                        list.FinishTyping()
                        local label = newLabel
                        if label == "" then label = string.format("%d%% Forces", newThreshold) end
                        if MK:AddMilestone(newThreshold, label, "sound_chat", selectedMapID) then
                            newLabel = "My Milestone"
                            page:Refresh()
                        else
                            print("|cffF5B80E[MilestoneKeys]|r A milestone at |cff00FF96" .. newThreshold
                                .. "%|r already exists.")
                        end
                    end,
                })
            end,
            function(f)
                return skin:CreateInput(f, {
                    name = "MilestoneKeysNewLabel", width = 200,
                    get = function() return newLabel end,
                    onChange = function(text) newLabel = text end,
                })
            end,
        },
    })

    MK_Predict_BuildUI(MK, page, function() return selectedMapID end, list.FinishTyping)
end

local function BuildAlertsPage(MK, page)
    local profile = MK.db.profile

    page:Section("Milestone alerts")
    local sound = page:Choice({
        label = "Alert sound", name = "MilestoneKeysSoundDropdown", width = 170,
        options = {
            { value = "alarm",   label = "Alarm Horn" },
            { value = "gong",    label = "Gong" },
            { value = "levelup", label = "Level Up" },
        },
        get = function() return profile.alertSound or "alarm" end,
        set = function(value) profile.alertSound = value end,
    })
    local play = MK.skin:CreateButton(sound.frame, {
        text = "Play", tooltip = "Hear this sound",
        onClick = function() MK_PlaySound(profile.alertSound or "alarm") end,
    })
    sound.controls[2] = play
    page:Switch({
        label = "Chat output", help = "Print a message to chat when a milestone is crossed.",
        get = function() return profile.chatOutput end,
        set = function(on) profile.chatOutput = on end,
    })
    page:Switch({
        label = "On-screen frame alerts", help = "Show a large banner on screen when a milestone is crossed.",
        get = function() return profile.frameAlerts end,
        set = function(on) profile.frameAlerts = on end,
    })
    page:Choice({
        label = "Forces display", help = "How forces are shown in alerts and tooltips.",
        name = "MilestoneKeysForcesDropdown", width = 200,
        options = {
            { value = "pct_0",   label = "Percentage (85%)" },
            { value = "pct_1",   label = "Percentage (84.9%)" },
            { value = "pct_2",   label = "Percentage (84.94%)" },
            { value = "nominal", label = "Nominal (382/450)" },
        },
        get = function() return profile.options.forcesDisplayMode or "pct_0" end,
        set = function(value) profile.options.forcesDisplayMode = value end,
    })

    page:Section("Keystone reroll")
    page:Switch({
        label = "Keystone reroll reminder",
        help = "After a timed run on someone else's key, remind you to reroll your own key at Lindormi "
            .. "if the completed level was at or above yours.",
        get = function() return profile.rerollReminder.enabled end,
        set = function(on) profile.rerollReminder.enabled = on end,
    })
    page:Switch({
        label = "Play sound", help = "Play the alert sound with the reroll reminder.",
        get = function() return profile.rerollReminder.sound end,
        set = function(on) profile.rerollReminder.sound = on end,
        disabled = function() return not profile.rerollReminder.enabled end,
    })
end

local function BuildHudPage(MK, page)
    local profile = MK.db.profile

    page:Section("Milestone HUD")
    page:Switch({
        label = "Show milestone HUD during keys",
        help = "A tracker that lists your milestones and marks the ones you have reached.",
        get = function() return profile.options.showHUD end,
        set = function(on) profile.options.showHUD = on end,
    })
    page:Switch({
        label = "Lock HUD position",
        help = "Stops the HUD being dragged by accident. When locked, clicks pass through it.",
        get = function() return profile.hudLocked or false end,
        set = function(on)
            profile.hudLocked = on
            MK_HUD_SetLocked(on)
        end,
    })
    page:Slider({
        label = "HUD opacity", name = "MilestoneKeysHudOpacity",
        min = 0.1, max = 1, step = 0.05, format = Percent,
        get = function() return profile.hudFrameAlpha or 0.8 end,
        set = function(value)
            profile.hudFrameAlpha = value
            MK_HUD_SetAlpha(value)
        end,
    })
    local function PreviewText() return MK_HUD_IsPreview() and "Hide HUD preview" or "Preview HUD" end
    local preview = page:Buttons({ {
        text = PreviewText(), tooltip = "Preview HUD",
        tooltipBody = "Show or hide the HUD outside of a key, so you can move it and see how it looks.",
        onClick = function()
            MK_HUD_TogglePreview()
            page:Refresh()
        end,
    } })
    preview.Refresh = function() preview.buttons[1]:SetText(PreviewText()) end
end

local function BuildBehaviorPage(MK, page)
    local options = MK.db.profile.options

    page:Section("Behavior")
    page:Switch({
        label = "Per-dungeon profiles",
        help = "During a run, use that dungeon's own milestones from the Milestones page. "
            .. "Dungeons without any use the Global list.",
        get = function() return options.perDungeonProfiles end,
        set = function(on) options.perDungeonProfiles = on end,
    })
    page:Switch({
        label = "Broadcast milestones to party",
        help = "Party members who also use MilestoneKeys with this on see it in chat when you cross a milestone, "
            .. "and you see theirs.",
        get = function() return options.partySync end,
        set = function(on) options.partySync = on end,
    })
    page:Switch({
        label = "MDT predictive pull alerts",
        help = "Warn in chat when the next MDT pull will push you past a milestone. Requires MDT.",
        get = function() return options.predictiveAlerts end,
        set = function(on) options.predictiveAlerts = on end,
    })
    page:Switch({
        label = "Show minimap button",
        get = function() return options.minimapEnabled end,
        set = function(on)
            options.minimapEnabled = on
            MK.db.profile.minimapPos.hide = not on   -- LibDBIcon reads this at login
            if MK._dbicon then
                if on then MK._dbicon:Show("MilestoneKeys") else MK._dbicon:Hide("MilestoneKeys") end
            end
        end,
    })
end

local function BuildAppearancePage(MK, page)
    local profile = MK.db.profile

    page:ThemePicker()
    page:Section("Opacity")
    page:Slider({
        label = "Alert banner opacity", name = "MilestoneKeysAlertOpacity",
        min = 0.2, max = 1, step = 0.05, format = Percent,
        get = function() return profile.alertFrameAlpha or 1 end,
        set = function(value)
            profile.alertFrameAlpha = value
            MK_SetAlertAlpha(value)
        end,
    })
    page:Slider({
        label = "Options window opacity", help = "Text and buttons stay fully visible.",
        name = "MilestoneKeysPanelOpacity", min = 0.3, max = 1, step = 0.05, format = Percent,
        get = function() return profile.options.panelOpacity or 1 end,
        set = function(value)
            profile.options.panelOpacity = value
            Panel:SetPanelAlpha(value)
        end,
    })
end

local function BuildPanel(MK)
    local function Build(builder)
        return function(page) builder(MK, page) end
    end
    return MK.skin:CreateWindow({
        name = "MilestoneKeysOptions", addon = "MilestoneKeys", title = "MilestoneKeys",
        width = WIDTH, height = HEIGHT, minWidth = MIN_WIDTH, minHeight = MIN_HEIGHT,
        alpha = function() return MK.db.profile.options.panelOpacity or 1 end,
        onMoved = function() SavePlacement(MK) end,
        hint = "Changes save as you make them.",
        buttons = {
            {
                text = "Test alert", tooltip = "Test alert", tooltipBody = "Same as /mk test.",
                onClick = function()
                    local kLevel = MK:GetKeystoneLevel()
                    MK_TriggerAlert(
                        { label = "Test Milestone", alertType = "sound_chat_frame", isTest = true },
                        42.7,
                        kLevel > 0 and kLevel or 10
                    )
                end,
            },
            {
                text = "Reset window", tooltip = "Reset window",
                tooltipBody = "Put this window back to its default size and position.",
                onClick = function()
                    wipe(MK.db.profile.uiState)
                    ApplyPlacement(MK)
                end,
            },
        },
        pages = {
            { title = "Milestones", build = Build(BuildMilestonesPage) },
            { title = "Alerts",     build = Build(BuildAlertsPage) },
            { title = "HUD",        build = Build(BuildHudPage) },
            { title = "Behavior",   build = Build(BuildBehaviorPage) },
            { title = "Appearance", build = Build(BuildAppearancePage) },
        },
    })
end

-- -------------------------------------------------------
-- Toggle and refresh
-- -------------------------------------------------------
function MK_UI_Toggle(MK)
    if Panel and Panel:IsShown() then
        Panel:Hide()
        return
    end
    Panel = Panel or BuildPanel(MK)
    ApplyPlacement(MK)
    -- Start on the dungeon the player is in, unless they picked a profile this session.
    selectedMapID, contextReason = nil, nil
    if not MK.sessionManualDungeonOverride then
        selectedMapID, contextReason = MK:GetCurrentDungeonContext()
    end
    Panel:Show()
end

-- Re-reads the open page after settings change elsewhere (the minimap menu).
function MK_UI_Refresh()
    if Panel and Panel:IsShown() then Panel:Refresh() end
end
