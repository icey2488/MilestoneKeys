-- ============================================================
-- IcehunterTheme-1.0: Widgets
-- Windows, pages and controls built on the theme.
--
-- A page is a vertical stack. Every item knows how to lay itself out for a
-- given width and reports its height, so long text, narrow windows and the
-- game's Text Size setting never overlap anything.
-- ============================================================
local MINOR = 1
local Theme = LibStub("IcehunterTheme-1.0")
if (Theme.widgetsMinor or 0) >= MINOR then return end
Theme.widgetsMinor = MINOR

local Skin = Theme.SkinMethods
local WHITE = "Interface\\Buttons\\WHITE8x8"
local max, min, floor = math.max, math.min, math.floor

local function Click(on)
    PlaySound(on == false and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
end

function Skin:Tooltip(frame, title, body)
    frame:HookScript("OnEnter", function()
        GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, 1, 1, 1)
        if body then GameTooltip:AddLine(body, 0.8, 0.8, 0.8, true) end
        GameTooltip:Show()
    end)
    frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

-- ------------------------------------------------------------
-- Button
-- opts: text, icon, kind ("primary", "plain"), tooltip, onClick, width, height, name
-- ------------------------------------------------------------
function Skin:CreateButton(parent, opts)
    local skin = self
    local b = CreateFrame("Button", opts.name, parent)
    local primary = opts.kind == "primary"
    local small = (opts.height or 0) > 0 and opts.height < 28
    local rest = primary and { fill = "accent", border = "accent" } or { fill = false, border = "control" }
    b.box = self:Box(b, small and 6 or 8, { fill = rest.fill, border = rest.border })

    if opts.icon then
        b.icon = self:Icon(b, opts.icon, opts.iconSize or 12, primary and "onAccent" or "text")
        b.icon:SetPoint("CENTER")
    else
        b.label = self:Text(b, primary and "strong" or "body", primary and "onAccent" or "text", "CENTER")
        b.label:SetPoint("CENTER")
        b.label:SetWordWrap(false)
    end

    function b.SetText(_, text)
        opts.text = text
        b.label:SetText(text)
        b:Fit()
    end
    function b.GetText() return opts.text end

    function b.Fit()
        if b.label then
            local height = opts.height or max(30, Theme:FontSize("body") + 16)
            b:SetSize(max(opts.width or 0, b.label:GetUnboundedStringWidth() + 28), height)
        else
            local size = opts.height or 28
            b:SetSize(opts.width or size, size)
        end
    end

    b:SetScript("OnEnter", function()
        if b:IsEnabled() and not primary then b.box:Set({ fill = "surfaceHi", border = "accent" }) end
    end)
    b:SetScript("OnLeave", function() b.box:Set(rest) end)
    b:SetScript("OnMouseDown", function() if b:IsEnabled() then b:SetAlpha(0.75) end end)
    b:SetScript("OnMouseUp", function() b:SetAlpha(1) end)
    b:SetScript("OnClick", function(_, mouseButton)
        Click()
        opts.onClick(b, mouseButton)
    end)
    if opts.tooltip then self:Tooltip(b, opts.tooltip, opts.tooltipBody) end
    if b.label then b.label:SetText(opts.text) end
    b:Fit()
    skin:OnFit(b.Fit)
    return b
end

-- ------------------------------------------------------------
-- Text field
-- opts: name, width, numeric, maxLetters, justify, placeholder, icon, get, onCommit, onChange
-- ------------------------------------------------------------
function Skin:CreateInput(parent, opts)
    local skin = self
    local e = CreateFrame("EditBox", opts.name, parent)
    e.box = self:Box(e, 6, { fill = "surfaceHi", border = "control" })
    e:SetAutoFocus(false)
    e:SetFontObject(Theme.fonts[opts.role or "body"])
    e:SetJustifyH(opts.justify or "LEFT")
    e:SetTextInsets(opts.icon and 26 or 8, 8, 0, 0)
    if opts.numeric then e:SetNumeric(true) end
    if opts.maxLetters then e:SetMaxLetters(opts.maxLetters) end
    self:OnPaint(function() e:SetTextColor(skin:Color("text")) end)

    if opts.icon then
        local icon = self:Icon(e, opts.icon, 12, "textMuted")
        icon:SetPoint("LEFT", e, "LEFT", 9, 0)
    end
    if opts.placeholder then
        e.placeholder = self:Text(e, "body", "textMuted")
        e.placeholder:SetPoint("LEFT", e, "LEFT", opts.icon and 26 or 8, 0)
        e.placeholder:SetPoint("RIGHT", e, "RIGHT", -6, 0)
        e.placeholder:SetWordWrap(false)
        e.placeholder:SetText(opts.placeholder)
    end

    function e.Fit()
        e:SetHeight(max(26, Theme:FontSize("body") + 12))
        if opts.width then e:SetWidth(floor(opts.width * max(1, (Theme:TextScale() + 1) / 2))) end
    end
    function e.Sync()
        if opts.get then e:SetText(tostring(opts.get())) end
    end
    local function Commit()
        if e.committing then return end
        e.committing = true
        if opts.onCommit then opts.onCommit(e:GetText(), e) end
        e:ClearFocus()
        e.committing = nil
    end
    e:SetScript("OnEnterPressed", Commit)
    e:SetScript("OnTabPressed", Commit)
    e:SetScript("OnEscapePressed", function()
        e.committing = true
        if opts.get then e:Sync() else e:SetText("") end
        e:ClearFocus()
        e.committing = nil
    end)
    e:SetScript("OnEditFocusGained", function() e.box:Set({ border = "focus", extra = 1 }) end)
    e:SetScript("OnEditFocusLost", function()
        e.box:Set({ border = "control", extra = 0 })
        if opts.commitOnBlur then Commit() end
    end)
    e:SetScript("OnTextChanged", function(_, userInput)
        if e.placeholder then e.placeholder:SetShown(e:GetText() == "") end
        if opts.onChange then opts.onChange(e:GetText(), userInput) end
    end)
    e:Fit()
    e:Sync()
    skin:OnFit(e.Fit)
    return e
