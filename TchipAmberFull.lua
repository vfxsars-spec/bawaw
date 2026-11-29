--==================================================================
--  TCHIP  |  hitbox + movement-safe fake invis + anti-ragdoll
--            + cannon picker + reset + speed + cframe walk
--            + auto grab + noclip + esp + rejoin
--  minimize -> black circle with amber "Tchip"
--  auto grab ON + minimized -> circle pulses yellow-orange
--==================================================================
print("[TCHIP] loading")

local Players           = game:GetService("Players")
local UserInputService  = game:GetService("UserInputService")
local RunService        = game:GetService("RunService")
local Workspace         = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService   = game:GetService("TeleportService")
local CoreGui           = game:GetService("CoreGui")
local lp                = Players.LocalPlayer
if _G.TchipAmberController then _G.TchipAmberController:Destroy() end
if _G.TeoInvisibilityArenaSync then _G.TeoInvisibilityArenaSync:Destroy() end
local running = true
local controller = {}
_G.TchipAmberController = controller

--===================== PERMANENT HITBOX EXCLUSIONS =====================
local HITBOX_EXCLUDE = {
    ["turbotofu6668"] = true,
    ["s1ukrq"]        = true,
    ["batmanranger67"] = true,
    ["dubesgetgenug"] = true,
    ["daisy73867"]    = true,
    ["bojackmogmog"]  = true,
}

local function isHitboxExcluded(player)
    return HITBOX_EXCLUDE[player.Name:lower()] == true
end

--===================== STATE =====================
local HitboxEnabled, HitboxVisible, InvisibilityEnabled = false, false, false
local AntiRagdollEnabled = false
local antiRagHum, antiRagStates
local function restoreAntiRagdoll()
    if antiRagHum and antiRagHum.Parent and antiRagStates then
        antiRagHum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, antiRagStates.ragdoll)
        antiRagHum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, antiRagStates.falling)
    end
    antiRagHum, antiRagStates = nil, nil
end
local CfwEnabled = false
local NoclipEnabled, EspEnabled = false, false

local invisCharacter, invisHumanoid, invisRoot
local invisParts = {}
local invisFrame, invisCameraOffset, invisLinearVelocity, invisAngularVelocity
local invisGeneration = 0
local HitboxSize, HitboxTransparency = 10, 0.9
local TargetInput, AvoidInput, GrabTargetInput = "", "", ""

local CurrentSpeed    = 16
local SpeedMultiplier = 1.5

local GrabRF = nil
local spamActive = false
local spamGeneration = 0
local grabInFlight = 0
local tpMode = false
local grabCycle = 1
local SPAM_DELAY = 0.01

local selectedCannon = nil
local cannonTimer = 0
local cannonAuto, cannonTriggered, cannonInboundUntil, lastCannonAttempt = false, false, 0, 0
local espFolder = nil
local espObjects = {}

local PINK = Color3.fromRGB(255, 179, 42)
local PINK_LIGHT = Color3.fromRGB(255, 230, 117)

local Keybinds = {
    Hitbox        = Enum.KeyCode.F1,
    HitboxVisible = Enum.KeyCode.F2,
    Invisibility  = Enum.KeyCode.F3,
    AntiRagdoll   = Enum.KeyCode.F4,
    ResetChar     = Enum.KeyCode.F6,
    CfwWalk       = Enum.KeyCode.F7,
    Noclip        = Enum.KeyCode.F9,
    Esp           = Enum.KeyCode.F10,
    Rejoin        = Enum.KeyCode.F11,
    GrabSpam      = Enum.KeyCode.G,
    GrabTP        = Enum.KeyCode.T,
    ToggleUI      = Enum.KeyCode.Insert,
}

--===================== LIST HELPERS =====================
local function parseList(text)
    local list = {}
    for entry in string.gmatch(text, "[^,]+") do
        local cleaned = entry:match("^%s*(.-)%s*$")
        if cleaned and cleaned ~= "" then
            table.insert(list, cleaned:lower())
        end
    end
    return list
end

local function matchesAny(player, list)
    local un = player.Name:lower()
    local dn = (player.DisplayName or ""):lower()
    for _, t in ipairs(list) do
        if un:find(t, 1, true) or dn:find(t, 1, true) then return true end
    end
    return false
end

--===================== GUI SHELL =====================
local sg = Instance.new("ScreenGui")
sg.Name = "Tchip"
sg.ResetOnSpawn = false
sg.IgnoreGuiInset = true
pcall(function() sg.Parent = (gethui and gethui()) or CoreGui end)
if not sg.Parent then sg.Parent = lp:WaitForChild("PlayerGui") end

local Frame = Instance.new("Frame")
Frame.Name = "TchipMain"
Frame.Size = UDim2.new(0, 300, 0, 540)
Frame.Position = UDim2.new(1, -320, 1, -560)
Frame.BackgroundColor3 = Color3.fromRGB(16, 16, 20)
Frame.BorderSizePixel = 0
Frame.Active = true
Frame.Parent = sg
Instance.new("UICorner", Frame).CornerRadius = UDim.new(0, 12)
local amberGradient = Instance.new("UIGradient", Frame)
amberGradient.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Color3.fromRGB(36, 29, 17)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(16, 17, 21)),
})
amberGradient.Rotation = 110
local fStroke = Instance.new("UIStroke", Frame)
fStroke.Color = PINK
fStroke.Thickness = 1.5
fStroke.Transparency = 0.45

local TitleBar = Instance.new("Frame")
TitleBar.Size = UDim2.new(1, 0, 0, 34)
TitleBar.BackgroundColor3 = Color3.fromRGB(35, 30, 21)
TitleBar.BorderSizePixel = 0
TitleBar.Parent = Frame
Instance.new("UICorner", TitleBar).CornerRadius = UDim.new(0, 12)

local TitleFix = Instance.new("Frame")
TitleFix.Size = UDim2.new(1, 0, 0, 8)
TitleFix.Position = UDim2.new(0, 0, 1, -8)
TitleFix.BackgroundColor3 = Color3.fromRGB(35, 30, 21)
TitleFix.BorderSizePixel = 0
TitleFix.Parent = TitleBar

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -70, 1, 0)
Title.Position = UDim2.new(0, 14, 0, 0)
Title.BackgroundTransparency = 1
Title.Text = "TCHIP"
Title.TextColor3 = PINK
Title.Font = Enum.Font.Kalam
Title.TextSize = 24
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = TitleBar

local MinBtn = Instance.new("TextButton")
MinBtn.Size = UDim2.new(0, 26, 0, 26)
MinBtn.Position = UDim2.new(1, -34, 0, 4)
MinBtn.BackgroundColor3 = Color3.fromRGB(40, 40, 48)
MinBtn.Text = "—"
MinBtn.TextColor3 = PINK
MinBtn.Font = Enum.Font.GothamBlack
MinBtn.TextSize = 16
MinBtn.Parent = TitleBar
Instance.new("UICorner", MinBtn).CornerRadius = UDim.new(0, 7)

