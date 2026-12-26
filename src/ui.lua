-- UI: Glassy/jelly pastel theme — frosted panels, rounded shapes, springy controls.
-- Tabs/sections carry a sea tag so Sea-2/Sea-3-only features stay hidden in other seas.
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")

local UI = {}
UI.tabs = {}
UI._current = nil
UI._controls = {}
UI._searchQ = ""
UI._currentSea = "Sea1"
UI._seaHooks = {}

local function register(page, title, api)
    if page and title and api and api.Get and api.Set then
        UI._controls[page.Name .. "/" .. title] = { get = api.Get, set = api.Set }
    end
end

-- tag can list several seas ("Sea2,Sea3"); no tag = shown in every sea.
local function seaMatches(tag, sea)
    if not tag or tag == "" then return true end
    return tag == sea or (tag:find(sea, 1, true) ~= nil)
end

local C = {
    bg       = Color3.fromRGB(245, 240, 255),
    bg2      = Color3.fromRGB(228, 219, 255),
    side     = Color3.fromRGB(255, 255, 255),
    panel    = Color3.fromRGB(255, 255, 255),
    line     = Color3.fromRGB(186, 170, 240),
    accent   = Color3.fromRGB(124, 92, 255),
    accent2  = Color3.fromRGB(255, 122, 214),
    accent3  = Color3.fromRGB(102, 210, 255),
    glow     = Color3.fromRGB(168, 140, 255),
    text     = Color3.fromRGB(48, 38, 86),
    dim      = Color3.fromRGB(124, 112, 166),
    white    = Color3.fromRGB(255, 255, 255),
}
local TOGGLE_KEY = Enum.KeyCode.RightShift
local TOGGLE_ICON = "rbxthumb://type=Asset&id=137991933013870&w=420&h=420"
local TOGGLE_ICON_DIRECT = "rbxassetid://137991933013870"
local TAB_LABELS = {
    Info = "ข้อมูล", Farm = "ฟาร์ม", ["Farm 2"] = "ฟาร์ม 2", ["Farm 3"] = "ฟาร์ม 3",
    PVP = "ต่อสู้ (PVP)", Teleport = "วาร์ป", Sea = "เดินทางข้ามทะเล", Fruit = "ผลไม้",
    Shop = "ร้านค้า", ["Shop 2"] = "ร้านค้า 2", ["Shop 3"] = "ร้านค้า 3",
    ["Raids/Events"] = "เรด / อีเวนต์", Extras = "พิเศษ", Player = "ผู้เล่น",
    Config = "ตั้งค่า", Logs = "บันทึก",
}

local function new(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    o.Parent = parent
    return o
end
local function corner(o, r) new("UICorner", { CornerRadius = UDim.new(0, r or 14) }, o) end
local function stroke(o, color, thickness, transparency)
    return new("UIStroke", {
        Color = color or C.white,
        Thickness = thickness or 1.5,
        Transparency = transparency or 0.3,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, o)
end
local function grad(o, colors, rotation)
    local kps = {}
    local n = #colors
    for i, c in ipairs(colors) do
        kps[#kps + 1] = ColorSequenceKeypoint.new(n > 1 and (i - 1) / (n - 1) or 0, c)
    end
    return new("UIGradient", { Color = ColorSequence.new(kps), Rotation = rotation or 90 }, o)
end
local function sheen(o, radius)
    local f = new("Frame", {
        Name = "Sheen", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.white,
        BackgroundTransparency = 0, BorderSizePixel = 0, ZIndex = 0,
    }, o)
    corner(f, radius or 20)
    new("UIGradient", {
        Rotation = 90,
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.55),
            NumberSequenceKeypoint.new(0.45, 0.9),
            NumberSequenceKeypoint.new(1, 1),
        }),
    }, f)
    return f
end

-- Jelly spring helpers: UIScale bounce on hover/press.
local function scaleOf(o)
    local s = o:FindFirstChildOfClass("UIScale")
    if not s then s = new("UIScale", { Scale = 1 }, o) end
    return s
end
local function tweenScale(o, to, dur, style)
    local s = scaleOf(o)
    TweenService:Create(s, TweenInfo.new(dur or 0.18, style or Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = to }):Play()
end
local function jelly(target, trigger, hover)
    trigger = trigger or target
    hover = hover or 1.015
    trigger.MouseEnter:Connect(function() tweenScale(target, hover, 0.18, Enum.EasingStyle.Back) end)
    trigger.MouseLeave:Connect(function() tweenScale(target, 1, 0.18, Enum.EasingStyle.Back) end)
    trigger.MouseButton1Down:Connect(function() tweenScale(target, 0.96, 0.07, Enum.EasingStyle.Quad) end)
    trigger.MouseButton1Up:Connect(function() tweenScale(target, hover, 0.24, Enum.EasingStyle.Back) end)