end

-- ------------------------------------------------------------
-- Menus: the game's own menu system, painted to match.
-- ------------------------------------------------------------
function Skin:MenuStyle()
    if self.menuStyle then return self.menuStyle end
    local skin = self
    local style = MenuStyleMixin and CreateFromMixins(MenuStyleMixin) or {}
    local inset = { left = 6, top = 6, right = 6, bottom = 6 }
    local padding = { width = 20, height = 0 }
    function style.Generate(menu)
        local box = Theme.BuildBox(menu, 8, function(layer, sublevel)
            local tex = menu:AttachTexture()
            tex:SetDrawLayer(layer, sublevel)
            return tex
        end)
        Theme.PaintBox(skin, box, "surface", 1, "control", skin.edge)
    end
    function style.GetInset() return inset end
    function style.GetChildExtentPadding() return padding end
    self.menuStyle = style
    return style
end

local function StyleMenuItem(skin, description, text, token)
    description:AddInitializer(function(button)
        local fs = button.fontString
        if fs then
            fs:SetFontObject(Theme.fonts[token and "eyebrow" or "body"])
            fs:SetTextColor(skin:Color(token or "text"))
            fs:SetHeight(max(22, Theme:FontSize("body") + 10))
            fs:SetTextToFit(text)
        end
        if button.highlight then
            button.highlight:SetTexture(WHITE)
            button.highlight:SetBlendMode("BLEND")
            button.highlight:SetVertexColor(skin:Color("surfaceHi"))
        end
        if button.arrow then
            button.arrow:SetTexture(Theme:Icon("chevron-right"))
            button.arrow:SetSize(10, 10)
            button.arrow:SetVertexColor(skin:Color("textMuted"))
        end
        local ring, mark = button.leftTexture1, button.leftTexture2
        if ring then
            ring:SetTexture(Theme.path .. "Textures\\ring-8-1.tga")
            ring:SetTexCoord(0, 1, 0, 1)
            ring:SetSize(16, 16)
            ring:ClearAllPoints()
            ring:SetPoint("LEFT", 0, 0)
            ring:SetVertexColor(skin:Color(mark and "accent" or "control"))
            fs:ClearAllPoints()
            fs:SetPoint("LEFT", ring, "RIGHT", 7, 0)
        end
        if mark then
            mark:SetTexture(Theme:Icon("check"))
            mark:SetTexCoord(0, 1, 0, 1)
            mark:SetSize(10, 10)
            mark:ClearAllPoints()
            mark:SetPoint("CENTER", ring, "CENTER", 0, 0)
            mark:SetVertexColor(skin:Color("accent"))
        end
    end)
end

-- Wraps a menu description so every entry comes out themed.
local MenuBuilder = {}
MenuBuilder.__index = MenuBuilder

function MenuBuilder:Title(text)
    StyleMenuItem(self.skin, self.root:CreateTitle(text), text, "textMuted")
end
function MenuBuilder:Button(text, onClick)
    local description = self.root:CreateButton(text, onClick)
    StyleMenuItem(self.skin, description, text)
    return setmetatable({ skin = self.skin, root = description }, MenuBuilder)
end
function MenuBuilder:Radio(text, isSelected, onSelect)
    StyleMenuItem(self.skin, self.root:CreateRadio(text, isSelected, onSelect), text)
end

function Skin:OpenMenu(owner, build)
    owner.menuMixin = self:MenuStyle()
    MenuUtil.CreateContextMenu(owner, function(_, root)
        build(setmetatable({ skin = self, root = root }, MenuBuilder))
    end)
end

-- opts: name, width, text (function or string), menu (function(builder)), tooltip (function(GameTooltip))
function Skin:CreateDropdown(parent, opts)
    local skin = self
    local d = CreateFrame("DropdownButton", opts.name, parent)
    d.menuMixin = self:MenuStyle()
    d.box = self:Box(d, 8, { fill = "surfaceHi", border = "control" })
    d.label = self:Text(d, "body", "text")
    d.label:SetPoint("LEFT", d, "LEFT", 10, 0)
    d.label:SetPoint("RIGHT", d, "RIGHT", -26, 0)
    d.label:SetWordWrap(false)
    d.arrow = self:Icon(d, "chevron-down", 11, "textMuted")
    d.arrow:SetPoint("RIGHT", d, "RIGHT", -9, 0)

    function d.Fit()
        d:SetSize(floor((opts.width or 180) * max(1, (Theme:TextScale() + 1) / 2)), max(30, Theme:FontSize("body") + 16))
    end
    function d.Sync()
        d.label:SetText(type(opts.text) == "function" and opts.text() or opts.text)
    end
    d.UpdateToMenuSelections = d.Sync   -- called by the game after every pick

    d:SetScript("OnEnter", function()
        d.box:Set({ border = "accent" })
        if opts.tooltip then
            GameTooltip:SetOwner(d, "ANCHOR_RIGHT")
            opts.tooltip(GameTooltip)
            GameTooltip:Show()
        end
    end)
    d:SetScript("OnLeave", function()
        d.box:Set({ border = "control" })
        GameTooltip:Hide()
    end)
    d:Fit()
    d:Sync()
    d:SetupMenu(function(_, root)
        opts.menu(setmetatable({ skin = skin, root = root }, MenuBuilder))
    end)
    skin:OnFit(d.Fit)
    return d
end