local Circle = Instance.new("TextButton")
Circle.Size = UDim2.new(0, 54, 0, 54)
Circle.Position = UDim2.new(1, -320, 1, -560)
Circle.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
Circle.BorderSizePixel = 0
Circle.Text = ""
Circle.Visible = false
Circle.Active = true
Circle.Parent = sg
Circle.ZIndex = 3
Instance.new("UICorner", Circle).CornerRadius = UDim.new(1, 0)
local cStroke = Instance.new("UIStroke", Circle)
cStroke.Color = PINK
cStroke.Thickness = 2

local CircleLabel = Instance.new("TextLabel")
CircleLabel.Size = UDim2.new(1, 0, 1, 0)
CircleLabel.BackgroundTransparency = 1
CircleLabel.Text = "Tchip"
CircleLabel.TextColor3 = PINK
CircleLabel.Font = Enum.Font.Kalam
CircleLabel.TextSize = 16
CircleLabel.Parent = Circle
CircleLabel.ZIndex = 4

--===================== DRAGGING =====================
local function makeDraggable(obj, handle)
    local dragging, dragStart, startPos, moved = false, nil, nil, false
    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
            dragging, moved = true, false
            dragStart, startPos = input.Position, obj.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then dragging = false end
            end)
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch) then
            local d = input.Position - dragStart
            if math.abs(d.X) > 4 or math.abs(d.Y) > 4 then moved = true end
            obj.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X,
                                     startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end)
    return function() return moved end
end

makeDraggable(Frame, TitleBar)
local circleMoved = makeDraggable(Circle, Circle)

MinBtn.MouseButton1Click:Connect(function()
    Circle.Position = UDim2.new(Frame.Position.X.Scale, Frame.Position.X.Offset,
                                Frame.Position.Y.Scale, Frame.Position.Y.Offset)
    Frame.Visible = false
    Circle.Visible = true
end)

Circle.MouseButton1Click:Connect(function()
    if circleMoved() then return end
    Frame.Position = UDim2.new(Circle.Position.X.Scale, Circle.Position.X.Offset,
                               Circle.Position.Y.Scale, Circle.Position.Y.Offset)
    Circle.Visible = false
    Frame.Visible = true
end)

--===================== CIRCLE GLOW =====================
local glowAccumulator = 0
RunService.RenderStepped:Connect(function(dt)
    if not running or not Circle.Visible then return end
    glowAccumulator += dt
    if glowAccumulator < 1 / 30 then return end
    glowAccumulator = 0
    if spamActive then
        local pulse = (math.sin(os.clock() * 6) + 1) / 2
        Circle.BackgroundColor3 = Color3.fromRGB(38, 25, 6)
            :Lerp(Color3.fromRGB(109, 68, 9), pulse)
        CircleLabel.TextColor3 = PINK:Lerp(PINK_LIGHT, pulse)
        cStroke.Color = PINK:Lerp(PINK_LIGHT, pulse)
        cStroke.Thickness = 2.5 + pulse * 2
        cStroke.Transparency = 0.28 - pulse * 0.22
    else
        Circle.BackgroundColor3 = Color3.fromRGB(4, 4, 5)
        CircleLabel.TextColor3 = Color3.fromRGB(153, 115, 48)
        cStroke.Color = Color3.fromRGB(100, 77, 38)
        cStroke.Thickness = 1.5
        cStroke.Transparency = 0.55
    end
end)

--===================== SCROLL =====================
local Scroll = Instance.new("ScrollingFrame")
Scroll.Size = UDim2.new(1, -14, 1, -80)
Scroll.Position = UDim2.new(0, 7, 0, 40)
Scroll.BackgroundTransparency = 1
Scroll.BorderSizePixel = 0
Scroll.ScrollBarThickness = 4
Scroll.ScrollBarImageColor3 = PINK
Scroll.CanvasSize = UDim2.new(0, 0, 0, 1070)
Scroll.Parent = Frame

local Content = Instance.new("Frame")
Content.Size = UDim2.new(1, -6, 0, 1070)
Content.BackgroundTransparency = 1
Content.Parent = Scroll

--===================== HELPERS =====================
local function header(y, text, col)
    local l = Instance.new("TextLabel")
    l.Size = UDim2.new(1, 0, 0, 18)
    l.Position = UDim2.new(0, 0, 0, y)
    l.BackgroundTransparency = 1
    l.Text = "━━ " .. text .. " ━━"
    l.TextColor3 = col or PINK
    l.Font = Enum.Font.Kalam
    l.TextSize = 11
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.Parent = Content
    return l
end

local rebindingKey = nil

local function bindBox(parent, bindName, x, y)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0, 48, 0, 26)
    b.Position = UDim2.new(0, x, 0, y)
    b.BackgroundColor3 = Color3.fromRGB(53, 43, 29)
    b.TextColor3 = PINK
    b.Font = Enum.Font.Kalam
    b.TextSize = 12
    b.Text = Keybinds[bindName] and Keybinds[bindName].Name or "N/A"
    b.Parent = parent
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
    b.MouseButton1Click:Connect(function()
        if rebindingKey then return end
        rebindingKey = bindName
        b.Text = "..."
    end)
    return b
end

local function row(parent, y, h)
    local r = Instance.new("Frame")
    r.Size = UDim2.new(1, 0, 0, h or 26)
    r.Position = UDim2.new(0, 0, 0, y)
    r.BackgroundTransparency = 1
    r.Parent = parent
    return r
end

local function optionRow(y, labelText, bindName, onClick)
    local r = row(Content, y)
    if bindName then bindBox(r, bindName, 0, 0) end
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, bindName and -54 or 0, 1, 0)
    btn.Position = UDim2.new(0, bindName and 54 or 0, 0, 0)
    btn.BackgroundColor3 = Color3.fromRGB(40, 36, 31)
    btn.TextColor3 = Color3.fromRGB(235, 235, 240)
    btn.Font = Enum.Font.GothamMedium
    btn.TextSize = 13
    btn.TextXAlignment = Enum.TextXAlignment.Left
    btn.Text = labelText
    btn.Parent = r
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
    btn.MouseButton1Click:Connect(function() onClick(btn) end)
    return btn
end