end

function UI.build(Core)
    local host = (gethui and gethui()) or game:GetService("CoreGui")
    local gui = new("ScreenGui", {
        Name = "Sollene", ResetOnSpawn = false, IgnoreGuiInset = true,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    }, host)
    UI.gui, UI._core = gui, Core
    local quickGui = new("ScreenGui", {
        Name = "SolleneToggle", ResetOnSpawn = false, IgnoreGuiInset = true,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    }, host)

    -- Frosted-glass backdrop: blur the 3D scene behind the translucent panels.
    local blur
    if UI._blur then pcall(function() UI._blur:Destroy() end) end
    local ok, b = pcall(function()
        return new("BlurEffect", { Name = "SolleneGlassBlur", Size = 12 }, Lighting)
    end)
    if ok then blur = b; UI._blur = blur end

    Core.onCleanup(function()
        gui:Destroy()
        quickGui:Destroy()
        if blur then pcall(function() blur:Destroy() end) end
    end)

    local quickToggle = new("ImageButton", {
        Name = "OpenCloseIcon", Image = TOGGLE_ICON, ImageColor3 = C.accent, AutoButtonColor = false,
        BackgroundColor3 = C.white, BackgroundTransparency = 0.12, BorderSizePixel = 0,
        AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -18, 1, -18),
        Size = UDim2.fromOffset(46, 46), ScaleType = Enum.ScaleType.Fit,
    }, quickGui)
    corner(quickToggle, 16)
    stroke(quickToggle, C.glow, 2, 0.3)
    sheen(quickToggle, 16)
    jelly(quickToggle, quickToggle, 1.08)
    local qDragging, qMoved, qStart, qPos = false, false, nil, nil
    Core.track(quickToggle.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            qDragging, qMoved, qStart, qPos = true, false, i.Position, quickToggle.Position
        end
    end))
    Core.track(UIS.InputChanged:Connect(function(i)
        if qDragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - qStart
            if d.Magnitude > 4 then qMoved = true end
            quickToggle.Position = UDim2.new(qPos.X.Scale, qPos.X.Offset + d.X, qPos.Y.Scale, qPos.Y.Offset + d.Y)
        end
    end))
    Core.track(UIS.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then qDragging = false end
    end))
    quickToggle.MouseButton1Click:Connect(function()
        if not qMoved then gui.Enabled = not gui.Enabled end
        qMoved = false
    end)

    local halo = new("Frame", {
        Name = "GlassGlow", Size = UDim2.fromOffset(650, 440),
        Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 0,
    }, gui)
    corner(halo, 32)
    stroke(halo, C.glow, 10, 0.74)

    local root = new("Frame", {
        Name = "Root", Size = UDim2.fromOffset(640, 430),
        Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundColor3 = C.bg, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 2,
    }, gui)
    corner(root, 26)
    stroke(root, C.white, 2.4, 0.25)

    local backdrop = new("Frame", {
        Name = "Backdrop", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.bg,
        BackgroundTransparency = 0.1, BorderSizePixel = 0, ZIndex = 0,
    }, root)
    corner(backdrop, 26)
    grad(backdrop, { Color3.fromRGB(253, 248, 255), Color3.fromRGB(230, 219, 255), Color3.fromRGB(255, 226, 247) }, 125)
    local gloss = new("Frame", {
        Name = "Gloss", Size = UDim2.new(1, -8, 0, 120), Position = UDim2.fromOffset(4, 4),
        BackgroundColor3 = C.white, BackgroundTransparency = 0, BorderSizePixel = 0, ZIndex = 0,
    }, root)
    corner(gloss, 24)
    new("UIGradient", {
        Rotation = 90,
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.5),
            NumberSequenceKeypoint.new(0.55, 0.88),
            NumberSequenceKeypoint.new(1, 1),
        }),
    }, gloss)
    local blob1 = new("Frame", {
        Size = UDim2.fromOffset(140, 140), Position = UDim2.fromOffset(440, 280),
        BackgroundColor3 = C.accent3, BackgroundTransparency = 0.78, BorderSizePixel = 0, ZIndex = 0,
    }, root)
    corner(blob1, 70)
    local blob2 = new("Frame", {
        Size = UDim2.fromOffset(90, 90), Position = UDim2.fromOffset(25, 330),
        BackgroundColor3 = C.accent2, BackgroundTransparency = 0.82, BorderSizePixel = 0, ZIndex = 0,
    }, root)
    corner(blob2, 45)

    local header = new("Frame", { Name = "Header", Size = UDim2.new(1, 0, 0, 56), BackgroundTransparency = 1 }, root)
    local hline = new("Frame", {
        Name = "HeaderLine", BackgroundColor3 = C.white, BackgroundTransparency = 0.25, BorderSizePixel = 0,
        Size = UDim2.new(1, -36, 0, 1), Position = UDim2.new(0, 18, 1, -1),
    }, header)
    grad(hline, { Color3.fromRGB(255, 255, 255), C.glow, Color3.fromRGB(255, 255, 255) }, 0)
    local logoWrap = new("Frame", {
        Name = "Logo", BackgroundColor3 = C.accent, BackgroundTransparency = 0.06, BorderSizePixel = 0,
        Size = UDim2.fromOffset(36, 36), Position = UDim2.fromOffset(14, 10),
    }, header)
    corner(logoWrap, 13)
    stroke(logoWrap, C.white, 1.6, 0.2)
    local logoGloss = new("Frame", {
        Size = UDim2.new(1, -4, 0, 14), Position = UDim2.fromOffset(2, 2),
        BackgroundColor3 = C.white, BackgroundTransparency = 0, BorderSizePixel = 0, ZIndex = 1,
    }, logoWrap)
    corner(logoGloss, 10)
    new("UIGradient", {
        Rotation = 90,
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.65),
            NumberSequenceKeypoint.new(1, 1),
        }),
    }, logoGloss)
    new("ImageLabel", {
        Name = "LogoImage", Image = TOGGLE_ICON, ImageColor3 = C.white,
        BackgroundTransparency = 1, Size = UDim2.fromScale(0.78, 0.78),
        Position = UDim2.fromScale(0.11, 0.11), ScaleType = Enum.ScaleType.Fit, ZIndex = 2,
    }, logoWrap)
    new("ImageLabel", {
        Name = "LogoImageDirect", Image = TOGGLE_ICON_DIRECT, ImageColor3 = C.white,
        BackgroundTransparency = 1, Size = UDim2.fromScale(0.78, 0.78),
        Position = UDim2.fromScale(0.11, 0.11), ScaleType = Enum.ScaleType.Fit, ZIndex = 2,
    }, logoWrap)
    local titleLbl = new("TextLabel", {
        Text = "Sollene", Font = Enum.Font.GothamBlack, TextSize = 19, TextColor3 = C.accent,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Size = UDim2.new(1, -160, 0, 22), Position = UDim2.fromOffset(60, 9),
    }, header)
    grad(titleLbl, { C.accent, C.accent2, C.accent3 }, 40)
    new("TextLabel", {
        Text = "คนไทย  •  Create By DKHUB", Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = C.dim,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Size = UDim2.new(1, -160, 0, 16), Position = UDim2.fromOffset(60, 32),
    }, header)

    local toggleIcon = new("ImageButton", {
        Name = "ToggleIcon", Image = TOGGLE_ICON, ImageColor3 = C.accent, AutoButtonColor = false,
        BackgroundColor3 = C.white, BackgroundTransparency = 0.2, BorderSizePixel = 0,
        Size = UDim2.fromOffset(30, 30), Position = UDim2.new(1, -132, 0, 13),
        ScaleType = Enum.ScaleType.Fit,
    }, header)
    corner(toggleIcon, 11)
    stroke(toggleIcon, C.white, 1.4, 0.15)
    jelly(toggleIcon, toggleIcon, 1.12)
    toggleIcon.MouseButton1Click:Connect(function() gui.Enabled = not gui.Enabled end)

    local function dot(color, x)
        local d = new("TextButton", {
            Text = "", AutoButtonColor = false, BackgroundColor3 = color, BorderSizePixel = 0,
            Size = UDim2.fromOffset(14, 14), Position = UDim2.new(1, x, 0, 21),
        }, header)
        corner(d, 7)
        stroke(d, C.white, 1.2, 0.2)
        jelly(d, d, 1.18)
        return d
    end
    local green = dot(Color3.fromRGB(140, 236, 190), -72)
    local minBtn = dot(Color3.fromRGB(255, 220, 140), -50)
    local closeBtn = dot(Color3.fromRGB(255, 150, 175), -28)

    local side = new("Frame", {
        Name = "Side", Size = UDim2.new(0, 166, 1, -72), Position = UDim2.fromOffset(10, 60),
        BackgroundColor3 = C.white, BackgroundTransparency = 0.42, BorderSizePixel = 0,
    }, root)
    corner(side, 20)
    stroke(side, C.white, 1.5, 0.2)
    local searchWrap = new("Frame", {
        BackgroundColor3 = C.white, BackgroundTransparency = 0.28, BorderSizePixel = 0,
        Size = UDim2.new(1, -16, 0, 32), Position = UDim2.fromOffset(8, 8),
    }, side)
    corner(searchWrap, 16)
    stroke(searchWrap, C.line, 1.2, 0.5)
    local search = new("TextBox", {
        PlaceholderText = "Search...", Text = "", ClearTextOnFocus = false,
        Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = C.text, PlaceholderColor3 = C.dim,
        BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left,
        Size = UDim2.new(1, -24, 1, 0), Position = UDim2.fromOffset(12, 0),
    }, searchWrap)
    local tabList = new("ScrollingFrame", {
        BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3,
        ScrollBarImageColor3 = C.glow, ScrollBarImageTransparency = 0.35,
        Size = UDim2.new(1, 0, 1, -48), Position = UDim2.fromOffset(0, 48),
        CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, side)
    new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, tabList)
    new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 4) }, tabList)
    UI._tabList = tabList

    local content = new("Frame", {
        Name = "Content", Size = UDim2.new(1, -192, 1, -72), Position = UDim2.fromOffset(184, 60),
        BackgroundTransparency = 1,
    }, root)
    UI._pages = content

    search:GetPropertyChangedSignal("Text"):Connect(function()
        UI._searchQ = search.Text:lower()
        UI.refreshTabs()
    end)

    local dragging, ds, sp
    Core.track(header.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging, ds, sp = true, i.Position, root.Position
        end
    end))
    Core.track(UIS.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - ds
            root.Position = UDim2.new(sp.X.Scale, sp.X.Offset + d.X, sp.Y.Scale, sp.Y.Offset + d.Y)
            halo.Position = root.Position
        end
    end))
    Core.track(UIS.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = false end
    end))

    local minimized = false
    Core.track(minBtn.MouseButton1Click:Connect(function()
        minimized = not minimized
        side.Visible, content.Visible = not minimized, not minimized
        root.Size = minimized and UDim2.new(0, 640, 0, 56) or UDim2.fromOffset(640, 430)
        halo.Size = minimized and UDim2.new(0, 650, 0, 66) or UDim2.fromOffset(650, 440)
    end))
    Core.track(closeBtn.MouseButton1Click:Connect(function() Core.unload() end))
    Core.track(UIS.InputBegan:Connect(function(i, gpe)
        if not gpe and i.KeyCode == TOGGLE_KEY then gui.Enabled = not gui.Enabled end
    end))

    -- Illustration-only key gate: shown when the script runs, submit opens the menu.
    gui.Enabled, quickGui.Enabled = false, false
    local keyGui = new("ScreenGui", {
        Name = "SolleneKey", ResetOnSpawn = false, IgnoreGuiInset = true,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    }, host)
    UI._keyGui = keyGui
    Core.onCleanup(function() keyGui:Destroy() end)

    local keyHalo = new("Frame", {
        Size = UDim2.fromOffset(378, 228), Position = UDim2.fromScale(0.5, 0.5),
        AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 0,
    }, keyGui)
    corner(keyHalo, 30)
    stroke(keyHalo, C.glow, 10, 0.74)

    local keyCard = new("Frame", {
        Name = "KeyCard", Size = UDim2.fromOffset(368, 218), Position = UDim2.fromScale(0.5, 0.5),
        AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = C.bg, BackgroundTransparency = 1,
        BorderSizePixel = 0, ZIndex = 1,
    }, keyGui)
    corner(keyCard, 24)
    stroke(keyCard, C.white, 2.2, 0.25)
    local kback = new("Frame", {
        Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.bg, BackgroundTransparency = 0.08,
        BorderSizePixel = 0, ZIndex = 0,
    }, keyCard)
    corner(kback, 24)
    grad(kback, { Color3.fromRGB(253, 248, 255), Color3.fromRGB(230, 219, 255), Color3.fromRGB(255, 226, 247) }, 125)
    local kgloss = new("Frame", {
        Size = UDim2.new(1, -8, 0, 84), Position = UDim2.fromOffset(4, 4),
        BackgroundColor3 = C.white, BackgroundTransparency = 0, BorderSizePixel = 0, ZIndex = 0,
    }, keyCard)
    corner(kgloss, 22)
    new("UIGradient", {
        Rotation = 90,
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.5),
            NumberSequenceKeypoint.new(0.55, 0.88),
            NumberSequenceKeypoint.new(1, 1),
        }),
    }, kgloss)

    local keyTitle = new("TextLabel", {
        Text = "Sollene", Font = Enum.Font.GothamBlack, TextSize = 22, TextColor3 = C.accent,
        TextXAlignment = Enum.TextXAlignment.Center, BackgroundTransparency = 1,
        Size = UDim2.new(1, -40, 0, 28), Position = UDim2.fromOffset(20, 18), ZIndex = 1,
    }, keyCard)
    grad(keyTitle, { C.accent, C.accent2, C.accent3 }, 35)
    new("TextLabel", {
        Text = "กรอกคีย์เพื่อปลดล็อกสคริปต์  •  Enter key (demo)", Font = Enum.Font.GothamBold,
        TextSize = 11, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Center,
        BackgroundTransparency = 1, Size = UDim2.new(1, -40, 0, 16), Position = UDim2.fromOffset(20, 48), ZIndex = 1,
    }, keyCard)

    local keyBox = new("TextBox", {
        PlaceholderText = "วางคีย์ที่นี่... / Enter key...", Text = "", ClearTextOnFocus = false,
        Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = C.text, PlaceholderColor3 = C.dim,
        BackgroundColor3 = C.white, BackgroundTransparency = 0.1, BorderSizePixel = 0,
        TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -48, 0, 38),
        Position = UDim2.fromOffset(24, 82), ZIndex = 1,
    }, keyCard)
    corner(keyBox, 19)
    stroke(keyBox, C.line, 1.4, 0.4)
    new("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) }, keyBox)

    local submit = new("TextButton", {
        Text = "ปลดล็อก  •  Submit", Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = C.white,
        AutoButtonColor = false, BackgroundColor3 = C.accent, BackgroundTransparency = 0.04,
        BorderSizePixel = 0, Size = UDim2.new(1, -48, 0, 42), Position = UDim2.fromOffset(24, 138), ZIndex = 1,
    }, keyCard)
    corner(submit, 21)
    stroke(submit, C.white, 1.6, 0.2)
    local submitGloss = new("Frame", {
        Size = UDim2.new(1, -8, 0, 16), Position = UDim2.fromOffset(4, 4),
        BackgroundColor3 = C.white, BackgroundTransparency = 0, BorderSizePixel = 0, ZIndex = 0,
    }, submit)
    corner(submitGloss, 14)
    new("UIGradient", {
        Rotation = 90,
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.68),
            NumberSequenceKeypoint.new(1, 1),
        }),
    }, submitGloss)
    jelly(submit, submit, 1.035)

    local unlocked = false
    local function unlock()
        if unlocked then return end
        unlocked = true
        keyGui.Enabled = false
        gui.Enabled, quickGui.Enabled = true, true
        local s = scaleOf(root)
        s.Scale = 0.92
        TweenService:Create(s, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
        Core.info("key gate: unlocked (illustration only)")
    end
    submit.MouseButton1Click:Connect(unlock)
    keyBox.FocusLost:Connect(function(enter) if enter then unlock() end end)
    local ks = scaleOf(keyCard)
    ks.Scale = 0.85
    TweenService:Create(ks, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()

    Core.info("UI built — toggle:", TOGGLE_KEY.Name)
    return UI
end

function UI.addTab(name, desc, sea)
    local btn = new("TextButton", {
        Name = name, Text = "", AutoButtonColor = false, BackgroundColor3 = C.white,
        BackgroundTransparency = 0.58, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 44),
        Visible = seaMatches(sea, UI._currentSea),
    }, UI._tabList)
    corner(btn, 14)
    stroke(btn, C.white, 1.2, 0.35)
    new("TextLabel", {
        Name = "Name", Text = TAB_LABELS[name] or name, Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Size = UDim2.new(1, -20, 0, 18), Position = UDim2.fromOffset(12, 4),
    }, btn)
    new("TextLabel", {
        Name = "Desc", Text = desc or "", Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = C.dim,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1, TextTruncate = Enum.TextTruncate.AtEnd,
        Size = UDim2.new(1, -20, 0, 14), Position = UDim2.fromOffset(12, 23),
    }, btn)
    jelly(btn, btn, 1.012)

    local page = new("ScrollingFrame", {
        Name = name, Visible = false, BackgroundTransparency = 1, BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 1, 0), CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 4,
        ScrollBarImageColor3 = C.glow, ScrollBarImageTransparency = 0.3,
    }, UI._pages)
    new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, page)
    new("UIPadding", { PaddingTop = UDim.new(0, 2), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 10) }, page)

    btn.MouseButton1Click:Connect(function() UI.select(name) end)
    UI.tabs[name] = { button = btn, page = page, sea = sea }
    if not UI._current then UI.select(name) end
    return page