-- ------------------------------------------------------------
-- Switch (the track and knob only; Page:Switch adds the row)
-- ------------------------------------------------------------
function Skin:CreateSwitch(parent)
    local s = CreateFrame("Frame", nil, parent)
    s:SetSize(44, 24)
    s.box = self:Box(s, 12, { fill = false, border = "control" })
    s.knob = s:CreateTexture(nil, "ARTWORK")
    s.knob:SetTexture(Theme.path .. "Textures\\disc.tga")
    s.knob:SetSize(18, 18)
    s.check = self:Icon(s, "check", 11, "accent")
    s.check:SetPoint("CENTER", s.knob, "CENTER", 0, 0)
    s.word = self:Text(s, "strong", "text", "RIGHT")
    s.word:SetPoint("RIGHT", s, "LEFT", -8, 0)

    local function Paint(skin)
        s.knob:SetVertexColor(skin:Color(s.on and "onAccent" or "control"))
    end
    function s.SetOn(_, on)
        s.on = on and true or false
        s.box:Set(s.on and { fill = "accent", border = "accent" } or { fill = false, border = "control" })
        s.knob:ClearAllPoints()
        if s.on then
            s.knob:SetPoint("RIGHT", s, "RIGHT", -3, 0)
        else
            s.knob:SetPoint("LEFT", s, "LEFT", 3, 0)
        end
        s.check:SetShown(s.on)
        s.word:SetText(s.on and "On" or "Off")
        Paint(self)
    end
    self:OnPaint(Paint)
    s:SetOn(false)
    return s
end

-- A compact on/off chip with a word on it, for table rows.
function Skin:CreateChip(parent, opts)
    local c = CreateFrame("Button", nil, parent)
    c.box = self:Box(c, 6, { fill = false, border = "control" })
    c.check = self:Icon(c, "check", 9, "onAccent")
    c.check:SetPoint("LEFT", c, "LEFT", 7, 0)
    c.label = self:Text(c, "help", "text", "LEFT")
    c.label:SetWordWrap(false)
    c.label:SetText(opts.text or "")
    function c.SetOn(_, on)
        c.on = on and true or false
        c.box:Set(c.on and { fill = "accent", border = "accent" } or { fill = false, border = "control" })
        c.check:SetShown(c.on)
        c.label:SetToken(c.on and "onAccent" or "text")
        c.label:ClearAllPoints()
        if opts.text then
            c.label:SetPoint("CENTER", c, "CENTER", c.on and 6 or 0, 0)
        end
    end
    function c.Fit()
        local height = max(24, Theme:FontSize("help") + 10)
        c:SetSize(opts.text and (c.label:GetUnboundedStringWidth() + 32) or height, height)
        c.check:ClearAllPoints()
        if opts.text then
            c.check:SetPoint("LEFT", c, "LEFT", 7, 0)
        else
            c.check:SetPoint("CENTER")
        end
    end
    c:SetScript("OnClick", function()
        c:SetOn(not c.on)
        Click(c.on)
        opts.onToggle(c.on)
    end)
    if opts.tooltip then self:Tooltip(c, opts.tooltip) end
    c:Fit()
    c:SetOn(false)
    self:OnFit(c.Fit)
    return c
end

-- ------------------------------------------------------------
-- Slider
-- opts: min, max, step, get, set
-- ------------------------------------------------------------
function Skin:CreateSlider(parent, opts)
    local s = CreateFrame("Slider", opts.name, parent)
    s:SetOrientation("HORIZONTAL")
    s:SetHeight(20)
    s:EnableMouse(true)
    s:SetHitRectInsets(-4, -4, -4, -4)
    local track = self:Fill(s, "control", "BACKGROUND", 1)
    track:SetHeight(4)
    track:SetPoint("LEFT", s, "LEFT", 0, 0)
    track:SetPoint("RIGHT", s, "RIGHT", 0, 0)
    local thumb = s:CreateTexture(nil, "OVERLAY")
    thumb:SetTexture(Theme.path .. "Textures\\disc.tga")
    thumb:SetSize(18, 18)
    s:SetThumbTexture(thumb)
    local done = self:Fill(s, "accent", "BACKGROUND", 2)
    done:SetHeight(4)
    done:SetPoint("LEFT", s, "LEFT", 0, 0)
    done:SetPoint("RIGHT", thumb, "CENTER", 0, 0)
    self:OnPaint(function(skin) thumb:SetVertexColor(skin:Color("accent")) end)

    s:SetMinMaxValues(opts.min, opts.max)
    s:SetValueStep(opts.step)
    s:SetObeyStepOnDrag(true)

    local function Clean(value)
        value = opts.min + floor((value - opts.min) / opts.step + 0.5) * opts.step
        return max(opts.min, min(opts.max, floor(value * 1000 + 0.5) / 1000))
    end
    function s.Sync()
        s.syncing = true
        s:SetValue(opts.get())
        s.syncing = nil
    end
    s:SetScript("OnValueChanged", function(_, value)
        if s.syncing then return end
        opts.set(Clean(value))
    end)
    s:Sync()
    return s
end

-- ------------------------------------------------------------
-- Status badge: a filled circle with an icon. Always sits next to a word.
-- ------------------------------------------------------------
local STATUS_ICON = { good = "check", warn = "bang", bad = "cross" }

function Skin:CreateBadge(parent, size)
    local b = CreateFrame("Frame", nil, parent)
    size = size or 18
    b:SetSize(size, size)
    local disc = b:CreateTexture(nil, "ARTWORK")
    disc:SetTexture(Theme.path .. "Textures\\disc.tga")
    disc:SetAllPoints()
    local icon = b:CreateTexture(nil, "OVERLAY")
    icon:SetSize(floor(size * 0.6), floor(size * 0.6))
    icon:SetPoint("CENTER")
    local function Paint(skin)
        disc:SetVertexColor(skin:Color(b.status or "good"))
        icon:SetVertexColor(skin:Color("bg"))
    end
    function b.SetStatus(_, status)
        b.status = status
        icon:SetTexture(Theme:Icon(STATUS_ICON[status]))
        Paint(self)
    end
    b:SetStatus("good")
    self:OnPaint(Paint)
    return b