local function makeSlider(y, labelText, mn, mx, default, onChange, fmt)
    local holder = row(Content, y, 40)
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -70, 0, 14)
    lbl.BackgroundTransparency = 1
    lbl.Text = labelText
    lbl.TextColor3 = Color3.fromRGB(200, 200, 210)
    lbl.Font = Enum.Font.GothamMedium
    lbl.TextSize = 10
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = holder

    local val = Instance.new("TextLabel")
    val.Size = UDim2.new(0, 64, 0, 14)
    val.Position = UDim2.new(1, -64, 0, 0)
    val.BackgroundTransparency = 1
    val.TextColor3 = PINK
    val.Font = Enum.Font.Code
    val.TextSize = 10
    val.TextXAlignment = Enum.TextXAlignment.Right
    val.Parent = holder

    local track = Instance.new("Frame")
    track.Size = UDim2.new(1, 0, 0, 7)
    track.Position = UDim2.new(0, 0, 0, 22)
    track.BackgroundColor3 = Color3.fromRGB(38, 35, 30)
    track.BorderSizePixel = 0
    track.Parent = holder
    Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

    local fill = Instance.new("Frame")
    fill.Size = UDim2.new(0, 0, 1, 0)
    fill.BackgroundColor3 = PINK
    fill.BorderSizePixel = 0
    fill.Parent = track
    Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

    local knob = Instance.new("TextButton")
    knob.Size = UDim2.new(0, 13, 0, 13)
    knob.AnchorPoint = Vector2.new(0.5, 0.5)
    knob.Position = UDim2.new(0, 0, 0.5, 0)
    knob.BackgroundColor3 = Color3.fromRGB(255, 239, 183)
    knob.Text = ""
    knob.BorderSizePixel = 0
    knob.Parent = track
    Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

    local dragging = false
    local function apply(v, fire)
        v = math.clamp(v, mn, mx)
        local t = (v - mn) / (mx - mn)
        fill.Size = UDim2.new(t, 0, 1, 0)
        knob.Position = UDim2.new(t, 0, 0.5, 0)
        val.Text = fmt and fmt(v) or string.format("%.1f", v)
        if fire then onChange(v) end
    end
    local function fromX(x)
        local a = (x - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X)
        return mn + math.clamp(a, 0, 1) * (mx - mn)
    end
    local function down(i)
        return i.UserInputType == Enum.UserInputType.MouseButton1
            or i.UserInputType == Enum.UserInputType.Touch
    end
    track.InputBegan:Connect(function(i) if down(i) then dragging = true; apply(fromX(i.Position.X), true) end end)
    knob.InputBegan:Connect(function(i) if down(i) then dragging = true end end)
    UserInputService.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement
        or i.UserInputType == Enum.UserInputType.Touch) then
            apply(fromX(i.Position.X), true)
        end
    end)
    UserInputService.InputEnded:Connect(function(i) if down(i) then dragging = false end end)

    apply(default, false)
    return apply
end

local function inputRow(y, labelText, placeholder, onText)
    local r = row(Content, y)
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(0, 58, 1, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = labelText
    lbl.TextColor3 = Color3.fromRGB(220, 220, 230)
    lbl.Font = Enum.Font.GothamBold
    lbl.TextSize = 12
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = r

    local box = Instance.new("TextBox")
    box.Size = UDim2.new(1, -62, 1, 0)
    box.Position = UDim2.new(0, 62, 0, 0)
    box.BackgroundColor3 = Color3.fromRGB(38, 35, 30)
    box.TextColor3 = Color3.fromRGB(240, 240, 245)
    box.PlaceholderText = placeholder
    box.PlaceholderColor3 = Color3.fromRGB(110, 110, 120)
    box.Font = Enum.Font.Gotham
    box.TextSize = 12
    box.Text = ""
    box.ClearTextOnFocus = false
    box.Parent = r
    Instance.new("UICorner", box).CornerRadius = UDim.new(0, 6)
    box:GetPropertyChangedSignal("Text"):Connect(function() onText(box.Text) end)
    return box
end

--===================== MOVEMENT =====================
header(4, "MOVEMENT", PINK)

local speedSlider = makeSlider(26, "WalkSpeed (0 - 23)", 0, 23, 16,
    function(v) CurrentSpeed = math.floor(v + 0.5) end,
    function(v) return tostring(math.floor(v + 0.5)) end)

local presetRow = row(Content, 68, 24)
local function preset(name, val, x)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0.31, 0, 1, 0)
    b.Position = UDim2.new(x, 0, 0, 0)
    b.BackgroundColor3 = Color3.fromRGB(40, 36, 31)
    b.Text = name
    b.TextColor3 = Color3.fromRGB(220, 220, 230)
    b.Font = Enum.Font.GothamBold
    b.TextSize = 10
    b.Parent = presetRow
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
    b.MouseButton1Click:Connect(function()
        CurrentSpeed = val
        speedSlider(val, true)
    end)
end
preset("Normal 16", 16, 0)
preset("Max 23", 23, 0.345)
preset("Stop 0", 0, 0.69)

local CfwBtn = optionRow(100, "CFrame Walk: OFF", "CfwWalk", function(btn)
    CfwEnabled = not CfwEnabled
    btn.Text = "CFrame Walk: " .. (CfwEnabled and "ON" or "OFF")
    btn.BackgroundColor3 = CfwEnabled and Color3.fromRGB(93, 63, 24) or Color3.fromRGB(40, 36, 31)
end)

local cfwSlider = makeSlider(132, "CFrame Speed Multiplier", 0.5, 5, 1.5,
    function(v) SpeedMultiplier = math.floor(v * 10 + 0.5) / 10 end,
    function(v) return string.format("%.1fx", v) end)

--===================== HITBOX =====================
header(180, "HITBOX", PINK)

local HitboxLabel = optionRow(202, "Hitbox: OFF", "Hitbox", function(btn)
    HitboxEnabled = not HitboxEnabled
    btn.Text = "Hitbox: " .. (HitboxEnabled and "ON" or "OFF")
    btn.BackgroundColor3 = HitboxEnabled and Color3.fromRGB(93, 63, 24) or Color3.fromRGB(40, 36, 31)
    updateAllHitboxes()
end)

local HitboxVisLabel = optionRow(234, "Hitbox Visibility: OFF", "HitboxVisible", function(btn)
    HitboxVisible = not HitboxVisible
    btn.Text = "Hitbox Visibility: " .. (HitboxVisible and "ON" or "OFF")
    btn.BackgroundColor3 = HitboxVisible and Color3.fromRGB(93, 63, 24) or Color3.fromRGB(40, 36, 31)
    updateAllHitboxes()
end)

local sizeRow = row(Content, 266)
local sizeLbl = Instance.new("TextLabel")
sizeLbl.Size = UDim2.new(1, -70, 1, 0)
sizeLbl.BackgroundTransparency = 1
sizeLbl.Text = "Hitbox Size"
sizeLbl.TextColor3 = Color3.fromRGB(220, 220, 230)
sizeLbl.Font = Enum.Font.GothamBold
sizeLbl.TextSize = 12
sizeLbl.TextXAlignment = Enum.TextXAlignment.Left
sizeLbl.Parent = sizeRow
local SizeBox = Instance.new("TextBox")
SizeBox.Size = UDim2.new(0, 64, 1, 0)
SizeBox.Position = UDim2.new(1, -64, 0, 0)
SizeBox.BackgroundColor3 = Color3.fromRGB(38, 35, 30)
SizeBox.TextColor3 = PINK
SizeBox.Font = Enum.Font.Code
SizeBox.TextSize = 12
SizeBox.Text = tostring(HitboxSize)
SizeBox.ClearTextOnFocus = false
SizeBox.Parent = sizeRow
Instance.new("UICorner", SizeBox).CornerRadius = UDim.new(0, 6)
SizeBox.FocusLost:Connect(function()
    local n = tonumber(SizeBox.Text)
    if n and n > 0 then HitboxSize = n; updateAllHitboxes()
    else SizeBox.Text = tostring(HitboxSize) end
end)

