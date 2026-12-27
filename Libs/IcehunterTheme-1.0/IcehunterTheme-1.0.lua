-- ============================================================
-- IcehunterTheme-1.0
-- The shared look for icey2488's addons: color themes, fonts and
-- painting helpers. Controls live in Widgets.lua.
--
-- Rules this file keeps:
--   * It reads the game's accessibility settings and never writes them.
--   * It saves nothing. Each addon keeps its own theme choice.
--   * Color is never the only signal; Widgets.lua adds an icon and a word.
-- ============================================================
local MAJOR, MINOR = "IcehunterTheme-1.0", 1
local Theme = LibStub:NewLibrary(MAJOR, MINOR)
if not Theme then return end

local hostAddon = ...
Theme.path = "Interface\\AddOns\\" .. tostring(hostAddon) .. "\\Libs\\IcehunterTheme-1.0\\"
Theme.minor = MINOR

local WHITE = "Interface\\Buttons\\WHITE8x8"

-- ------------------------------------------------------------
-- Themes
-- ------------------------------------------------------------
local HEX = {
    ice = {
        bg = "070b14", surface = "111827", surfaceHi = "1e2a3f", border = "2a3651",
        control = "6e7d95", text = "e4e9f2", textMuted = "9aa5b8", accent = "7dd3fc",
        onAccent = "04111f", good = "6ee7b7", warn = "fbbf24", bad = "fb7185", focus = "a5b4fc",
    },
    frost = {
        bg = "f5f5f4", surface = "ffffff", surfaceHi = "eef2f7", border = "e5e7eb",
        control = "6b7687", text = "0f172a", textMuted = "525d6e", accent = "0369a1",
        onAccent = "ffffff", good = "047857", warn = "a1450a", bad = "c81e1e", focus = "6d28d9",
    },
    hc = {
        bg = "000000", surface = "000000", surfaceHi = "1a1a1a", border = "ffffff",
        control = "ffffff", text = "ffffff", textMuted = "e0e0e0", accent = "ffd23f",
        onAccent = "000000", good = "7dffb3", warn = "ffd23f", bad = "ff9a9a", focus = "00e5ff",
    },
    cs = {
        bg = "0b0f17", surface = "131a26", surfaceHi = "1f2937", border = "334155",
        control = "7a8699", text = "f1f5f9", textMuted = "adb8c8", accent = "56b4e9",
        onAccent = "04111f", good = "56b4e9", warn = "f0e442", bad = "ff7043", focus = "f0e442",
    },
}

Theme.order = { "auto", "ice", "frost", "hc", "cs" }
Theme.names = { auto = "Auto", ice = "Ice", frost = "Frost", hc = "High contrast", cs = "Clear Sight" }
Theme.notes = {
    auto = "Follows game settings", ice = "Default dark", frost = "Light",
    hc = "Strongest contrast", cs = "Colorblind-safe",
}

Theme.palettes = {}
for key, tokens in pairs(HEX) do
    local palette = { hex = tokens }
    for token, hex in pairs(tokens) do
        palette[token] = {
            tonumber(hex:sub(1, 2), 16) / 255,
            tonumber(hex:sub(3, 4), 16) / 255,
            tonumber(hex:sub(5, 6), 16) / 255,
        }
    end
    Theme.palettes[key] = palette
end

-- ------------------------------------------------------------
-- Game settings (read only)
-- ------------------------------------------------------------
local function CVarNumber(name, fallback)
    return tonumber(C_CVar.GetCVar(name)) or fallback
end

function Theme:ReadGame()
    return {
        colorblindMode = C_CVar.GetCVarBool("colorblindMode") and true or false,
        filter         = CVarNumber("colorblindSimulator", 0),
        noFlash        = C_CVar.GetCVarBool("overrideScreenFlash") and true or false,
        noShake        = CVarNumber("ShakeStrengthUI", 1) == 0,
    }
end

-- The player's own pick always wins. Auto steps aside when the game's color
-- filter is on, because that already recolors the whole screen.
function Theme:Resolve(choice)
    if self.palettes[choice] then return choice end
    local game = self:ReadGame()
    if game.filter > 0 then return "ice" end
    if game.colorblindMode then return "cs" end
    return "ice"
end