end

-- ============================================================
-- Pages
-- ============================================================
local Page = Theme.PageMethods or {}
Theme.PageMethods = Page
Theme.pageMeta = Theme.pageMeta or { __index = Page }

local PAD = 14

function Skin:CreatePage(parent)
    local page = setmetatable({ skin = self, items = {} }, Theme.pageMeta)
    page.frame = CreateFrame("Frame", nil, parent)
    page.frame:SetSize(1, 1)
    return page
end

-- item: { frame=, Layout=function(item, width) return height end, Refresh=, gap=, hidden=function }
function Page:Add(item)
    item.gap = item.gap or 6
    local at = #self.items + 1
    if self.pinned then at = at - 1 end
    table.insert(self.items, at, item)
    return item
end

-- Keeps the page's newest item at the bottom, under anything added later.
function Page:PinLast()
    self.pinned = true
end

function Page:Layout(width)
    width = width or self.width
    if not width or width < 50 then return 0 end
    self.width = width
    local y = 0
    for i, item in ipairs(self.items) do
        local hidden = item.hidden and item.hidden()
        item.frame:SetShown(not hidden)
        if not hidden then
            if i > 1 then y = y + (item.before or 0) end
            item.frame:ClearAllPoints()
            item.frame:SetPoint("TOPLEFT", self.frame, "TOPLEFT", 0, -y)
            item.frame:SetWidth(width)
            local height = math.ceil(item:Layout(width))
            item.frame:SetHeight(height)
            y = y + height + item.gap
        end
    end
    self.height = max(1, y)
    self.frame:SetSize(width, self.height)
    if self.onHeight then self.onHeight(self.height) end
    return self.height
end

function Page:Refresh()
    if self.BeforeRefresh then self:BeforeRefresh() end
    for _, item in ipairs(self.items) do
        if item.Refresh then item:Refresh() end
    end
    self:Layout()
end

function Page:Section(title, help)
    local skin = self.skin
    local f = CreateFrame("Frame", nil, self.frame)
    local head = skin:Text(f, "eyebrow", "textMuted")
    head:SetPoint("TOPLEFT")
    head:SetText(title:upper())
    local body
    if help then
        body = skin:Text(f, "help", "textMuted")
        body:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -4)
        body:SetText(help)
    end
    return self:Add({
        frame = f, before = 14, gap = 8,
        Layout = function(_, width)
            head:SetWidth(width)
            local height = head:GetStringHeight()
            if body then
                body:SetWidth(width)
                height = height + 4 + body:GetStringHeight()
            end
            return height
        end,
    })
end

function Page:Text(text, token)
    local f = CreateFrame("Frame", nil, self.frame)
    local fs = self.skin:Text(f, "help", token or "textMuted")
    fs:SetPoint("TOPLEFT")
    return self:Add({
        frame = f, gap = 8, text = fs,
        Refresh = function() fs:SetText(type(text) == "function" and text() or text) end,
        Layout = function(_, width)
            fs:SetWidth(width)
            fs:SetText(type(text) == "function" and text() or text)
            return fs:GetStringHeight()
        end,
    })
end

-- The bordered row that holds one setting: words on the left, control on the right.
local function CreateCard(page, frameType, opts)
    local skin = page.skin
    local f = CreateFrame(frameType, nil, page.frame)
    f.box = skin:Box(f, 8, { fill = "surface", border = "border" })
    f.label = skin:Text(f, "label", "text")
    f.label:SetText(opts.label)
    if opts.help then
        f.help = skin:Text(f, "help", "textMuted")
        f.help:SetText(opts.help)
    end
    -- Places the words in textWidth and returns their height.
    function f.LayoutWords(_, textWidth, top)
        f.label:ClearAllPoints()
        f.label:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -(top or 10))
        f.label:SetWidth(textWidth)
        local height = f.label:GetStringHeight()
        if f.help then
            f.help:ClearAllPoints()
            f.help:SetPoint("TOPLEFT", f.label, "BOTTOMLEFT", 0, -3)
            f.help:SetWidth(textWidth)
            height = height + 3 + f.help:GetStringHeight()
        end
        return height
    end
    -- Same, centred against a control of the given height. Returns the row's height.
    function f.CenterWords(_, textWidth, controlHeight)
        local words = f:LayoutWords(textWidth)
        local height = math.ceil(max(words, controlHeight)) + 20
        f:LayoutWords(textWidth, floor((height - words) / 2))
        return height
    end
    function f.SetUsable(_, usable)
        f.usable = usable
        f.label:SetToken(usable and "text" or "textMuted")
        if f.control then f.control:SetAlpha(usable and 1 or 0.45) end
    end
    f.usable = true
    return f
end

-- opts: label, help, get, set, disabled
function Page:Switch(opts)
    local page = self
    local f = CreateCard(self, "Button", opts)
    local switch = self.skin:CreateSwitch(f)
    f.control = switch
    switch:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
    f:SetScript("OnClick", function()
        if not f.usable then return end
        local on = not opts.get()
        opts.set(on)
        Click(on)
        page:Refresh()
    end)
    f:SetScript("OnEnter", function() if f.usable then f.box:Set({ border = "control" }) end end)
    f:SetScript("OnLeave", function() f.box:Set({ border = "border" }) end)
    return self:Add({
        frame = f, switch = switch, opts = opts,
        Refresh = function()
            switch:SetOn(opts.get())
            f:SetUsable(not (opts.disabled and opts.disabled()))
        end,
        Layout = function(_, width)
            local wordWidth = max(28, switch.word:GetUnboundedStringWidth())
            return f:CenterWords(width - PAD * 3 - 44 - 8 - wordWidth, 24)
        end,
    })
end

