-- ============================================================
-- MilestoneKeys - HUD.lua
-- Persistent in-run milestone tracker frame.
-- Visible only during an active M+ key.
-- Left-drag to reposition; position auto-saved on drag stop.
-- ============================================================

local HudFrame     = nil
local HudRows      = {}   -- pooled: { frame, ring, badge, label, strike, flashGroup, originalIndex, reached }
local HudCount     = 0    -- rows in use
local HudMK        = nil
local IsPreviewMode = false

local WIDTH    = 280
local PADDING  = 12

local function SaveHudPos(profile)
    local point, _, _, x, y = HudFrame:GetPoint(1)
    profile.hudFramePos = { point = point, x = x, y = y }
end

local function ApplyHudPos(profile)
    HudFrame:ClearAllPoints()
    local pos = profile.hudFramePos
    if pos then
        HudFrame:SetPoint(pos.point, UIParent, pos.point, pos.x, pos.y)
    else
        HudFrame:SetPoint("RIGHT", UIParent, "RIGHT", -20, 0)
    end
end

-- A reached milestone gets a check, muted text and a line through it.
local function PaintRow(row)
    row.badge:SetShown(row.reached)
    row.ring:SetShown(not row.reached)
    row.strike:SetShown(row.reached)
    row.label:SetToken(row.reached and "textMuted" or "text")
end

local function AcquireRow(i)
    if HudRows[i] then return HudRows[i] end
    local skin = HudMK.skin
    local rowFrame = CreateFrame("Frame", nil, HudFrame)
    local row = { frame = rowFrame }

    row.ring = skin:Icon(rowFrame, "ring-8-1", 16, "control", "ARTWORK")
    row.ring:SetPoint("LEFT", rowFrame, "LEFT", 0, 0)
    row.badge = skin:CreateBadge(rowFrame, 16)
    row.badge:SetPoint("LEFT", rowFrame, "LEFT", 0, 0)

    row.label = skin:Shadow(skin:Text(rowFrame, "body", "text"))
    row.label:SetWordWrap(false)
    row.label:SetPoint("LEFT", rowFrame, "LEFT", 24, 0)
    row.label:SetPoint("RIGHT", rowFrame, "RIGHT", 0, 0)

    row.strike = skin:Fill(rowFrame, "textMuted", "OVERLAY", 1)
    row.strike:SetPoint("LEFT", row.label, "LEFT", 0, 0)

    local ag       = rowFrame:CreateAnimationGroup()
    local flashOut = ag:CreateAnimation("Alpha")
    flashOut:SetOrder(1)
    flashOut:SetDuration(0.1)
    flashOut:SetFromAlpha(1)
    flashOut:SetToAlpha(0.3)
    local flashIn  = ag:CreateAnimation("Alpha")
    flashIn:SetOrder(2)
    flashIn:SetDuration(0.3)
    flashIn:SetFromAlpha(0.3)
    flashIn:SetToAlpha(1)
    ag:SetScript("OnFinished", function()
        row.reached = true
        PaintRow(row)
    end)
    row.flashGroup = ag

    HudRows[i] = row
    return row
end

-- A HUD that is only up as a preview. During a key with the HUD on, it is the real one.
local function IsOnlyPreview()
    return IsPreviewMode and not (HudMK:IsRunActive() and HudMK.db.profile.options.showHUD)
end

-- Sizes the HUD to its rows and to the game's Text Size setting.
local function LayoutHud()
    local Theme = LibStub("IcehunterTheme-1.0")
    local width = math.floor(WIDTH * math.max(1, (Theme:TextScale() + 1) / 2))
    HudFrame:SetWidth(width)
    HudFrame.header:ClearAllPoints()
    HudFrame.header:SetPoint("TOPLEFT", HudFrame, "TOPLEFT", PADDING, -10)
    HudFrame.close:SetShown(IsOnlyPreview())
    local y = 10 + math.ceil(HudFrame.header:GetStringHeight()) + 6
    local rowHeight = math.max(22, Theme:FontSize("body") + 9)
    for i, row in ipairs(HudRows) do
        row.frame:SetShown(i <= HudCount)
        if i <= HudCount then
            row.frame:ClearAllPoints()
            row.frame:SetPoint("TOPLEFT", HudFrame, "TOPLEFT", PADDING, -y)
            row.frame:SetSize(width - PADDING * 2, rowHeight)
            row.strike:SetHeight(Theme.Pixels(row.frame, 1))
            row.strike:SetWidth(math.min(row.label:GetUnboundedStringWidth(), width - PADDING * 2 - 24))
            PaintRow(row)
            y = y + rowHeight
        end
    end
    HudFrame:SetHeight(math.max(50, y + 8))
