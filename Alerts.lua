-- ============================================================
-- MilestoneKeys - Alerts.lua
-- Handles the three alert delivery modes:
--   sound_chat  →  plays a sound + prints to chat
--   sound       →  plays a sound only
--   frame       →  large on-screen flash frame
-- ============================================================

-- -------------------------------------------------------
-- Sound definitions
-- -------------------------------------------------------

-- Raw WoW FileDataIDs — passed to PlaySoundFile, which is more reliable than
-- PlaySound(soundKitID) in The War Within. FileDataIDs differ from SoundKit IDs;
-- these three are verified working in TWW (cross-referenced from BigWigs Media.lua).
local SOUNDS = {
    alarm   = 567397,  -- Raid Warning horn  (BigWigs Alarm.ogg)
    gong    = 569200,  -- PvP bell chime     (BigWigs Long.ogg)
    levelup = 569593,  -- WoW LevelUp fanfare (Sound/Spells/LevelUp.ogg, SoundKit 888)
}

local SOUND_FALLBACK_DEFAULT = 567397

function MK_PlaySound(key, channel)
    PlaySoundFile(SOUNDS[key] or SOUND_FALLBACK_DEFAULT, channel or "SFX")
end

function MK_GetSoundID(key)
    return SOUNDS[key] or SOUND_FALLBACK_DEFAULT
end

-- -------------------------------------------------------
-- Alert frame  (created once, reused)
-- -------------------------------------------------------
local AlertFrame

local function SaveFramePos(profile)
    local point, _, _, x, y = AlertFrame:GetPoint(1)
    profile.alertFramePos = { point = point, x = x, y = y }
end

local function ApplyFramePos(profile)
    local pos = profile.alertFramePos
    if pos then
        AlertFrame:ClearAllPoints()
        AlertFrame:SetPoint(pos.point, UIParent, pos.point, pos.x, pos.y)
    else
        AlertFrame:ClearAllPoints()
        AlertFrame:SetPoint("TOP", UIParent, "TOP", 0, -180)
    end
end

local function ShowLockMenu(frame)
    local MK      = _G["MilestoneKeys"]
    local profile = MK.db.profile
    MK.skin:OpenMenu(frame, function(menu)
        menu:Title("Alert banner")
        menu:Button("Lock position", function()
            SaveFramePos(profile)
            frame:SetMovable(false)
            frame:EnableMouse(false)
        end)
        menu:Button("Unlock position", function()
            frame:SetMovable(true)
            frame:EnableMouse(true)
        end)
    end)
end

local function GetAlertFrame()
    if AlertFrame then return AlertFrame end

    local MK      = _G["MilestoneKeys"]
    local profile = MK.db.profile
    local skin    = MK.skin

    AlertFrame = CreateFrame("Frame", "MilestoneKeysAlertFrame", UIParent)
    AlertFrame:SetSize(420, 70)
    AlertFrame:SetFrameStrata("HIGH")
    AlertFrame:SetClampedToScreen(true)
    AlertFrame:Hide()

    -- Draggable by default
    AlertFrame:SetMovable(true)
    AlertFrame:EnableMouse(true)
    AlertFrame:RegisterForDrag("LeftButton")
    AlertFrame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    AlertFrame:SetScript("OnDragStop",  function(self)
        self:StopMovingOrSizing()
        -- Auto-save position whenever the player moves the frame
        SaveFramePos(profile)
    end)

    -- Right-click → lock/unlock menu
    AlertFrame:SetScript("OnMouseDown", function(self, button)
        if button == "RightButton" then
            ShowLockMenu(self)
        end
    end)

    -- Background; its alpha is controlled by the opacity slider
    local alpha = profile.alertFrameAlpha or 1.0
    AlertFrame.box = skin:Box(AlertFrame, 10, { fill = "surface", border = "accent", alpha = alpha, lineAlpha = alpha })

    local icon = AlertFrame:CreateTexture(nil, "ARTWORK")
    icon:SetSize(40, 40)
    icon:SetPoint("LEFT", AlertFrame, "LEFT", 16, 0)
    icon:SetTexture("Interface\\Icons\\Achievement_Dungeon_GloryoftheHero")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    AlertFrame.icon = icon

    -- Milestone label, and the forces line under it
    local title = skin:Shadow(skin:Text(AlertFrame, "title", "accent"))
    local sub   = skin:Shadow(skin:Text(AlertFrame, "body", "text"))
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    AlertFrame.title, AlertFrame.sub = title, sub

    -- Closes a test alert. Real alerts leave it out: they fade on their own, and a button
    -- there could catch a click in the middle of a pull.
    AlertFrame.close = skin:CreateButton(AlertFrame, {
        icon = "cross", height = 24, iconSize = 10, tooltip = "Close",
        onClick = function()
            AlertFrame.anim:Stop()
            AlertFrame:Hide()
        end,
    })
    AlertFrame.close:SetPoint("TOPRIGHT", AlertFrame, "TOPRIGHT", -10, -10)
    AlertFrame.close:Hide()

    -- Grows with the text, so a long reminder or a large Text Size still fits.
    local function Layout()
        local width = math.floor(420 * math.max(1, (LibStub("IcehunterTheme-1.0"):TextScale() + 1) / 2))
        local right = AlertFrame.close:IsShown() and 42 or 16
        title:SetWidth(width - 72 - right)
        sub:SetWidth(width - 72 - right)
        local text = title:GetStringHeight() + 4 + sub:GetStringHeight()
        local height = math.max(70, math.ceil(text) + 24)
        AlertFrame:SetSize(width, height)
        title:ClearAllPoints()
        title:SetPoint("TOPLEFT", AlertFrame, "TOPLEFT", 72, -math.floor((height - text) / 2))
    end
    skin:OnChange(Layout)

    function AlertFrame:Flash(titleText, subText, isTest)
        self.close:SetShown(isTest or false)
        title:SetText(titleText)
        sub:SetText(subText)
        Layout()
        self.anim:Stop()
        self.anim:Play()
    end

    -- Animation group: fade in → hold → fade out
    local ag = AlertFrame:CreateAnimationGroup()

    local fadeIn = ag:CreateAnimation("Alpha")
    fadeIn:SetOrder(1)
    fadeIn:SetDuration(0.2)
    fadeIn:SetFromAlpha(0)
    fadeIn:SetToAlpha(1)

    local hold = ag:CreateAnimation("Alpha")
    hold:SetOrder(2)
    hold:SetDuration(2.8)
    hold:SetFromAlpha(1)
    hold:SetToAlpha(1)

    local fadeOut = ag:CreateAnimation("Alpha")
    fadeOut:SetOrder(3)
    fadeOut:SetDuration(0.5)
    fadeOut:SetFromAlpha(1)
    fadeOut:SetToAlpha(0)

    ag:SetScript("OnPlay", function()
        AlertFrame:Show()
        AlertFrame:SetAlpha(0)
    end)
    ag:SetScript("OnFinished", function()
        AlertFrame:Hide()
    end)

    AlertFrame.anim = ag

    -- Restore saved position
    ApplyFramePos(profile)

    return AlertFrame