inputRow(298, "Target:", "user1, user2...", function(t)
    TargetInput = t; updateAllHitboxes()
end)
inputRow(330, "Avoid:", "user1, user2...", function(t)
    AvoidInput = t; updateAllHitboxes()
end)

local excludeHint = Instance.new("TextLabel")
excludeHint.Size = UDim2.new(1, 0, 0, 24)
excludeHint.Position = UDim2.new(0, 0, 0, 358)
excludeHint.BackgroundTransparency = 1
excludeHint.Text = "Auto-skipped: turbotofu6668, s1ukrq, Batmanranger67,\ndubesgetgenug, daisy73867, Bojackmogmog"
excludeHint.TextColor3 = Color3.fromRGB(243, 179, 109)
excludeHint.Font = Enum.Font.Gotham
excludeHint.TextSize = 10
excludeHint.TextXAlignment = Enum.TextXAlignment.Left
excludeHint.TextYAlignment = Enum.TextYAlignment.Top
excludeHint.Parent = Content

--===================== GRAB =====================
header(386, "AUTO GRAB", PINK)

local GrabBtn = optionRow(408, "Spam Grab: OFF", "GrabSpam", function(btn)
    spamActive = not spamActive
    spamGeneration += 1
    btn.Text = "Spam Grab: " .. (spamActive and "ON" or "OFF")
    btn.BackgroundColor3 = spamActive and Color3.fromRGB(93, 63, 24) or Color3.fromRGB(40, 36, 31)
    if spamActive then startSpam() end
end)

local TpModeBtn = optionRow(440, "Grab TP Mode: OFF", "GrabTP", function(btn)
    tpMode = not tpMode
    btn.Text = "Grab TP Mode: " .. (tpMode and "ON" or "OFF")
    btn.BackgroundColor3 = tpMode and Color3.fromRGB(93, 63, 24) or Color3.fromRGB(40, 36, 31)
end)

inputRow(472, "Grab:", "user1, user2... (empty = nearest)", function(t)
    GrabTargetInput = t
    grabCycle = 1
end)

local grabHint = Instance.new("TextLabel")
grabHint.Size = UDim2.new(1, 0, 0, 14)
grabHint.Position = UDim2.new(0, 0, 0, 500)
grabHint.BackgroundTransparency = 1
grabHint.Text = "TP bind only teleports while Grab TP Mode is ON"
grabHint.TextColor3 = Color3.fromRGB(130, 130, 145)
grabHint.Font = Enum.Font.Gotham
grabHint.TextSize = 10
grabHint.TextXAlignment = Enum.TextXAlignment.Left
grabHint.Parent = Content

--===================== UTILITY =====================
header(522, "UTILITY", PINK)

local InvisLabel = optionRow(544, "Invisibility: OFF", "Invisibility", function(btn)
    if InvisibilityEnabled then
        disableInvisibility()
        btn.Text = "Invisibility: OFF"
        btn.BackgroundColor3 = Color3.fromRGB(40, 36, 31)
    else
        enableInvisibility()
        btn.Text = "Invisibility: ON"
        btn.BackgroundColor3 = Color3.fromRGB(93, 63, 24)
    end
end)

local RagdollLabel = optionRow(576, "Anti-Ragdoll: OFF", "AntiRagdoll", function(btn)
    AntiRagdollEnabled = not AntiRagdollEnabled
    if not AntiRagdollEnabled then restoreAntiRagdoll() end
    btn.Text = "Anti-Ragdoll: " .. (AntiRagdollEnabled and "ON" or "OFF")
    btn.BackgroundColor3 = AntiRagdollEnabled and Color3.fromRGB(93, 63, 24) or Color3.fromRGB(40, 36, 31)
end)

local NoclipBtn = optionRow(608, "Noclip: OFF", "Noclip", function(btn)
    NoclipEnabled = not NoclipEnabled
    btn.Text = "Noclip: " .. (NoclipEnabled and "ON" or "OFF")
    btn.BackgroundColor3 = NoclipEnabled and Color3.fromRGB(93, 63, 24) or Color3.fromRGB(40, 36, 31)
    if not NoclipEnabled then restoreCollision() end
end)

local EspBtn = optionRow(640, "ESP: OFF", "Esp", function(btn)
    EspEnabled = not EspEnabled
    btn.Text = "ESP: " .. (EspEnabled and "ON" or "OFF")
    btn.BackgroundColor3 = EspEnabled and Color3.fromRGB(93, 63, 24) or Color3.fromRGB(40, 36, 31)
    applyEsp()
end)

local ResetBtn = optionRow(672, "Reset Character", "ResetChar", function()
    resetCharacter()
end)

local RejoinBtn = optionRow(704, "Rejoin Server", "Rejoin", function()
    rejoin()
end)

--===================== CANNON =====================
header(740, "AUTO CANNON", PINK)

local cannonStatus = Instance.new("TextLabel")
cannonStatus.Size = UDim2.new(1, 0, 0, 14)
cannonStatus.Position = UDim2.new(0, 0, 0, 760)
cannonStatus.BackgroundTransparency = 1
cannonStatus.Text = "Scanning..."
cannonStatus.TextColor3 = Color3.fromRGB(160, 160, 175)
cannonStatus.Font = Enum.Font.Code
cannonStatus.TextSize = 10
cannonStatus.TextXAlignment = Enum.TextXAlignment.Left
cannonStatus.Parent = Content

local cannonList = Instance.new("ScrollingFrame")
cannonList.Size = UDim2.new(1, 0, 0, 104)
cannonList.Position = UDim2.new(0, 0, 0, 778)
cannonList.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
cannonList.BorderSizePixel = 0
cannonList.ScrollBarThickness = 4
cannonList.CanvasSize = UDim2.new(0, 0, 0, 0)
cannonList.Parent = Content
Instance.new("UICorner", cannonList).CornerRadius = UDim.new(0, 6)

local AutoCannonBtn = optionRow(890, "Auto Cannon: OFF", nil, function(btn)
    cannonAuto = not cannonAuto
    btn.Text = "Auto Cannon: " .. (cannonAuto and "ON" or "OFF")
    btn.BackgroundColor3 = cannonAuto and Color3.fromRGB(93, 63, 24)
        or Color3.fromRGB(40, 36, 31)
end)