end

local function RebuildHudRows()
    HudCount = 0
    for i, ms in ipairs(HudMK:GetActiveDungeonProfile()) do
        if ms.enabled then
            HudCount = HudCount + 1
            local row = AcquireRow(HudCount)
            row.flashGroup:Stop()
            row.reached = false
            row.originalIndex = i
            row.label:SetText(string.format("%s  •  %s", MK_FormatForces(ms.threshold, nil, nil), ms.label))
        end
    end
    LayoutHud()
end

-- -------------------------------------------------------
-- Public API
-- -------------------------------------------------------
function MK_HUD_Init(MK)
    HudMK = MK
    local profile = MK.db.profile

    local skin = MK.skin

    HudFrame = CreateFrame("Frame", "MilestoneKeysHUDFrame", UIParent)
    HudFrame:SetWidth(WIDTH)
    HudFrame:SetHeight(50)
    HudFrame:SetFrameStrata("MEDIUM")
    HudFrame:SetClampedToScreen(true)
    HudFrame:Hide()

    local alpha = profile.hudFrameAlpha or 0.8
    HudFrame.box = skin:Box(HudFrame, 10, { fill = "surface", border = "border", alpha = alpha, lineAlpha = alpha })

    HudFrame.header = skin:Shadow(skin:Text(HudFrame, "eyebrow", "accent"))
    HudFrame.header:SetText("MILESTONES")

    -- Closes the preview. It is not there during a key.
    HudFrame.close = skin:CreateButton(HudFrame, {
        icon = "cross", height = 22, iconSize = 9, tooltip = "Close",
        onClick = function()
            if IsPreviewMode then MK_HUD_TogglePreview() end
            MK_UI_Refresh()   -- the options page's button goes back to "Preview HUD"
        end,
    })
    HudFrame.close:SetPoint("TOPRIGHT", HudFrame, "TOPRIGHT", -6, -6)
    HudFrame.close:Hide()
    skin:OnChange(LayoutHud)

    HudFrame:RegisterForDrag("LeftButton")
    HudFrame:SetScript("OnDragStart", function(self)
        if self:IsMovable() then self:StartMoving() end
    end)
    HudFrame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SaveHudPos(profile)
    end)

    ApplyHudPos(profile)
    MK_HUD_SetLocked(profile.hudLocked or false)
end

function MK_HUD_OnRunStart()
    if not HudMK.db.profile.options.showHUD then return end
    RebuildHudRows()
    if HudCount > 0 then
        HudFrame:Show()
    end
end

function MK_HUD_OnRunEnd()
    IsPreviewMode = false
    if HudFrame then HudFrame:Hide() end
end

function MK_HUD_OnMilestoneTriggered(index)
    for i = 1, HudCount do
        local row = HudRows[i]
        if row.originalIndex == index then
            row.flashGroup:Stop()
            if LibStub("IcehunterTheme-1.0"):ReadGame().noFlash then
                -- The game's "Alternate screen effects" is on: no flash, straight to done.
                row.reached = true
                PaintRow(row)
            else
                row.flashGroup:Play()
            end
            break
        end
    end
end

function MK_HUD_SetAlpha(alpha)
    if HudFrame then HudFrame.box:Set({ alpha = alpha, lineAlpha = alpha }) end
end

function MK_HUD_SetLocked(locked)
    if not HudFrame then return end
    if locked then
        HudFrame:SetMovable(false)
        HudFrame:EnableMouse(false)
    else
        HudFrame:SetMovable(true)
        HudFrame:EnableMouse(true)
    end
end

function MK_HUD_TogglePreview()
    if not HudFrame then return end
    IsPreviewMode = not IsPreviewMode
    if IsPreviewMode then
        RebuildHudRows()
        HudFrame:Show()
    elseif not (HudMK:IsRunActive() and HudMK.db.profile.options.showHUD) then
        HudFrame:Hide()
    end
end

function MK_HUD_IsPreview()
    return IsPreviewMode
end