end

function UI.page(name) local t = UI.tabs[name]; return t and t.page end

function UI.refreshTabs()
    local firstVisible
    for name, t in pairs(UI.tabs) do
        local seaOk = seaMatches(t.sea, UI._currentSea)
        local sOk = UI._searchQ == "" or (name:lower():find(UI._searchQ, 1, true) ~= nil)
        t.button.Visible = seaOk and sOk
        if seaOk and sOk then firstVisible = firstVisible or name end
    end
    local cur = UI.tabs[UI._current]
    if firstVisible and (not cur or not cur.button.Visible) then UI.select(firstVisible) end
end

function UI.onSea(fn)
    UI._seaHooks[#UI._seaHooks + 1] = fn
    pcall(fn, UI._currentSea)
end

function UI.setSea(sea)
    if sea and sea ~= UI._currentSea then
        UI._currentSea = sea
        UI.refreshTabs()
        for _, fn in ipairs(UI._seaHooks) do pcall(fn, sea) end
    end
end

function UI.select(name)
    for n, t in pairs(UI.tabs) do
        local on = (n == name)
        t.page.Visible = on
        local btn = t.button
        btn.BackgroundColor3 = on and C.accent or C.white
        btn.BackgroundTransparency = on and 0.04 or 0.58
        local nl = btn:FindFirstChild("Name")
        if nl then nl.TextColor3 = on and C.white or C.text end
        local dl = btn:FindFirstChild("Desc")
        if dl then dl.TextColor3 = on and Color3.fromRGB(242, 236, 255) or C.dim end
        local st = btn:FindFirstChildOfClass("UIStroke")
        if st then
            st.Color = on and C.accent2 or C.white
            st.Transparency = on and 0.12 or 0.35
        end
    end
    UI._current = name
end

local function rowBase(page, h, title, desc)
    local f = new("Frame", {
        BackgroundColor3 = C.white, BackgroundTransparency = 0.22, BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, h or 50),
    }, page)
    corner(f, 15)
    stroke(f, C.white, 1.3, 0.15)
    new("TextLabel", {
        Name = "Title", Text = title or "", Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Size = UDim2.new(1, -170, 0, 18), Position = UDim2.fromOffset(14, desc and 7 or 15),
    }, f)
    if desc then
        new("TextLabel", {
            Name = "Desc", Text = desc, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = C.dim,
            TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1, TextTruncate = Enum.TextTruncate.AtEnd,
            Size = UDim2.new(1, -170, 0, 15), Position = UDim2.fromOffset(14, 26),
        }, f)
    end
    return f