function Theme:Explain(choice)
    if self.palettes[choice] then
        return "You picked this theme, so game settings no longer choose it. Pick Auto to follow the game again."
    end
    local game = self:ReadGame()
    if game.filter > 0 then
        return "Auto is using Ice because the game's color filter is on and already recolors the whole screen."
    elseif game.colorblindMode then
        return "Auto is using Clear Sight because the game's Colorblind Mode is on and its color filter is off."
    end
    return "Auto is using Ice. It switches to Clear Sight when the game's Colorblind Mode is on."
end

function Theme:TextScale()
    if TextSizeManager and TextSizeManager.GetScale then
        return TextSizeManager:GetScale() or 1
    end
    return 1
end

-- ------------------------------------------------------------
-- Fonts
-- Shared font objects, so a Text Size change resizes every label at once.
-- ------------------------------------------------------------
local FONTS = {
    display = { "Fraunces9pt-SemiBold.ttf", 21 },
    title   = { "Geist-SemiBold.ttf", 17 },
    label   = { "Geist-Medium.ttf", 14 },
    strong  = { "Geist-SemiBold.ttf", 13 },
    body    = { "Geist-Regular.ttf", 13 },
    help    = { "Geist-Regular.ttf", 12 },
    eyebrow = { "Geist-SemiBold.ttf", 11 },
    mono    = { "GeistMono-Regular.ttf", 12 },
}

-- These clients need glyphs the bundled fonts don't have.
local GAME_FONT_LOCALES = { koKR = true, zhCN = true, zhTW = true }

Theme.fonts = Theme.fonts or {}

function Theme:UpdateFonts()
    local scale = self:TextScale()
    local useGameFont = GAME_FONT_LOCALES[GetLocale()]
    for role, def in pairs(FONTS) do
        local font = self.fonts[role]
        if not font then
            font = CreateFont("IcehunterTheme_" .. role)
            self.fonts[role] = font
        end
        local size = math.floor(def[2] * scale + 0.5)
        local file = useGameFont and STANDARD_TEXT_FONT or (self.path .. "Fonts\\" .. def[1])
        local ok = pcall(font.SetFont, font, file, size, "")
        if not ok or not font:GetFont() then
            font:SetFont(STANDARD_TEXT_FONT, size, "")
        end
    end
end

function Theme:FontSize(role)
    return math.floor(FONTS[role][2] * self:TextScale() + 0.5)
end

function Theme:Icon(name)
    return self.path .. "Textures\\" .. name .. ".tga"
end

-- ------------------------------------------------------------
-- Skin: one per addon. Remembers what it painted and repaints it
-- when the theme, the text size or a game setting changes.
-- ------------------------------------------------------------
local Skin = Theme.SkinMethods or {}
Theme.SkinMethods = Skin
Theme.skinMeta = Theme.skinMeta or { __index = Skin }
Theme.skins = Theme.skins or {}