-- opts: label, help, min, max, step, format, get, set, input (type a value), suffix
function Page:Slider(opts)
    local skin = self.skin
    local f = CreateCard(self, "Frame", { label = opts.label })
    local slider, value, suffix
    local function Show(v)
        if opts.input then value:SetText(tostring(v)) else value:SetText(opts.format(v)) end
    end
    if opts.input then
        value = skin:CreateInput(f, {
            name = opts.inputName, width = 52, numeric = true, maxLetters = #tostring(opts.max), justify = "CENTER",
            get = opts.get,
            onCommit = function(text, box)
                local v = tonumber(text)
                if v then
                    v = max(opts.min, min(opts.max, floor(v + 0.5)))
                    opts.set(v)
                    if opts.onTyped then opts.onTyped(v) end
                end
                box:Sync()
                slider:Sync()
            end,
        })
        suffix = skin:Text(f, "help", "textMuted")
        suffix:SetText(opts.suffix or "")
        suffix:SetPoint("RIGHT", f, "TOPRIGHT", -PAD, -23)
        value:SetPoint("RIGHT", suffix, "LEFT", -6, 0)
    else
        value = skin:Text(f, "mono", "accent", "RIGHT")
        value:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -11)
    end
    slider = skin:CreateSlider(f, {
        name = opts.name, min = opts.min, max = opts.max, step = opts.step, get = opts.get,
        set = function(v)
            opts.set(v)
            Show(v)
        end,
    })
    f.control = slider
    local help
    if opts.help then
        help = skin:Text(f, "help", "textMuted")
        help:SetText(opts.help)
    end
    return self:Add({
        frame = f, slider = slider, value = value, opts = opts,
        Refresh = function()
            slider:Sync()
            Show(opts.get())
        end,
        Layout = function(_, width)
            local valueWidth = opts.input and (value:GetWidth() + 6 + suffix:GetUnboundedStringWidth()) or value:GetUnboundedStringWidth()
            local height = f:LayoutWords(width - PAD * 3 - valueWidth)
            if opts.input then height = max(height, value:GetHeight()) end
            slider:ClearAllPoints()
            slider:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -(10 + height + 6))
            slider:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
            height = 10 + height + 6 + 20
            if help then
                help:ClearAllPoints()
                help:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -(height + 4))
                help:SetWidth(width - PAD * 2)
                height = height + 4 + help:GetStringHeight()
            end
            return height + 10
        end,
    })
end

-- Any ready-made control on the right of a labelled row, or under the words when the
-- row is too narrow for both.
-- opts: label, help, controls (list of functions that make one, right to left)
function Page:Control(opts)
    local f = CreateCard(self, "Frame", opts)
    local controls = {}
    for i, make in ipairs(opts.controls) do controls[i] = make(f) end
    return self:Add({
        frame = f, controls = controls, opts = opts,
        Refresh = function()
            for _, c in ipairs(controls) do if c.Sync then c:Sync() end end
        end,
        Layout = function(_, width)
            local used, tall = 0, 0
            for _, c in ipairs(controls) do
                used = used + c:GetWidth() + 8
                tall = max(tall, c:GetHeight())
                c:ClearAllPoints()
            end
            if width - PAD * 2 - used >= min(120, f.label:GetUnboundedStringWidth()) then
                for i, c in ipairs(controls) do
                    if i == 1 then
                        c:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
                    else
                        c:SetPoint("RIGHT", controls[i - 1], "LEFT", -8, 0)
                    end
                end
                return f:CenterWords(width - PAD * 2 - used, tall)
            end
            local x, y = PAD, 10 + f:LayoutWords(width - PAD * 2) + 8
            for i = #controls, 1, -1 do
                local c = controls[i]
                if x > PAD and x + c:GetWidth() > width - PAD then x, y = PAD, y + tall + 8 end
                c:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
                x = x + c:GetWidth() + 8
            end
            return y + tall + 10
        end,
    })
end

-- A dropdown for one value out of a list.
-- opts: label, help, name, width, options { { value=, label= } }, get, set
function Page:Choice(opts)
    return self:Control({
        label = opts.label, help = opts.help,
        controls = { function(f)
            local dropdown
            dropdown = self.skin:CreateDropdown(f, {
                name = opts.name, width = opts.width,
                text = function()
                    local current = opts.get()
                    for _, o in ipairs(opts.options) do
                        if o.value == current then return o.label end
                    end
                    return opts.options[1].label
                end,
                menu = function(menu)
                    for _, o in ipairs(opts.options) do
                        menu:Radio(o.label,
                            function() return opts.get() == o.value end,
                            function() opts.set(o.value) dropdown:Sync() end)
                    end
                end,
            })
            return dropdown
        end },
    })
end

-- Buttons in a line, wrapping when the window is narrow.
function Page:Buttons(list)
    local f = CreateFrame("Frame", nil, self.frame)
    local buttons = {}
    for i, opts in ipairs(list) do buttons[i] = self.skin:CreateButton(f, opts) end
    return self:Add({
        frame = f, buttons = buttons, before = 4,
        Layout = function(_, width)
            local x, y, tall = 0, 0, 0
            for _, b in ipairs(buttons) do
                if x > 0 and x + b:GetWidth() > width then x, y = 0, y + tall + 8 end
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
                x = x + b:GetWidth() + 8
                tall = b:GetHeight()
            end
            return y + tall
        end,
    })
end