end

function UI.section(page, title)
    local f = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 30) }, page)
    local bar = new("Frame", {
        BackgroundColor3 = C.accent, BorderSizePixel = 0,
        Size = UDim2.fromOffset(4, 15), Position = UDim2.new(0, 4, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5),
    }, f)
    corner(bar, 2)
    grad(bar, { C.accent, C.accent2 }, 90)
    new("TextLabel", {
        Text = title, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = C.accent,
        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
        BackgroundTransparency = 1, Size = UDim2.new(1, -18, 1, 0), Position = UDim2.fromOffset(16, 0),
    }, f)
    return f
end

function UI.button(page, title, desc, cb)
    local f = rowBase(page, 50, title, desc)
    local arrow = new("TextLabel", {
        Text = "›", Font = Enum.Font.GothamBold, TextSize = 24, TextColor3 = C.accent,
        BackgroundTransparency = 1, Size = UDim2.fromOffset(26, 50), Position = UDim2.new(1, -34, 0, 0),
    }, f)
    local hit = new("TextButton", {
        Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 1, 0), ZIndex = 3,
    }, f)
    jelly(f, hit, 1.012)
    hit.MouseEnter:Connect(function() f.BackgroundTransparency = 0.08 end)
    hit.MouseLeave:Connect(function() f.BackgroundTransparency = 0.22 end)
    hit.MouseButton1Down:Connect(function() f.BackgroundTransparency = 0 end)
    hit.MouseButton1Click:Connect(function() if cb then cb() end end)
    return hit