end

-- Called from UI.lua when the opacity slider moves.
function MK_SetAlertAlpha(alpha)
    GetAlertFrame().box:Set({ alpha = alpha, lineAlpha = alpha })
end

-- -------------------------------------------------------
-- Main entry point  (called from Core.lua)
-- -------------------------------------------------------

-- Check whether alertType includes a specific output mode (plain substring).
-- Handles legacy values ("sound_chat", "sound", "chat", "frame") and new
-- combinations ("sound_chat_frame", "sound_frame", "chat_frame", "none").
local function hasAlert(aType, flag)
    return aType and aType:find(flag, 1, true) ~= nil
end

-- quantity/total are the raw C_Scenario values; nil when called from /mk test.
function MK_TriggerAlert(milestone, currentPct, keystoneLevel, quantity, total)
    local MK      = _G["MilestoneKeys"]
    local profile = MK.db.profile
    local aType   = milestone.alertType or "sound_chat"
    local opts    = profile.options

    -- Build a forces string once, shared by chat and frame output.
    -- When called from /mk test, quantity/total are nil; MK_FormatForces
    -- derives stand-ins from currentPct (e.g. 42/100 in nominal mode).
    local forcesStr = MK_FormatForces(currentPct, quantity, total)

    -- ── Sound ────────────────────────────────────────────
    if hasAlert(aType, "sound") then
        MK_PlaySound(profile.alertSound)
    end

    -- ── Chat ─────────────────────────────────────────────
    if hasAlert(aType, "chat") and profile.chatOutput then
        local msg = string.format(
            "|cffF5B80E[MilestoneKeys]|r |cffFFFFFF%s|r — |cff00FF96%s|r (+%d)",
            milestone.label,
            forcesStr,
            keystoneLevel
        )
        print(msg)
    end

    -- ── Frame ─────────────────────────────────────────────
    if hasAlert(aType, "frame") and profile.frameAlerts then
        GetAlertFrame():Flash(milestone.label, string.format("%s  •  +%d Key", forcesStr, keystoneLevel),
            milestone.isTest)
    end
end

-- -------------------------------------------------------
-- Keystone reroll reminder (standalone; not a milestone alert)
--
-- Always prints to chat and flashes the existing on-screen alert frame;
-- sound is gated by its own toggle. Local-only -- never sent to the party.
-- -------------------------------------------------------
function MK_ShowRerollReminder(message, isTest)
    local MK      = _G["MilestoneKeys"]
    local profile = MK.db.profile
    local opts    = profile.rerollReminder or {}

    print("|cffF5B80E[MilestoneKeys]|r " .. message)

    GetAlertFrame():Flash("Keystone reroll available", message, isTest)

    if opts.sound then
        MK_PlaySound(profile.alertSound)
    end
end