local cannonBtnRow = row(Content, 922)
local rescanBtn = Instance.new("TextButton")
rescanBtn.Size = UDim2.new(0.62, 0, 1, 0)
rescanBtn.BackgroundColor3 = Color3.fromRGB(40, 36, 31)
rescanBtn.Text = "RESCAN CANNONS"
rescanBtn.TextColor3 = Color3.fromRGB(225, 225, 235)
rescanBtn.Font = Enum.Font.GothamBold
rescanBtn.TextSize = 11
rescanBtn.Parent = cannonBtnRow
Instance.new("UICorner", rescanBtn).CornerRadius = UDim.new(0, 6)

local clearBtn = Instance.new("TextButton")
clearBtn.Size = UDim2.new(0.35, 0, 1, 0)
clearBtn.Position = UDim2.new(0.65, 0, 0, 0)
clearBtn.BackgroundColor3 = Color3.fromRGB(45, 24, 24)
clearBtn.Text = "CLEAR"
clearBtn.TextColor3 = Color3.fromRGB(255, 170, 170)
clearBtn.Font = Enum.Font.GothamBold
clearBtn.TextSize = 11
clearBtn.Parent = cannonBtnRow
Instance.new("UICorner", clearBtn).CornerRadius = UDim.new(0, 6)

local cannonHint = Instance.new("TextLabel")
cannonHint.Size = UDim2.new(1, 0, 0, 26)
cannonHint.Position = UDim2.new(0, 0, 0, 954)
cannonHint.BackgroundTransparency = 1
cannonHint.Text = "On incoming grab: TP and fire once; invis turns off.\nNo selection = first found. OFF leaves you where you are."
cannonHint.TextColor3 = Color3.fromRGB(130, 130, 145)
cannonHint.Font = Enum.Font.Gotham
cannonHint.TextSize = 10
cannonHint.TextXAlignment = Enum.TextXAlignment.Left
cannonHint.TextYAlignment = Enum.TextYAlignment.Top
cannonHint.Parent = Content

--===================== UNLOAD =====================
local UnloadBtn = Instance.new("TextButton")
UnloadBtn.Size = UDim2.new(1, -14, 0, 30)
UnloadBtn.Position = UDim2.new(0, 7, 1, -38)
UnloadBtn.BackgroundColor3 = Color3.fromRGB(70, 30, 40)
UnloadBtn.Text = "Unload"
UnloadBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
UnloadBtn.Font = Enum.Font.GothamBold
UnloadBtn.TextSize = 13
UnloadBtn.Parent = Frame
Instance.new("UICorner", UnloadBtn).CornerRadius = UDim.new(0, 8)
function controller:Destroy()
    if not running then return end
    if InvisibilityEnabled then pcall(disableInvisibility) end
    restoreAntiRagdoll()
    if NoclipEnabled then
        NoclipEnabled = false
        pcall(restoreCollision)
    end
    if EspEnabled then EspEnabled = false; pcall(applyEsp) end
    spamActive = false
    spamGeneration += 1
    cannonAuto = false
    if HitboxEnabled then
        HitboxEnabled = false
        pcall(updateAllHitboxes)
    end
    running = false
    if _G.TchipAmberController == self then _G.TchipAmberController = nil end
    pcall(function() sg:Destroy() end)
end
UnloadBtn.MouseButton1Click:Connect(function()
    controller:Destroy()
end)

--===================== HITBOX SYSTEM =====================
local hrpCache = {}

function updateHitbox(player, hrp)
    if not running then return end
    if not hrp or not hrp.Parent then return end

    if isHitboxExcluded(player) then
        hrp.Size = Vector3.new(2, 2, 1)
        hrp.Transparency = 1
        hrp.Material = Enum.Material.Plastic
        hrp.CanCollide = false
        return
    end

    local targets = parseList(TargetInput)
    local avoids  = parseList(AvoidInput)

    local should = HitboxEnabled
    if #avoids > 0 and matchesAny(player, avoids) then should = false end
    if should and #targets > 0 and not matchesAny(player, targets) then should = false end

    if not should then
        hrp.Size = Vector3.new(2, 2, 1)
        hrp.Transparency = 1
        hrp.Material = Enum.Material.Plastic
        hrp.CanCollide = false
        return
    end
    hrp.Size = Vector3.new(HitboxSize, HitboxSize, HitboxSize)
    hrp.Transparency = HitboxVisible and HitboxTransparency or 1
    hrp.Material = HitboxVisible and Enum.Material.Neon or Enum.Material.Plastic
    hrp.CanCollide = false
end

function updateAllHitboxes()
    for player, hrp in pairs(hrpCache) do
        if player.Parent then updateHitbox(player, hrp) end
    end
end

local function cachePlayerHRP(player)
    if not running then return end
    local char = player.Character
    if char then
        local hrp = char:FindFirstChild("HumanoidRootPart")
        if hrp then hrpCache[player] = hrp; updateHitbox(player, hrp) end
    end
    player.CharacterAdded:Connect(function(c)
        local hrp = c:WaitForChild("HumanoidRootPart", 5)
        if hrp then hrpCache[player] = hrp; updateHitbox(player, hrp) end
    end)
end

for _, p in ipairs(Players:GetPlayers()) do
    if p ~= lp then cachePlayerHRP(p) end
end
Players.PlayerAdded:Connect(function(p) if p ~= lp then cachePlayerHRP(p) end end)
Players.PlayerRemoving:Connect(function(p) hrpCache[p] = nil end)

--===================== INVISIBILITY =====================
local function restoreInvisibilityFrame()
    if lp.Character == invisCharacter then
        if invisRoot and invisRoot.Parent and invisFrame then
            invisRoot.CFrame = invisFrame
            if invisLinearVelocity then invisRoot.AssemblyLinearVelocity = invisLinearVelocity end
            if invisAngularVelocity then invisRoot.AssemblyAngularVelocity = invisAngularVelocity end
        end
        if invisHumanoid and invisHumanoid.Parent and invisCameraOffset then
            invisHumanoid.CameraOffset = invisCameraOffset
        end
    end
    invisFrame, invisCameraOffset = nil, nil
    invisLinearVelocity, invisAngularVelocity = nil, nil
end

local function captureInvisibilityCharacter()
    invisCharacter = lp.Character
    invisHumanoid = invisCharacter and invisCharacter:FindFirstChildOfClass("Humanoid")
    invisRoot = invisCharacter and invisCharacter:FindFirstChild("HumanoidRootPart")
    invisParts = {}
    if not invisCharacter then return end
    for _, part in ipairs(invisCharacter:GetDescendants()) do
        if part:IsA("BasePart") and part.Transparency < 1 then
            invisParts[part] = part.Transparency
        end
    end
end

local function paintInvisibility()
    for part, transparency in pairs(invisParts) do
        if part.Parent then
            part.Transparency = InvisibilityEnabled and math.max(0.5, transparency)
                or transparency
        end
    end
end

function enableInvisibility()
    captureInvisibilityCharacter()
    if not invisRoot or not invisHumanoid then return end
    invisGeneration += 1
    InvisibilityEnabled = true
    paintInvisibility()