end

function UI.toggle(page, title, desc, default, cb)
    local f = rowBase(page, 50, title, desc)
    local knob = new("TextButton", {
        Text = "", AutoButtonColor = false, BackgroundColor3 = C.line, BackgroundTransparency = 0.35,
        BorderSizePixel = 0, Size = UDim2.fromOffset(46, 24), Position = UDim2.new(1, -56, 0.5, -12),
    }, f)
    corner(knob, 12)
    stroke(knob, C.white, 1.2, 0.25)
    local dot = new("Frame", {
        BackgroundColor3 = C.white, BorderSizePixel = 0, Size = UDim2.fromOffset(18, 18),
        Position = UDim2.fromOffset(3, 3),
    }, knob)
    corner(dot, 9)
    stroke(dot, C.glow, 1, 0.35)
    local state = default and true or false
    local api = {}
    function api.Set(v)
        state = v and true or false
        local pos = state and UDim2.fromOffset(25, 3) or UDim2.fromOffset(3, 3)
        TweenService:Create(dot, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = pos }):Play()
        dot.BackgroundColor3 = C.white
        knob.BackgroundColor3 = state and C.accent or C.line
        knob.BackgroundTransparency = state and 0.04 or 0.35
        local st = knob:FindFirstChildOfClass("UIStroke")
        if st then st.Color = state and C.accent2 or C.white end
        if cb then cb(state) end
    end
    function api.Get() return state end
    knob.MouseButton1Click:Connect(function() api.Set(not state) end)
    jelly(knob, knob, 1.07)
    if state then api.Set(true) end
    register(page, title, api)
    return api