-- ------------------------------------------------------------
-- Theme picker
-- ------------------------------------------------------------
function Page:ThemePicker()
    local skin, page = self.skin, self
    self:Section("Theme")
    local f = CreateFrame("Frame", nil, self.frame)
    local cards = {}
    for i, choice in ipairs(Theme.order) do
        local c = CreateFrame("Button", nil, f)
        c.choice = choice
        c.box = skin:Box(c, 8, { fill = "surface", border = "control" })
        c.swatches = {}
        for n = 1, 4 do
            local ring = c:CreateTexture(nil, "ARTWORK", nil, 1)
            ring:SetTexture(WHITE)
            ring:SetSize(16, 16)
            ring:SetPoint("TOPLEFT", c, "TOPLEFT", 11 + (n - 1) * 20, -11)
            local chip = c:CreateTexture(nil, "ARTWORK", nil, 2)
            chip:SetTexture(WHITE)
            chip:SetPoint("TOPLEFT", ring, "TOPLEFT", 1, -1)
            chip:SetPoint("BOTTOMRIGHT", ring, "BOTTOMRIGHT", -1, 1)
            c.swatches[n] = { ring = ring, chip = chip }
        end
        c.title = skin:Text(c, "strong", "text")
        c.title:SetText(Theme.names[choice])
        c.title:SetWordWrap(false)
        c.note = skin:Text(c, "help", "textMuted")
        c.note:SetText(Theme.notes[choice])
        c.mark = skin:Text(c, "eyebrow", "accent")
        c.mark:SetText("Selected")
        c.tick = skin:Icon(c, "check", 10, "accent")
        c.tick:SetPoint("RIGHT", c.mark, "LEFT", -5, 0)
        c:SetScript("OnClick", function()
            Click()
            skin:SetChoice(choice)
        end)
        cards[i] = c
    end

    skin:OnPaint(function()
        for _, c in ipairs(cards) do
            local palette = Theme.palettes[c.choice] or Theme.palettes[Theme:Resolve("auto")]
            local swatches = { palette.bg, palette.surface, palette.accent, palette.text }
            for n, s in ipairs(c.swatches) do
                s.ring:SetVertexColor(skin:Color("control"))
                s.chip:SetVertexColor(swatches[n][1], swatches[n][2], swatches[n][3])
            end
            local selected = skin:Choice() == c.choice
            c.selected = selected
            c.box:Set({
                fill = selected and "surfaceHi" or "surface",
                border = selected and "focus" or "control",
                extra = selected and 1 or 0,
            })
            c.mark:SetShown(selected)
            c.tick:SetShown(selected)
        end
    end)

    local item = self:Add({
        frame = f, cards = cards, gap = 10,
        Layout = function(_, width)
            local least = 104 * max(1, Theme:TextScale() * 0.95)
            local columns = max(1, min(#cards, floor((width + 8) / (least + 8))))
            local cardWidth = floor((width - (columns - 1) * 8) / columns)
            local inner, tallest = cardWidth - 18, 0
            for _, c in ipairs(cards) do
                c.title:ClearAllPoints()
                c.title:SetPoint("TOPLEFT", c, "TOPLEFT", 11, -36)
                c.title:SetWidth(inner)
                c.note:ClearAllPoints()
                c.note:SetPoint("TOPLEFT", c.title, "BOTTOMLEFT", 0, -3)
                c.note:SetWidth(inner)
                c.mark:ClearAllPoints()
                c.mark:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", 26, 11)
                tallest = max(tallest, 36 + c.title:GetStringHeight() + 3 + c.note:GetStringHeight()
                    + 8 + c.mark:GetStringHeight() + 11)
            end
            for i, c in ipairs(cards) do
                local column, row = (i - 1) % columns, floor((i - 1) / columns)
                c:ClearAllPoints()
                c:SetPoint("TOPLEFT", f, "TOPLEFT", column * (cardWidth + 8), -row * (tallest + 8))
                c:SetSize(cardWidth, tallest)
            end
            local rows = floor((#cards - 1) / columns) + 1
            return rows * tallest + (rows - 1) * 8
        end,
    })

    self:Text(function() return Theme:Explain(skin:Choice()) end)

    local function OthersDiffer()
        for _, other in ipairs(Theme.skins) do
            if other ~= skin and other:Choice() ~= skin:Choice() then return true end
        end
        return false
    end
    local share = self:Buttons({ {
        text = "Use in all Icehunter addons",
        onClick = function()
            local choice = skin:Choice()
            for _, other in ipairs(Theme.skins) do
                if other ~= skin then other:SetChoice(choice) end
            end
            page:Refresh()
        end,
    } })
    share.hidden = function() return not OthersDiffer() end
    share.gap = 10
    -- The button above depends on the other addons' themes too.
    for _, any in ipairs(Theme.skins) do
        any:OnChange(function() if page.frame:IsVisible() then page:Layout() end end)
    end
    return item
end

-- ============================================================
-- Windows
-- ============================================================

-- A scrolling area with a slim bar that only shows when there is more to see.
-- Anchor .scroll and .bar, call scroll:SetScrollChild, then :SetContentHeight.
function Skin:CreateScroll(parent)
    local list = {}
    local scroll = CreateFrame("ScrollFrame", nil, parent)
    local bar = CreateFrame("Slider", nil, parent)
    list.scroll, list.bar = scroll, bar
    bar:SetOrientation("VERTICAL")
    bar:SetWidth(8)
    local thumb = bar:CreateTexture(nil, "ARTWORK")
    thumb:SetTexture(WHITE)
    thumb:SetSize(6, 44)
    bar:SetThumbTexture(thumb)
    self:OnPaint(function(skin) thumb:SetVertexColor(skin:Color("control")) end)
    bar:SetMinMaxValues(0, 0)
    bar:SetValueStep(1)
    bar:SetValue(0)
    bar:SetScript("OnValueChanged", function(_, value) scroll:SetVerticalScroll(value) end)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(_, delta)
        local _, most = bar:GetMinMaxValues()
        bar:SetValue(max(0, min(most, bar:GetValue() - delta * 48)))
    end)

    function list.SetContentHeight(_, height)
        local over = max(0, height - scroll:GetHeight())
        bar:SetMinMaxValues(0, over)
        bar:SetShown(over > 0)
        if bar:GetValue() > over then bar:SetValue(over) end
        scroll:SetVerticalScroll(min(bar:GetValue(), over))
    end
    return list
end

-- A movable themed window with a title bar.
-- opts: name, title, eyebrow, version, width, height, minWidth, minHeight,
--       strata, alpha (function), onMoved (function), escape (Escape closes it)
function Skin:CreatePanel(opts)
    local skin = self
    local w = CreateFrame("Frame", opts.name, UIParent)
    w:SetSize(opts.width, opts.height)
    w:SetPoint("CENTER")
    w:SetFrameStrata(opts.strata or "HIGH")
    w:SetToplevel(true)
    w:SetClampedToScreen(true)
    w:SetMovable(true)
    w:EnableMouse(true)
    w:RegisterForDrag("LeftButton")
    w:SetScript("OnDragStart", w.StartMoving)
    w:SetScript("OnDragStop", function()
        w:StopMovingOrSizing()
        if opts.onMoved then opts.onMoved(w) end
    end)
    w:Hide()
    if opts.escape then tinsert(UISpecialFrames, opts.name) end   -- Escape closes it

    w.box = self:Box(w, 10, { fill = "surface", border = "border", alpha = opts.alpha and opts.alpha() })

    w.eyebrow = self:Text(w, "eyebrow", "textMuted")
    w.eyebrow:SetText((opts.eyebrow or "Options"):upper())
    w.eyebrow:SetPoint("TOPLEFT", w, "TOPLEFT", 20, -13)
    w.title = self:Text(w, "display", "text")
    w.title:SetText(opts.title)
    w.title:SetPoint("TOPLEFT", w.eyebrow, "BOTTOMLEFT", 0, -3)
    w.title:SetWordWrap(false)

    w.close = self:CreateButton(w, {
        icon = "cross", height = 30, tooltip = "Close",
        onClick = function() w:Hide() end,
    })
    w.close:SetPoint("TOPRIGHT", w, "TOPRIGHT", -16, -16)

    if opts.version then
        local tag = CreateFrame("Frame", nil, w)
        self:Box(tag, 6, { fill = false, border = "control" })
        tag.text = self:Text(tag, "mono", "textMuted", "CENTER")
        tag.text:SetPoint("CENTER")
        tag.text:SetText(opts.version)
        tag:SetPoint("LEFT", w.title, "RIGHT", 12, 0)
        w.version = tag
    end

    w.headLine = self:Fill(w, "border", "BORDER", 2)

    function w.LayoutHead()
        local height = 13 + w.eyebrow:GetStringHeight() + 3 + w.title:GetStringHeight() + 12
        height = max(62, floor(height + 0.5))
        w.headHeight = height
        w.headLine:ClearAllPoints()
        w.headLine:SetPoint("TOPLEFT", w, "TOPLEFT", 1, -height)
        w.headLine:SetPoint("TOPRIGHT", w, "TOPRIGHT", -1, -height)
        w.headLine:SetHeight(Theme.Pixels(w, skin.edge))
        if w.version then
            w.version:SetSize(w.version.text:GetUnboundedStringWidth() + 16, w.version.text:GetStringHeight() + 8)
        end
        -- Very large text in a small window: cut the title short of the close button.
        local room = w:GetWidth() - 20 - 58 - (w.version and w.version:GetWidth() + 12 or 0)
        w.title:SetWidth(max(20, min(w.title:GetUnboundedStringWidth() + 1, room)))
        return height
    end

    if opts.minWidth then
        w:SetResizable(true)
        w:SetResizeBounds(opts.minWidth, opts.minHeight)
        local grip = CreateFrame("Button", nil, w)
        grip:SetSize(18, 18)
        grip:SetPoint("BOTTOMRIGHT", w, "BOTTOMRIGHT", -3, 3)
        grip:SetFrameLevel(w:GetFrameLevel() + 20)
        self:Icon(grip, "grip", 14, "control"):SetPoint("CENTER")
        grip:SetScript("OnMouseDown", function() w:StartSizing("BOTTOMRIGHT") end)
        grip:SetScript("OnMouseUp", function()
            w:StopMovingOrSizing()
            if opts.onMoved then opts.onMoved(w) end
        end)
        w.grip = grip
    end

    function w.SetPanelAlpha(_, alpha) w.box:Set({ alpha = alpha }) end
    return w
end

-- The addon's version for the title bar. Nil in a checkout the packager hasn't stamped.
local function VersionOf(addon)
    local version = addon and C_AddOns.GetAddOnMetadata(addon, "Version")
    if not version or version == "" or version:find("@", 1, true) then return nil end
    return "v" .. version:gsub("^v", "")
end

-- A full options window: title bar, page list, scrolling page and footer.
-- Extra opts: addon (folder name, for the version), hint, buttons (footer),
--             pages { { title=, build=function(page) } }
function Skin:CreateWindow(opts)
    local skin = self
    opts.escape = true
    opts.strata = opts.strata or "DIALOG"
    opts.version = opts.version or VersionOf(opts.addon)
    local w = self:CreatePanel(opts)
    w.pages, w.nav = {}, {}

    w.inUse = self:Text(w, "help", "textMuted", "RIGHT")
    w.inUse:SetPoint("RIGHT", w.close, "LEFT", -14, 0)
    w.inUse:SetWordWrap(false)

    local ground = self:Fill(w, "bg", "BACKGROUND", 3)
    ground.fillAlpha = opts.alpha and opts.alpha() or 1
    local sideLine = self:Fill(w, "border", "BORDER", 2)
    local footLine = self:Fill(w, "border", "BORDER", 2)

    local list = self:CreateScroll(w)
    local scroll, bar = list.scroll, list.bar
    w.scroll, w.bar = scroll, bar

    w.hint = self:Text(w, "help", "textMuted")
    w.hint:SetText(opts.hint or "")
    w.buttons = {}
    for i, b in ipairs(opts.buttons or {}) do w.buttons[i] = self:CreateButton(w, b) end
    w.buttons[#w.buttons + 1] = self:CreateButton(w, {
        text = "Done", kind = "primary", onClick = function() w:Hide() end,
    })

    for i, def in ipairs(opts.pages) do
        local n = CreateFrame("Button", nil, w)
        n.box = self:Box(n, 8, { fill = false, border = false })
        n.label = self:Text(n, "label", "text")
        n.label:SetPoint("LEFT", n, "LEFT", 12, 0)
        n.label:SetText(def.title)
        n:SetScript("OnClick", function() Click() w:Select(i) end)
        n:SetScript("OnEnter", function() if w.current ~= i then n.box:Set({ fill = "surfaceHi" }) end end)
        n:SetScript("OnLeave", function() if w.current ~= i then n.box:Set({ fill = false }) end end)
        w.nav[i] = n
    end

    function w.UpdateScroll()
        local page = w.pages[w.current]
        if page then list:SetContentHeight((page.height or 0) + 32) end
    end

    function w.Layout()
        local head = w.LayoutHead()
        w.inUse:SetText("Theme in use: " .. skin:Wrap("text", Theme.names[skin.key])
            .. (skin:Choice() == "auto" and " (Auto)" or ""))
        local taken = 20 + w.title:GetWidth() + (w.version and w.version:GetWidth() + 12 or 0) + 12 + 14 + 46
        w.inUse:SetShown(taken + w.inUse:GetUnboundedStringWidth() <= w:GetWidth())

        local widest = 0
        for _, n in ipairs(w.nav) do widest = max(widest, n.label:GetUnboundedStringWidth()) end
        local side = floor(max(150, widest + 24 + 24))
        local navHeight = max(36, Theme:FontSize("label") + 20)
        for i, n in ipairs(w.nav) do
            n:ClearAllPoints()
            n:SetPoint("TOPLEFT", w, "TOPLEFT", 12, -(head + 14 + (i - 1) * (navHeight + 4)))
            n:SetSize(side - 24, navHeight)
        end

        local foot = 0
        local x = 20
        for i = #w.buttons, 1, -1 do
            local b = w.buttons[i]
            b:ClearAllPoints()
            foot = max(foot, b:GetHeight() + 24)
            b:SetPoint("RIGHT", w, "BOTTOMRIGHT", -x, foot / 2)
            x = x + b:GetWidth() + 8
        end
        w.hint:ClearAllPoints()
        w.hint:SetPoint("LEFT", w, "BOTTOMLEFT", 20, foot / 2)
        w.hint:SetWidth(max(40, w:GetWidth() - x - 32))

        local line = Theme.Pixels(w, skin.edge)
        ground:ClearAllPoints()
        ground:SetPoint("TOPLEFT", w, "TOPLEFT", side, -head)
        ground:SetPoint("BOTTOMRIGHT", w, "BOTTOMRIGHT", -line, foot)
        sideLine:ClearAllPoints()
        sideLine:SetPoint("TOPLEFT", w, "TOPLEFT", side, -head)
        sideLine:SetPoint("BOTTOMLEFT", w, "BOTTOMLEFT", side, foot)
        sideLine:SetWidth(line)
        footLine:ClearAllPoints()
        footLine:SetPoint("BOTTOMLEFT", w, "BOTTOMLEFT", 1, foot)
        footLine:SetPoint("BOTTOMRIGHT", w, "BOTTOMRIGHT", -1, foot)
        footLine:SetHeight(line)

        local viewWidth, viewHeight = w:GetWidth() - side - line, w:GetHeight() - head - foot
        scroll:ClearAllPoints()
        scroll:SetPoint("TOPLEFT", w, "TOPLEFT", side + line, -(head + line))
        scroll:SetSize(max(10, viewWidth), max(10, viewHeight - line * 2))
        bar:ClearAllPoints()
        bar:SetPoint("TOPRIGHT", w, "TOPRIGHT", -6, -(head + 8))
        bar:SetHeight(max(10, viewHeight - 16))

        local page = w.pages[w.current]
        if page then
            page.holder:SetSize(max(10, viewWidth), 10)
            page.frame:ClearAllPoints()
            page.frame:SetPoint("TOPLEFT", page.holder, "TOPLEFT", 20, -16)
            page:Layout(viewWidth - 44)
        end
    end

    function w.Select(_, index)
        local page = w.pages[index]
        if not page then
            local holder = CreateFrame("Frame", nil, scroll)
            page = skin:CreatePage(holder)
            page.holder = holder
            page.onHeight = function(height)
                holder:SetHeight(height + 32)
                if w.pages[w.current] == page then w.UpdateScroll() end
            end
            w.pages[index] = page
            opts.pages[index].build(page)
        end
        for i, n in ipairs(w.nav) do
            local on = i == index
            n.box:Set({ fill = on and "surfaceHi", border = on and "accent" })
            n.label:SetToken(on and "accent" or "text")
        end
        if w.current and w.pages[w.current] then w.pages[w.current].holder:Hide() end
        w.current = index
        scroll:SetScrollChild(page.holder)
        page.holder:Show()
        bar:SetValue(0)
        w.Layout()
        page:Refresh()
    end

    function w.SelectByTitle(_, title)
        for i, def in ipairs(opts.pages) do
            if def.title == title then w:Select(i) end
        end
    end

    -- Re-reads every setting on the open page.
    function w.Refresh()
        if w.pages[w.current] then w.pages[w.current]:Refresh() end
    end

    local setAlpha = w.SetPanelAlpha
    function w.SetPanelAlpha(_, alpha)
        setAlpha(w, alpha)
        ground.fillAlpha = alpha
        local r, g, b = skin:Color("bg")
        ground:SetVertexColor(r, g, b, alpha)
    end

    w:SetScript("OnShow", function()
        if not w.current then w:Select(1) else w.Layout() w.Refresh() end
    end)
    w:SetScript("OnSizeChanged", function() if w.current then w.Layout() end end)
    self:OnChange(function() if w.current then w.Layout() w.Refresh() end end)
    return w
end