end

function disableInvisibility()
    invisGeneration += 1
    InvisibilityEnabled = false
    restoreInvisibilityFrame()
    paintInvisibility()
end

lp.CharacterAdded:Connect(function()
    disableInvisibility()
    task.wait(0.3)
    if not running then return end
    captureInvisibilityCharacter()
    if InvisLabel then
        InvisLabel.Text = "Invisibility: OFF"
        InvisLabel.BackgroundColor3 = Color3.fromRGB(40, 36, 31)
    end
end)

RunService.Heartbeat:Connect(function()
    if not running or not InvisibilityEnabled or not invisRoot or not invisRoot.Parent
        or not invisHumanoid or invisHumanoid.Health <= 0
        or lp.Character ~= invisCharacter then return end
    local generation = invisGeneration
    invisFrame, invisCameraOffset = invisRoot.CFrame, invisHumanoid.CameraOffset
    invisLinearVelocity = invisRoot.AssemblyLinearVelocity
    invisAngularVelocity = invisRoot.AssemblyAngularVelocity
    local displaced = invisFrame * CFrame.new(0, -200000, 0)
    invisRoot.CFrame = displaced
    invisHumanoid.CameraOffset = displaced:ToObjectSpace(CFrame.new(invisFrame.Position)).Position
    RunService.RenderStepped:Wait()
    if generation == invisGeneration then restoreInvisibilityFrame() end
end)

--===================== NOCLIP =====================
local collisionCache = {}

function restoreCollision()
    for part, state in pairs(collisionCache) do
        if part and part.Parent then part.CanCollide = state end
    end
    collisionCache = {}
end

RunService.Stepped:Connect(function()
    if not running or not NoclipEnabled then return end
    local char = lp.Character
    if not char then return end
    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") then
            if collisionCache[part] == nil then collisionCache[part] = part.CanCollide end
            part.CanCollide = false
        end
    end
end)

--===================== ESP =====================
local function espStyle(obj)
    obj.hl.FillColor = PINK
    obj.hl.OutlineColor = PINK
    obj.name.TextColor3 = PINK
    obj.dist.TextColor3 = PINK_LIGHT
end

local function makeEsp(player)
    if player == lp or espObjects[player] then return end
    local obj = {}

    local hl = Instance.new("Highlight")
    hl.FillTransparency = 0.65
    hl.OutlineTransparency = 0
    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    hl.Parent = espFolder
    obj.hl = hl

    local bb = Instance.new("BillboardGui")
    bb.Size = UDim2.new(0, 130, 0, 34)
    bb.StudsOffsetWorldSpace = Vector3.new(0, 3.2, 0)
    bb.AlwaysOnTop = true
    bb.Parent = espFolder
    obj.bb = bb

    local nameL = Instance.new("TextLabel")
    nameL.Size = UDim2.new(1, 0, 0, 16)
    nameL.BackgroundTransparency = 1
    nameL.Font = Enum.Font.GothamBold
    nameL.TextSize = 12
    nameL.TextStrokeTransparency = 0.3
    nameL.Text = player.Name
    nameL.Parent = bb
    obj.name = nameL

    local distL = Instance.new("TextLabel")
    distL.Size = UDim2.new(1, 0, 0, 14)
    distL.Position = UDim2.new(0, 0, 0, 16)
    distL.BackgroundTransparency = 1
    distL.Font = Enum.Font.Code
    distL.TextSize = 10
    distL.TextStrokeTransparency = 0.5
    distL.Parent = bb
    obj.dist = distL

    espObjects[player] = obj
    espStyle(obj)
end

local function killEsp(player)
    local o = espObjects[player]
    if not o then return end
    if o.hl then o.hl:Destroy() end
    if o.bb then o.bb:Destroy() end
    espObjects[player] = nil
end

local function espTick()
    if not running then return end
    local myHrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
    for player, obj in pairs(espObjects) do
        local char = player.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        local head = char and char:FindFirstChild("Head")
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local ok = EspEnabled and hrp ~= nil and hum ~= nil and hum.Health > 0

        obj.hl.Adornee = ok and char or nil
        obj.bb.Adornee = ok and head or nil
        obj.hl.Enabled = ok
        obj.bb.Enabled = ok

        if ok and myHrp then
            obj.dist.Text = string.format("%d studs", math.floor((hrp.Position - myHrp.Position).Magnitude))
        end
    end
end

function applyEsp()
    if EspEnabled then
        if not espFolder then
            espFolder = Instance.new("Folder")
            espFolder.Name = "TchipESP"
            espFolder.Parent = Workspace
        end
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= lp then makeEsp(p) end
        end
    else
        for p in pairs(espObjects) do killEsp(p) end
    end
end

Players.PlayerAdded:Connect(function(p) if EspEnabled then task.wait(0.3); makeEsp(p) end end)
Players.PlayerRemoving:Connect(function(p) killEsp(p) end)
RunService.RenderStepped:Connect(espTick)

--===================== RESET / REJOIN =====================
function resetCharacter()
    local char = lp.Character
    if char then
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then hum.Health = 0 end
    end
end

function rejoin()
    pcall(function()
        TeleportService:Teleport(game.PlaceId, lp)
    end)
end

--===================== ANTI-RAGDOLL =====================
local BAD_STATES = {
    [Enum.HumanoidStateType.Physics]     = true,
    [Enum.HumanoidStateType.FallingDown] = true,
    [Enum.HumanoidStateType.GettingUp]   = true,
    [Enum.HumanoidStateType.Ragdoll]     = true,
}

local ragdollEvent
task.spawn(function()
    local events = ReplicatedStorage:WaitForChild("Events", 10)
    if events then ragdollEvent = events:WaitForChild("RagdollState", 10) end
end)

RunService.Heartbeat:Connect(function()
    if not running or not AntiRagdollEnabled then return end
    local char = lp.Character
    if not char then return end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum or not hum.Parent then return end
    if hum ~= antiRagHum then
        restoreAntiRagdoll()
        antiRagHum = hum
        antiRagStates = {
            ragdoll = hum:GetStateEnabled(Enum.HumanoidStateType.Ragdoll),
            falling = hum:GetStateEnabled(Enum.HumanoidStateType.FallingDown),
        }
    end

    if ragdollEvent then pcall(function() ragdollEvent:FireServer(false) end) end
    hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
    hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
    if BAD_STATES[hum:GetState()] then hum:ChangeState(Enum.HumanoidStateType.Running) end
    if hum.PlatformStand then hum.PlatformStand = false end
end)

--===================== SPEED ENFORCER =====================
task.spawn(function()
    while sg.Parent do
        task.wait(0.1)
        pcall(function()
            local char = lp.Character
            if char then
                local hum = char:FindFirstChildOfClass("Humanoid")
                if hum and hum.WalkSpeed ~= CurrentSpeed then
                    hum.WalkSpeed = CurrentSpeed
                end
            end
        end)
    end
end)