end

function UI.slider(page, title, desc, min, max, default, cb)
    local f = rowBase(page, 62, title, desc)
    local val = new("TextLabel", {
        Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = C.accent,
        TextXAlignment = Enum.TextXAlignment.Right, BackgroundTransparency = 1,
        Size = UDim2.fromOffset(60, 18), Position = UDim2.new(1, -64, 0, 8),
    }, f)
    local track = new("Frame", {
        BackgroundColor3 = C.line, BackgroundTransparency = 0.35, BorderSizePixel = 0,
        Size = UDim2.new(1, -30, 0, 10), Position = UDim2.new(0, 15, 1, -19),
    }, f)
    corner(track, 5)
    local fill = new("Frame", { BackgroundColor3 = C.accent, BorderSizePixel = 0, Size = UDim2.new(0, 0, 1, 0) }, track)
    corner(fill, 5)
    grad(fill, { C.accent3, C.accent, C.accent2 }, 0)
    local thumb = new("Frame", {
        BackgroundColor3 = C.white, BorderSizePixel = 0, Size = UDim2.fromOffset(18, 18),
        Position = UDim2.new(0, 0, 0.5, 0), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 2,
    }, track)
    corner(thumb, 9)
    stroke(thumb, C.accent, 2, 0.15)
    local value = math.clamp(default or min, min, max)
    local api = {}
    function api.Set(v)
        value = math.clamp(math.floor(v + 0.5), min, max)
        local a = (max > min) and (value - min) / (max - min) or 0
        fill.Size = UDim2.new(a, 0, 1, 0)
        thumb.Position = UDim2.new(a, 0, 0.5, 0)
        val.Text = tostring(value)
        if cb then cb(value) end
    end
    function api.Get() return value end
    local dragging = false
    local function setFromX(x)
        local a = math.clamp((x - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
        api.Set(min + a * (max - min))
    end
    track.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = true; setFromX(i.Position.X)
        end
    end)
    UI._core.track(UIS.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then setFromX(i.Position.X) end
    end))
    UI._core.track(UIS.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = false end
    end))
    api.Set(value)
    register(page, title, api)
    return api
