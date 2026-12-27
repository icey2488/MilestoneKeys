-- ============================================================
-- MilestoneKeys - Minimap.lua
-- LibDBIcon-1.0 minimap launcher button.
-- Left-click: toggle config panel.
-- Right-click: compact dropdown (Enable All / Disable All / Test).
-- Tooltip: live forces % when a key is active.
-- ============================================================

local function SetAllMilestones(MK, enabled)
    for _, ms in ipairs(MK:GetMilestones()) do
        ms.enabled = enabled
    end
    MK_UI_Refresh()
end

local function ShowRightClickMenu(MK, owner)
    MK.skin:OpenMenu(owner, function(menu)
        menu:Title("MilestoneKeys")
        menu:Button("Enable all milestones", function() SetAllMilestones(MK, true) end)
        menu:Button("Disable all milestones", function() SetAllMilestones(MK, false) end)
        menu:Button("Test alert", function()
            local kLevel = MK:GetKeystoneLevel()
            MK_TriggerAlert(
                { label = "Test Alert", alertType = "sound_chat" },
                42.7,
                kLevel > 0 and kLevel or 10
            )
        end)
    end)
end

function MK_Minimap_Init(MK)
    local LDB    = LibStub("LibDataBroker-1.1")
    local DBIcon = LibStub("LibDBIcon-1.0")

    local broker = LDB:NewDataObject("MilestoneKeys", {
        type  = "launcher",
        icon  = "Interface\\Icons\\Achievement_Dungeon_GloryoftheHero",
        label = "MilestoneKeys",
        OnClick = function(self, button)
            if button == "LeftButton" then
                MK_UI_Toggle(MK)
            elseif button == "RightButton" then
                ShowRightClickMenu(MK, self)
            end
        end,
        OnTooltipShow = function(tt)
            tt:AddLine("|cffF5B80EMilestoneKeys|r")
            if MK:IsRunActive() then
                local pct, q, t = MK:GetCurrentForcesInfo()
                tt:AddLine(
                    string.format("Forces: |cff00FF96%s|r", MK_FormatForces(pct, q, t)),
                    1, 1, 1
                )
            else
                tt:AddLine("|cff888888No active key|r", 1, 1, 1)
            end
            tt:AddLine(" ")
            tt:AddLine("|cffFFFFFFLeft-click:|r  Open config",  0.8, 0.8, 0.8)
            tt:AddLine("|cffFFFFFFRight-click:|r Options menu", 0.8, 0.8, 0.8)
        end,
    })

    -- LibDBIcon shows its buttons at login unless this says otherwise, so calling Hide
    -- here isn't enough.
    MK.db.profile.minimapPos.hide = not MK.db.profile.options.minimapEnabled
    DBIcon:Register("MilestoneKeys", broker, MK.db.profile.minimapPos)

    MK._dbicon = DBIcon
end