--===================== CFRAME WALK =====================
RunService.Heartbeat:Connect(function(dt)
    if not running or not CfwEnabled then return end
    local char = lp.Character
    if not char then return end
    local root = char:FindFirstChild("HumanoidRootPart")
    local hum  = char:FindFirstChildOfClass("Humanoid")
    if root and hum and hum.MoveDirection.Magnitude > 0 then
        local dir = hum.MoveDirection
        root.CFrame = root.CFrame + dir * (SpeedMultiplier * dt * 45)
        root.AssemblyLinearVelocity = Vector3.new(
            dir.X * 16 * SpeedMultiplier,
            root.AssemblyLinearVelocity.Y,
            dir.Z * 16 * SpeedMultiplier
        )
    end
end)

--===================== CANNON SYSTEM =====================
local function cannonPart(obj)
    if not obj or not obj.Parent then return nil end
    if obj:IsA("BasePart") then return obj end
    if obj.PrimaryPart then return obj.PrimaryPart end
    for _, p in ipairs(obj:GetDescendants()) do
        if p:IsA("BasePart") then return p end
    end
    return nil
end

local function findCannons()
    local found = {}
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("Model") or obj:IsA("BasePart") then
            local n = obj.Name:lower()
            if (n:find("cannon") or n:find("cañon")) and not n:find("fito") then
                local dup = false
                for _, ex in ipairs(found) do
                    if obj:IsDescendantOf(ex) or ex:IsDescendantOf(obj) then
                        dup = true
                        break
                    end
                end
                if not dup then table.insert(found, obj) end
            end
        end
    end
    table.sort(found, function(a, b)
        local ap, bp = cannonPart(a), cannonPart(b)
        return ap and bp and ap.Position.X < bp.Position.X or false
    end)
    return found
end

function tpAndActivateCannon()
    local hrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
    if not running or not hrp then return false end

    local obj = selectedCannon
    if not obj or not obj.Parent then
        local list = findCannons()
        obj = list[1]
        if not obj then
            cannonStatus.Text = "No cannons found"
            cannonStatus.TextColor3 = Color3.fromRGB(255, 140, 140)
            return false
        end
    end

    local part = cannonPart(obj)
    if not part then return false end

    hrp.CFrame = part.CFrame + Vector3.new(0, 4, 0)
    hrp.AssemblyLinearVelocity = Vector3.zero
    hrp.AssemblyAngularVelocity = Vector3.zero
    local selected = obj
    task.spawn(function()
        -- Fire only once. Do not teleport again during the launch.
        task.wait(0.12)
        if not running or lp.Character ~= hrp.Parent or not selected.Parent then return end
        local click = selected:FindFirstChildWhichIsA("ClickDetector", true)
        local prompt = selected:FindFirstChildWhichIsA("ProximityPrompt", true)
        local ok = false
        if click and fireclickdetector then
            ok = pcall(fireclickdetector, click)
        elseif prompt and fireproximityprompt then
            ok = pcall(fireproximityprompt, prompt)
        elseif firetouchinterest then
            ok = pcall(firetouchinterest, hrp, part, 0)
            task.wait(0.05)
            pcall(firetouchinterest, hrp, part, 1)
        end
        cannonStatus.Text = ok and ("Launched: " .. selected.Name)
            or ("At " .. selected.Name .. " (no interaction)")
        cannonStatus.TextColor3 = ok and PINK_LIGHT or Color3.fromRGB(255, 140, 140)
    end)
    return true
end

RunService.RenderStepped:Connect(function()
    if not running then return end
    local char = lp.Character
    local grabbed = lp:GetAttribute("Grabbed") == true
        or (char and char:GetAttribute("Grabbed") == true)
    if grabbed then cannonInboundUntil = os.clock() + 0.65 end
    local inbound = grabbed or os.clock() < cannonInboundUntil
    if not inbound then
        cannonTriggered = false
        return
    end
    if not cannonAuto or cannonTriggered or os.clock() - lastCannonAttempt < 0.5 then return end
    lastCannonAttempt = os.clock()
    if InvisibilityEnabled then
        disableInvisibility()
        InvisLabel.Text = "Invisibility: OFF"
        InvisLabel.BackgroundColor3 = Color3.fromRGB(40, 36, 31)
    end
    cannonTriggered = tpAndActivateCannon()
end)