end

function UI.dropdown(page, title, desc, options, cb)
    local ROW, ITEM = 50, 26
    local listH = math.min(#options, 6) * ITEM + 6
    local f = rowBase(page, ROW, title, desc)
    f.ClipsDescendants = false
    local btn = new("TextButton", {
        Text = (options[1] or "-") .. "  ▾", Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = C.accent,
        TextXAlignment = Enum.TextXAlignment.Right, BackgroundTransparency = 1, AutoButtonColor = false,
        Size = UDim2.fromOffset(150, ROW), Position = UDim2.new(1, -158, 0, 0), ZIndex = 3,
    }, f)
    local list = new("ScrollingFrame", {
        Visible = false, BackgroundColor3 = C.white, BackgroundTransparency = 0.06, BorderSizePixel = 0, ZIndex = 6,
        Size = UDim2.new(1, -20, 0, listH), Position = UDim2.new(0, 10, 0, ROW - 4),
        CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollBarThickness = 3, ScrollBarImageColor3 = C.glow, ScrollBarImageTransparency = 0.3,
    }, f)
    corner(list, 13)
    stroke(list, C.glow, 1.3, 0.5)
    new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, list)
    new("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) }, list)
    local current = options[1]
    local api = { Get = function() return current end, frame = f }
    local function setOpen(v)
        list.Visible = v
        f.Size = UDim2.new(1, 0, 0, v and (ROW + listH) or ROW)
    end
    function api.Set(opt)
        current = opt
        btn.Text = tostring(opt) .. "  ▾"
        if cb then cb(opt) end
    end
    for _, opt in ipairs(options) do
        local o = new("TextButton", {
            Text = "  " .. opt, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = C.text,
            TextXAlignment = Enum.TextXAlignment.Left, BackgroundColor3 = C.white, BackgroundTransparency = 0.75,
            BorderSizePixel = 0, AutoButtonColor = false, Size = UDim2.new(1, 0, 0, 24), ZIndex = 7,
        }, list)
        corner(o, 10)
        o.MouseEnter:Connect(function() o.BackgroundColor3 = C.accent; o.BackgroundTransparency = 0.15; o.TextColor3 = C.white end)
        o.MouseLeave:Connect(function() o.BackgroundColor3 = C.white; o.BackgroundTransparency = 0.75; o.TextColor3 = C.text end)
        o.MouseButton1Click:Connect(function() api.Set(opt); setOpen(false) end)
    end
    btn.MouseButton1Click:Connect(function() setOpen(not list.Visible) end)
    register(page, title, api)
    return api
end

function UI.stat(page, label)
    local f = new("Frame", {
        BackgroundColor3 = C.white, BackgroundTransparency = 0.24, BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 32),
    }, page)
    corner(f, 14)
    stroke(f, C.white, 1.2, 0.15)
    new("TextLabel", {
        Text = label, Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = C.dim,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Size = UDim2.new(0.45, -16, 1, 0), Position = UDim2.fromOffset(14, 0),
    }, f)
    local v = new("TextLabel", {
        Text = "", Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = C.accent,
        TextXAlignment = Enum.TextXAlignment.Right, BackgroundTransparency = 1, TextTruncate = Enum.TextTruncate.AtEnd,
        Size = UDim2.new(0.55, -16, 1, 0), Position = UDim2.new(0.45, 0, 0, 0),
    }, f)
    new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 2) }, page)
    return v