-- opts.get() returns the saved choice, opts.set(choice) saves it.
function Theme:NewSkin(name, opts)
    local skin = setmetatable({
        name = name, get = opts.get, set = opts.set,
        painters = {}, fitters = {}, listeners = {},
    }, self.skinMeta)
    skin:Resolve()
    self.skins[#self.skins + 1] = skin
    return skin
end

function Skin:Choice()
    local choice = self.get()
    return Theme.palettes[choice] and choice or "auto"
end

function Skin:Resolve()
    self.key     = Theme:Resolve(self:Choice())
    self.palette = Theme.palettes[self.key]
    self.edge    = self.key == "hc" and 2 or 1
end

function Skin:SetChoice(choice)
    self.set(choice)
    self:Apply()
end

function Skin:Apply()
    self:Resolve()
    for _, paint in ipairs(self.painters) do paint(self) end
    for _, fit in ipairs(self.fitters) do fit() end
    for _, listener in ipairs(self.listeners) do listener(self) end
end

-- Runs paint now and again on every theme change.
function Skin:OnPaint(paint)
    self.painters[#self.painters + 1] = paint
    paint(self)
end

-- Runs after repainting, for controls that size themselves to their text.
function Skin:OnFit(fit)
    self.fitters[#self.fitters + 1] = fit
end

-- Runs last, when every control has its new size; used for layout.
function Skin:OnChange(listener)
    self.listeners[#self.listeners + 1] = listener
end

function Skin:Color(token)
    local c = self.palette[token]
    return c[1], c[2], c[3]
end

-- Color escape for inline text: skin:Wrap("bad", "Missing")
function Skin:Wrap(token, text)
    return "|cff" .. self.palette.hex[token] .. text .. "|r"
end

-- ------------------------------------------------------------
-- Painting
-- ------------------------------------------------------------
local function Unsnap(texture)
    if texture.SetSnapToPixelGrid then
        texture:SetSnapToPixelGrid(false)
        texture:SetTexelSnappingBias(0)
    end
    return texture
end
Theme.Unsnap = Unsnap

local function Pixels(frame, count)
    if PixelUtil and frame.GetEffectiveScale then
        return PixelUtil.GetNearestPixelSize(count, frame:GetEffectiveScale(), count)
    end
    return count
end
Theme.Pixels = Pixels

-- Quarters of a circle: point, left, right, top, bottom
local CORNERS = {
    { "TOPLEFT", 0, 0.5, 0, 0.5 },
    { "TOPRIGHT", 0.5, 1, 0, 0.5 },
    { "BOTTOMLEFT", 0, 0.5, 0.5, 1 },
    { "BOTTOMRIGHT", 0.5, 1, 0.5, 1 },
}

-- Builds a rounded box out of plain textures: a fill, and a line around it.
-- make(layer, sublevel) returns a new texture on the target frame.
local function BuildBox(frame, radius, make)
    local box = { frame = frame, radius = radius, fill = {}, line = {}, arcs = {} }

    for i, c in ipairs(CORNERS) do
        local tex = Unsnap(make("BACKGROUND", 1))
        tex:SetTexture(Theme.path .. "Textures\\disc.tga")
        tex:SetTexCoord(c[2], c[3], c[4], c[5])
        tex:SetSize(radius, radius)
        tex:SetPoint(c[1], frame, c[1], 0, 0)
        box.fill[i] = tex
    end
    local middle = Unsnap(make("BACKGROUND", 1))
    middle:SetTexture(WHITE)
    middle:SetPoint("TOPLEFT", frame, "TOPLEFT", radius, 0)
    middle:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -radius, 0)
    local left = Unsnap(make("BACKGROUND", 1))
    left:SetTexture(WHITE)
    left:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -radius)
    left:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", radius, radius)
    local right = Unsnap(make("BACKGROUND", 1))
    right:SetTexture(WHITE)
    right:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -radius)
    right:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", -radius, radius)
    box.fill[5], box.fill[6], box.fill[7] = middle, left, right

    for i, c in ipairs(CORNERS) do
        local tex = Unsnap(make("BORDER", 1))
        tex:SetTexCoord(c[2], c[3], c[4], c[5])
        tex:SetSize(radius, radius)
        tex:SetPoint(c[1], frame, c[1], 0, 0)
        box.arcs[i] = tex
        box.line[i] = tex
    end
    local top, bottom = Unsnap(make("BORDER", 1)), Unsnap(make("BORDER", 1))
    top:SetPoint("TOPLEFT", frame, "TOPLEFT", radius, 0)
    top:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -radius, 0)
    bottom:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", radius, 0)
    bottom:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -radius, 0)
    local lineLeft, lineRight = Unsnap(make("BORDER", 1)), Unsnap(make("BORDER", 1))
    lineLeft:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -radius)
    lineLeft:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, radius)
    lineRight:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -radius)
    lineRight:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, radius)
    for _, tex in ipairs({ top, bottom, lineLeft, lineRight }) do
        tex:SetTexture(WHITE)
        box.line[#box.line + 1] = tex
    end
    box.horizontal, box.vertical = { top, bottom }, { lineLeft, lineRight }
    return box
end

-- fill and border are tokens, or false for none; width is 1 to 3.
local function PaintBox(skin, box, fill, fillAlpha, border, width, lineAlpha)
    for _, tex in ipairs(box.fill) do
        if fill then
            local r, g, b = skin:Color(fill)
            tex:SetVertexColor(r, g, b, fillAlpha or 1)
            tex:Show()
        else
            tex:Hide()
        end
    end
    for _, tex in ipairs(box.line) do
        if border then
            local r, g, b = skin:Color(border)
            tex:SetVertexColor(r, g, b, lineAlpha or 1)
            tex:Show()
        else
            tex:Hide()
        end
    end
    if border then
        if box.width ~= width then
            box.width = width
            for _, tex in ipairs(box.arcs) do
                tex:SetTexture(Theme.path .. "Textures\\ring-" .. box.radius .. "-" .. width .. ".tga")
            end
        end
        local thickness = Pixels(box.frame, width)
        for _, tex in ipairs(box.horizontal) do tex:SetHeight(thickness) end
        for _, tex in ipairs(box.vertical) do tex:SetWidth(thickness) end
    end
end
Theme.BuildBox, Theme.PaintBox = BuildBox, PaintBox

-- Gives a frame a rounded, themed background. Returns an object whose
-- :Set{ fill=, border=, alpha=, lineAlpha=, extra= } changes its look later. fill and
-- border are tokens, or false for none; extra thickens the edge. radius is 6, 8, 10 or 12.
function Skin:Box(frame, radius, look)
    local box = BuildBox(frame, radius, function(layer, sublevel)
        return frame:CreateTexture(nil, layer, nil, sublevel)
    end)
    box.look = look
    local skin = self
    local function Paint()
        local l = box.look
        local width = math.min(skin.edge + (l.extra or 0), radius == 8 and 3 or 2)
        PaintBox(skin, box, l.fill, l.alpha, l.border, width, l.lineAlpha)
    end
    function box.Set(_, changes)
        for k, v in pairs(changes) do box.look[k] = v end
        Paint()
    end
    self:OnPaint(Paint)
    return box
end

-- A flat color area or hairline.
function Skin:Fill(frame, token, layer, sublevel)
    local tex = Unsnap(frame:CreateTexture(nil, layer or "BACKGROUND", nil, sublevel or 0))
    tex:SetTexture(WHITE)
    self:OnPaint(function(skin)
        local r, g, b = skin:Color(tex.token or token)
        tex:SetVertexColor(r, g, b, tex.fillAlpha or 1)
    end)
    return tex
end

function Skin:Icon(frame, name, size, token, layer)
    local tex = frame:CreateTexture(nil, layer or "OVERLAY")
    tex:SetTexture(Theme:Icon(name))
    tex:SetSize(size, size)
    tex.token = token
    self:OnPaint(function(skin) tex:SetVertexColor(skin:Color(tex.token)) end)
    function tex.SetToken(_, newToken)
        tex.token = newToken
        tex:SetVertexColor(self:Color(newToken))
    end
    return tex
end

-- A text label in one of the shared fonts. fs:SetToken(token) recolors it.
function Skin:Text(frame, role, token, justify)
    local fs = frame:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(Theme.fonts[role])
    fs:SetJustifyH(justify or "LEFT")
    fs.token = token or "text"
    self:OnPaint(function(skin) fs:SetTextColor(skin:Color(fs.token)) end)
    function fs.SetToken(_, newToken)
        fs.token = newToken
        fs:SetTextColor(self:Color(newToken))
    end
    return fs
end

-- Keeps text readable over the game world when a window is see-through.
function Skin:Shadow(fs)
    self:OnPaint(function(skin)
        local r, g, b = skin:Color("bg")
        fs:SetShadowColor(r, g, b, 0.9)
        fs:SetShadowOffset(1, -1)
    end)
    return fs
end

-- ------------------------------------------------------------
-- Watching the game's settings
-- ------------------------------------------------------------
local WATCHED = {
    colorblindmode = true, colorblindsimulator = true,
    overridescreenflash = true, shakestrengthui = true,
}

function Theme:Refresh()
    self:UpdateFonts()
    for _, skin in ipairs(self.skins) do skin:Apply() end
end

Theme.watcher = Theme.watcher or CreateFrame("Frame")
Theme.watcher:RegisterEvent("CVAR_UPDATE")
Theme.watcher:RegisterEvent("UI_SCALE_CHANGED")
Theme.watcher:SetScript("OnEvent", function(_, event, cvar)
    if event == "UI_SCALE_CHANGED" or (cvar and WATCHED[cvar:lower()]) then Theme:Refresh() end
end)
if EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("TextSizeManager.OnTextScaleUpdated", function() Theme:Refresh() end, Theme)
end

Theme:UpdateFonts()