function refreshCannons()
    for _, c in ipairs(cannonList:GetChildren()) do
        if c:IsA("TextButton") then c:Destroy() end
    end

    local list = findCannons()
    local hrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")

    if selectedCannon and not selectedCannon.Parent then selectedCannon = nil end

    if #list == 0 then
        cannonStatus.Text = "No cannons found"
        cannonStatus.TextColor3 = Color3.fromRGB(255, 140, 140)
    else
        cannonStatus.Text = string.format("%d found | selected: %s", #list, selectedCannon and selectedCannon.Name or "none")
        cannonStatus.TextColor3 = Color3.fromRGB(160, 160, 175)
    end

    for i, obj in ipairs(list) do
        local part = cannonPart(obj)
        local d = ""
        if part and hrp then d = string.format("  [%d]", math.floor((part.Position - hrp.Position).Magnitude)) end

        local b = Instance.new("TextButton")
        b.Size = UDim2.new(1, -6, 0, 24)
        b.Position = UDim2.new(0, 3, 0, (i - 1) * 26)
        b.BackgroundColor3 = (selectedCannon == obj) and Color3.fromRGB(93, 63, 24) or Color3.fromRGB(36, 33, 29)
        b.TextColor3 = (selectedCannon == obj) and PINK or Color3.fromRGB(220, 220, 230)
        b.Font = Enum.Font.GothamBold
        b.TextSize = 11
        b.TextXAlignment = Enum.TextXAlignment.Left
        b.Text = string.format("%d. %s%s", i, obj.Name, d)
        b.Parent = cannonList
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
        b.MouseButton1Click:Connect(function()
            selectedCannon = (selectedCannon == obj) and nil or obj
            refreshCannons()
        end)
    end

    cannonList.CanvasSize = UDim2.new(0, 0, 0, math.max(0, #list * 26))
end

rescanBtn.MouseButton1Click:Connect(refreshCannons)
clearBtn.MouseButton1Click:Connect(function()
    selectedCannon = nil
    refreshCannons()
end)

task.spawn(function()
    task.wait(1.5)
    refreshCannons()
end)

RunService.Heartbeat:Connect(function(dt)
    if not running then return end
    cannonTimer += dt
    if cannonTimer >= 5 then
        cannonTimer = 0
        if Frame.Visible then refreshCannons() end
    end
end)

--===================== GRAB LOGIC =====================
function pickGrabTarget()
    local char = lp.Character
    local hrp  = char and char:FindFirstChild("HumanoidRootPart")
    local list = parseList(GrabTargetInput)

    if #list == 0 then
        if not hrp then return nil end
        local closest, cd = nil, math.huge
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= lp and p.Character then
                local oHrp = p.Character:FindFirstChild("HumanoidRootPart")
                local hum  = p.Character:FindFirstChildOfClass("Humanoid")
                if oHrp and hum and hum.Health > 0 then
                    local d = (oHrp.Position - hrp.Position).Magnitude
                    if d < cd then cd = d; closest = p end
                end
            end
        end
        return closest
    end

    if grabCycle > #list then grabCycle = 1 end
    local search = list[grabCycle]
    grabCycle = grabCycle + 1

    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= lp and p.Character then
            local un = p.Name:lower()
            local dn = (p.DisplayName or ""):lower()
            if un:find(search, 1, true) or dn:find(search, 1, true) then
                return p
            end
        end
    end
    return nil
end

function doGrab()
    if not running or grabInFlight >= 2
        or (cannonAuto and os.clock() < cannonInboundUntil) then return false end
    local hrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
    if not hrp then return false end
    if not GrabRF then
        pcall(function()
            GrabRF = ReplicatedStorage.Packages.Knit.Services.CombatService.RF.Grab
        end)
    end
    if not GrabRF then return false end
    grabInFlight += 1
    task.spawn(function()
        pcall(function() GrabRF:InvokeServer() end)
        grabInFlight -= 1
    end)
    return true
end

function doGrabTeleport()
    if not tpMode then return end
    local hrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    local t = pickGrabTarget()
    if not t or not t.Character then return end
    local tHrp = t.Character:FindFirstChild("HumanoidRootPart")
    if tHrp then hrp.CFrame = tHrp.CFrame end
end

function startSpam()
    local generation = spamGeneration
    task.spawn(function()
        while running and spamActive and generation == spamGeneration do
            doGrab()
            task.wait(SPAM_DELAY)
        end
    end)
end

pcall(function()
    GrabRF = ReplicatedStorage.Packages.Knit.Services.CombatService.RF.Grab
end)

--===================== SINGLE KEY HANDLER =====================
UserInputService.InputBegan:Connect(function(input, gp)
    if not running or gp then return end
    if input.UserInputType ~= Enum.UserInputType.Keyboard then return end

    if rebindingKey then
        local target = rebindingKey
        local box = nil
        for _, d in ipairs(Content:GetDescendants()) do
            if d:IsA("TextButton") and d.Size == UDim2.new(0, 48, 0, 26) and d.Text == "..." then
                box = d; break
            end
        end
        if input.KeyCode == Enum.KeyCode.Escape then
            Keybinds[target] = nil
            if box then box.Text = "N/A" end
        else
            Keybinds[target] = input.KeyCode
            if box then box.Text = input.KeyCode.Name end
        end
        rebindingKey = nil
        return
    end

    local k = input.KeyCode
    if Keybinds.Hitbox and k == Keybinds.Hitbox then
        HitboxEnabled = not HitboxEnabled
        HitboxLabel.Text = "Hitbox: " .. (HitboxEnabled and "ON" or "OFF")
        HitboxLabel.BackgroundColor3 = HitboxEnabled and Color3.fromRGB(93, 63, 24) or Color3.fromRGB(40, 36, 31)
        updateAllHitboxes()
    elseif Keybinds.HitboxVisible and k == Keybinds.HitboxVisible then
        HitboxVisible = not HitboxVisible
        HitboxVisLabel.Text = "Hitbox Visibility: " .. (HitboxVisible and "ON" or "OFF")
        HitboxVisLabel.BackgroundColor3 = HitboxVisible and Color3.fromRGB(93, 63, 24) or Color3.fromRGB(40, 36, 31)
        updateAllHitboxes()
    elseif Keybinds.Invisibility and k == Keybinds.Invisibility then
        if InvisibilityEnabled then
            disableInvisibility()
            InvisLabel.Text = "Invisibility: OFF"
            InvisLabel.BackgroundColor3 = Color3.fromRGB(40, 36, 31)
        else
            enableInvisibility()
            InvisLabel.Text = "Invisibility: ON"
            InvisLabel.BackgroundColor3 = Color3.fromRGB(93, 63, 24)
        end
    elseif Keybinds.AntiRagdoll and k == Keybinds.AntiRagdoll then
        AntiRagdollEnabled = not AntiRagdollEnabled
        if not AntiRagdollEnabled then restoreAntiRagdoll() end
        RagdollLabel.Text = "Anti-Ragdoll: " .. (AntiRagdollEnabled and "ON" or "OFF")
        RagdollLabel.BackgroundColor3 = AntiRagdollEnabled and Color3.fromRGB(93, 63, 24) or Color3.fromRGB(40, 36, 31)
    elseif Keybinds.Noclip and k == Keybinds.Noclip then
        NoclipEnabled = not NoclipEnabled
        NoclipBtn.Text = "Noclip: " .. (NoclipEnabled and "ON" or "OFF")
        NoclipBtn.BackgroundColor3 = NoclipEnabled and Color3.fromRGB(93, 63, 24) or Color3.fromRGB(40, 36, 31)
        if not NoclipEnabled then restoreCollision() end
    elseif Keybinds.Esp and k == Keybinds.Esp then
        EspEnabled = not EspEnabled
        EspBtn.Text = "ESP: " .. (EspEnabled and "ON" or "OFF")
        EspBtn.BackgroundColor3 = EspEnabled and Color3.fromRGB(93, 63, 24) or Color3.fromRGB(40, 36, 31)
        applyEsp()
    elseif Keybinds.CfwWalk and k == Keybinds.CfwWalk then
        CfwEnabled = not CfwEnabled
        CfwBtn.Text = "CFrame Walk: " .. (CfwEnabled and "ON" or "OFF")
        CfwBtn.BackgroundColor3 = CfwEnabled and Color3.fromRGB(93, 63, 24) or Color3.fromRGB(40, 36, 31)
    elseif Keybinds.GrabSpam and k == Keybinds.GrabSpam then
        spamActive = not spamActive
        spamGeneration += 1
        GrabBtn.Text = "Spam Grab: " .. (spamActive and "ON" or "OFF")
        GrabBtn.BackgroundColor3 = spamActive and Color3.fromRGB(93, 63, 24) or Color3.fromRGB(40, 36, 31)
        if spamActive then startSpam() end
    elseif Keybinds.GrabTP and k == Keybinds.GrabTP then
        doGrabTeleport()
    elseif Keybinds.ResetChar and k == Keybinds.ResetChar then
        resetCharacter()
    elseif Keybinds.Rejoin and k == Keybinds.Rejoin then
        rejoin()
    elseif Keybinds.ToggleUI and k == Keybinds.ToggleUI then
        if Frame.Visible then
            Frame.Visible = false
            Circle.Visible = true
        else
            Circle.Visible = false
            Frame.Visible = true
        end
    end
end)

print("[TCHIP] loaded")