end

function UI.textbox(page, placeholder, cb)
    local f = rowBase(page, 46)
    local box = new("TextBox", {
        PlaceholderText = placeholder or "", Text = "", ClearTextOnFocus = false,
        Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = C.text, PlaceholderColor3 = C.dim,
        BackgroundColor3 = C.white, BackgroundTransparency = 0.12, BorderSizePixel = 0,
        TextXAlignment = Enum.TextXAlignment.Left,
        Size = UDim2.new(1, -20, 0, 34), Position = UDim2.fromOffset(10, 6),
    }, f)
    corner(box, 17)
    stroke(box, C.line, 1.2, 0.45)
    new("UIPadding", { PaddingLeft = UDim.new(0, 12) }, box)
    box.FocusLost:Connect(function(enter) if cb then cb(box.Text, enter) end end)
    return box
end

function UI.output(page)
    local f = new("Frame", {
        Size = UDim2.new(1, 0, 0, 220), BackgroundColor3 = C.white, BackgroundTransparency = 0.2, BorderSizePixel = 0,
    }, page)
    corner(f, 18)
    stroke(f, C.white, 1.4, 0.2)
    return new("TextLabel", {
        Text = "", Font = Enum.Font.Code, TextSize = 11, TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
        TextWrapped = true, BackgroundTransparency = 1,
        Size = UDim2.new(1, -24, 1, -20), Position = UDim2.fromOffset(12, 10),
    }, f)
end

function UI.notify(text, duration)
    if not UI.gui then return end
    local holder = UI._toasts
    if not holder then
        holder = new("Frame", {
            Name = "Toasts", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1),
            Position = UDim2.new(1, -12, 1, -12), Size = UDim2.fromOffset(260, 300),
        }, UI.gui)
        local l = new("UIListLayout", { Padding = UDim.new(0, 6), VerticalAlignment = Enum.VerticalAlignment.Bottom }, holder)
        l.HorizontalAlignment = Enum.HorizontalAlignment.Right
        UI._toasts = holder
    end
    local t = new("TextLabel", {
        Text = "  " .. text, Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundColor3 = C.white, BackgroundTransparency = 0.1,
        BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 36), TextWrapped = true,
    }, holder)
    corner(t, 16)
    stroke(t, C.glow, 1.6, 0.45)
    new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, t)
    local s = scaleOf(t)
    s.Scale = 0.8
    TweenService:Create(s, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
    task.delay(duration or 3, function() if t then t:Destroy() end end)
    return t
end

function UI.stop()
    if UI.gui then UI.gui:Destroy() end
    if UI._keyGui then pcall(function() UI._keyGui:Destroy() end); UI._keyGui = nil end
    if UI._blur then pcall(function() UI._blur:Destroy() end); UI._blur = nil end
    UI.tabs, UI._current = {}, nil
end

return UI
