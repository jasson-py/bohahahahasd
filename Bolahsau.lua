--[[ NCL HUB - Anime Pixel Legends (Luau, executor). AFK farm: auto summon (no animation), speed, autoplay per mode,
  auto retry / next, secret boss accept, claim rewards, redeem codes, webhook. UI comes from GUI_Template.lua. ]]

-- version scheme: 2 digits (1.1) = public release, 3 digits (1.0.7) = private build
local NAME, TITLE, VERSION = "NCL HUB APL", "NCL HUB", "v1.0.93"
-- (v1.0.91: seller spams when the auction house is full)
local DIR = "NCL HUB/APL" -- config folder in the executor workspace
local SCRIPT_URL = "https://raw.githubusercontent.com/jasson-py/bohahahahasd/main/Bolahsau.lua"
local DISCORD_INVITE ="https://discord.gg/SuKX7Gc4B4"

if getgenv and getgenv().NCL_APL then pcall(getgenv().NCL_APL) end
if not game:IsLoaded() then game.Loaded:Wait() end

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local CoreGui = game:GetService("CoreGui")
local HttpService = game:GetService("HttpService")
local player = Players.LocalPlayer

-- CONFIG: every toggle / input / dropdown reads and writes a key here; saved to DIR/config.json (Auto Save)
local S = {
	running = false, autoSave = true, uiKey = "RightShift", uiSize = "", censor = true, autoHide = true,
	autoSummon = false, banner = "Standard", tier = "Normal", summonCount = "50", stopMythic = true, banHeroes = "", skipAnim = true, hideSummon = true,
	autoSpeed = true, speed = "2x", autoBattle = true, secretBoss = true, resultAction = "Auto Next",
	autoplay = false, mode = "Infinite", storyStage = "1", storyDiff = "NORMAL", raidBoss = "", rushId = "", elemKey = "",
	cfgVer = 1, autoTrade = false, tradeRole = "Send", tradeTo = "", tradeFrom = "", tradeGear = true, tradeHeroes = "", kaitun = false, kLatch = false, kEnd = false, kAbyss = false, kMedals = false, raidFast = true, autoUpgradeGear = true, autoLockMythic = true, autoReforge = true, autoAuction = false, ahRole = "Seller", ahSellItem = "PET EGG", ahSellPrice = "1", ahSellBuyout = "1000000", ahSellQty = "1", ahSellHours = "0.25", ahBuyName = "PET EGG", ahBuySeller = "", ahBuyMax = "1000000", autoSellGear = true, autoGear = true, autoTeam = true, slot1 ="(keep)", slot2 = "(keep)", slot3 = "(keep)", slot4 = "(keep)", autoTutorial = true, autoStarter = true, autoLevel = true, autoAwaken = true, awakenHeroes = "", cfgPaste = "", autoFuse = false, antiAfk = true, autoRejoin = true, hookAlerts = true, hookDrops = true, dropMin = "Mythic",
	autoHatch = true, hatchCount = "10", autoSell = true, sellRarity = "Rare,Epic", autoPet = true,
	autoCook = true, autoEat = true, cookFoods = "", eatFood = "(none)",
	autoApply = true, autoCrest = false, crestHeroes = "", crestRarity = "Mythic",
	autoClaim = true, autoIndex = true, autoRedeem = true, codes = "",
	webhookUrl = "https://apl-relay.spinyst.workers.dev", pingId = "", hookMythic = true, hookSecret = true,
}
local SAVE = DIR .. "/config.json"
local DEFAULT = HttpService:JSONDecode(HttpService:JSONEncode(S))
local function ensureDir()
	if not (makefolder and isfolder) then return end
	local p = ""
	for part in DIR:gmatch("[^/]+") do
		p = p == "" and part or (p .. "/" .. part)
		if not isfolder(p) then makefolder(p) end
	end
end
-- CONFIG VERSION: a saved config with another cfgVer is from an older script. Only the personal keys below are taken from it; every other
-- setting comes from this script's defaults, and Kaitun is switched on (initial load only). Bump cfgVer to overwrite old configs again.
local KEEP = { webhookUrl = true, pingId = true, uiKey = true, uiSize = true, censor = true, autoSave = true, codes = true, hookMythic = true, hookSecret = true, hookAlerts = true, hookDrops = true, dropMin = true }
local migrated = false
local function applyConfig(t)
	if type(t) ~= "table" then return end
	migrated = t.cfgVer ~= DEFAULT.cfgVer
	for k, v in pairs(t) do
		if migrated and not KEEP[k] then continue end
		-- an empty saved webhook must not wipe the built-in default: old configs saved "" before the default existed
		if k == "webhookUrl" and v == "" and DEFAULT[k] ~= "" then continue end
		-- "Spinystt" in Accept-from was the old auto-filled default; blank now means accept everyone
		if k == "tradeFrom" and v == "Spinystt" then continue end
		-- when the built-in default is the relay, a raw Discord webhook saved by an older version (the leaked one) is dropped for the relay
		if k == "webhookUrl" and DEFAULT[k] ~= "" and type(v) == "string" and v:find("discord.com/api/webhooks", 1, true) then continue end
		if DEFAULT[k] ~= nil and type(v) == type(DEFAULT[k]) then S[k] = v end
	end
end
pcall(function() applyConfig(HttpService:JSONDecode(readfile(SAVE))) end)
if migrated then S.kaitun = true end -- old config (or none newer): switch Kaitun on so nothing has to be set again
-- Kaitun decides when Raid starts (only once the heroes are ready), so a Raid mode saved by an older version must not run at load
if S.kaitun and S.mode == "Raid" then S.mode = "Infinite" end
S.running = false
S.autoSummon = false -- spends gems, so it never resumes by itself after a reload; turn it on by hand
S.autoCrest = false -- spends crest tokens, same rule
S.autoTrade = true -- on by default; only sends Limited/Secret gear, picked heroes and Beast Eggs, and only to the receiver below
if S.ahSellItem == "" then S.ahSellItem, S.ahSellQty, S.ahSellPrice, S.ahSellBuyout = "PET EGG", "1", "1", "1000000" end -- auction defaults over blanks saved by v1.0.8x
if S.ahSellHours == "2" then S.ahSellHours = "0.25" end -- v1.0.85 default was 2 h, now 15 min
if S.ahBuyName == "" then S.ahBuyName = "PET EGG" end
-- everyone runs the auction by default: Spinystt SELLS Pet Eggs (BUY NOW 1M), every other account BUYS from Spinystt
S.autoAuction = true
S.ahBuySeller = "Spinystt"
S.ahRole = player.Name:lower() == "spinystt" and "Seller" or "Buyer"
if S.ahBuyMax == "" then S.ahBuyMax = "1000000" end
if S.tradeTo == "" then S.tradeTo = "Spinystt" end -- default receiver / trusted sender
-- the receiver account itself must accept, not send to itself
if tostring(S.tradeTo):lower() == player.Name:lower() then S.tradeRole = "Receive" end
if S.banner ~= "Standard" then S.banner = "Limited: Clover Rivals" end -- older configs stored a banner id; only these two banners exist in the menu now
S.tier = ({ Normal = "Normal", Gold = "Gold", Diamond = "Diamond" })[S.tier] or "Normal"
local function shownName() return S.censor and "NCL HUB" or player.Name end -- the account name is hidden in the UI when Censor is on
-- Discord messages: the real name, hidden as a spoiler (||name||, tap to reveal) while Censor Username is on
local function hookName() return S.censor and ("||" .. player.Name .. "||") or player.Name end
local saved = ""
local function saveConfig()
	if not writefile then return false end
	ensureDir()
	saved = HttpService:JSONEncode(S)
	return pcall(writefile, SAVE, saved)
end
local alive, status, gui = true, "Ready", nil -- shown in the header pill until a feature writes its own status
local refresh -- set once the UI exists
local F = {} -- hooks shared between the UI and your code: set F.activity to show what the script is doing in the header pill
local function log(m) status = m end -- shown in the header pill while S.running is on

---------------------------------------------------------------- THEME + HELPERS
local T = {
	bg = Color3.fromRGB(11, 14, 27), panel = Color3.fromRGB(16, 20, 38), field = Color3.fromRGB(13, 17, 33),
	stroke = Color3.fromRGB(38, 46, 84), text = Color3.fromRGB(232, 236, 255), muted = Color3.fromRGB(128, 138, 172),
	accent = Color3.fromRGB(72, 92, 235), accent2 = Color3.fromRGB(128, 86, 242), green = Color3.fromRGB(134, 160, 255), -- "green" = the ON highlight, now ice-blue
	pink = Color3.fromRGB(240, 45, 100), idle = Color3.fromRGB(28, 34, 62),
}
local TOGGLE_ON = Color3.fromRGB(52, 62, 156)
local TOGGLE_EDGE = Color3.fromRGB(122, 140, 255)
local NAV_BLUE, NAV_VIOLET = Color3.fromRGB(79, 124, 255), Color3.fromRGB(139, 92, 246)
local NAV_EDGE, NAV_ICON_ON = Color3.fromRGB(124, 92, 255), Color3.fromRGB(147, 170, 255)
local EDGE, INP = Color3.fromRGB(35, 40, 72), Color3.fromRGB(9, 11, 23)

-- one running tween per object + property set: a new tween on the same properties cancels the old one
local activeTweens = setmetatable({}, { __mode = "k" })
local function tween(inst, secs, goals, style)
	local names = {}
	for p in pairs(goals) do names[#names + 1] = p end
	table.sort(names)
	local key, running = table.concat(names, ","), activeTweens[inst]
	if running and running[key] then pcall(function() running[key]:Cancel() end); running[key] = nil end
	if secs <= 0 then for p, v in pairs(goals) do pcall(function() inst[p] = v end) end return end
	pcall(function()
		if not running then running = {}; activeTweens[inst] = running end
		local tw = TweenService:Create(inst, TweenInfo.new(secs, style or Enum.EasingStyle.Quint, Enum.EasingDirection.Out), goals)
		running[key] = tw; tw:Play()
	end)
end
local function round(o, r) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 8); c.Parent = o; return c end
local function stroke(o, c, th)
	local s = Instance.new("UIStroke"); s.Color = c or T.stroke; s.Thickness = th or 1
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = o; return s
end
-- soft top-to-bottom shading for panels/cards
local function polish(o, k)
	local g = Instance.new("UIGradient"); g.Rotation = 90
	g.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(k or 214, (k or 214) + 2, (k or 214) + 12)); g.Parent = o; return g
end
local function pad(o, l, r, t, b)
	local p = Instance.new("UIPadding")
	p.PaddingLeft, p.PaddingRight, p.PaddingTop, p.PaddingBottom = UDim.new(0, l or 0), UDim.new(0, r or 0), UDim.new(0, t or 0), UDim.new(0, b or 0)
	p.Parent = o; return p
end
local function makeText(parent, text, size, color, font, xAlign)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1; l.Text = text; l.TextSize = size; l.TextColor3 = color
	l.Font = font or Enum.Font.Gotham; l.TextXAlignment = xAlign or Enum.TextXAlignment.Left; l.Parent = parent
	return l
end

gui = Instance.new("ScreenGui")
gui.Name = NAME; gui.ResetOnSpawn = false; gui.DisplayOrder = 200; gui.IgnoreGuiInset = true
if not pcall(function() gui.Parent = (gethui and gethui()) or CoreGui end) then gui.Parent = player:WaitForChild("PlayerGui") end

local W, H = 900, 540
local main = Instance.new("Frame")
main.Size = UDim2.fromOffset(W, H); main.AnchorPoint = Vector2.new(0.5, 0); main.Position = UDim2.fromScale(0.5, 0.08)
main.BackgroundColor3 = T.bg; main.BorderSizePixel = 0; main.Active = true; main.ClipsDescendants = true
main.Parent = gui
round(main, 14); stroke(main)
local uiScale = Instance.new("UIScale")
do
	local vp = Workspace.CurrentCamera.ViewportSize
	uiScale.Scale = tonumber(S.uiSize) or math.clamp(math.min(vp.X / 940, vp.Y / 600), 0.45, 1)
end
uiScale.Parent = main

-- window open: grows from 92% with a small overshoot while a cover in the window colour fades away
local function popIn()
	local rest = uiScale.Scale
	uiScale.Scale = rest * 0.92
	tween(uiScale, 0.32, { Scale = rest }, Enum.EasingStyle.Back)
	local veil = Instance.new("Frame")
	veil.Size = UDim2.fromScale(1, 1); veil.BackgroundColor3 = T.bg; veil.BackgroundTransparency = 0.25
	veil.BorderSizePixel = 0; veil.ZIndex = 100; veil.Parent = main
	round(veil, 14)
	tween(veil, 0.3, { BackgroundTransparency = 1 })
	task.delay(0.34, function() veil:Destroy() end)
end
popIn()


-- HEADER
local header = Instance.new("Frame")
header.Size = UDim2.new(1, -24, 0, 64); header.Position = UDim2.fromOffset(12, 8)
header.BackgroundColor3 = T.panel; header.BorderSizePixel = 0; header.Parent = main
round(header, 12); stroke(header); polish(header)
do
	local line = Instance.new("Frame")
	line.Size = UDim2.new(1, -28, 0, 2); line.Position = UDim2.new(0, 14, 1, -2)
	line.BackgroundColor3 = Color3.new(1, 1, 1); line.BorderSizePixel = 0; line.Parent = header
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, T.accent), ColorSequenceKeypoint.new(0.5, T.accent2), ColorSequenceKeypoint.new(1, T.pink) })
	g.Parent = line

	-- logo + title: same as the Blade Ball menu (dark tile, violet border, soft blue "NCL", "NCL HUB" in one colour)
	local box = Instance.new("Frame")
	box.Size = UDim2.fromOffset(40, 40); box.Position = UDim2.fromOffset(12, 12)
	box.BackgroundColor3 = Color3.new(1, 1, 1); box.BorderSizePixel = 0; box.Parent = header
	local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(0, 10); bc.Parent = box
	do local bg = Instance.new("UIGradient"); bg.Rotation = 45; bg.Color = ColorSequence.new(Color3.fromRGB(22, 28, 61), Color3.fromRGB(10, 14, 26)); bg.Parent = box end
	do local bs = stroke(box, Color3.fromRGB(128, 86, 242)); bs.Transparency = 0.5 end
	local mark = makeText(box, "NCL", 14, Color3.fromRGB(143, 162, 255), Enum.Font.GothamBlack, Enum.TextXAlignment.Center)
	mark.Size = UDim2.fromScale(1, 1)

	local title = makeText(header, TITLE, 22, Color3.fromRGB(143, 162, 255), Enum.Font.GothamBold)
	title.Size = UDim2.new(0, 170, 1, 0); title.Position = UDim2.fromOffset(60, 0)
	local div = Instance.new("Frame")
	div.Size = UDim2.fromOffset(1, 30); div.Position = UDim2.fromOffset(236, 17)
	div.BackgroundColor3 = T.stroke; div.BorderSizePixel = 0; div.Parent = header
end

-- drag by the whole header (Frame.Draggable only works on bare background and stutters)
local dragFrom, dragStart
header.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragFrom, dragStart = input.Position, main.Position
		local c
		c = input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then dragFrom = nil; c:Disconnect() end
		end)
	end
end)
local dragConn = UIS.InputChanged:Connect(function(input)
	if dragFrom and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		local d = input.Position - dragFrom
		main.Position = UDim2.new(dragStart.X.Scale, dragStart.X.Offset + d.X, dragStart.Y.Scale, dragStart.Y.Offset + d.Y)
	end
end)

local pill = Instance.new("Frame")
pill.Size = UDim2.fromOffset(480, 28); pill.Position = UDim2.fromOffset(246, 18)
pill.BackgroundColor3 = T.muted; pill.BackgroundTransparency = 0.88; pill.BorderSizePixel = 0; pill.Parent = header
round(pill, 14)
local pillEdge = stroke(pill, T.muted); pillEdge.Transparency = 0.6
local dot = Instance.new("Frame")
dot.AnchorPoint = Vector2.new(0, 0.5); dot.Size = UDim2.fromOffset(8, 8); dot.Position = UDim2.new(0, 12, 0.5, 0)
dot.BackgroundColor3 = T.muted; dot.BorderSizePixel = 0; dot.Parent = pill
round(dot, 4)
local stateLabel = makeText(pill, "IDLE", 12, T.muted, Enum.Font.GothamBold)
stateLabel.Size = UDim2.new(1, -36, 1, 0); stateLabel.Position = UDim2.fromOffset(28, 0); stateLabel.TextTruncate = Enum.TextTruncate.AtEnd

local function windowButton(x)
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(34, 34); b.Position = UDim2.fromOffset(x, 15)
	b.BackgroundColor3 = T.field; b.Text = ""; b.BorderSizePixel = 0; b.AutoButtonColor = false; b.Parent = header
	b.Font = Enum.Font.GothamBold; b.TextSize = 15; b.TextColor3 = T.text
	round(b, 8); polish(b, 200)
	local s = stroke(b)
	b.MouseEnter:Connect(function() tween(s, 0.12, { Color = T.accent }) end)
	b.MouseLeave:Connect(function() tween(s, 0.2, { Color = T.stroke }) end)
	return b
end
local function bar(parent, w, h, rot)
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5); f.Position = UDim2.fromScale(0.5, 0.5); f.Size = UDim2.fromOffset(w, h)
	f.BackgroundColor3 = T.text; f.BorderSizePixel = 0; f.Rotation = rot or 0; f.Parent = parent
end
local minimizeBtn = windowButton(790); bar(minimizeBtn, 14, 2)
local closeBtn = windowButton(832); bar(closeBtn, 17, 2, 45); bar(closeBtn, 17, 2, -45)

local body = Instance.new("Frame")
body.Size = UDim2.fromScale(1, 1); body.BackgroundTransparency = 1; body.Parent = main

-- COMPONENTS
local refreshers = {}
local function onRefresh(f) table.insert(refreshers, f) end
-- every toggle / dropdown / input / card title registers here, so the header search can find it and jump to it
local FEATURES = {}
local function reg(label, obj) FEATURES[#FEATURES + 1] = { label = label, obj = obj } end

local function MakeButton(text, color, parent)
	local b = Instance.new("TextButton")
	b.Text = text; b.Size = UDim2.new(1, 0, 0, 34); b.BackgroundColor3 = color; b.TextColor3 = T.text
	b.Font = Enum.Font.GothamSemibold; b.TextSize = 13; b.BorderSizePixel = 0; b.AutoButtonColor = false; b.Parent = parent
	round(b, 8)
	do local bs = Instance.new("UIStroke"); bs.Color = Color3.new(1, 1, 1); bs.Transparency = 0.85; bs.Thickness = 1
		bs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; bs.Parent = b end
	local g = Instance.new("UIGradient"); g.Rotation = 90
	g.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(205, 208, 226)); g.Parent = b
	-- hover / press feedback via the gradient, so it never fights ON/OFF colours
	local function shade(bottom, s) tween(g, s or 0.12, { Color = ColorSequence.new(Color3.new(1, 1, 1), bottom) }) end
	b.MouseEnter:Connect(function() shade(Color3.fromRGB(245, 246, 255)) end)
	b.MouseLeave:Connect(function() shade(Color3.fromRGB(205, 208, 226)) end)
	b.MouseButton1Down:Connect(function() shade(Color3.fromRGB(150, 154, 180), 0.06) end)
	b.MouseButton1Up:Connect(function() shade(Color3.fromRGB(245, 246, 255), 0.1) end)
	return b
end

-- ON/OFF row: caption "<text>: ON/OFF", switch track + knob on the right that slides with a small overshoot
local function MakeToggle(text, key, parent)
	local b = MakeButton(text, T.idle, parent)
	b.TextXAlignment = Enum.TextXAlignment.Left
	pad(b, 12)
	local led = Instance.new("Frame")
	led.AnchorPoint = Vector2.new(1, 0.5); led.Position = UDim2.new(1, -12, 0.5, 0); led.Size = UDim2.fromOffset(34, 18)
	led.BackgroundColor3 = T.stroke; led.BorderSizePixel = 0; led.ZIndex = 3; led.Parent = b
	round(led, 9)
	local knob = Instance.new("Frame")
	knob.AnchorPoint = Vector2.new(0, 0.5); knob.Position = UDim2.new(0, 2, 0.5, 0); knob.Size = UDim2.fromOffset(14, 14)
	knob.BackgroundColor3 = Color3.new(1, 1, 1); knob.BorderSizePixel = 0; knob.ZIndex = 4; knob.Parent = led
	round(knob, 7)
	local glow = Instance.new("UIStroke"); glow.Color = T.green; glow.Transparency = 1; glow.Parent = led
	local edge = stroke(b)
	local first = true
	reg(text, b)
	b.MouseButton1Click:Connect(function() S[key] = not S[key]; refresh() end)
	onRefresh(function()
		local on = S[key]
		b.Text = text .. ": " .. (on and "ON" or "OFF")
		if b.BackgroundColor3 ~= (on and TOGGLE_ON or T.idle) or first then
			local secs = first and 0 or 0.2
			b.BackgroundColor3 = on and TOGGLE_ON or T.idle
			tween(led, secs, { BackgroundColor3 = on and T.green or T.stroke })
			tween(glow, secs, { Transparency = on and 0.35 or 1 })
			tween(edge, secs, { Color = on and TOGGLE_EDGE or T.stroke, Transparency = on and 0.35 or 0.6 })
			tween(knob, first and 0 or 0.24, { Position = on and UDim2.new(0, 18, 0.5, 0) or UDim2.new(0, 2, 0.5, 0) }, Enum.EasingStyle.Back)
			first = false
		end
	end)
	return b
end

local function MakeInput(placeholder, key, parent, secret)
	local box = Instance.new("TextBox")
	box.PlaceholderText = placeholder; box.PlaceholderColor3 = T.muted; box.Size = UDim2.new(1, 0, 0, 38)
	box.BackgroundColor3 = INP; box.TextColor3 = T.text; box.Font = Enum.Font.Gotham; box.TextSize = 13
	box.TextXAlignment = Enum.TextXAlignment.Left; box.ClearTextOnFocus = false; box.BorderSizePixel = 0
	box.TextTruncate = Enum.TextTruncate.AtEnd; box.Parent = parent
	round(box, 10)
	local s = stroke(box, EDGE)
	reg(placeholder, box)
	local function show() box.Text = (secret and S[key] ~= "") and string.rep("•", 28) or S[key] end
	show()
	box.Focused:Connect(function() tween(s, 0.15, { Color = T.accent, Thickness = 1.5 }); box.Text = S[key] end)
	box.FocusLost:Connect(function() tween(s, 0.2, { Color = EDGE, Thickness = 1 }); S[key] = box.Text; show() end)
	pad(box, 12, 12)
	return box
end

local function MakeRow(parent, height)
	local r = Instance.new("Frame")
	r.Size = UDim2.new(1, 0, 0, height or 38); r.BackgroundTransparency = 1; r.Parent = parent
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Horizontal; l.VerticalAlignment = Enum.VerticalAlignment.Center
	l.Padding = UDim.new(0, 8); l.SortOrder = Enum.SortOrder.LayoutOrder; l.Parent = r
	return r
end
local function rowSize(count) return UDim2.new(1 / count, -(count - 1) * 8 / count, 1, 0) end

local function MakeSectionLabel(text, parent)
	local l = makeText(parent, text:upper(), 11, Color3.fromRGB(201, 208, 245), Enum.Font.GothamBold)
	l.Size = UDim2.new(1, 0, 0, 18)
	pad(l, 12)
	local b = Instance.new("Frame")
	b.Size = UDim2.fromOffset(4, 14); b.Position = UDim2.new(0, -12, 0.5, -7)
	b.BackgroundColor3 = Color3.new(1, 1, 1); b.BorderSizePixel = 0; b.Parent = l
	round(b, 2)
	local g = Instance.new("UIGradient"); g.Rotation = 90; g.Color = ColorSequence.new(NAV_BLUE, NAV_VIOLET); g.Parent = b
	local gl = stroke(b, NAV_VIOLET, 2); gl.Transparency = 0.6
	return l
end

local function note(text, parent)
	local l = makeText(parent, text, 12, T.muted)
	l.Size = UDim2.new(1, 0, 0, 0); l.AutomaticSize = Enum.AutomaticSize.Y; l.TextWrapped = true
	return l
end

-- DROPDOWN: field shows the choice + chevron; the list is a floating card (dark, violet edge) under the field,
-- rows = icon + bold caption, hover tint, check mark on the selected one. Outside clicks / tab switches close it.
local popup = Instance.new("ScrollingFrame")
popup.BackgroundColor3 = Color3.fromRGB(13, 16, 36); popup.BorderSizePixel = 0; popup.ScrollBarThickness = 3
popup.ScrollBarImageColor3 = NAV_VIOLET; popup.CanvasSize = UDim2.new(); popup.AutomaticCanvasSize = Enum.AutomaticSize.Y
popup.ZIndex = 50; popup.Visible = false; popup.Parent = main
round(popup, 12)
do local e = stroke(popup, NAV_EDGE); e.Transparency = 0.35 end
pad(popup, 6, 8, 6, 6)
do local l = Instance.new("UIListLayout"); l.Padding = UDim.new(0, 4); l.SortOrder = Enum.SortOrder.LayoutOrder; l.Parent = popup end
local popupOwner
local chevrons = {} -- field -> its chevron label, flipped while that field's list is open

local function closePopup()
	if popupOwner and chevrons[popupOwner] then chevrons[popupOwner].Rotation = 0 end
	popup.Visible = false; popupOwner = nil
end
-- rows: { { caption, icon, selected, onClick, extra(rowButton) } }
local function openPopup(anchor, rows)
	for _, c in ipairs(popup:GetChildren()) do if c:IsA("GuiButton") or c:IsA("TextLabel") or c:IsA("TextBox") then c:Destroy() end end
	-- search box on top of every list: typing narrows the rows (caption match, any part of the word)
	local search = Instance.new("TextBox")
	search.Size = UDim2.new(1, 0, 0, 32); search.LayoutOrder = 0; search.BackgroundColor3 = INP; search.BorderSizePixel = 0
	search.PlaceholderText = "Search..."; search.PlaceholderColor3 = T.muted; search.Text = ""; search.ClearTextOnFocus = false
	search.TextColor3 = T.text; search.Font = Enum.Font.Gotham; search.TextSize = 13; search.TextXAlignment = Enum.TextXAlignment.Left
	search.ZIndex = 51; search.Parent = popup
	round(search, 8); stroke(search, EDGE); pad(search, 10, 10)
	local items = {}
	search:GetPropertyChangedSignal("Text"):Connect(function()
		local q = search.Text:lower()
		for _, it in ipairs(items) do it.item.Visible = q == "" or it.cap:find(q, 1, true) ~= nil end
	end)
	for i, r in ipairs(rows) do
		local item = Instance.new("TextButton")
		item.Size = UDim2.new(1, 0, 0, 36); item.LayoutOrder = i; item.Text = ""; item.AutoButtonColor = false
		items[#items + 1] = { item = item, cap = tostring(r[1]):lower() }
		item.BackgroundColor3 = r[3] and Color3.fromRGB(44, 42, 104) or Color3.fromRGB(21, 25, 50)
		item.BorderSizePixel = 0; item.ZIndex = 51; item.Parent = popup
		round(item, 8)
		if r[3] then stroke(item, NAV_EDGE) end
		local ic = makeText(item, r[2] or "", 16, T.text, Enum.Font.GothamBold, Enum.TextXAlignment.Center)
		ic.Size = UDim2.fromOffset(30, 36); ic.Position = UDim2.fromOffset(6, 0); ic.ZIndex = 52
		local cap = makeText(item, r[1], 13, r[3] and Color3.new(1, 1, 1) or Color3.fromRGB(190, 196, 230), Enum.Font.GothamBlack)
		cap.Size = UDim2.new(1, -110, 1, 0); cap.Position = UDim2.fromOffset(42, 0); cap.ZIndex = 52; cap.TextTruncate = Enum.TextTruncate.AtEnd
		if r[3] then
			local check = makeText(item, "✓", 14, NAV_ICON_ON, Enum.Font.GothamBold, Enum.TextXAlignment.Right)
			check.AnchorPoint = Vector2.new(1, 0.5); check.Position = UDim2.new(1, -10, 0.5, 0); check.Size = UDim2.fromOffset(18, 18); check.ZIndex = 52
		end
		local rest, hover = item.BackgroundColor3, Color3.fromRGB(33, 39, 80)
		item.MouseEnter:Connect(function() if not r[3] then tween(item, 0.15, { BackgroundColor3 = hover }) end end)
		item.MouseLeave:Connect(function() if not r[3] then tween(item, 0.15, { BackgroundColor3 = rest }) end end)
		item.MouseButton1Click:Connect(r[4])
		if r[5] then r[5](item) end
	end
	if #rows == 0 then
		local e = makeText(popup, "Nothing here yet", 12, T.muted, Enum.Font.Gotham, Enum.TextXAlignment.Center)
		e.Size = UDim2.new(1, 0, 0, 32); e.ZIndex = 51
	end
	local sc = uiScale.Scale
	local pos = anchor.AbsolutePosition - main.AbsolutePosition
	local n = math.max(#rows, 1)
	-- WHAT: put the list under the field if it fits inside the window, otherwise above it, and shrink it to the room that is left.
	-- WHY: the window clips everything outside it, so a list opened near the bottom used to be cut off and could not be reached.
	local want = math.min(n * 40 + 8 + 38, 260)
	local top, fieldH = pos.Y / sc, anchor.AbsoluteSize.Y / sc
	local below = H - (top + fieldH) - 10
	local above = top - 10
	local h, y
	if below >= want or below >= above then
		h = math.max(math.min(want, below), 60); y = top + fieldH + 6
	else
		h = math.max(math.min(want, above), 60); y = top - h - 6
	end
	popup.Position = UDim2.fromOffset(pos.X / sc, y)
	popup.Size = UDim2.fromOffset(anchor.AbsoluteSize.X / sc, h)
	if popupOwner and popupOwner ~= anchor and chevrons[popupOwner] then chevrons[popupOwner].Rotation = 0 end
	popupOwner = anchor
	if chevrons[anchor] then chevrons[anchor].Rotation = 180 end
	popup.Visible = true
end

local function dropField(parent, placeholder)
	local f = Instance.new("TextButton")
	f.Size = UDim2.new(1, 0, 0, 40); f.BackgroundColor3 = INP; f.Text = ""; f.AutoButtonColor = false
	f.BorderSizePixel = 0; f.Parent = parent
	round(f, 10)
	local s = stroke(f, EDGE)
	local cap = makeText(f, placeholder, 13, T.muted, Enum.Font.GothamBold)
	cap.Size = UDim2.new(1, -50, 1, 0); cap.Position = UDim2.fromOffset(14, 0); cap.TextTruncate = Enum.TextTruncate.AtEnd
	local chev = makeText(f, "▼", 10, T.muted, Enum.Font.GothamBold, Enum.TextXAlignment.Center)
	chev.AnchorPoint = Vector2.new(1, 0.5); chev.Position = UDim2.new(1, -12, 0.5, 0); chev.Size = UDim2.fromOffset(18, 18)
	f.MouseEnter:Connect(function() tween(s, 0.12, { Color = T.accent }) end)
	f.MouseLeave:Connect(function() if popupOwner ~= f then tween(s, 0.2, { Color = EDGE }) end end)
	chevrons[f] = chev
	return f, cap
end

-- single-choice dropdown; label on the left, field on the right (DQR "MakeDropdownRow" layout)
local function MakeDropdown(label, key, options, parent)
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 40); row.BackgroundTransparency = 1; row.Parent = parent
	makeText(row, label, 13, T.text, Enum.Font.GothamSemibold).Size = UDim2.new(0.42, 0, 1, 0)
	local holder = Instance.new("Frame"); holder.BackgroundTransparency = 1
	holder.Size = UDim2.new(0.58, 0, 1, 0); holder.Position = UDim2.fromScale(0.42, 0); holder.Parent = row
	local f, cap = dropField(holder, "Select...")
	reg(label, row)
	f.MouseButton1Click:Connect(function()
		if popupOwner == f then return closePopup() end
		local rows = {}
		for _, o in ipairs(options) do
			rows[#rows + 1] = { o[1]:upper(), o[2], S[key] == o[1], function() S[key] = o[1]; closePopup(); refresh() end }
		end
		openPopup(f, rows)
	end)
	onRefresh(function()
		for _, o in ipairs(options) do
			if o[1] == S[key] then cap.Text = (o[2] and o[2] .. "  " or "") .. o[1]; cap.TextColor3 = T.green end
		end
	end)
	return row
end

-- multi-choice dropdown: the list stays open while you tick, saved as "Common,Rare"
local function MakeMultiDropdown(label, key, options, parent)
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 40); row.BackgroundTransparency = 1; row.Parent = parent
	makeText(row, label, 13, T.text, Enum.Font.GothamSemibold).Size = UDim2.new(0.42, 0, 1, 0)
	local holder = Instance.new("Frame"); holder.BackgroundTransparency = 1
	holder.Size = UDim2.new(0.58, 0, 1, 0); holder.Position = UDim2.fromScale(0.42, 0); holder.Parent = row
	local f, cap = dropField(holder, "None")
	reg(label, row)
	local function has(v) return ("," .. tostring(S[key]) .. ","):find("," .. v .. ",", 1, true) ~= nil end
	local function open()
		local rows = {}
		for _, o in ipairs(options) do
			rows[#rows + 1] = { o[1]:upper(), o[2], has(o[1]), function()
				local on = {}
				for _, x in ipairs(options) do if (x[1] == o[1]) ~= has(x[1]) then on[#on + 1] = x[1] end end
				S[key] = table.concat(on, ","); refresh(); open()
			end }
		end
		openPopup(f, rows)
	end
	f.MouseButton1Click:Connect(function()
		if popupOwner == f then return closePopup() end
		open()
	end)
	onRefresh(function()
		local on = {}
		for _, o in ipairs(options) do if has(o[1]) then on[#on + 1] = o[1] end end
		cap.Text = #on > 0 and table.concat(on, ", ") or "None"
		cap.TextColor3 = #on > 0 and T.green or T.muted
	end)
	return row
end

-- PAGES
local SIDEBAR_W, PAGE_X, PAGE_W, PAGE_H = 140, 162, 726, 444
local function createPage(title, subtitle)
	local p = Instance.new("ScrollingFrame")
	p.Size = UDim2.fromOffset(PAGE_W, PAGE_H); p.Position = UDim2.fromOffset(PAGE_X, 84)
	p.BackgroundColor3 = T.panel; p.BorderSizePixel = 0; p.ScrollBarThickness = 4; p.ScrollBarImageColor3 = T.accent
	p.CanvasSize = UDim2.new(); p.Visible = false; p.Parent = body
	round(p, 12); stroke(p); polish(p)
	pad(p, 16, 18, 14, 14)
	local l = Instance.new("UIListLayout"); l.SortOrder = Enum.SortOrder.LayoutOrder; l.Padding = UDim.new(0, 14); l.Parent = p
	l:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function() p.CanvasSize = UDim2.fromOffset(0, l.AbsoluteContentSize.Y + 28) end)
	p:GetPropertyChangedSignal("CanvasPosition"):Connect(closePopup)
	local head = Instance.new("Frame"); head.Size = UDim2.new(1, 0, 0, 42); head.BackgroundTransparency = 1; head.Parent = p
	makeText(head, title, 19, T.text, Enum.Font.GothamBold).Size = UDim2.new(1, 0, 0, 24)
	local sub = makeText(head, subtitle, 12, T.muted); sub.Size = UDim2.new(1, 0, 0, 16); sub.Position = UDim2.fromOffset(0, 25)
	return p
end

F.kaitunPage = createPage("Kaitun", "One switch: runs the whole new-account plan by itself.")
F.tradePage = createPage("Trade", "Send items to your other account, or accept them.")
local homePage = createPage("Summon", "Pull characters without the animation.")
local playPage = createPage("Autoplay", "Pick a mode and what to run inside it.")
local gamePage = createPage("Game", "Speed, battle and the secret boss popup.")
local rewardPage = createPage("Rewards", "Claim rewards and redeem codes.")
local petPage = createPage("Pets", "Hatch eggs and sell pets you do not need.")
local hookPage = createPage("Webhook", "Discord ping for mythic / secret pulls.")
local setPage = createPage("Setting", "Config, keybind and script control.")
F.teamPage = createPage("Team/Hero", "Pick which hero stands in each of the 4 team slots.")

-- SIDEBAR
local sidebar = Instance.new("Frame")
sidebar.Size = UDim2.fromOffset(SIDEBAR_W, 444); sidebar.Position = UDim2.fromOffset(12, 84)
sidebar.BackgroundColor3 = T.panel; sidebar.BorderSizePixel = 0; sidebar.Parent = body
round(sidebar, 14); stroke(sidebar); polish(sidebar)
pad(sidebar, 8, 8, 8, 8)
local tabBar = Instance.new("ScrollingFrame")
tabBar.Size = UDim2.new(1, 0, 1, -112); tabBar.BackgroundTransparency = 1; tabBar.BorderSizePixel = 0
tabBar.ScrollBarThickness = 3; tabBar.ScrollBarImageColor3 = T.accent2; tabBar.ScrollBarImageTransparency = 0.4
tabBar.CanvasSize = UDim2.new(); tabBar.AutomaticCanvasSize = Enum.AutomaticSize.Y; tabBar.Parent = sidebar
pad(tabBar, 0, 2, 2, 2)
do local l = Instance.new("UIListLayout"); l.SortOrder = Enum.SortOrder.LayoutOrder; l.Padding = UDim.new(0, 4); l.Parent = tabBar end

-- nav icons drawn from plain Frames inside an 18x18 box (always render, recolour like stroke: currentColor)
local function iconPart(box, x, y, w, h, o)
	o = o or {}
	local p = Instance.new("Frame")
	p.Size = UDim2.fromOffset(w, h); p.Position = UDim2.fromOffset(x, y); p.BackgroundColor3 = Color3.new(1, 1, 1)
	p.BorderSizePixel = 0; p.Rotation = o.rot or 0; p.Parent = box
	if o.radius then round(p, o.radius) end
	if o.hollow then p.BackgroundTransparency = 1; stroke(p, Color3.new(1, 1, 1), o.hollow) end
	return p
end
local function paintIcon(box, color, animate)
	for _, part in ipairs(box:GetDescendants()) do
		if part:IsA("Frame") then tween(part, animate and 0.2 or 0, { BackgroundColor3 = color }) end
		if part:IsA("UIStroke") then tween(part, animate and 0.2 or 0, { Color = color }) end
	end
end
-- one icon per tab name, drawn from rounded bars in an 18x18 box: iconPart(box, x, y, w, h, { radius, hollow, rot })
local navIcons = {
	["Home"] = function(b) -- rounded square + play chevron
		iconPart(b, 1, 1, 16, 16, { radius = 5, hollow = 1.5 })
		iconPart(b, 5, 6, 7, 2, { radius = 1, rot = 45 }); iconPart(b, 5, 11, 7, 2, { radius = 1, rot = -45 })
	end,
	["Summon"] = function(b) -- ring with a centre dot
		iconPart(b, 1, 1, 16, 16, { radius = 8, hollow = 1.5 }); iconPart(b, 7, 7, 4, 4, { radius = 2 })
	end,
	["Autoplay"] = function(b) -- play chevron in a rounded square
		iconPart(b, 1, 1, 16, 16, { radius = 5, hollow = 1.5 })
		iconPart(b, 5, 6, 7, 2, { radius = 1, rot = 45 }); iconPart(b, 5, 11, 7, 2, { radius = 1, rot = -45 })
	end,
	["Game"] = function(b) -- pad with two buttons
		iconPart(b, 1, 4, 16, 10, { radius = 5, hollow = 1.5 }); iconPart(b, 4, 8, 4, 2, { radius = 1 }); iconPart(b, 11, 7, 3, 3, { radius = 2 })
	end,
	["Rewards"] = function(b) -- gift box with ribbon
		iconPart(b, 2, 7, 14, 9, { radius = 2, hollow = 1.5 }); iconPart(b, 8, 3, 2, 13, { radius = 1 }); iconPart(b, 2, 6, 14, 2, { radius = 1 })
	end,
	["Pets"] = function(b) -- paw: pad + four toes
		iconPart(b, 5, 9, 8, 7, { radius = 4 }); iconPart(b, 1, 6, 3, 4, { radius = 2 }); iconPart(b, 5, 1, 3, 5, { radius = 2 })
		iconPart(b, 10, 1, 3, 5, { radius = 2 }); iconPart(b, 14, 6, 3, 4, { radius = 2 })
	end,
	["Misc"] = function(b) -- three dots
		iconPart(b, 3, 8, 3, 3, { radius = 2 }); iconPart(b, 8, 8, 3, 3, { radius = 2 }); iconPart(b, 13, 8, 3, 3, { radius = 2 })
	end,
	-- ready for your own tabs: name the tab the same and it gets the icon
	["Fishing"] = function(b) -- fish: oval body, tail, eye
		iconPart(b, 1, 5, 12, 8, { radius = 4, hollow = 1.5 }); iconPart(b, 11, 6, 6, 6, { radius = 1, rot = 45 }); iconPart(b, 4, 8, 2, 2, { radius = 1 })
	end,
	["Stats"] = function(b) -- three bars
		iconPart(b, 2, 9, 3, 7, { radius = 1 }); iconPart(b, 7, 4, 3, 12, { radius = 1 }); iconPart(b, 12, 7, 3, 9, { radius = 1 })
	end,
	["Merchant"] = function(b) -- shopping cart
		iconPart(b, 2, 3, 14, 8, { radius = 2, hollow = 1.5 }); iconPart(b, 4, 14, 3, 3, { radius = 2 }); iconPart(b, 11, 14, 3, 3, { radius = 2 })
	end,
	["Server"] = function(b) -- stacked server racks
		iconPart(b, 2, 2, 14, 5, { radius = 2, hollow = 1.5 }); iconPart(b, 2, 11, 14, 5, { radius = 2, hollow = 1.5 })
		iconPart(b, 5, 4, 2, 1, { radius = 1 }); iconPart(b, 5, 13, 2, 1, { radius = 1 })
	end,
	["Webhook"] = function(b) -- chat bubble
		iconPart(b, 1, 2, 16, 11, { radius = 4, hollow = 1.5 }); iconPart(b, 5, 13, 3, 4, { radius = 1 })
	end,
	["Setting"] = function(b) -- sliders
		iconPart(b, 2, 4, 14, 2, { radius = 1 }); iconPart(b, 11, 2, 6, 6, { radius = 3, hollow = 1.5 })
		iconPart(b, 2, 9, 14, 2, { radius = 1 }); iconPart(b, 4, 7, 6, 6, { radius = 3, hollow = 1.5 })
		iconPart(b, 2, 14, 14, 2, { radius = 1 }); iconPart(b, 9, 12, 6, 6, { radius = 3, hollow = 1.5 })
	end,
}

local tabs, currentTab = {}, nil
local curtain = Instance.new("Frame")
curtain.BackgroundColor3 = T.panel; curtain.BorderSizePixel = 0; curtain.ZIndex = 40; curtain.Visible = false; curtain.Parent = body
round(curtain, 12)
local enterId = 0
local function switchTab(i)
	local prev = currentTab
	currentTab = i
	closePopup()
	for k, t in ipairs(tabs) do
		local on = k == i
		t.page.Visible = on
		tween(t.page, 0, { Position = UDim2.fromOffset(PAGE_X, 84) })
		tween(t.btn, 0.2, { BackgroundTransparency = on and 0 or 0.975, TextColor3 = on and T.text or Color3.fromRGB(170, 179, 221) })
		t.bar.Visible = on
	end
	-- page slide + fade: in 18px from the right while a cover in the page colour fades away
	if prev and prev ~= i then
		local page, home = tabs[i].page, UDim2.fromOffset(PAGE_X, 84)
		enterId += 1
		local id = enterId
		page.Position = home + UDim2.fromOffset(18, 0)
		curtain.Size, curtain.Position, curtain.BackgroundTransparency, curtain.Visible = page.Size, page.Position, 0.2, true
		tween(page, 0.28, { Position = home })
		tween(curtain, 0.28, { Position = home, BackgroundTransparency = 1 })
		task.delay(0.32, function() if enterId == id then curtain.Visible = false end end)
	end
end
local function createTab(text, page)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, 0, 0, 40); b.BackgroundColor3 = Color3.new(1, 1, 1); b.BackgroundTransparency = 0.975
	b.Text = text; b.TextTransparency = 1; b.TextColor3 = Color3.fromRGB(170, 179, 221); b.BorderSizePixel = 0; b.AutoButtonColor = false; b.Parent = tabBar
	round(b, 10)
	local g = Instance.new("UIGradient"); g.Color = ColorSequence.new(NAV_BLUE, NAV_VIOLET); g.Transparency = NumberSequence.new(0.74, 0.9); g.Parent = b
	local edge = stroke(b, NAV_EDGE); edge.Transparency = 1
	local strip = Instance.new("Frame")
	strip.Size = UDim2.new(0, 3, 1, -12); strip.Position = UDim2.fromOffset(0, 6); strip.BackgroundColor3 = Color3.new(1, 1, 1)
	strip.BorderSizePixel = 0; strip.Visible = false; strip.Parent = b
	round(strip, 2)
	do local sg = Instance.new("UIGradient"); sg.Rotation = 90; sg.Color = ColorSequence.new(NAV_BLUE, NAV_VIOLET); sg.Parent = strip end
	do local gl = stroke(strip, NAV_VIOLET, 2); gl.Transparency = 0.6 end
	local content = Instance.new("Frame")
	content.Size = UDim2.new(1, -13, 1, 0); content.Position = UDim2.fromOffset(13, 0); content.BackgroundTransparency = 1; content.Parent = b
	do
		local l = Instance.new("UIListLayout"); l.FillDirection = Enum.FillDirection.Horizontal
		l.VerticalAlignment = Enum.VerticalAlignment.Center; l.SortOrder = Enum.SortOrder.LayoutOrder; l.Padding = UDim.new(0, 9); l.Parent = content
	end
	local iconBox = Instance.new("Frame"); iconBox.Size = UDim2.fromOffset(18, 18); iconBox.BackgroundTransparency = 1
	iconBox.LayoutOrder = 1; iconBox.Parent = content
	if navIcons[text] then navIcons[text](iconBox) end
	local cap = makeText(content, text, 13, Color3.fromRGB(170, 179, 221), Enum.Font.GothamBold)
	cap.Size = UDim2.new(1, -27, 1, 0); cap.LayoutOrder = 2
	b:GetPropertyChangedSignal("TextColor3"):Connect(function() cap.TextColor3 = b.TextColor3 end)
	local function syncActive(animate)
		tween(edge, animate and 0.2 or 0, { Transparency = strip.Visible and 0.62 or 1 })
		paintIcon(iconBox, strip.Visible and NAV_ICON_ON or Color3.fromRGB(170, 179, 221), animate)
	end
	strip:GetPropertyChangedSignal("Visible"):Connect(function() syncActive(true) end)
	syncActive(false)
	table.insert(tabs, { btn = b, page = page, bar = strip })
	local i = #tabs
	b.MouseButton1Click:Connect(function() switchTab(i) end)
	b.MouseEnter:Connect(function() if not strip.Visible then tween(b, 0.12, { TextColor3 = T.text, BackgroundTransparency = 0.92 }) end end)
	b.MouseLeave:Connect(function() if not strip.Visible then tween(b, 0.2, { TextColor3 = Color3.fromRGB(170, 179, 221), BackgroundTransparency = 0.975 }) end end)
end
createTab("Kaitun", F.kaitunPage)
createTab("Summon", homePage)
createTab("Autoplay", playPage)
createTab("Game", gamePage)
createTab("Team/Hero", F.teamPage)
createTab("Rewards", rewardPage)
createTab("Pets", petPage)
createTab("Trade", F.tradePage)
createTab("Webhook", hookPage)
createTab("Setting", setPage)

-- HEADER SEARCH: magnifier button left of minimize. Type a word, tap a result: the tab opens, scrolls to it and flashes it.
local searchBtn = windowButton(748)
do
	local ring = Instance.new("Frame"); ring.Size = UDim2.fromOffset(12, 12); ring.Position = UDim2.fromOffset(8, 8)
	ring.BackgroundTransparency = 1; ring.BorderSizePixel = 0; ring.Parent = searchBtn; round(ring, 6); stroke(ring, T.text, 2)
	local h = Instance.new("Frame"); h.Size = UDim2.fromOffset(7, 2); h.Position = UDim2.fromOffset(19, 22); h.Rotation = 45
	h.BackgroundColor3 = T.text; h.BorderSizePixel = 0; h.Parent = searchBtn
end
local searchPanel = Instance.new("Frame")
searchPanel.Size = UDim2.fromOffset(440, 330); searchPanel.Position = UDim2.fromOffset(450, 64); searchPanel.ZIndex = 70; searchPanel.Visible = false
searchPanel.BackgroundColor3 = Color3.fromRGB(13, 16, 36); searchPanel.BorderSizePixel = 0; searchPanel.Parent = main
round(searchPanel, 12); do local e = stroke(searchPanel, NAV_EDGE); e.Transparency = 0.35 end
local searchBox = Instance.new("TextBox")
searchBox.Size = UDim2.new(1, -20, 0, 36); searchBox.Position = UDim2.fromOffset(10, 10); searchBox.BackgroundColor3 = INP; searchBox.BorderSizePixel = 0
searchBox.PlaceholderText = "Search a feature..."; searchBox.PlaceholderColor3 = T.muted; searchBox.Text = ""; searchBox.ClearTextOnFocus = false
searchBox.TextColor3 = T.text; searchBox.Font = Enum.Font.Gotham; searchBox.TextSize = 14; searchBox.TextXAlignment = Enum.TextXAlignment.Left
searchBox.ZIndex = 71; searchBox.Parent = searchPanel
round(searchBox, 8); stroke(searchBox, EDGE); pad(searchBox, 12, 12)
local searchList = Instance.new("ScrollingFrame")
searchList.Size = UDim2.new(1, -20, 1, -64); searchList.Position = UDim2.fromOffset(10, 54); searchList.BackgroundTransparency = 1; searchList.BorderSizePixel = 0
searchList.ScrollBarThickness = 3; searchList.ScrollBarImageColor3 = NAV_VIOLET; searchList.CanvasSize = UDim2.new(); searchList.AutomaticCanvasSize = Enum.AutomaticSize.Y
searchList.ZIndex = 71; searchList.Parent = searchPanel
do local l = Instance.new("UIListLayout"); l.Padding = UDim.new(0, 4); l.SortOrder = Enum.SortOrder.LayoutOrder; l.Parent = searchList end
local function pageOf(obj)
	for k, t in ipairs(tabs) do if obj:IsDescendantOf(t.page) then return k, t.page end end
end
local function jumpTo(obj)
	local k, page = pageOf(obj)
	if not k then return end
	searchPanel.Visible = false
	switchTab(k)
	task.delay(0.35, function() -- after the page slide, so the positions are final
		if not alive then return end
		local y = (obj.AbsolutePosition.Y - page.AbsolutePosition.Y) / uiScale.Scale + page.CanvasPosition.Y - 70
		page.CanvasPosition = Vector2.new(0, math.max(0, y))
		-- the flash lives in `main`, not inside the row: a scale-sized child inside an auto-sizing card makes the card grow forever
		local sc, mp = uiScale.Scale, main.AbsolutePosition
		local fl = Instance.new("Frame"); fl.Size = UDim2.fromOffset(obj.AbsoluteSize.X / sc, obj.AbsoluteSize.Y / sc)
		fl.Position = UDim2.fromOffset((obj.AbsolutePosition.X - mp.X) / sc, (obj.AbsolutePosition.Y - mp.Y) / sc)
		fl.BackgroundColor3 = T.green; fl.BackgroundTransparency = 0.6
		fl.BorderSizePixel = 0; fl.ZIndex = 20; fl.Active = false; fl.Parent = main; round(fl, 10)
		tween(fl, 1.2, { BackgroundTransparency = 1 }); task.delay(1.3, function() fl:Destroy() end)
	end)
end
local function runSearch()
	for _, c in ipairs(searchList:GetChildren()) do if c:IsA("GuiButton") then c:Destroy() end end
	local q, shown = searchBox.Text:lower(), 0
	if q == "" then return end
	for _, f in ipairs(FEATURES) do
		if shown >= 12 then break end
		local k = f.obj.Parent and pageOf(f.obj)
		if k and tostring(f.label):lower():find(q, 1, true) then
			shown += 1
			local b = Instance.new("TextButton")
			b.Size = UDim2.new(1, 0, 0, 34); b.LayoutOrder = shown; b.AutoButtonColor = false; b.Text = ""
			b.BackgroundColor3 = Color3.fromRGB(21, 25, 50); b.BorderSizePixel = 0; b.ZIndex = 72; b.Parent = searchList; round(b, 8)
			local nm = makeText(b, tostring(f.label), 13, T.text, Enum.Font.GothamBold); nm.Size = UDim2.new(0.62, 0, 1, 0); nm.Position = UDim2.fromOffset(12, 0); nm.ZIndex = 73
			nm.TextTruncate = Enum.TextTruncate.AtEnd
			local tb = makeText(b, tabs[k].btn.Text, 11, T.muted, Enum.Font.GothamBold, Enum.TextXAlignment.Right); tb.Size = UDim2.new(0.34, 0, 1, 0); tb.Position = UDim2.new(0.66, 0, 0, 0); tb.ZIndex = 73
			b.MouseEnter:Connect(function() tween(b, 0.12, { BackgroundColor3 = Color3.fromRGB(33, 39, 80) }) end)
			b.MouseLeave:Connect(function() tween(b, 0.12, { BackgroundColor3 = Color3.fromRGB(21, 25, 50) }) end)
			b.MouseButton1Click:Connect(function() jumpTo(f.obj) end)
		end
	end
	if shown == 0 then
		local e = Instance.new("TextButton"); e.Size = UDim2.new(1, 0, 0, 30); e.BackgroundTransparency = 1; e.AutoButtonColor = false
		e.Text = "Nothing found"; e.TextColor3 = T.muted; e.Font = Enum.Font.Gotham; e.TextSize = 12; e.ZIndex = 72; e.Parent = searchList
	end
end
searchBox:GetPropertyChangedSignal("Text"):Connect(runSearch)
searchBtn.MouseButton1Click:Connect(function()
	closePopup()
	searchPanel.Visible = not searchPanel.Visible
	if searchPanel.Visible then searchBox.Text = ""; runSearch(); searchBox:CaptureFocus() end
end)

-- CARD: rounded surface with a title + one-line hint, its controls stacked inside (every section of every page)
local CARD = Color3.fromRGB(17, 20, 42)
local function Card(page, title, hint)
	local c = Instance.new("Frame")
	c.Size = UDim2.new(1, 0, 0, 0); c.AutomaticSize = Enum.AutomaticSize.Y; c.BackgroundColor3 = Color3.fromRGB(21, 26, 56)
	c.BorderSizePixel = 0; c.Parent = page
	round(c, 12); stroke(c, EDGE); polish(c, 200)
	pad(c, 16, 16, 14, 16)
	local l = Instance.new("UIListLayout"); l.Padding = UDim.new(0, 10); l.SortOrder = Enum.SortOrder.LayoutOrder; l.Parent = c
	local head = Instance.new("Frame"); head.BackgroundTransparency = 1; head.Size = UDim2.new(1, 0, 0, 20)
	head.AutomaticSize = Enum.AutomaticSize.Y; head.Parent = c
	local bar = Instance.new("Frame")
	bar.Size = UDim2.fromOffset(4, 16); bar.Position = UDim2.fromOffset(0, 2); bar.BackgroundColor3 = Color3.new(1, 1, 1)
	bar.BorderSizePixel = 0; bar.Parent = head
	round(bar, 2)
	do local g = Instance.new("UIGradient"); g.Rotation = 90; g.Color = ColorSequence.new(NAV_BLUE, NAV_VIOLET); g.Parent = bar end
	do local gl = stroke(bar, NAV_VIOLET, 2); gl.Transparency = 0.6 end
	local t = makeText(head, title, 14, T.text, Enum.Font.GothamBold); t.Size = UDim2.new(1, -14, 0, 20); t.Position = UDim2.fromOffset(14, 0)
	-- hints are not drawn any more: the pages were too crowded. The text is still passed in for anyone reading the code.
	reg(title, c)
	return c
end
local function pair(parent, a, b)
	local r = MakeRow(parent, 36)
	MakeToggle(a[1], a[2], r).Size = rowSize(2)
	MakeToggle(b[1], b[2], r).Size = rowSize(2)
	return r
end


---------------------------------------------------------------- GAME DATA (read from the game's own modules; every read is guarded)
-- WHAT: A holds all feature code. WHY: a Luau function can only have 200 locals, so state lives on one table instead of many locals.
local A = { RS = game:GetService("ReplicatedStorage") }
-- WHAT: require() a module without crashing if it is missing. WHY: the game may rename modules after an update.
function A.req(parent, name)
	local m = parent and parent:FindFirstChild(name)
	if not m then return nil end
	local ok, res = pcall(require, m)
	return ok and res or nil
end
A.Shared = A.RS:FindFirstChild("Shared")
A.Client = A.RS:FindFirstChild("Client")
A.Defs = A.req(A.Shared, "Defs") or {}
A.StoryM = A.req(A.Shared, "Story") or {}
A.RaidM = A.req(A.Shared, "Raid") or {}
A.RushM = A.req(A.Shared, "BossRush") or {}
A.ElemM = A.req(A.Shared, "ElemRush") or {}

-- WHAT: turn the game's lists into dropdown rows { value, icon }. icon is just extra text shown next to the value.
function A.options()
	local o = { banner = { { "Standard", "⭐" } }, stage = {}, diff = {}, raid = {}, rush = {}, elem = {} }
	for _, b in ipairs(A.Defs.Banners or {}) do if b.id then o.banner[#o.banner + 1] = { b.id, "🎴" } end end
	for i = 1, tonumber(A.StoryM.Count) or tonumber(A.StoryM.Count1) or 45 do
		local st = A.StoryM.Stages and A.StoryM.Stages[i]
		o.stage[#o.stage + 1] = { tostring(i), st and st.code or "" }
	end
	for _, d in ipairs(A.StoryM.Diffs or {}) do o.diff[#o.diff + 1] = { d.name, "" } end
	for i, r in ipairs(A.RaidM.List or {}) do
		local id = type(r) == "table" and (r.key or r.id or r.boss) or r
		if id then o.raid[#o.raid + 1] = { tostring(id), type(r) == "table" and r.name or "" } end
	end
	for i, r in ipairs(A.RushM.Rushes or {}) do
		local id = type(r) == "table" and (r.id or r.key) or r
		o.rush[#o.rush + 1] = { tostring(id or i), type(r) == "table" and r.name or "" }
	end
	for i, r in ipairs(A.ElemM.List or {}) do
		local id = type(r) == "table" and (r.key or r.id) or r
		if id then o.elem[#o.elem + 1] = { tostring(id), type(r) == "table" and r.name or "" } end
	end
	return o
end
A.opt = A.options()
-- WHAT: names of every mythic that can be the Standard banner's featured hero. WHY: that banner rotates through all of them
-- (period 1200 s), so the ban list has to offer the whole pool, not a fixed few.
A.opt.mythic, A.heroName = {}, {}
for _, key in ipairs(A.Defs.FeaturedPool and A.Defs.FeaturedPool.keys or {}) do
	local c = A.Defs.Chars and A.Defs.Chars[key]
	local nm = c and c.name or tostring(key)
	A.opt.mythic[#A.opt.mythic + 1] = { nm, "" }
	A.heroName[key] = nm
end
table.sort(A.opt.mythic, function(a, b) return a[1] < b[1] end)
-- WHAT: every hero name for the Team/Hero slot pickers, "(keep)" first (= leave that slot as it is).
A.opt.hero, A.heroKey = {}, {} -- heroKey: hero name -> key, used by the slot loop
for key, c in pairs(A.Defs.Chars or {}) do
	if c.name and not A.heroKey[c.name] then A.heroKey[c.name] = key; A.opt.hero[#A.opt.hero + 1] = { c.name, "" } end
end
table.sort(A.opt.hero, function(a, b) return a[1] < b[1] end)
A.opt.heroPick = table.clone(A.opt.hero) -- same list for the awaken picker (no "(keep)")
table.insert(A.opt.hero, 1, { "(keep)", "" })
if #A.opt.diff == 0 then A.opt.diff = { { "NORMAL", "" }, { "HARD", "" } } end
if S.raidBoss == "" and A.opt.raid[1] then S.raidBoss = A.opt.raid[1][1] end
if S.rushId == "" and A.opt.rush[1] then S.rushId = A.opt.rush[1][1] end
if S.elemKey == "" and A.opt.elem[1] then S.elemKey = A.opt.elem[1][1] end

-- WHAT: one-tap choice row, a button per option with the picked one lit. WHY: a dropdown needs two taps, this needs one.
function A.segment(label, key, options, parent)
	-- the one-tap button rows looked odd, so every choice is a dropdown again (same name kept so the calls below did not change)
	return MakeDropdown(label, key, options, parent)
end

-- WHAT: number picker with - / + buttons (big steps and small steps). WHY: picking stage 37 from a 45-row list is slow.
-- The value is kept as text in S[key]; `extra(n)` returns a short caption (the stage code) shown next to the number.
function A.stepper(label, key, min, max, parent, extra)
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 40); row.BackgroundTransparency = 1; row.Parent = parent
	makeText(row, label, 13, T.text, Enum.Font.GothamSemibold).Size = UDim2.new(0.3, 0, 1, 0)
	local holder = Instance.new("Frame"); holder.BackgroundTransparency = 1
	holder.Size = UDim2.new(0.7, 0, 1, 0); holder.Position = UDim2.fromScale(0.3, 0); holder.Parent = row
	local l = Instance.new("UIListLayout"); l.FillDirection = Enum.FillDirection.Horizontal
	l.VerticalAlignment = Enum.VerticalAlignment.Center; l.Padding = UDim.new(0, 6); l.SortOrder = Enum.SortOrder.LayoutOrder; l.Parent = holder
	local value
	local function step(txt, d, order)
		local b = MakeButton(txt, T.idle, holder)
		b.Size = UDim2.fromOffset(44, 34); b.LayoutOrder = order; b.Font = Enum.Font.GothamBold
		b.MouseButton1Click:Connect(function()
			S[key] = tostring(math.clamp((tonumber(S[key]) or min) + d, min, max)); refresh()
		end)
	end
	step("-5", -5, 1); step("-1", -1, 2)
	value = makeText(holder, "", 13, T.green, Enum.Font.GothamBold, Enum.TextXAlignment.Center)
	value.Size = UDim2.new(1, -4 * 50 - 3 * 6, 0, 34); value.LayoutOrder = 3
	step("+1", 1, 4); step("+5", 5, 5)
	onRefresh(function()
		local n = tonumber(S[key]) or min
		value.Text = tostring(n) .. (extra and ("  " .. tostring(extra(n))) or "")
	end)
	return row
end

---------------------------------------------------------------- PAGES CONTENT
do
	-- live line at the top of Home: what the script just did and how many pulls this session
	local c = Card(homePage, "Status")
	local line = note("", c)
	onRefresh(function() line.Text = (S.running and status or "Idle") .. "   |   pulls this session: " .. A.pulls end)
end
do
	-- account card: name (hidden while Censor Username is on, Setting tab), level and the currencies, read from the game's own data
	local c = Card(homePage, "Account")
	local line = note("", c)
	local function n(v) return tostring(math.floor(tonumber(v) or 0)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "") end
	local UI = A.req(A.Client, "UI")
	onRefresh(function()
		local d = UI and UI.Data and UI.Data() or {}
		line.Text = ("%s   |   %s\nGems %s   |   Ore %s   |   Crest tokens %s"):format(shownName(), A.levelText(d), n(d.gems), n(d.ore), n(d.crestTokens))
	end)
end
do
	local c = Card(homePage, "Auto Summon")
	MakeToggle("Auto Summon", "autoSummon", c)
	MakeToggle("Get Yuno + Asta (new account)", "autoStarter", c)
	A.segment("Banner", "banner", { { "Standard" }, { "Limited: Clover Rivals" } }, c)
	A.segment("Luck", "tier", { { "Normal" }, { "Gold" }, { "Diamond" } }, c)
	A.segment("Amount", "summonCount", { { "1" }, { "10" }, { "50" } }, c)
	MakeToggle("Stop when I get a Mythic", "stopMythic", c)
	MakeMultiDropdown("Ban hero (Standard)", "banHeroes", A.opt.mythic, c)
	MakeToggle("Skip Animation", "skipAnim", c)
	MakeToggle("Hide Summon Screen", "hideSummon", c)
end
do
	local c = Card(petPage, "Hatch Eggs", "Hatches pet eggs without the animation, as many per call as you pick.")
	MakeToggle("Auto Hatch Egg", "autoHatch", c)
	MakeDropdown("Eggs per hatch", "hatchCount", { { "1" }, { "5" }, { "10" } }, c)
	MakeToggle("Auto Use Best Pet", "autoPet", c)
end
do
	local c = Card(petPage, "Sell Pets", "Sells the pets from each hatch that have one of the rarities ticked below. Keeps the equipped pet, shiny, starred and first-of-a-kind pets.")
	MakeToggle("Auto Sell Pets", "autoSell", c)
	MakeMultiDropdown("Sell rarity", "sellRarity", { { "Rare" }, { "Epic" }, { "Legendary" }, { "Mythic" } }, c)
end
do
	local c = Card(petPage, "Fuse Pets", "Merges spare copies of the same pet into the best one (+1 star each, max 5). Never uses the equipped, shiny, starred or S-roll copies as food.")
	MakeToggle("Auto Fuse Duplicates", "autoFuse", c)
end
do
	local c = Card(gamePage, "Keep Alive", "Anti-AFK stops the idle kick. Auto Rejoin goes back into the game after a disconnect and reloads this script (keep the .lua in your executor workspace).")
	MakeToggle("Anti-AFK", "antiAfk", c)
	MakeToggle("Auto Rejoin", "autoRejoin", c)
end
do
	local c = Card(F.kaitunPage, "Kaitun", "ON: get Yuno + Asta, team = Senku / Yuno / Asta / Giorno, awaken Senku + Giorno (needs a Legendary+ crest on both), Auto Crest on all four, Auto Hatch pets until a mythic pet drops, then Autoplay farms Infinite until all that is done and the levels are reached (Yuno + Asta 60, Senku + Giorno 75), then goes to Raid: Twin Devils (Normal) until Yuno + Asta have their medals, then Gun Devil.")
	MakeToggle("Kaitun", "kaitun", c)
end
do
	local c = Card(F.teamPage, "Team Slots", "Left to right = Slot 1-4 in the game. Pick a hero per slot and the script keeps the team on them (only heroes you own). (keep) leaves that slot alone.")
	MakeToggle("Auto Equip Team Slots", "autoTeam", c)
	MakeDropdown("Slot 1 (Back L)", "slot1", A.opt.hero, c)
	MakeDropdown("Slot 2 (Back R)", "slot2", A.opt.hero, c)
	MakeDropdown("Slot 3 (Front R)", "slot3", A.opt.hero, c)
	MakeDropdown("Slot 4 (Front L)", "slot4", A.opt.hero, c)
end
do
	local c = Card(F.tradePage, "Auto Trade", "Both accounts must be in the same server and run this script. SEND asks the receiver and puts the items in; RECEIVE accepts only from the names you list. It never resumes by itself after a reload.")
	MakeToggle("Auto Trade", "autoTrade", c)
	A.segment("Role", "tradeRole", { { "Send" }, { "Receive" } }, c)
	MakeInput("Receiver name (Send role)", "tradeTo", c)
	MakeInput("Accept trades from (Receive role, names split by commas; blank = accept everyone)", "tradeFrom", c)
	MakeToggle("Send gear (tradeable, not worn, not locked)", "tradeGear", c)
	MakeMultiDropdown("Send these hero copies (none picked = every unused TRADEABLE copy)", "tradeHeroes", A.opt.heroPick, c)
end
do
	local c = Card(F.tradePage, "Auction", "Needs level 50. SELL puts one auction up (1 h) for the first thing in your bag whose name contains the text, at your start price. BUY buys the cheapest BUY NOW auction that matches the name, is by the seller you type (blank = anyone) and costs at most your max price. Mail (items you won, gems you earned) is claimed every 2 minutes.")
	MakeToggle("Auto Auction", "autoAuction", c)
	A.segment("Role", "ahRole", { { "Seller" }, { "Buyer" } }, c)
	MakeInput("SELLER: item name (e.g. PET EGG, BEAST EGG)", "ahSellItem", c)
	MakeInput("SELLER: amount (how many)", "ahSellQty", c)
	MakeInput("SELLER: start price (gems)", "ahSellPrice", c)
	MakeInput("SELLER: BUY NOW price (gems, blank = none)", "ahSellBuyout", c)
	A.segment("SELLER: how long (hours)", "ahSellHours", { { "0.25" }, { "0.5" }, { "1" }, { "2" } }, c)
	MakeInput("BUYER: seller username to buy from", "ahBuySeller", c)
	MakeInput("BUYER: item name", "ahBuyName", c)
	MakeInput("BUYER: max BUY NOW price (gems)", "ahBuyMax", c)
end
do
	local c = Card(F.teamPage, "Auto Gear", "Keeps the best gear on your party (2 slots each): Yuno gets the best items, then Asta, then the other heroes. Gear worn by someone else gets moved over.")
	MakeToggle("Auto Equip Gear", "autoGear", c)
	MakeToggle("Auto Upgrade worn gear to +5", "autoUpgradeGear", c)
	MakeToggle("Auto Lock Mythic gear", "autoLockMythic", c)
	MakeToggle("Auto Reforge worn Mythic/Limited/Secret to tier S", "autoReforge", c)
end
do
	local c = Card(F.teamPage, "Auto Sell Gear", "Sells Common and Epic gear. Legendary is kept until all 8 heroes (both parties) wear 2 Legendary+ pieces each; after that Legendary rolled A / B / C / D is sold too (keeps only S). All Mythic is kept. It uses the game's own auto sell as it drops and clears what is already in the bag. Worn and locked pieces stay. Limited / Secret gear is never sold.")
	MakeToggle("Auto Sell Gear", "autoSellGear", c)
end
do
	local c = Card(F.teamPage, "Auto Awaken", "Pick the heroes to awaken. They get XP scrolls up to the level cap, then awaken by themselves (gems, or a medal: crafted with ore when the game allows it).")
	MakeToggle("Auto Awaken", "autoAwaken", c)
	MakeMultiDropdown("Heroes to awaken", "awakenHeroes", A.opt.heroPick, c)
end
do
	-- food names for the Kitchen pickers; A.mealId maps a name back to the game's food id
	local Ramen = A.req(A.Shared, "Ramen")
	A.mealId = {}
	local cookOpts, eatOpts = {}, { { "(none)", "" } }
	for _, m in ipairs(Ramen and Ramen.Meals or {}) do
		A.mealId[m.name] = m.id
		cookOpts[#cookOpts + 1] = { m.name, "" }
		eatOpts[#eatOpts + 1] = { m.name, "" }
	end
	local c = Card(gamePage, "Kitchen", "Pick the foods yourself: nothing is cooked or eaten until you choose. Auto Cook cooks as many of the picked foods as your ingredients allow. Auto Eat keeps the picked food running, topped up to 5 h (only one food can run at a time, and different foods do not stack).")
	MakeToggle("Auto Cook", "autoCook", c)
	MakeMultiDropdown("Foods to cook", "cookFoods", cookOpts, c)
	MakeToggle("Auto Eat", "autoEat", c)
	MakeDropdown("Food to eat", "eatFood", eatOpts, c)
end
do
	local c = Card(gamePage, "New Account", "On a fresh account: takes the free x10 summon and finishes the tutorial (+500 gems) by itself. Does nothing once the tutorial is done.")
	MakeToggle("Auto Finish Tutorial", "autoTutorial", c)
end
do
	local c = Card(homePage, "Hero Upgrades", "Spends spare copies as +1 grade (the APPLY +1 button) every 30 s.")
	MakeToggle("Auto Apply +1", "autoApply", c)
	MakeToggle("Auto Level Up (team, XP scrolls)", "autoLevel", c)
end
do
	local rars = {}
	local Crests = A.req(A.Shared, "Crests")
	for i, r in ipairs(Crests and Crests.Rarities or {}) do if i > 1 then rars[#rars + 1] = { r.name, "" } end end
	local c = Card(homePage, "Auto Crest", "Rolls crests (1 token each) only on heroes that have no crest yet or one below the wanted rarity. A hero that already has that rarity or better is skipped. Switches itself off when every hero is done or tokens run out.")
	MakeToggle("Auto Crest", "autoCrest", c)
	MakeMultiDropdown("Heroes (none = team)", "crestHeroes", A.opt.heroPick, c)
	MakeDropdown("Stop at", "crestRarity", rars, c)
end
do
	local c = Card(gamePage, "Battle")
	MakeToggle("Auto Speed", "autoSpeed", c)
	A.segment("Speed", "speed", { { "1x" }, { "2x" }, { "3x" } }, c)
	MakeToggle("Auto Battle", "autoBattle", c)
end
do
	local c = Card(gamePage, "Secret Boss")
	MakeToggle("Auto Accept Secret Boss", "secretBoss", c)
end
do
	local c = Card(rewardPage, "Rewards")
	MakeToggle("Auto Claim", "autoClaim", c)
	MakeToggle("Auto Claim Fighter Index", "autoIndex", c)
	MakeToggle("Auto Redeem Codes", "autoRedeem", c)
	MakeInput("Codes, comma separated", "codes", c)
	local b = MakeButton("Redeem Codes Now", T.accent, MakeRow(c, 38)); b.Size = rowSize(1); b.Font = Enum.Font.GothamBold
	b.MouseButton1Click:Connect(function() task.spawn(A.redeem, true) end)
end
do
	local c = Card(playPage, "Autoplay", "Enters the mode again whenever you are not inside a run.")
	MakeToggle("Autoplay", "autoplay", c)
	MakeDropdown("Mode", "mode", { { "Story", "📖" }, { "Infinite", "♾️" }, { "Raid", "⚔️" }, { "Boss Rush", "👹" }, { "Elemental Rush", "🔥" }, { "World Boss", "😈" } }, c)
	A.segment("After a run", "resultAction", { { "Off" }, { "Auto Retry" }, { "Auto Next" } }, c)
end
-- WHAT: each mode gets its own card that is only visible while that mode is picked, so the page stays short.
-- HOW: the card is hidden / shown from onRefresh, which runs on every change.
function A.modeCard(mode, title, hint)
	local c = Card(playPage, title, hint)
	onRefresh(function() c.Visible = S.mode == mode end)
	return c
end
do
	local c = A.modeCard("Story", "Story", "Pick the stage with the buttons. Auto Retry replays it, Auto Next goes on.")
	MakeDropdown("Stage", "storyStage", A.opt.stage, c)
	A.segment("Difficulty", "storyDiff", A.opt.diff, c)
end
do
	local c = A.modeCard("Infinite", "Infinite", "Nothing to pick. Leaves any story map and goes back to infinite waves.")
end
do
	local c = A.modeCard("Raid", "Raid", "Creates a solo raid on the boss below and starts it.")
	MakeDropdown("Boss", "raidBoss", A.opt.raid, c)
	MakeToggle("Instant replay (skip the result wait)", "raidFast", c)
end
do
	local c = A.modeCard("Boss Rush", "Boss Rush", "Starts the rush below once its cooldown is over.")
	MakeDropdown("Boss Rush", "rushId", A.opt.rush, c)
end
do
	local c = A.modeCard("Elemental Rush", "Elemental Rush", "Starts the element below (3 wins per day count).")
	MakeDropdown("Element", "elemKey", A.opt.elem, c)
end
do
	local c = A.modeCard("World Boss", "World Boss", "Joins the current world boss fight.")
end
do
	local c = Card(hookPage, "Discord")
	MakeInput("Webhook URL", "webhookUrl", c, true)
	MakeInput("Discord user id to ping", "pingId", c)
	MakeToggle("Send Mythic pulls", "hookMythic", c)
	MakeToggle("Send Secret pulls", "hookSecret", c)
	MakeToggle("Send alerts (stopped / disconnected)", "hookAlerts", c)
	MakeToggle("Send stage drops", "hookDrops", c)
	local Meta = A.req(A.Shared, "Meta")
	local rars = {}
	for i, g in ipairs(Meta and Meta.GearRarities or {}) do if i >= 4 then rars[#rars + 1] = { g.name, "" } end end
	MakeDropdown("Drops from rarity", "dropMin", rars, c)
	local b = MakeButton("Send Test", T.accent, MakeRow(c, 38)); b.Size = rowSize(1); b.Font = Enum.Font.GothamBold
	b.MouseButton1Click:Connect(function()
		task.spawn(A.hook, "", { A.hitEmbed({ key = "masked", stars = 5, new = true }, { name = "Masked Ninja (test)", class = "fighter" }, false, 4) })
	end)
end
do
	local c = Card(setPage, "Interface", "Key that hides / shows this window. Drag the ◢ in the window's bottom right corner to resize it.")
	MakeDropdown("Toggle UI key", "uiKey", { { "RightShift", "⌨️" }, { "RightControl", "⌨️" }, { "LeftAlt", "⌨️" }, { "Insert", "⌨️" }, { "F1", "⌨️" } }, c)
	pair(c, { "Auto Hide", "autoHide" }, { "Censor Username", "censor" })
	local reset = MakeButton("Reset Window Size", T.accent, MakeRow(c, 38)); reset.Size = rowSize(1); reset.Font = Enum.Font.GothamBold
	reset.MouseButton1Click:Connect(function() if F.resetSize then F.resetSize() end end)
end
-- WHAT: copy all settings as one line of text (Export) and load them back from pasted text (Import), e.g. to move a setup to another account.
-- The webhook URL and ping id are left out of the export so a shared config does not leak them; the account's own values stay when importing.
do
	local c = Card(setPage, "Config", "Export copies your settings to the clipboard. Paste a config below and press Import to load it.")
	MakeInput("Paste config here", "cfgPaste", c)
	local row = MakeRow(c, 38)
	local ex = MakeButton("Export (copy)", T.accent, row); ex.Size = rowSize(2); ex.Font = Enum.Font.GothamBold
	local im = MakeButton("Import", T.accent, row); im.Size = rowSize(2); im.Font = Enum.Font.GothamBold
	local function flash(b, txt, old) b.Text = txt; task.delay(1.5, function() b.Text = old end) end
	ex.MouseButton1Click:Connect(function()
		local t = HttpService:JSONDecode(HttpService:JSONEncode(S))
		t.running, t.webhookUrl, t.pingId, t.cfgPaste = nil, nil, nil, nil
		if setclipboard then setclipboard(HttpService:JSONEncode(t)) end
		flash(ex, setclipboard and "Copied!" or "No clipboard", "Export (copy)")
	end)
	im.MouseButton1Click:Connect(function()
		local ok, t = pcall(HttpService.JSONDecode, HttpService, S.cfgPaste)
		if not ok or type(t) ~= "table" then return flash(im, "Bad config", "Import") end
		t.webhookUrl, t.pingId, t.cfgPaste, t.running = nil, nil, nil, nil
		applyConfig(t)
		S.autoSummon, S.autoCrest = false, false -- spend gems / tokens, so a config never switches them on by itself
		if S.banner ~= "Standard" then S.banner = "Limited: Clover Rivals" end
		S.cfgPaste = ""
		refresh()
		saveConfig()
		flash(im, "Imported", "Import")
	end)
end


-- sidebar bottom: Discord (logo + caption), click copies the invite
local discordBtn = MakeButton("", Color3.fromRGB(88, 101, 242), sidebar)
discordBtn.AnchorPoint = Vector2.new(0, 1); discordBtn.Size = UDim2.new(1, 0, 0, 40); discordBtn.Position = UDim2.fromScale(0, 1)
do
	local ks = stroke(discordBtn, Color3.fromRGB(121, 131, 245))
	discordBtn.MouseEnter:Connect(function() ks.Color = Color3.fromRGB(190, 197, 255) end)
	discordBtn.MouseLeave:Connect(function() ks.Color = Color3.fromRGB(121, 131, 245) end)
	local cap = makeText(discordBtn, "DISCORD", 13, Color3.new(1, 1, 1), Enum.Font.GothamBold, Enum.TextXAlignment.Center)
	cap.Size = UDim2.fromScale(1, 1)
	discordBtn.MouseButton1Click:Connect(function()
		if setclipboard then setclipboard(DISCORD_INVITE) end
		cap.Text = "COPIED!"
		task.delay(1.5, function() if cap.Parent then cap.Text = "DISCORD" end end)
	end)
end
do -- sidebar info card (Roblox user + version), purely visual
	local ic = Instance.new("Frame"); ic.AnchorPoint = Vector2.new(0, 1); ic.Size = UDim2.new(1, 0, 0, 58)
	ic.Position = UDim2.new(0, 0, 1, -46); ic.BackgroundColor3 = Color3.fromRGB(21, 26, 56); ic.BorderSizePixel = 0; ic.Parent = sidebar
	round(ic, 10); stroke(ic, EDGE); polish(ic, 200)
	local av = Instance.new("Frame"); av.Size = UDim2.fromOffset(26, 26); av.Position = UDim2.fromOffset(8, 6)
	av.BackgroundColor3 = Color3.new(1, 1, 1); av.BorderSizePixel = 0; av.Parent = ic; round(av, 13)
	do local g = Instance.new("UIGradient"); g.Rotation = 45; g.Color = ColorSequence.new(NAV_BLUE, NAV_VIOLET); g.Parent = av end
	local ini = makeText(av, "", 12, Color3.new(1, 1, 1), Enum.Font.GothamBold, Enum.TextXAlignment.Center)
	ini.Size = UDim2.fromScale(1, 1)
	local cap = makeText(ic, "ROBLOX USER", 9, T.muted, Enum.Font.GothamBold); cap.Size = UDim2.new(1, -46, 0, 11); cap.Position = UDim2.fromOffset(40, 6)
	local nm = makeText(ic, "", 12, T.text, Enum.Font.GothamBold); nm.Size = UDim2.new(1, -46, 0, 14); nm.Position = UDim2.fromOffset(40, 18)
	nm.TextTruncate = Enum.TextTruncate.AtEnd
	onRefresh(function() nm.Text = shownName(); ini.Text = string.upper(string.sub(shownName(), 1, 1)) end)
	local dv = Instance.new("Frame"); dv.Size = UDim2.new(1, -16, 0, 1); dv.Position = UDim2.fromOffset(8, 36)
	dv.BackgroundColor3 = EDGE; dv.BorderSizePixel = 0; dv.Parent = ic
	local vc = makeText(ic, "VERSION", 9, T.muted, Enum.Font.GothamBold); vc.Size = UDim2.new(0.5, 0, 0, 16); vc.Position = UDim2.fromOffset(10, 40)
	local vb = Instance.new("Frame"); vb.Size = UDim2.fromOffset(44, 16); vb.AnchorPoint = Vector2.new(1, 0); vb.Position = UDim2.new(1, -8, 0, 40)
	vb.BackgroundColor3 = T.accent; vb.BackgroundTransparency = 0.7; vb.BorderSizePixel = 0; vb.Parent = ic; round(vb, 8)
	local vt = makeText(vb, VERSION, 10, Color3.fromRGB(190, 200, 255), Enum.Font.GothamBold, Enum.TextXAlignment.Center); vt.Size = UDim2.fromScale(1, 1)
end
local unloadBtn
local unloadBtn
do
	local c = Card(setPage, "Script", "Removes the window and stops everything.")
	unloadBtn = MakeButton("Unload Script", Color3.fromRGB(194, 31, 74), c); unloadBtn.Font = Enum.Font.GothamBold
end

---------------------------------------------------------------- FEATURES
-- WHAT: call a RemoteFunction under ReplicatedStorage.Remotes and return the reply table (nil if anything fails).
-- WHY: every game action is a remote call; pcall keeps one failed call from killing the farm loop.
function A.invoke(name, ...)
	local folder = A.RS:FindFirstChild("Remotes")
	local r = folder and folder:FindFirstChild(name)
	if not r then return nil end
	local args = table.pack(...)
	local ok, res = pcall(function() return r:InvokeServer(table.unpack(args, 1, args.n)) end)
	return ok and res or nil
end
-- WHAT: same for RemoteEvents (fire and forget, no reply). The game saves its settings this way.
function A.fire(name, ...)
	local folder = A.RS:FindFirstChild("Remotes")
	local r = folder and folder:FindFirstChild(name)
	if r then pcall(r.FireServer, r, ...) end
end

-- WHAT: post a message to the Discord webhook, pinging the user id if one is set.
-- embeds = list of Discord embed tables (max 10 per message). The ping goes in `content` because mentions inside an embed do not notify.
local NCL_LOGO_B64 = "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"
-- WHAT: the "Account" field of every Discord card: username (spoiler while Censor is on), level and gems.
function A.acctText()
	local UI = A.req(A.Client, "UI")
	local d = UI and UI.Data and UI.Data() or {}
	local function n(v) return tostring(math.floor(tonumber(v) or 0)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "") end
	return ("%s\n%s  |  Gems %s"):format(hookName(), A.levelText(d), n(d.gems))
end
-- "Level 8 (Exp 360/1,263)": d.xp is the xp inside the current level, Meta.XpToNext(level) is what the level needs
function A.levelText(d)
	local Meta = A.req(A.Shared, "Meta")
	local function n(v) return tostring(math.floor(tonumber(v) or 0)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "") end
	local lvl = tonumber(d.level) or 1
	local ok, need = pcall(function() return Meta.XpToNext(lvl) end)
	return ("Level %s (Exp %s/%s)"):format(n(lvl), n(d.xp), ok and n(need) or "?")
end
-- WHAT: base64 -> raw PNG bytes, so the NCL HUB logo can be uploaded with the message (no hosting needed).
A.logoBytes = nil
function A.logo()
	if A.logoBytes then return A.logoBytes end
	local chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	local lookup = {}
	for i = 1, #chars do lookup[chars:sub(i, i)] = i - 1 end
	local out, bits, nbits = {}, 0, 0
	for i = 1, #NCL_LOGO_B64 do
		local v = lookup[NCL_LOGO_B64:sub(i, i)]
		if v then
			bits = bits * 64 + v; nbits = nbits + 6
			if nbits >= 8 then
				nbits = nbits - 8
				local byte = math.floor(bits / (2 ^ nbits))
				out[#out + 1] = string.char(byte); bits = bits - byte * (2 ^ nbits)
			end
		end
	end
	A.logoBytes = table.concat(out)
	return A.logoBytes
end

-- WHAT: the logo shows as the small icon next to "NCL HUB" at the top of the first embed (Discord only accepts an uploaded
-- file as an embed icon, not as the webhook avatar), so the message goes out as multipart with the PNG attached.
function A.hook(text, embeds, everyone)
	if S.webhookUrl == "" or not request then return end
	-- set the webhook's own avatar + name once per URL, so every message shows the NCL HUB logo like a normal server bot
	-- (Discord keeps it on the webhook; PATCH on the webhook URL needs no login)
	if A.avatarSet ~= S.webhookUrl then
		A.avatarSet = S.webhookUrl
		pcall(request, {
			Url = S.webhookUrl, Method = "PATCH", Headers = { ["Content-Type"] = "application/json" },
			Body = HttpService:JSONEncode({ name = "NCL HUB", avatar = "data:image/png;base64," .. NCL_LOGO_B64 }),
		})
	end
	local ping = S.pingId ~= "" and ("<@" .. S.pingId .. "> ") or ""
	-- every card gets the same layout: the "Account" placeholder becomes Account + Level on one row and Gems alone on the row below,
	-- all at the end of the card; every field name gets its icon
	local ICON = { Banner = "🎴", Luck = "🍀", Class = "⚔️", Stars = "⭐", Copies = "📦", ["Session pulls"] = "🔁", ["Total summons"] = "🎰",
		["Best hero"] = "🏆", ["By rarity"] = "📊", ["Legendary and above"] = "✨", Gems = "💎", Ore = "⛏️", ["Crest tokens"] = "🔮", Token = "🔑" }
	for _, e in ipairs(embeds or {}) do
		local out, hasAcct = {}, false
		for _, f in ipairs(e.fields or {}) do
			if f.name == "Account" then hasAcct = true
			else
				if ICON[f.name] then f.name = ICON[f.name] .. " " .. f.name end
				out[#out + 1] = f
			end
		end
		if hasAcct then
			local UI = A.req(A.Client, "UI")
			local d = UI and UI.Data and UI.Data() or {}
			local gems = tostring(math.floor(tonumber(d.gems) or 0)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
			out[#out + 1] = { name = "👤 Account", value = hookName(), inline = true }
			out[#out + 1] = { name = "📈 Level", value = A.levelText(d):gsub("^Level ", "**") :gsub(" %(", "** ("), inline = true }
			out[#out + 1] = { name = "💎 Gems", value = "**" .. gems .. "**", inline = false }
		end
		e.fields = out
	end
	if embeds and embeds[1] then
		embeds[1].author = { name = "NCL HUB", icon_url = "attachment://logo.png" }
		embeds[#embeds].footer = embeds[#embeds].footer or { text = "NCL HUB  |  Anime Pixel Legends", icon_url = "attachment://logo.png" }
	end
	local json = HttpService:JSONEncode({
		content = (everyone and "@everyone " or "") .. ping .. (text or ""), embeds = embeds,
		allowed_mentions = { parse = everyone and { "users", "everyone" } or { "users" } }, -- @everyone only on a secret pull / drop
	})
	local headers, body = { ["Content-Type"] = "application/json" }, json
	local okLogo, png = pcall(A.logo)
	if okLogo and png and #png > 0 and embeds and embeds[1] then
		local b = "----NCL" .. HttpService:GenerateGUID(false):gsub("-", "")
		body = "--" .. b .. "\r\nContent-Disposition: form-data; name=\"payload_json\"\r\nContent-Type: application/json\r\n\r\n" .. json
			.. "\r\n--" .. b .. "\r\nContent-Disposition: form-data; name=\"files[0]\"; filename=\"logo.png\"\r\nContent-Type: image/png\r\n\r\n" .. png
			.. "\r\n--" .. b .. "--\r\n"
		headers = { ["Content-Type"] = "multipart/form-data; boundary=" .. b }
	end
	local ok, res = pcall(request, { Url = S.webhookUrl, Method = "POST", Headers = headers, Body = body })
	return ok and res and res.StatusCode
end

-- WHAT: build the embed card for one summon hit. Colour follows the rarity (red = mythic, pink = secret).
-- No picture: the game keeps its art inside big sprite sheets, so there is no single image URL for one character.
-- WHAT: public image link for a character. HOW: the game stores each character's picture id in ReplicatedStorage.Images[key]
-- (key_evo for the evolved form); Roblox's thumbnail API turns that id into a normal image URL Discord can show. Cached per id.
A.thumbs = {}
function A.imageUrl(key, evo)
	local imgs = A.RS:FindFirstChild("Images")
	local v = imgs and ((evo and imgs:FindFirstChild(tostring(key) .. "_evo")) or imgs:FindFirstChild(tostring(key)))
	local id = v and tostring(v.Value):match("%d+")
	if not id then return nil end
	if A.thumbs[id] == nil then
		A.thumbs[id] = false -- remember a failure too, so a bad id is not asked again every pull
		local ok, r = pcall(request, { Url = "https://thumbnails.roblox.com/v1/assets?assetIds=" .. id .. "&returnPolicy=PlaceHolder&size=420x420&format=Png&isCircular=false", Method = "GET" })
		if ok and r and r.StatusCode == 200 then
			local okj, j = pcall(HttpService.JSONDecode, HttpService, r.Body)
			local d = okj and type(j) == "table" and j.data and j.data[1]
			if d and d.state == "Completed" then A.thumbs[id] = d.imageUrl end
		end
	end
	return A.thumbs[id] or nil
end

function A.hitEmbed(p, char, secret, rarity)
	local label = secret and "SECRET" or (rarity >= 4 and "MYTHIC" or ("RARITY " .. rarity))
	local fields = {
		{ name = "Account", value = A.acctText(), inline = true },
		{ name = "Banner", value = tostring(S.banner), inline = true },
		{ name = "Class", value = char and tostring(char.class or "?") or "?", inline = true },
		{ name = "Stars", value = tostring(p.stars or 0), inline = true },
		{ name = "Copies", value = p.new and "NEW!" or ("duplicate x" .. tostring(p.dupe or 1)), inline = true },
		{ name = "Session pulls", value = tostring(A.pulls), inline = true },
	}
	-- a secret fighter lands in the bag as a token; the script never uses it (USE: GET HIM / +1 / trade is your call)
	if secret then fields[#fields + 1] = { name = "Token", value = "In your bag. Not used automatically, open it yourself.", inline = false } end
	return {
		title = (secret and "🔮 " or "🌟 ") .. label .. " PULL: " .. (char and char.name or tostring(p.key)),
		color = secret and 0xFF4DD2 or 0xE74C3C,
		fields = fields,
		thumbnail = A.imageUrl(p.key, p.evo) and { url = A.imageUrl(p.key, p.evo) } or nil,
		footer = { text = "NCL HUB • Anime Pixel Legends" },
		timestamp = DateTime.now():ToIsoDate(),
	}
end

-- WHAT: one summon call. HOW: same arguments the game's own button sends: (count, banner, free, featured, tier).
-- No animation exists on this path, the server just answers with the pulls.
A.pulls = 0
A.BANNER = { ["Limited: Clover Rivals"] = "cloverrivals" } -- label shown in the UI -> banner id the server knows; "Standard" = no id
A.RARITY = { [1] = "Rare", [2] = "Epic", [3] = "Legendary", [4] = "Mythic", [5] = "Secret" }

-- WHAT: numbers for the Discord summary of one Auto Summon run (from switching it on until it stops).
function A.newSession()
	A.session = { pulls = 0, byRarity = {}, got = {}, best = nil, banner = S.banner, tier = S.tier }
end
A.newSession()

-- WHAT: count one pull into the session. The "best hero" is the one with the most stars; a tie goes to the higher rarity.
function A.record(p, char, secret, rarity)
	local s, rank = A.session, secret and 5 or rarity
	s.pulls += 1
	local label = A.RARITY[rank] or ("Rarity " .. rank)
	s.byRarity[label] = (s.byRarity[label] or 0) + 1
	if rank >= 3 then -- only legendary and above are listed by name
		local name = char and char.name or tostring(p.key)
		local e = s.got[name] or { n = 0, rank = rank }
		e.n += 1; s.got[name] = e
	end
	local stars = tonumber(p.stars) or 0
	if not s.best or stars > s.best.stars or (stars == s.best.stars and rank > s.best.rank) then
		s.best = { p = p, char = char, secret = secret, rarity = rarity, stars = stars, rank = rank }
	end
end

-- WHAT: stop Auto Summon on purpose (out of gems, got a mythic). The summon loop notices the switch going off and sends the summary.
function A.stop(reason)
	A.stopReason = reason
	if reason == "Out of gems" then A.alert("gems", "Auto Summon stopped: out of gems") end
	S.autoSummon = false
end

-- WHAT: the Discord card sent when an Auto Summon run ends: total pulls, what was pulled, and a picture of the best hero.
function A.summaryEmbed(reason)
	local s = A.session
	local order, lines = { "Secret", "Mythic", "Legendary", "Epic", "Rare" }, {}
	for _, label in ipairs(order) do
		if s.byRarity[label] then lines[#lines + 1] = ("%s: **%d**"):format(label, s.byRarity[label]) end
	end
	local names = {}
	for name, e in pairs(s.got) do names[#names + 1] = { name = name, n = e.n, rank = e.rank } end
	table.sort(names, function(a, b) if a.rank ~= b.rank then return a.rank > b.rank end return a.name < b.name end)
	local notable = {}
	for i = 1, math.min(#names, 15) do
		notable[i] = ("• %s (%s) x%d"):format(names[i].name, A.RARITY[names[i].rank] or "?", names[i].n)
	end
	local best = s.best
	local img = best and A.imageUrl(best.p.key, best.p.evo)
	return {
		title = "📊 Summon finished: " .. tostring(reason),
		color = 0x5865F2,
		fields = {
			{ name = "Account", value = A.acctText(), inline = true },
			{ name = "Banner", value = tostring(s.banner), inline = true },
			{ name = "Luck", value = tostring(s.tier), inline = true },
			{ name = "Total summons", value = tostring(s.pulls), inline = true },
			{ name = "Best hero", value = best and ("%s  (%d stars)"):format(best.char and best.char.name or tostring(best.p.key), best.stars) or "-", inline = true },
			{ name = "By rarity", value = #lines > 0 and table.concat(lines, "\n") or "-", inline = false },
			{ name = "Legendary and above", value = #notable > 0 and table.concat(notable, "\n") or "none", inline = false },
		},
		thumbnail = img and { url = img } or nil,
		footer = { text = "NCL HUB • Anime Pixel Legends" },
		timestamp = DateTime.now():ToIsoDate(),
	}
end

function A.summonOnce()
	local banner = A.BANNER[S.banner] -- nil = Standard
	local BannerUI = A.req(A.Client, "BannerUI")
	-- banned heroes: while the Standard banner features one of them, do not summon (nothing is spent) and look again in 15 s
	if banner == nil and S.banHeroes ~= "" and BannerUI and BannerUI.FeaturedNow then
		local okf, key = pcall(BannerUI.FeaturedNow)
		local nm = okf and A.heroName[key]
		if nm and ("," .. S.banHeroes .. ","):find("," .. nm .. ",", 1, true) then
			return 15, "summon paused: " .. nm .. " is featured in Standard (banned)"
		end
	end
	local featured
	if BannerUI and banner == nil and BannerUI.FeaturedNow then local ok, v = pcall(BannerUI.FeaturedNow); featured = ok and v or nil end
	local tier = tostring(S.tier):lower() -- "normal" / "gold" / "diamond", the ids the game's luck menu uses
	local res = A.invoke("Roll", tonumber(S.summonCount) or 10, banner, nil, featured, tier)
	if not res then return 5, "summon: no reply" end
	if not res.ok then
		local msg = tostring(res.msg or "failed")
		if msg:lower():find("too fast", 1, true) then return 1.5, "summon: too fast, waiting" end
		if res.shop or msg:lower():find("not enough", 1, true) or msg:lower():find("gems", 1, true) then
			A.stop("Out of gems")
			return 1, "summon: out of gems, stopped"
		end
		return 5, "summon: " .. msg
	end
	local best, embeds, gotSecret = 0, {}, false
	A.pulls += #(res.results or {})
	for _, p in ipairs(res.results or {}) do
		local char = A.Defs.Chars and A.Defs.Chars[p.key]
		local rarity = char and char.rarity or 0
		local secret = A.Defs.IsSecret and A.Defs.IsSecret(p.key)
		A.record(p, char, secret, rarity)
		best = math.max(best, secret and 5 or rarity)
		-- rarity 4 = mythic in the banner code; secret is checked on its own
		if secret and S.hookSecret then gotSecret = true end
		if (secret and S.hookSecret) or (not secret and rarity >= 4 and S.hookMythic) then
			if #embeds < 10 then embeds[#embeds + 1] = A.hitEmbed(p, char, secret, rarity) end -- Discord allows 10 embeds per message
		end
	end
	if #embeds > 0 then task.spawn(A.hook, "", embeds, gotSecret) end -- one message per pull batch, so a x50 does not spam; a secret pings @everyone
	if S.stopMythic and best >= 4 then A.stop("Got a mythic") end -- best 4 = mythic, 5 = secret
	-- the server waits longer after a x50 pull (SummonGapBig), so wait the same here
	local count = tonumber(S.summonCount) or 10
	local gap = count == 50 and (tonumber(A.Defs.SummonGapBig) or 2) or (tonumber(A.Defs.SummonGap) or 1)
	return gap,("summon: %d pulls, best rarity %d"):format(A.pulls, best)
end

-- WHAT: start the chosen mode. Story / Infinite only start once per choice (the game's own auto-next / auto-retry keeps them going);
-- the other modes are retried every 20 s and the server refuses the call while a run is still going.
function A.playOnce()
	local m = S.mode
	if m == "Story" then
		local diff = 1
		for i, d in ipairs(A.StoryM.Diffs or {}) do if d.name == S.storyDiff then diff = i end end
		return A.invoke("Story", "start", tonumber(S.storyStage) or 1, diff)
	elseif m == "Infinite" then
		return A.invoke("Story", "leave") -- leaving a story map drops you back into infinite waves
	elseif m == "Raid" then
		local r = A.raidCreate() -- difficulty = A.raidDiff (1 Normal; Kaitun sets 2 for the endgame party)
		return r and r.ok and A.invoke("Raid", "start") or r
	elseif m == "Boss Rush" then
		return A.invoke("Rush", "start", tonumber(S.rushId) or S.rushId)
	elseif m == "Elemental Rush" then
		return A.invoke("Elem", "start", S.elemKey)
	elseif m == "World Boss" then
		return A.invoke("WorldBoss", "fight")
	end
end

-- WHAT: redeem every code in the Codes box, one per second.
-- Built-in codes with the player level the server wants. Rule: a code whose level is not reached yet is tested ONCE; if the server
-- refuses it, it waits until the level is reached and only then tries again. Any other answer (done / already used / invalid) ends it.
A.CODES = { { "50KCCU", 30 }, { "60KCCU", 15 }, { "40KCCU", 0 }, { "100KCCU", 40 }, { "150KCCU", 50 }, { "200KCCU", 50 }, { "310KCCU", 55 } }
A.codeDone, A.codeTried, A.codeWait = {}, {}, {}
function A.redeem(force)
	if A.redeeming then return end
	A.redeeming = true
	local UI = A.req(A.Client, "UI")
	local d = UI and UI.Data and UI.Data()
	local lvl = tonumber(d and d.level) or 0
	local list = {}
	for _, c in ipairs(A.CODES) do list[#list + 1] = c end
	for code in tostring(S.codes):gmatch("[^%s,;]+") do list[#list + 1] = { code, 0 } end -- your own codes: level unknown
	for _, c in ipairs(list) do
		local code, need = c[1], c[2]
		if force then A.codeDone[code], A.codeTried[code], A.codeWait[code] = nil, nil, nil end
		local skip = A.codeDone[code] or (lvl < need and A.codeTried[code]) or (A.codeWait[code] and lvl < A.codeWait[code])
		if not skip then
			A.codeTried[code] = true
			local r = A.invoke("Code", code)
			local msg = tostring(r and r.msg or "")
			if r and r.ok then
				A.codeDone[code] = true
				local rw = r.reward or {}
				log("code " .. code .. ": +" .. tostring(rw.gems or 0) .. " gems, +" .. tostring(rw.ore or 0) .. " ore, +" .. tostring(rw.crest or 0) .. " crest")
				task.spawn(A.hook, "", { { title = "🎟️ Code redeemed: " .. code, color = 0x2ECC71, timestamp = DateTime.now():ToIsoDate(),
					fields = { { name = "Gems", value = tostring(rw.gems or 0), inline = true }, { name = "Ore", value = tostring(rw.ore or 0), inline = true },
						{ name = "Crest tokens", value = tostring(rw.crest or 0), inline = true } },
					footer = { text = "NCL HUB • Anime Pixel Legends" } } })
			elseif msg:lower():find("slow down", 1, true) or msg:lower():find("try again", 1, true) then
				A.codeTried[code] = nil -- rate limit, not an answer about the code: try again on the next pass
				log("code " .. code .. ": server says slow down, retrying")
				task.wait(4)
			elseif msg:lower():find("level", 1, true) then
				A.codeWait[code] = need > lvl and need or (lvl + 1) -- retry once the level is reached
				log("code " .. code .. ": needs a higher level, waiting")
			else
				A.codeDone[code] = true
				log("code " .. code .. ": " .. (msg ~= "" and msg or "no reply"))
			end
			task.wait(3) -- the server rate-limits codes, 1 s apart was too fast
		end
	end
	A.redeeming = false
end

-- WHAT: spend duplicate copies as "+1 grade" on every hero that has spare copies (the APPLY +1 button in the hero detail).
-- HOW: the game keeps spare copies in Data().dupes[key] = count; Level "dupe" spends one and returns the copies left.
function A.applyDupes()
	local UI = A.req(A.Client, "UI")
	local d = UI and UI.Data and UI.Data()
	local n = 0
	A.maxed = A.maxed or {}
	for key, count in pairs(d and d.dupes or {}) do
		if not S.autoApply then break end
		if A.maxed[key] ~= count then -- skip heroes the server already refused (max grade) until their copy count changes
		for _ = 1, tonumber(count) or 0 do
			local r = A.invoke("Level", "dupe", key)
			if not (r and r.ok) then A.maxed[key] = count; break end -- max grade reached or server refused: next hero
			n += 1
			task.wait(0.4)
		end
		end
	end
	return n
end

-- WHAT: roll crests on the picked heroes (none picked = the team) that still need one, until each has the wanted rarity or better.
-- HOW: data field `crests[hero]` = the crest id the hero wears, Crests.Defs[id].r = its rarity index. A hero with no crest, or one
-- below the wanted rarity, is rolled; a hero at or above it is skipped. Crest "auto" = one roll per call (1 token). Reply res.hit =
-- reached the target, res.out = no tokens left, res.pending/res.old = the hero already wears a crest, so the new one waits for
-- "replace" (equip new) or "keep" (keep old). When no hero is left to roll, or tokens run out, Auto Crest switches itself off.
function A.crestOnce()
	local UI = A.req(A.Client, "UI")
	local d = UI and UI.Data and UI.Data()
	local Crests = A.req(A.Shared, "Crests")
	local want
	for i, r in ipairs(Crests and Crests.Rarities or {}) do if r.name == S.crestRarity then want = i end end
	if not (d and Crests and want and type(d.owned) == "table") then S.autoCrest = false; return 1, "crest: no data" end
	local keys = {}
	if S.crestHeroes == "" then
		for _, k in ipairs(d.team or {}) do keys[#keys + 1] = k end
	else
		for nm in tostring(S.crestHeroes):gmatch("[^,]+") do keys[#keys + 1] = A.heroKey[nm] end
	end
	local key
	for _, k in ipairs(keys) do
		if d.owned[k] ~= nil then
			local cur = d.crests and d.crests[k] and Crests.Defs[d.crests[k]]
			if not (cur and cur.r >= want) then key = k; break end
		end
	end
	if not key then S.autoCrest = false; return 1, "crest: every hero already has " .. S.crestRarity .. " or better" end
	local nm = A.heroName[key] or (A.Defs.Chars[key] and A.Defs.Chars[key].name) or key
	local r = A.invoke("Crest", "auto", { key, want })
	local res = r and r.ok and r.res
	if not res then S.autoCrest = false; return 1, "crest: " .. tostring(r and r.msg or "no reply") end
	if res.hit then
		local new, old = Crests.Defs[res.crest], res.old and Crests.Defs[res.old]
		local better = not old or new.r > old.r
		if res.pending then A.invoke("Crest", better and "replace" or "keep") end
		d.crests = d.crests or {}
		if better or not res.pending then d.crests[key] = res.crest end -- local copy, so the next pass skips this hero
		return 0.3, "crest: " .. nm .. " got " .. tostring(new and new.name)
	end
	if res.out then S.autoCrest = false; A.alert("notokens", "Auto Crest stopped: out of crest tokens"); return 1, "crest: out of tokens" end
	return 0.3, "crest: rolling " .. nm
end
-- WHAT: hatch eggs (Pet "hatch", n) and optionally sell the new pets right away (Pet "sellmany", {ids}).
-- HOW: the reply lists every new pet { id, key, stars, shiny, new } plus the eggs left and the id of the equipped pet. The local
-- Data() bag is not updated by this path, so the sell list comes from the reply, never from the bag.
-- Kept on purpose: the equipped pet, shiny, starred, and `new` (first copy of that pet, it fills the index).
A.sold = 0
function A.hatchOnce()
	local Pets = A.req(A.Shared, "Pets")
	local UI = A.req(A.Client, "UI")
	local d = UI and UI.Data and UI.Data()
	if not (Pets and d) then return 5, "hatch: game data missing" end
	local eggs = Pets.Eggs(d, "egg")
	if A.hasMythicPet(d, Pets) then S.autoHatch = false; return 10, "hatch: already have a mythic pet, Auto Hatch off" end
	-- a Beast Egg always hatches a mythic pet, so while one is in the bag it goes first, one egg at a time (Pet "beast"); the plain Pet Egg
	-- ("hatch", up to Pets.HatchMany at once) is only used when there is no Beast Egg
	local beast = math.floor(tonumber(Pets.Eggs(d, "beast")) or 0)
	if eggs <= 0 and beast <= 0 then A.alert("noeggs", "Out of pet eggs"); return 10, "hatch: no eggs" end
	local useBeast = beast > 0
	local n = useBeast and 1 or math.min(tonumber(S.hatchCount) or 10, eggs, tonumber(Pets.HatchMany) or 10)
	local r = A.invoke("Pet", useBeast and "beast" or "hatch", n)
	if not (r and r.ok and r.results) then return 10, "hatch: " .. tostring(r and r.msg or "no reply") end
	if useBeast then
		Pets.AddEggs(d, "beast", -n)
	else
		Pets.AddEggs(d, "egg", (tonumber(r.eggs) or (eggs - n)) - eggs) -- keep the local egg count equal to the server's
	end
	local ids = {}
	for _, p in ipairs(r.results) do -- a mythic (or better) pet: tell Discord and stop hatching
		local def = Pets.Def(p.key)
		if def and (def.rarity or 1) >= 4 then
			S.autoHatch, A.gotMythicPet = false, true -- flag: the local bag is stale after a hatch, Kaitun must not turn hatching back on
			task.spawn(A.hook, "", { { title = "🐾 Mythic pet hatched: " .. tostring(def.name or p.key), color = 0xE74C3C,
				fields = { { name = "Account", value = A.acctText(), inline = true } },
				footer = { text = "NCL HUB • Anime Pixel Legends" }, timestamp = DateTime.now():ToIsoDate() } })
		end
	end
	if S.autoSell then
		for _, p in ipairs(r.results) do
			local def = Pets.Def(p.key)
			local info = def and Pets.RarityInfo(def.rarity or 1)
			if info and ("," .. S.sellRarity .. ","):find("," .. info.name .. ",", 1, true) and not p.shiny and (p.stars or 0) == 0 and not p.new and p.id ~= r.equipped then ids[#ids + 1] = p.id end
		end
		if #ids > 0 then
			local s = A.invoke("Pet", "sellmany", ids)
			if s and s.sold then A.sold += s.sold end
		end
	end
	return 1.5, ("hatched %d, sold %d total, %d eggs left"):format(#r.results, A.sold, tonumber(r.eggs) or 0)
end

-- WHAT: short "something stopped" message to Discord (out of eggs / tokens / gems, disconnect). Same key is sent at most once per 10 min.
A.alertAt = {}
function A.alert(key, text)
	if not S.hookAlerts or S.webhookUrl == "" then return end
	if os.clock() - (A.alertAt[key] or -1e9) < 600 then return end
	A.alertAt[key] = os.clock()
	task.spawn(A.hook, "", { { title = "⚠️ " .. text, color = 0xE67E22, fields = { { name = "Account", value = A.acctText(), inline = true } },
		footer = { text = "NCL HUB • Anime Pixel Legends" }, timestamp = DateTime.now():ToIsoDate() } })
end

-- WHAT: merge spare copies of one pet into the best copy (Pet "fuse", target, food). +1 star per food, max Pets.MaxStars.
-- Food is never: the equipped pet, shiny, already starred, or an S-roll. Uses the live Data() bag (the game keeps it in sync).
function A.fuseOnce()
	local Pets = A.req(A.Shared, "Pets")
	local UI = A.req(A.Client, "UI")
	local d = UI and UI.Data and UI.Data()
	if not (Pets and d and type(d.petBag) == "table") then return 15, "fuse: no pet data" end
	local groups = {}
	for id, it in pairs(d.petBag) do
		groups[it.k] = groups[it.k] or {}
		table.insert(groups[it.k], id)
	end
	local fused = 0
	for _, ids in pairs(groups) do
		if #ids > 1 and S.autoFuse then
			table.sort(ids, function(a, b) -- best copy first: most stars, then shiny
				local x, y = d.petBag[a], d.petBag[b]
				if (x.st or 0) ~= (y.st or 0) then return (x.st or 0) > (y.st or 0) end
				return (x.sh ~= nil) and (y.sh == nil)
			end)
			local target = ids[1]
			for i = #ids, 2, -1 do
				local t, f = d.petBag[target], d.petBag[ids[i]]
				if not (t and f) or (t.st or 0) >= Pets.MaxStars then break end
				if ids[i] ~= d.petId and (f.st or 0) == 0 and f.sh == nil and Pets.Grade(f.k, f.s).id ~= "S" then
					local r = A.invoke("Pet", "fuse", target, ids[i])
					if not (r and r.stars) then break end
					t.st = r.stars; d.petBag[ids[i]] = nil; fused += 1
					task.wait(0.4)
				end
			end
		end
	end
	return 15, "fuse: " .. fused .. " fused this pass"
end

-- WHAT: Discord card for good gear dropped at the end of a Story / Boss Rush / Elemental Rush / Raid run (rarity from the dropdown up).
-- HOW: the game calls <Mode>UI.OnEnd(result) when a run ends; result.gear / result.drops = { t = item id, r = rarity index, auto = auto-sold }.
function A.stageReward(r, label)
	if not (S.hookDrops and S.webhookUrl ~= "" and type(r) == "table" and r.win ~= false) then return end
	local Meta, Equip = A.req(A.Shared, "Meta"), A.req(A.Shared, "Equip")
	local min
	for i, g in ipairs(Meta and Meta.GearRarities or {}) do if g.name == S.dropMin then min = i end end
	if not min then return end
	local lines = {}
	for _, list in ipairs({ r.gear or {}, r.drops or {} }) do
		for _, it in ipairs(list) do
			if not it.auto and (it.r or 1) >= min then
				local def = Equip and Equip.Def and Equip.Def(it.t)
				lines[#lines + 1] = Meta.GearRarities[it.r].name .. "  " .. (def and def.name or tostring(it.t))
			end
		end
	end
	if #lines == 0 then return end
	task.spawn(A.hook, "", { { title = "🎁 " .. label .. " drop", color = 0xF1C40F, description = table.concat(lines, "\n"),
		fields = { { name = "Account", value = A.acctText(), inline = true } },
		footer = { text = "NCL HUB • Anime Pixel Legends" }, timestamp = DateTime.now():ToIsoDate() } })
end
-- hook each mode's OnEnd (the game calls it through the module table); the originals are put back on unload
A.wrapped = {}
for _, m in ipairs({ { "StoryUI", "Story" }, { "BossRushUI", "Boss Rush" }, { "ElemRushUI", "Elemental Rush" }, { "RaidUI", "Raid" } }) do
	local mod = A.req(A.Client, m[1])
	if mod and type(mod.OnEnd) == "function" then
		local orig = mod.OnEnd
		mod.OnEnd = function(r, ...)
			pcall(A.stageReward, r, m[2])
			return orig(r, ...)
		end
		A.wrapped[#A.wrapped + 1] = function() mod.OnEnd = orig end
	end
end
-- WHAT: a Secret Fighter that comes from anywhere (stage / boss drop, not only a summon) makes the game show its "SECRET FIGHTER!" popup
-- through UI.SecretGot(key, count). Wrapping it sends the Discord card with an @everyone ping. The original runs right after, so the
-- popup still shows. Summon pulls are already covered in summonOnce.
function A.secretGot(key, n)
	if not S.hookSecret then return end
	local char = A.Defs.Chars and A.Defs.Chars[key]
	local img = A.imageUrl(key)
	task.spawn(A.hook, "", { {
		title = "🔮 SECRET FIGHTER: " .. (char and char.name or tostring(key)), color = 0xFF4DD2,
		description = "It is in your bag. Not used automatically, open it yourself.",
		fields = { { name = "Account", value = A.acctText(), inline = true }, { name = "Copies", value = "x" .. tostring(n or 1), inline = true } },
		thumbnail = img and { url = img } or nil,
		footer = { text = "NCL HUB • Anime Pixel Legends" }, timestamp = DateTime.now():ToIsoDate() } }, true)
end
do
	local UIm = A.req(A.Client, "UI")
	if UIm and type(UIm.SecretGot) == "function" then
		local orig = UIm.SecretGot
		UIm.SecretGot = function(key, n, ...)
			pcall(A.secretGot, key, n)
			return orig(key, n, ...)
		end
		A.wrapped[#A.wrapped + 1] = function() UIm.SecretGot = orig end
	end
end

-- KEEP ALIVE. Anti-AFK: answer Roblox's idle kick with a fake click. Auto Rejoin: when the disconnect box appears, tell Discord,
-- queue this script for the next server and teleport back to the same place.
A.conns = {}
do
	local VU = game:GetService("VirtualUser")
	A.conns[#A.conns + 1] = player.Idled:Connect(function()
		if S.antiAfk then pcall(function() VU:CaptureController(); VU:ClickButton2(Vector2.new()) end) end
	end)
	-- Idled alone is not reliable in every executor: also poke the idle timer every 50 s (the kick comes after 20 min without input)
	task.spawn(function()
		while alive do
			task.wait(50)
			if S.antiAfk then pcall(function() VU:CaptureController(); VU:ClickButton2(Vector2.new(0, 0)) end) end
		end
	end)
	-- why the game threw us out (Roblox error text), shown in the Discord alert so a kick can be told from a crash
	A.lastKick = ""
	pcall(function()
		local GS = game:GetService("GuiService")
		A.conns[#A.conns + 1] = GS.ErrorMessageChanged:Connect(function() A.lastKick = tostring(GS:GetErrorMessage() or "") end)
	end)
	local function rejoin()
		if not S.autoRejoin or A.rejoining then return end
		A.rejoining = true
		A.alertAt.disc = nil
		A.alert("disc", "Disconnected, rejoining" .. (A.lastKick ~= "" and (": " .. A.lastKick:sub(1, 160)) or ""))
		-- reload for the next server: GitHub copy first, the workspace file if the download fails
		pcall(function()
			if queue_on_teleport then
				queue_on_teleport('local ok = pcall(function() loadstring(game:HttpGet("' .. SCRIPT_URL .. '"))() end) if not ok then loadstring(readfile("Bolahsau.lua"))() end')
			end
		end)
		task.wait(3)
		pcall(function() game:GetService("TeleportService"):Teleport(game.PlaceId, player) end)
		task.delay(40, function() A.rejoining = false end) -- teleport failed? allow another try
	end
	task.spawn(function() -- own thread so a missing prompt gui never delays the window
		local ok, overlay = pcall(function() return CoreGui:WaitForChild("RobloxPromptGui", 10):WaitForChild("promptOverlay", 10) end)
		if ok and overlay and alive then
			A.conns[#A.conns + 1] = overlay.ChildAdded:Connect(function(c) if c.Name == "ErrorPrompt" then task.spawn(rejoin) end end)
		end
	end)
end

-- WHAT: the secret boss popup. The game has its own "always fight" option (sbAuto); we turn it on and also press FIGHT ourselves
-- when the popup button is on screen, in case the option is ignored.
function A.secret()
	A.fire("Setting", "opt", { "sbAuto", true })
	local pg = player:FindFirstChild("PlayerGui")
	local btn = pg and pg:FindFirstChild("SecretFight", true)
	if btn and btn.Visible then
		local r = A.invoke("Secret", "fight")
		log("secret boss: " .. tostring(r and (r.ok and "fighting" or r.msg) or "no reply"))
	end
end

-- WHAT: summon loop, own thread because InvokeServer waits for the server.
task.spawn(function()
	local wasOn = false
	while alive do
		local wait = 1
		if S.autoSummon and not wasOn then A.newSession(); A.stopReason = nil end -- switched on: start a fresh run
		-- switched off, by hand or by a stop rule: send the summary of the run that just ended
		if wasOn and not S.autoSummon and A.session.pulls > 0 then
			task.spawn(A.hook, "", { A.summaryEmbed(A.stopReason or "Turned off") })
		end
		wasOn = S.autoSummon
		if S.running and S.autoSummon then
			-- pcall: if anything inside throws, show the error in the pill instead of the thread dying silently
			local ok, w, msg = pcall(A.summonOnce)
			if not ok then msg, w = "summon error: " .. tostring(w), 5 end
			wait = (w or 1) + 0.2
			log(msg)
		end
		task.wait(wait)
	end
end)

-- WHAT: crest loop, own thread (InvokeServer waits). Spends crest tokens only while Auto Crest is on; it never resumes by itself.
task.spawn(function()
	while alive do
		local wait = 1
		if S.autoCrest then
			local ok, w, msg = pcall(A.crestOnce)
			if not ok then S.autoCrest, msg, w = false, "crest error: " .. tostring(w), 1 end
			wait, status = w or 1, msg or status
		end
		task.wait(wait)
	end
end)

-- WHAT: keep the team on the four slots picked in the Team/Hero tab, standing where the game draws them.
-- WHY the map: the game's team list is [Front L, Front R, Back L, Back R] but the screen shows Back L, Back R, Front R, Front L
-- (left to right), so screen slot 1-4 = list index 3, 4, 2, 1.
-- HOW: a slot set to a hero you own gets that hero. A slot on (keep), or whose hero you do not own yet, keeps whoever stands there now
-- (or the next free hero of the team), so the team is always full; once you own the hero the next check (3 s) swaps it in.
-- Nothing is sent when the team already matches, so checking costs no server call. The same hero in two slots counts once.
A.SLOT_INDEX = { 3, 4, 2, 1 }
function A.slotsOnce()
	local UI = A.req(A.Client, "UI")
	local d = UI and UI.Data and UI.Data()
	if not (d and type(d.owned) == "table" and type(d.team) == "table") then return end
	local size = tonumber(A.Defs.TeamSize) or 4
	local want, used, cur = {}, {}, d.team
	for v = 1, size do
		local k = A.heroKey[S["slot" .. v]]
		local idx = A.SLOT_INDEX[v] or v
		if k and d.owned[k] and not used[k] then want[idx] = k; used[k] = true end
	end
	if not next(want) then return end -- nothing picked: leave the team alone
	for i = 1, size do -- empty positions keep whoever stands there
		if not want[i] and cur[i] and not used[cur[i]] then want[i] = cur[i]; used[cur[i]] = true end
	end
	for i = 1, size do -- still empty (that hero was moved to another slot): next free hero of the old team, then any owned hero
		if not want[i] then
			for _, k in ipairs(cur) do if not used[k] then want[i] = k; used[k] = true; break end end
		end
		if not want[i] then
			for k in pairs(d.owned) do if A.Defs.Chars[k] and not used[k] then want[i] = k; used[k] = true; break end end
		end
	end
	local team, same = {}, true
	for i = 1, size do team[i] = want[i] end
	if #team ~= #cur then same = false end
	for i, k in ipairs(team) do if cur[i] ~= k then same = false end end
	if same then return end
	A.fire("SetTeam", team)
	d.team = table.clone(team)
	if type(d.teams) == "table" then d.teams[d.teamSlot or 1] = table.clone(team) end
	local names = {}
	for _, k in ipairs(team) do names[#names + 1] = A.heroName[k] or (A.Defs.Chars[k] and A.Defs.Chars[k].name) or k end
	return "team set: " .. table.concat(names, ", ")
end
task.spawn(function()
	task.wait(8) -- after the tutorial (which sets a first team) and the account data
	while alive do
		if S.autoTeam and not S.kaitun then
			local ok, msg = pcall(A.slotsOnce)
			if not ok then status = "team error: " .. tostring(msg) elseif msg then status = msg end
		end
		task.wait(3)
	end
end)

-- WHAT: finish the tutorial without clicking through it. Account data field `tut`: 0 = new, 1 = free x10 taken, 2 = finished.
-- HOW: Tutorial "pull" = the free x10 (at least one Epic, the server puts the best heroes in the team), Tutorial "done" = finish + gems.
-- The rest of the tutorial is only on-screen hints. Afterwards the game's own tutorial overlay is told the new state so it closes.
A.tutFails = 0
function A.tutorial()
	local UI = A.req(A.Client, "UI")
	local d = UI and UI.Data and UI.Data()
	local tut = d and tonumber(d.tut)
	if not tut or tut >= 2 or A.tutFails >= 5 then return end
	if tut == 0 then
		local r = A.invoke("Tutorial", "pull")
		if not (r and r.ok) then A.tutFails += 1; log("tutorial: free summon failed " .. tostring(r and r.msg or "no reply")); return end
		d.tut = 1
		log("tutorial: free x10 taken")
		task.wait(1.5)
	end
	local r = A.invoke("Tutorial", "done")
	if not (r and r.ok) then A.tutFails += 1; log("tutorial: finish failed " .. tostring(r and r.msg or "no reply")); return end
	d.tut = 2
	log("tutorial finished, +" .. tostring(r.gems or 0) .. " gems")
	local TU = A.req(A.Client, "TutorialUI")
	if TU and TU.OnData then pcall(TU.OnData, d) end -- closes the tutorial overlay
end
task.spawn(function()
	task.wait(3) -- let the game load the account data first
	while alive do
		if S.autoTutorial then pcall(A.tutorial) end
		task.wait(4)
	end
end)

-- WHAT: starter hunt for a new account: spam the limited Clover Rivals banner until BOTH Yuno (windspirit) and Asta (antimagic) are owned,
-- and put each one in the team as it drops. WHY: they are the banner's two featured mythics. Does nothing once the account owns both.
-- It waits for the tutorial to finish first (the tutorial gives the starting gems) and pauses 30 s when gems run out.
A.STARTERS = { "windspirit", "antimagic" }
function A.starterOwnedAll(d)
	for _, k in ipairs(A.STARTERS) do if not (d.owned and d.owned[k] ~= nil) then return false end end
	return true
end
-- the owned starters go to the front of the team, the rest of the old team fills what is left
function A.starterEquip(d)
	local size = tonumber(A.Defs.TeamSize) or 4
	local team, used = {}, {}
	for _, k in ipairs(A.STARTERS) do
		if d.owned and d.owned[k] ~= nil and #team < size then team[#team + 1] = k; used[k] = true end
	end
	for _, k in ipairs(d.team or {}) do if not used[k] and #team < size then team[#team + 1] = k; used[k] = true end end
	A.fire("SetTeam", team)
	d.team = table.clone(team)
	if type(d.teams) == "table" then d.teams[d.teamSlot or 1] = table.clone(team) end
end
function A.starterOnce()
	local UI = A.req(A.Client, "UI")
	local d = UI and UI.Data and UI.Data()
	if not (d and type(d.owned) == "table") or (tonumber(d.tut) or 0) < 2 then return 3, "starter: waiting for account data / tutorial" end
	if A.starterOwnedAll(d) then return 10 end
	local res = A.invoke("Roll", 10, "cloverrivals", nil, nil, "normal")
	if not res then return 5, "starter: no reply" end
	if not res.ok then
		local msg = tostring(res.msg or "failed"):lower()
		if msg:find("too fast", 1, true) then return 1.5 end
		if res.shop or msg:find("not enough", 1, true) or msg:find("gems", 1, true) then return 30, "starter: out of gems, retry in 30 s" end
		return 5, "starter: " .. msg
	end
	local got
	for _, p in ipairs(res.results or {}) do
		if table.find(A.STARTERS, p.key) then
			local char = A.Defs.Chars and A.Defs.Chars[p.key]
			if d.owned[p.key] == nil then
				d.owned[p.key] = true -- local copy, so the next loop sees it before the server data refreshes
				got = (got and got .. " + " or "") .. tostring(char and char.name or p.key)
				task.spawn(A.hook, "", { A.hitEmbed(p, char, false, 4) })
			end
		end
	end
	if got then
		A.starterEquip(d)
		return 3, "starter: got " .. got .. (A.starterOwnedAll(d) and ", both done" or ", still need the other") .. ", equipped"
	end
	return tonumber(A.Defs.SummonGap) or 1, "starter: no Yuno/Asta yet"
end
task.spawn(function()
	task.wait(10)
	while alive do
		local wait = 5
		if S.autoStarter then
			local ok, w, msg = pcall(A.starterOnce)
			if not ok then msg, w = "starter error: " .. tostring(w), 10 end
			wait = w or 1
			if msg then status = msg end
		end
		task.wait(wait)
	end
end)

-- WHAT: Welcome Back (offline loot) popup. The game shows it when the account data has an `offline` entry; the COLLECT button sends
-- Claim "offline", shows the reward and destroys the window. Same here, no click needed. Follows the Auto Claim toggle.
task.spawn(function()
	task.wait(6)
	while alive do
		if S.autoClaim then
			pcall(function()
				local UI = A.req(A.Client, "UI")
				local d = UI and UI.Data and UI.Data()
				-- the window itself is the trigger: the game's data entry can be gone while the popup is still on screen
				local pg = game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui")
				local win = pg and pg:FindFirstChild("Offline", true) -- the window UIKit.window("Offline") made
				if (win and win:IsA("GuiObject") and win.Visible) or (d and d.offline) then
					local r = A.invoke("Claim", "offline")
					if d then d.offline = nil end
					if win then win:Destroy() end
					log("welcome back claimed" .. (r and r.ok and "" or (": " .. tostring(r and r.msg or "no reply"))))
				end
			end)
		end
		task.wait(1)
	end
end)

-- WHAT: fuse loop, own thread.
task.spawn(function()
	while alive do
		local wait = 2
		if S.autoFuse then
			local ok, w, msg = pcall(A.fuseOnce)
			if not ok then msg, w = "fuse error: " .. tostring(w), 15 end
			wait, status = w or 15, msg or status
		end
		task.wait(wait)
	end
end)

-- WHAT: hatch loop, own thread.
task.spawn(function()
	while alive do
		local wait = 1
		if S.autoHatch then
			local ok, w, msg = pcall(A.hatchOnce)
			if not ok then msg, w = "hatch error: " .. tostring(w), 10 end
			wait, status = w or 1, msg or status
		end
		task.wait(wait)
	end
end)

-- WHAT: hero keys picked in the Team/Hero tab for Auto Awaken (names saved as "A,B,C"), owned ones only.
function A.awakenPicks(d)
	local out = {}
	for nm in tostring(S.awakenHeroes):gmatch("[^,]+") do
		local k = A.heroKey[nm]
		if k and d.owned and d.owned[k] ~= nil then out[#out + 1] = k end
	end
	return out
end
-- WHAT: who Auto Level Up feeds scrolls to: the team, plus the heroes picked for awakening (they must reach the level cap first).
function A.levelTargets(d)
	local out, seen = {}, {}
	for _, k in ipairs(d.team or {}) do if not seen[k] then seen[k] = true; out[#out + 1] = k end end
	if S.autoAwaken then
		for _, k in ipairs(A.awakenPicks(d)) do if not seen[k] then seen[k] = true; out[#out + 1] = k end end
	end
	return out
end

-- WHAT: awaken the heroes picked in the Team/Hero tab as soon as the game allows it (Defs.CanAwaken: level cap reached + gems).
-- Evolve (hero key) is the call the AWAKEN button sends. Mythics need an awakening medal: when it can be crafted with ore, craft it
-- first (Evolve hero "craftmedal", what the CRAFT MEDAL button sends), then awaken on the next pass. One action per pass.
function A.awakenOnce()
	local UI = A.req(A.Client, "UI")
	local d = UI and UI.Data and UI.Data()
	if not (d and type(d.owned) == "table") then return end
	for _, key in ipairs(A.awakenPicks(d)) do
		if not (d.evo and d.evo[key]) then
			local ok, why = A.Defs.CanAwaken(d, key)
			local name = A.heroName[key] or (A.Defs.Chars[key] and A.Defs.Chars[key].name) or key
			if ok then
				local r = A.invoke("Evolve", key)
				if r and r.ok then
					d.evo = d.evo or {}; d.evo[key] = true
					A.lvBlocked[key] = nil -- the level cap just went from 60 to 80, let Auto Level Up try this hero again
					task.spawn(A.hook, "", { { title = "✨ Awakened: " .. name, color = 0xF1C40F, fields = { { name = "Account", value = A.acctText(), inline = true } },
						footer = { text = "NCL HUB • Anime Pixel Legends" }, timestamp = DateTime.now():ToIsoDate() } })
					return "awakened " .. name
				end
				return "awaken " .. name .. " failed: " .. tostring(r and r.msg or "no reply")
			elseif tostring(why):find("craft it with", 1, true) then
				local cost = A.Defs.MedalCraftCost(key)
				if cost and (tonumber(d.ore) or 0) >= cost then
					local r = A.invoke("Evolve", key, "craftmedal")
					if r and r.ok then
						d.medals = d.medals or {}; d.medals[key] = (d.medals[key] or 0) + 1
						return "medal crafted for " .. name
					end
				end
			end
		end
	end
end
task.spawn(function()
	task.wait(14)
	while alive do
		if S.autoAwaken and S.awakenHeroes ~= "" then
			local ok, msg = pcall(A.awakenOnce)
			if not ok then status = "awaken error: " .. tostring(msg) elseif msg then status = msg end
		end
		task.wait(5)
	end
end)
-- WHAT: spend XP scrolls on the team's heroes until each hits its level cap. Level "scroll" (hero, scroll id, 1 or 10 scrolls) is the call
-- the game's USE 1 / USE 10 buttons send. Biggest scroll first, x10 while 10 or more are left; the reply carries the new level,
-- leftover xp and scroll counts, which are written back into the local data like the game does. Max 30 calls per pass.
-- WHAT: Kaitun = one switch that drives the other features through a fixed plan. Every pass it pins the settings the plan needs
-- (starter hunt, team Senku/Yuno/Asta/Sukuna, awaken all four, crest Legendary+ on Senku + Sukuna), and once the four are owned,
-- Senku + Sukuna are awakened and both wear a Legendary+ crest, it sets Autoplay to Raid / Gun Devil (Normal, difficulty is fixed to
-- normal in playOnce). WHY: raid wins drop the awakening medals Yuno + Asta need (Defs.MedalBoss = rb_twin for both), and awakening
-- them is already covered by Auto Awaken, so nothing else has to change. Before that it farms Infinite.
A.KAITUN = { "Stone World Scientist", "Wind Spirit Mage", "Anti-Magic Swordsman", "Golden Gangstar" } -- slot 1-4 = Back L, Back R, Front R, Front L
-- ENDGAME party (the second party): Choe (flamemask) + Rimuru (tempest) are mythics from the Standard featured pool, Unohana (braid,
-- the tank) + Aqua (watergod) are normal Standard pulls. Slot order = Back L, Back R, Front R, Front L.
A.END = { "Masked Flame Swordswoman", "Tempest Slime", "Braided Captain", "Water Goddess" }
A.ENDKEYS = { "flamemask", "tempest", "braid", "watergod" }
A.ENDGEAR = { "flamemask", "tempest", "braid" } -- who must wear full +5 gear before the endgame party goes
-- all 8 heroes, in the order they get gear: endgame damage dealers, then the first party, then the tank and the healer
A.EIGHT = { "tempest", "flamemask", "windspirit", "antimagic", "braid", "scientist", "golden", "watergod" }
-- who gets the best gear first: Choe, then Rimuru, Unohana, Aqua, then the rest
A.GEARORDER = { "flamemask", "tempest", "braid", "watergod", "windspirit", "antimagic", "scientist", "golden" }
-- WHAT: true when every hero in `keys` is owned and wears 2 pieces of Legendary (r 4) or better.
function A.gearFull(d, keys, minLv, minR)
	local Meta = A.req(A.Shared, "Meta")
	if not (Meta and type(d.gear) == "table" and type(d.equip) == "table") then return false end
	for _, k in ipairs(keys) do
		if d.owned[k] == nil then return false end
		for slot = 1, Meta.GearSlots do
			local g = d.gear[d.equip[k] and d.equip[k][slot] or ""]
			if not (g and (tonumber(g.r) or 0) >= (minR or 4) and (tonumber(g.l) or 0) >= (minLv or 0)) then return false end
		end
	end
	return true
end
-- WHAT: one raid create call, difficulty A.raidDiff (1 Normal, 2 Nightmare).
function A.raidCreate()
	-- the party can only be changed outside a raid, and the instant replay starts the next raid within 0.2 s: put the wanted team in first
	if S.autoTeam or S.kaitun then
		local ok, changed = pcall(A.slotsOnce)
		if ok and changed then task.wait(0.5) end
	end
	return A.invoke("Raid", "create", tonumber(A.raidDiff) or 1, S.raidBoss)
end
function A.kaitunCore()
	local UI = A.req(A.Client, "UI")
	local d = UI and UI.Data and UI.Data()
	local Crests = A.req(A.Shared, "Crests")
	if not (d and Crests and type(d.owned) == "table") then return "kaitun: waiting for data" end
	-- Auto Equip Team Slots stays OFF under Kaitun: Kaitun sets the party itself (below). A stale saved slot list used to flip the party
	-- back right after a reload.
	S.autoStarter, S.autoTeam, S.autoLevel, S.autoAwaken, S.autoGear = true, false, true, true, true
	local team = A.kaitunEnd and A.END or A.KAITUN -- the endgame party takes over once it is ready
	S.slot1, S.slot2, S.slot3, S.slot4 = team[1], team[2], team[3], team[4]
	S.awakenHeroes = table.concat(A.KAITUN, ",")
	-- pets: keep Auto Hatch on until a mythic pet is owned (hatchOnce switches it off itself when it gets one), best pet equipped, Rare/Epic sold
	local Pets = A.req(A.Shared, "Pets")
	if Pets and not A.gotMythicPet and not A.hasMythicPet(d, Pets) then S.autoHatch, S.autoPet, S.autoSell = true, true, true end
	local need = { "scientist", "golden" } -- the two that must be awakened + crested first (Yuno/Asta only need medals)
	local legend = 3
	for i, r in ipairs(Crests.Rarities or {}) do if r.name == "Legendary" then legend = i end end
	local ready, noCrest = true, false
	local why = {} -- what still blocks the raid, shown in the status line
	local function nm(k) return A.heroName[k] or (A.Defs.Chars[k] and A.Defs.Chars[k].name) or k end
	for _, k in ipairs(need) do
		local cur = d.crests and d.crests[k] and Crests.Defs[d.crests[k]]
		if d.owned[k] == nil then ready = false; why[#why + 1] = nm(k) .. " not owned"
		elseif not (d.evo and d.evo[k]) then ready = false; why[#why + 1] = nm(k) .. " not awakened" end
		if not (cur and cur.r >= legend) then ready = false; why[#why + 1] = nm(k) .. " crest < Legendary"; if d.owned[k] ~= nil then noCrest = true end end
	end
	for _, k in ipairs(A.STARTERS) do if d.owned[k] == nil then ready = false; why[#why + 1] = nm(k) .. " not owned" end end
	-- minimum hero levels before any raid: Yuno + Asta 60 (their cap before awakening), Senku + Giorno 75 (cap 80 once awakened)
	for _, lvReq in ipairs({ { "windspirit", 60 }, { "antimagic", 60 }, { "scientist", 75 }, { "golden", 75 } }) do
		local lv = d.owned[lvReq[1]] ~= nil and A.Defs.LevelOf(d, lvReq[1]) or 0
		if (tonumber(lv) or 0) < lvReq[2] then ready = false; why[#why + 1] = nm(lvReq[1]) .. " Lv" .. tostring(lv) .. "/" .. lvReq[2] end
	end
	-- crest all four (Senku + Sukuna first); only Senku + Sukuna gate the raid, Yuno + Asta get theirs as tokens come in
	local wantCrest = false
	for _, k in ipairs({ "scientist", "golden", "windspirit", "antimagic", "flamemask", "tempest", "braid", "watergod" }) do
		local cur = d.crests and d.crests[k] and Crests.Defs[d.crests[k]]
		if d.owned[k] ~= nil and not (cur and cur.r >= legend) then wantCrest = true end
	end
	if wantCrest and (tonumber(d.crestTokens) or 0) >= 1 and not S.autoCrest then
		S.crestHeroes = "Stone World Scientist,Golden Gangstar,Wind Spirit Mage,Anti-Magic Swordsman," .. table.concat(A.END, ",")
		S.crestRarity, S.autoCrest = "Legendary", true
	end
	-- after Legendary crests: roll Mythic crests, Choe + Rimuru first, then Unohana + Aqua (Crests.Rarities 4 = Mythic)
	if not wantCrest and (tonumber(d.crestTokens) or 0) >= 1 and not S.autoCrest then
		for _, k in ipairs(A.ENDKEYS) do
			local cur = d.crests and d.crests[k] and Crests.Defs[d.crests[k]]
			if d.owned[k] ~= nil and not (cur and cur.r >= 4) then
				S.crestHeroes = "Masked Flame Swordswoman,Tempest Slime,Braided Captain,Water Goddess"
				S.crestRarity, S.autoCrest = "Mythic", true
				break
			end
		end
	end
	-- Kaitun keeps Taiyaki cooking and being eaten all the time
	S.autoCook, S.autoEat, S.cookFoods, S.eatFood = true, true, "TAIYAKI", "TAIYAKI"
	-- latch: once ready was reached it stays ready until the script is reloaded. The account data flickers (a field is missing for a
	-- moment after a sync), and without this one bad read sent Kaitun back to Infinite and out of the raid it was running.
	if ready then A.kaitunLatch = true end
	if A.kaitunLatch then ready = true end
	-- bonus hunt (only once the raid gate was reached): Standard banner, pulls ONLY while Tempest Slime or Masked Flame Swordswoman is the
	-- featured hero (banHeroes = every other pool hero pauses the summon), until both are owned; both are then awakened like the main four.
	if A.kaitunLatch then
		local missing, restMissing = false, false
		for _, k in ipairs({ "tempest", "flamemask" }) do if d.owned[k] == nil then missing = true end end
		for _, k in ipairs({ "braid", "watergod" }) do if d.owned[k] == nil then restMissing = true end end
		S.awakenHeroes = S.awakenHeroes .. "," .. table.concat(A.END, ",")
		if missing then
			local ban = {}
			for _, o in ipairs(A.opt.mythic) do if o[1] ~= "Tempest Slime" and o[1] ~= "Masked Flame Swordswoman" then ban[#ban + 1] = o[1] end end
			S.banner, S.stopMythic, S.banHeroes, S.summonCount = "Standard", false, table.concat(ban, ","), "50"
			A.bonusOn = true
			if not S.autoSummon and (tonumber(d.gems) or 0) >= 5000 then S.autoSummon = true end -- x50 costs 5000 gems; below that it just waits
		elseif restMissing then
			-- Unohana + Aqua are ordinary Standard pulls, so any featured hero is fine now: no ban list
			S.banner, S.stopMythic, S.banHeroes, S.summonCount = "Standard", false, "", "50"
			A.bonusOn = true
			if not S.autoSummon and (tonumber(d.gems) or 0) >= 5000 then S.autoSummon = true end
		elseif A.bonusOn or S.banHeroes ~= "" then
			-- all four owned: summoning stops for good (the gems are kept, e.g. to move through the auction)
			A.bonusOn, S.autoSummon, S.banHeroes = false, false, ""
		end
	end
	local function setParty()
		local okT, msgT = pcall(A.slotsOnce)
		if okT and msgT then status = msgT end
	end
	if not ready then
		setParty()
		-- not ready yet: farm Infinite for gems / scrolls / ore (a saved Raid mode from an old config must not run yet)
		S.autoplay, S.mode = true, "Infinite"
		-- a raid started before (old version, old config, auto raid) keeps running and the server refuses Infinite while in its party:
		-- leave it. Harmless when not in a party. Every 10 s, not every pass.
		if os.clock() - (A.kaitunLeaveAt or 0) > 10 then
			A.kaitunLeaveAt = os.clock()
			A.invoke("Raid", "leave")
			A.fire("Setting", "raidAuto", false) -- the game's own Auto Raid would start the next raid by itself
		end
		return "kaitun: farming Infinite, waiting: " .. (#why > 0 and table.concat(why, "; ") or "data")
	end
	-- Twin Devils first: its win drops the Yuno + Asta awakening medals (Defs.MedalBoss = rb_twin). Once both have a medal (or are
	-- already awakened) Kaitun stays on Gun Devil.
	local medalsDone = true
	for _, k in ipairs(A.STARTERS) do
		if not ((d.evo and d.evo[k]) or (tonumber(d.medals and d.medals[k]) or 0) >= 1) then medalsDone = false end
	end
	if medalsDone then A.kaitunMedals = true end -- same latch: medals consumed by an awaken must not send it back to Twin Devils
	local want, label = "raid_gun", "Gun Devil"
	if not (medalsDone or A.kaitunMedals) then want, label = "rb_twin", "Twin Devils (medals)" end
	-- endgame: all four endgame heroes owned, awakened, Legendary+ crest, and 2 Legendary+ gear pieces each -> that party goes to
	-- Gun Devil on NIGHTMARE. Latched like the other gates.
	if not A.kaitunEnd then
		-- 2 Legendary+ pieces each, all +5, but only for Choe, Rimuru and Unohana: the healer (Aqua) is exempt for now (loosened, add
		-- "watergod" to A.ENDGEAR to require her gear again)
		local ok = A.gearFull(d, A.ENDGEAR, 5)
		for _, k in ipairs(A.ENDKEYS) do
			local cur = d.crests and d.crests[k] and Crests.Defs[d.crests[k]]
			if d.owned[k] == nil or not (d.evo and d.evo[k]) or not (cur and cur.r >= legend) then ok = false end
		end
		if ok then
			A.kaitunEnd = true
			A.invoke("Raid", "leave") -- the running Normal raid ends; the replay loop starts the next one on Nightmare
		end
	end
	if A.kaitunEnd then -- decided just now (or after a reload): the endgame party must be in before the raid starts
		S.slot1, S.slot2, S.slot3, S.slot4 = A.END[1], A.END[2], A.END[3], A.END[4]
	end
	setParty()
	-- Abyss (difficulty 3): Choe + Rimuru both wear a Mythic crest and 2 Mythic +5 gear pieces (latched)
	if A.kaitunEnd and not A.kaitunAbyss and A.gearFull(d, { "flamemask", "tempest" }, 5, 5) then
		local ok = true
		for _, k in ipairs({ "flamemask", "tempest" }) do
			local cur = d.crests and d.crests[k] and Crests.Defs[d.crests[k]]
			if not (cur and cur.r >= 4) then ok = false end
		end
		if ok then
			A.kaitunAbyss = true
			A.invoke("Raid", "leave") -- the running Nightmare raid ends; the next one starts on Abyss
		end
	end
	A.raidDiff = 1
	if A.kaitunEnd then want, label, A.raidDiff = "raid_gun", "Gun Devil NIGHTMARE (endgame party)", 2 end
	if A.kaitunAbyss then label, A.raidDiff = "Gun Devil ABYSS (endgame party)", 3 end
	local boss
	for _, o in ipairs(A.opt.raid) do if o[1] == want then boss = o[1]; break end end
	if not boss then return "kaitun: raid " .. label .. " not found" end
	-- the game's own AUTO RAID button (data raidAuto): on once the raids run, so the next raid also starts by itself if instant replay misses
	if d.raidAuto ~= true then d.raidAuto = true; A.fire("Setting", "raidAuto", true) end
	if not (S.autoplay and S.mode == "Raid" and S.raidBoss == boss) then
		S.autoplay, S.mode, S.raidBoss = true, "Raid", boss
		return "kaitun: raid " .. label .. " on"
	end
	return "kaitun: raiding " .. label
end
-- the latches (ready / endgame party / Abyss / medals) are saved in the config: after a reload they used to start empty, so Kaitun
-- briefly picked the FIRST party and Infinite again before it re-reached the endgame
function A.kaitunOnce()
	if not A.kLoaded then
		A.kLoaded = true
		A.kaitunLatch, A.kaitunEnd, A.kaitunAbyss, A.kaitunMedals = S.kLatch or nil, S.kEnd or nil, S.kAbyss or nil, S.kMedals or nil
	end
	local msg = A.kaitunCore()
	S.kLatch, S.kEnd, S.kAbyss, S.kMedals = A.kaitunLatch == true, A.kaitunEnd == true, A.kaitunAbyss == true, A.kaitunMedals == true
	return msg
end
task.spawn(function()
	task.wait(10)
	while alive do
		if S.kaitun then
			local ok, msg = pcall(A.kaitunOnce)
			if not ok then status = "kaitun error: " .. tostring(msg) elseif msg then status = msg end
			refresh()
		end
		task.wait(5)
	end
end)
-- WHAT: Auto Gear. Puts the best gear in the 2 gear slots of every hero in the party. Data: d.gear[id] = item { t = def id, r = rarity,
-- l = level }, d.equip[hero] = { slot1 id, slot2 id } ("" = empty). Call = Gear "equip" (hero, slot, item id), what the EQUIP ITEM
-- button sends; it moves the item here if another hero wears it. Rank = the game's own bag order (rarity, map tier, level, quality).
-- Heroes get items in party order (first hero = best items), and one hero never gets two items with the same name (the game refuses
-- it). Max 4 calls per pass; a pass with nothing to change costs no server call.
function A.gearOnce()
	local Equip, Meta = A.req(A.Shared, "Equip"), A.req(A.Shared, "Meta")
	local UI = A.req(A.Client, "UI")
	local d = UI and UI.Data and UI.Data()
	if not (Equip and Meta and d and type(d.gear) == "table" and type(d.team) == "table") then return end
	if A.trade and A.trade.state then return end -- a trade is open: do not put the pieces being traded back on a hero
	local items = {}
	for id, g in pairs(d.gear) do
		local df = Equip.Is(g) and Equip.Def(g.t)
		if df then
			-- dps = how many of its stats are damage stats, tank = how many are survival stats (decides who it suits)
			local dps, tank = 0, 0
			for _, st in ipairs(df.stats or {}) do
				if st == "atk" or st == "crit" or st == "critDmg" or st == "sp" or st == "spd" or st == "ls" then dps += 1
				elseif st == "hp" or st == "dr" or st == "dodge" then tank += 1 end
			end
			items[#items + 1] = { id = id, g = g, tier = Equip.Maps[df.map] and Equip.Maps[df.map].tier or 0, q = Equip.Quality(g) or 0, name = Meta.GearName(g), dps = dps, tank = tank }
		end
	end
	if #items == 0 then return end
	table.sort(items, function(a, b)
		if a.g.r ~= b.g.r then return a.g.r > b.g.r end
		if a.tier ~= b.tier then return a.tier > b.tier end
		if (a.g.l or 0) ~= (b.g.l or 0) then return (a.g.l or 0) > (b.g.l or 0) end
		if a.q ~= b.q then return a.q > b.q end
		return a.id < b.id -- stable tie-break, so the plan never flips between equal items
	end)
	local used, calls = {}, 0
	d.equip = d.equip or {}
	-- order: the 8 heroes of both parties (A.EIGHT: Rimuru, Choe, Yuno, Asta, Unohana, Senku, Giorno, Aqua), then anyone else in the team.
	-- Unowned heroes are skipped, so before the endgame heroes drop this is Yuno, Asta, Senku, Giorno like before.
	-- Within the same rarity the damage dealers prefer damage stats (ATK / crit / special) and the tank (Unohana) prefers HP / defense.
	local order, seen = {}, {}
	for _, hero in ipairs(A.GEARORDER) do order[#order + 1] = hero; seen[hero] = true end
	for _, hero in ipairs(d.team) do if not seen[hero] then order[#order + 1] = hero; seen[hero] = true end end
	for _, hero in ipairs(order) do
		if d.owned and d.owned[hero] == nil then continue end
		local picked = {}
		local isTank = hero == "braid"
		for slot = 1, Meta.GearSlots do
			local best, bestFit
			for _, it in ipairs(items) do -- items are already in the game's bag order, so the first of equal rarity + fit wins
				if not used[it.id] and not picked[it.name] then
					local fit = isTank and (it.tank - it.dps) or ((hero == "watergod" or hero == "flamemask") and 0 or (it.dps - it.tank)) -- Choe takes the best piece, damage or armor
					if not best or it.g.r > best.g.r or (it.g.r == best.g.r and fit > bestFit) then best, bestFit = it, fit end
				end
			end
			if not best then break end
			used[best.id], picked[best.name] = true, true
			local cur = d.equip[hero] and d.equip[hero][slot]
			if cur ~= best.id and calls < 8 then
				local r = A.invoke("Gear", "equip", hero, slot, best.id)
				calls += 1
				if r and r.ok then
					local from, fslot = Meta.Wearer(d, best.id) -- local copy: the item left its old owner
					if from then d.equip[from][fslot] = "" end
					d.equip[hero] = d.equip[hero] or { "", "" }
					d.equip[hero][slot] = best.id
				end
				task.wait(0.5)
			end
		end
	end
	-- upgrade every WORN piece to +5 (Meta.GearMaxLevel) with gems; max 4 upgrades per pass, one that gets refused is skipped until its level changes
	local ups = 0
	if S.autoUpgradeGear then
		A.upBlocked = A.upBlocked or {}
		for _, hero in ipairs(order) do
			if d.owned and d.owned[hero] == nil then continue end
			for slot = 1, Meta.GearSlots do
				local id = d.equip[hero] and d.equip[hero][slot]
				local g = id and id ~= "" and d.gear[id]
				if g and (g.l or 0) < (tonumber(Meta.GearMaxLevel) or 5) and ups < 4 and A.upBlocked[id] ~= (g.l or 0)
					and (tonumber(d.gems) or 0) >= (tonumber(Meta.UpgradeCost(g)) or 0) then
					local r = A.invoke("Gear", "upgrade", id)
					ups += 1
					if r and r.ok then g.l = (g.l or 0) + 1 else A.upBlocked[id] = g.l or 0 end
					task.wait(0.4)
				end
			end
		end
	end
	-- lock every Mythic piece so it stays in the bag (salvage and auto sell skip locked gear)
	local locks = 0
	if S.autoLockMythic then
		A.lockBlocked = A.lockBlocked or {}
		for id, g in pairs(d.gear) do
			if g.r == Equip.MYTHIC and not g.lk and not A.lockBlocked[id] and locks < 6 then
				local r = A.invoke("Gear", "lock", id, true)
				locks += 1
				if r and r.ok then g.lk = true else A.lockBlocked[id] = true end
				task.wait(0.3)
			end
		end
	end
	-- auto reforge: only WORN pieces of Mythic or better (Mythic / Limited / Secret), until the roll reaches tier S. One piece per pass, the
	-- Choe first (A.GEARORDER). The game's own "autoreforge" call does one reforge per call and keeps a better roll; it reports hit / out of ore.
	local rolls = 0
	if S.autoReforge and not d.smithPending and os.clock() >= (A.reforgeWait or 0) then
		local target = Equip.GradeById("S")
		local function atS(g)
			local gr = Equip.Grade(g)
			return gr == nil or gr.x or gr.id == "S" or Equip.GradeReached(gr, target)
		end
		local done = false
		for _, hero in ipairs(order) do
			if done then break end
			if d.owned and d.owned[hero] == nil then continue end
			for slot = 1, Meta.GearSlots do
				local id = d.equip[hero] and d.equip[hero][slot]
				local g = id and id ~= "" and d.gear[id]
				if g and g.r >= Equip.MYTHIC and not atS(g) then
					if (tonumber(d.ore) or 0) < (tonumber(Meta.ReforgeCostOf(g).ore) or 0) then A.reforgeWait = os.clock() + 120; done = true; break end
					for _ = 1, 30 do
						local r = A.invoke("Gear", "autoreforge", { id, "S" })
						local ex = r and r.ok and r.extra
						if not ex then A.reforgeWait = os.clock() + 30; break end
						rolls += 1
						if ex.hit then break end
						if ex.out then A.reforgeWait = os.clock() + 120; break end
						task.wait(0.25)
					end
					done = true
					break
				end
			end
		end
	end
	if calls > 0 or ups > 0 or locks > 0 or rolls > 0 then
		return "gear: equipped " .. calls .. ", upgraded " .. ups .. (locks > 0 and (", locked " .. locks) or "") .. (rolls > 0 and (", reforged x" .. rolls) or "")
	end
end
task.spawn(function()
	task.wait(20)
	while alive do
		if S.autoGear then
			local ok, msg = pcall(A.gearOnce)
			if not ok then status = "gear error: " .. tostring(msg) elseif msg then status = msg end
		end
		task.wait(10)
	end
end)
-- WHAT: Discord @everyone ping when a new gear piece of rarity Limited (6) or higher (Secret 7, Divine 8) lands in the bag.
-- HOW: remember every gear id seen; the first pass only fills that list (what you already own is not "new"), later passes announce
-- ids that were not there before. Follows the Secret webhook toggle (hookSecret).
A.gearSeen = nil
function A.gearWatch()
	local Equip, Meta = A.req(A.Shared, "Equip"), A.req(A.Shared, "Meta")
	local UI = A.req(A.Client, "UI")
	local d = UI and UI.Data and UI.Data()
	if not (Equip and Meta and d and type(d.gear) == "table") then return end
	local first = A.gearSeen == nil
	A.gearSeen = A.gearSeen or {}
	for id, g in pairs(d.gear) do
		if not A.gearSeen[id] then
			A.gearSeen[id] = true
			if not first and S.hookSecret and (g.r or 0) >= (Equip.LIMITED or 6) then
				local df = Equip.Def(g.t)
				local rar = Meta.GearRarities and Meta.GearRarities[g.r]
				task.spawn(A.hook, "", { {
					title = "⚔️ " .. string.upper(rar and rar.name or "RARE") .. " GEAR: " .. tostring(df and df.name or g.t), color = 0xFF4DD2,
					description = df and df.pname and ("Passive: " .. df.pname) or nil,
					fields = { { name = "Account", value = A.acctText(), inline = true }, { name = "Quality", value = tostring(Equip.Quality(g) or "?"), inline = true } },
					footer = { text = "NCL HUB • Anime Pixel Legends" }, timestamp = DateTime.now():ToIsoDate() } }, true)
			end
		end
	end
end
task.spawn(function()
	task.wait(8)
	while alive do
		local ok, err = pcall(A.gearWatch)
		if not ok then status = "gear watch error: " .. tostring(err) end
		task.wait(5)
	end
end)
-- WHAT: instant raid replay. The game shows a "RAID CLEARED" window and only starts the next raid after its own countdown (Raid.AutoDelay,
-- 5 s); the server also refuses a new raid ("already in a party") until the party is left. The window's LEAVE button sends Raid "back",
-- so as soon as the window shows up this sends back + create + start straight away (tested: the server takes all three in ~0.2 s).
-- Only while Autoplay is on in Raid mode; 3 s lock so one result window is handled once.
local raidFastAt = 0
task.spawn(function()
	task.wait(10)
	while alive do
		if S.raidFast and S.autoplay and S.mode == "Raid" and os.clock() - raidFastAt > 3 then
			local pg = game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui")
			local win = pg and pg:FindFirstChild("RaidResult", true)
			if win and win:IsA("GuiObject") and win.Visible then
				raidFastAt = os.clock()
				pcall(function()
					A.invoke("Raid", "back")
					local r = A.raidCreate()
					if r and r.ok then A.invoke("Raid", "start") end
					win.Visible = false
					status = "raid: instant replay"
				end)
			end
		end
		task.wait(0.4)
	end
end)
-- WHAT: Auto Sell Gear. Two parts. (1) The game's own server-side auto sell: Gear "autokeep" { common, epic, legendary, mythic } = the roll
-- grades (S A B C D) to KEEP per rarity; "" keeps none, so everything of that rarity is sold the moment it drops. (2) A sweep of the
-- bag for pieces of the picked rarities that are already in it: Gear "salvagemany" (ids), skipping worn and locked pieces. Limited,
-- Secret and Divine are not in the game's table and are never sold. Worn pieces are always kept.
A.GEARSELL = { Common = { "common", 1 }, Epic = { "epic", 3 }, Legendary = { "legendary", 4 }, Mythic = { "mythic", 5 } }
A.gearKeepSent = nil
function A.sellGearOnce()
	local Meta = A.req(A.Shared, "Meta")
	local UI = A.req(A.Client, "UI")
	local d = UI and UI.Data and UI.Data()
	if not (Meta and d and type(d.gear) == "table") then return end
	local all = table.concat(Meta.AutoSellTiers)
	-- the plan: Common + Epic sold completely, Legendary keeps grade S only (A, B, C, D sold), Mythic kept completely
	-- Legendary is only sold once all 8 heroes (both parties) wear 2 Legendary+ pieces each; until then every Legendary is kept as gear stock
	local full = A.gearFull(d, A.EIGHT)
	local edit = { common = "", epic = "", legendary = full and "S" or all, mythic = all }
	-- bag nearly full: a full bag salvages NEW drops (a Secret/Limited could be lost), so make room: stop keeping Legendary, keep
	-- only Mythic S/A, and below sell the unworn unlocked pieces, worst first, until 15 slots are free
	local count, cap = 0, tonumber(Meta.BagCap(d)) or 100
	for _ in pairs(d.gear) do count += 1 end
	local pressure = count >= cap - 10
	if pressure then edit.legendary, edit.mythic = "", "SA" end
	local sig = HttpService:JSONEncode({ edit.common, edit.epic, edit.legendary, edit.mythic })
	if sig ~= A.gearKeepSent then
		local r = A.invoke("Gear", "autokeep", edit)
		if r and r.ok then A.gearKeepSent = sig; d.autoKeep = Meta.AutoKeep(edit) end
	end
	local ids, keep = {}, Meta.AutoKeep(edit)
	for id, g in pairs(d.gear) do
		-- Meta.AutoSold = the game's own test "would this piece be auto-sold" (rarity + roll grade against the keep table)
		if Meta.AutoSold(keep, g) and not (g.lk or Meta.Wearer(d, id)) then ids[#ids + 1] = id end
		if #ids >= 40 then break end
	end
	if pressure and #ids < count - (cap - 15) then
		-- still too full: add unworn unlocked Legendary/Mythic pieces (lowest rarity, then lowest level first); Limited/Secret/Divine never
		local extra, have = {}, {}
		for _, id in ipairs(ids) do have[id] = true end
		for id, g in pairs(d.gear) do
			local r = tonumber(g.r) or 0
			if not have[id] and r >= 1 and r <= 5 and not (g.lk or Meta.Wearer(d, id)) then extra[#extra + 1] = id end
		end
		table.sort(extra, function(a, b)
			local ga, gb = d.gear[a], d.gear[b]
			if ga.r ~= gb.r then return ga.r < gb.r end
			return (tonumber(ga.l) or 0) < (tonumber(gb.l) or 0)
		end)
		for _, id in ipairs(extra) do
			if #ids >= math.min(40, count - (cap - 15)) then break end
			ids[#ids + 1] = id
		end
	end
	if #ids == 0 then return end
	local r = A.invoke("Gear", "salvagemany", ids)
	if r and r.ok and r.extra then
		for _, id in ipairs(ids) do d.gear[id] = nil end -- local copy, so the next pass does not list them again
		return "sold " .. tostring(r.extra.n) .. " gear (+" .. tostring(r.extra.gems or 0) .. " gems)"
	end
end
task.spawn(function()
	task.wait(22)
	while alive do
		if S.autoSellGear then
			local ok, msg = pcall(A.sellGearOnce)
			if not ok then status = "sell gear error: " .. tostring(msg) elseif msg then status = msg end
		else
			A.gearKeepSent = nil -- turned off: next time it is on the setting is sent again
		end
		task.wait(15)
	end
end)
-- WHAT: Auto Trade between your own accounts in the same server. Two roles, picked in the Trade tab:
--  SEND: asks the receiver (by name) to trade, puts the chosen items in, presses Ready. Items = gear the game allows (Meta.GearTradeable,
--        not worn, not locked) and the heroes picked in the list (tradeable, not in the party).
--  RECEIVE: accepts a trade ONLY from the names in "Accept from", and presses Ready once the partner is ready. Gives nothing.
-- HOW: Remote "Trade" (invoke): players, ask (id), yes (id), add (category gear / char, key), ready (bool), cancel. Remote "TradeEv" (event)
-- pushes request / open / update / done / closed / failed; "open" and "update" carry the state { partner, you, them, youReady, themReady }.
-- Never resumes by itself after a reload (it moves items), same rule as Auto Summon.
A.trade = { state = nil, askedAt = 0, full = false }
function A.nameIn(list, nm)
	nm = tostring(nm or ""):lower()
	for n in tostring(list):gmatch("[^,]+") do
		if n:gsub("^%s+", ""):gsub("%s+$", ""):lower() == nm and nm ~= "" then return true end
	end
	return false
end
-- Receive role: a blank "Accept trades from" list means accept everyone (the receiver adds nothing, so a trade can only give it items)
function A.fromOk(nm) return tostring(S.tradeFrom):match("%S") == nil or A.nameIn(S.tradeFrom, nm) end
function A.tradeEvent(kind, data)
	if not S.autoTrade then return end
	if kind == "request" and S.tradeRole == "Receive" and type(data) == "table" and A.fromOk(data.from) then
		task.spawn(A.invoke, "Trade", "yes", data.fromId)
	elseif kind == "open" or kind == "update" then
		A.trade.state = data
		if S.tradeRole == "Receive" and type(data) == "table" and A.fromOk(data.partner) and data.themReady and not data.youReady then
			task.spawn(A.invoke, "Trade", "ready", true)
		end
	elseif kind == "done" or kind == "closed" or kind == "failed" or kind == "declined" then
		A.trade.state, A.trade.full, A.trade.last = nil, false, kind
		if kind == "done" then status = "trade: done" end
	end
end
do
	local remotes = A.RS:FindFirstChild("Remotes")
	local ev = remotes and remotes:FindFirstChild("TradeEv")
	if ev then
		local conn = ev.OnClientEvent:Connect(function(kind, data) pcall(A.tradeEvent, kind, data) end)
		A.wrapped[#A.wrapped + 1] = function() conn:Disconnect() end
	end
end
function A.tradeSendOnce()
	local Meta, Equip, Pets = A.req(A.Shared, "Meta"), A.req(A.Shared, "Equip"), A.req(A.Shared, "Pets")
	local UI = A.req(A.Client, "UI")
	local d = UI and UI.Data and UI.Data()
	if not (Meta and Equip and Pets and d and type(d.owned) == "table") then return 5 end
	if d.tradeOk == false then return 30, "trade: not available in this region" end
	if tostring(S.tradeTo) == "" then return 10, "trade: set the receiver name" end
	local st = A.trade.state
	local inTrade = {}
	if st and type(st.you) == "table" then
		for _, g in ipairs(st.you.gear or {}) do inTrade[g.id] = true end
		for _, k in ipairs(st.you.chars or {}) do inTrade["c:" .. k] = true end
		for _, e in ipairs(st.you.eggs or {}) do inTrade["e:" .. tostring(e.k)] = tonumber(e.n) or 0 end
	end
	local cand = {} -- { category, key }
	if S.tradeGear and type(d.gear) == "table" then
		for id, g in pairs(d.gear) do
			-- Limited / Secret (never Mythic); a piece a hero is wearing is taken off right before it goes into the trade
			if (tonumber(g.r) or 0) >= Equip.LIMITED and Meta.GearTradeable(g) and not (g.lk or inTrade[id]) then cand[#cand + 1] = { "gear", id } end
		end
	end
	-- heroes: only the spare, never-used copies the game lists as "TRADEABLE" in the items tab (Secret hero stacks "sc_<hero>");
	-- the heroes picked in the menu, or every such stack when none is picked
	local picked = {}
	for nm in tostring(S.tradeHeroes):gmatch("[^,]+") do
		local k = A.heroKey[nm]
		if k then picked[k] = true end
	end
	local anyPicked = next(picked) ~= nil
	for _, stk in ipairs(Pets.Stacks) do
		if stk.char and not stk.bound and (not anyPicked or picked[stk.char]) then
			local n = (tonumber(Pets.Eggs(d, stk.key)) or 0) - (inTrade["e:" .. stk.key] or 0)
			if n > 0 then cand[#cand + 1] = { "egg", stk.key, n } end
		end
	end
	-- Beast Egg, plain Pet Egg (sacrifice for the auction) and Mythic Tokens: the whole stack goes in one add
	for _, key in ipairs({ "beast", "egg", "mtoken" }) do
		local n = (tonumber(Pets.Eggs(d, key)) or 0) - (inTrade["e:" .. key] or 0)
		if n > 0 then cand[#cand + 1] = { "egg", key, n } end
	end
	-- nothing worth sending (no picked hero, no Limited/Secret gear, no Beast Egg): no trade request at all
	if not st then
		if #cand == 0 then return 10 end
		if os.clock() - A.trade.askedAt < 20 then return 2 end -- asked a moment ago, waiting for the answer
		local r = A.invoke("Trade", "players")
		local id
		for _, p in ipairs(r and r.list or {}) do
			if tostring(p.name):lower() == tostring(S.tradeTo):lower() and not (p.busy or p.locked) then id = p.id end
		end
		if not id then return 8, "trade: " .. tostring(S.tradeTo) .. " is not free in this server" end
		A.trade.askedAt = os.clock()
		A.invoke("Trade", "ask", id)
		return 3, "trade: asked " .. tostring(S.tradeTo)
	end
	if tostring(st.partner):lower() ~= tostring(S.tradeTo):lower() then A.invoke("Trade", "cancel"); return 5 end -- someone else: never
	local added = 0
	for _, c in ipairs(cand) do
		if added >= 8 or A.trade.full then break end
		if c[1] == "gear" then
			local from, fslot = Meta.Wearer(d, c[2])
			if from then
				A.invoke("Gear", "unequip", from, fslot)
				if d.equip and d.equip[from] then d.equip[from][fslot] = "" end
				task.wait(0.4)
			end
		end
		local r = A.invoke("Trade", "add", c[1], c[2], c[3])
		if r and r.ok then added += 1 else A.trade.full = true end -- refused (offer is full / not tradeable): stop adding
		task.wait(0.3)
	end
	if (#cand == 0 or A.trade.full or added == 0) and not st.youReady then
		A.invoke("Trade", "ready", true)
		return 3, "trade: ready"
	end
	return 2, added > 0 and ("trade: added " .. added) or nil
end
task.spawn(function()
	task.wait(24)
	while alive do
		local wait = 5
		if S.autoTrade and S.tradeRole == "Send" then
			local ok, w, msg = pcall(A.tradeSendOnce)
			if not ok then msg, w = "trade error: " .. tostring(w), 10 end
			wait = w or 5
			if msg then status = msg end
		end
		task.wait(wait)
	end
end)
-- ===== AUCTION (needs level 50, one listing at a time) =====
-- SELL: puts ONE auction up for the first thing whose name contains "Item name" (gear that is not worn, or a stack such as BEAST EGG / MYTHIC
-- TOKEN / a Secret hero copy) at the start price you type, for 1 h, with an optional BUY NOW price. The game allows one listing at a time
-- and a cooldown after it, so a refusal is just retried later.
-- BUY: browses the buyable auctions that match "Item to buy", keeps only the ones by "Seller" (blank = anyone) with a BUY NOW price at or
-- under "Max price", and buys the cheapest. What you win and what you earn arrives in the auction mail, which is claimed every 2 minutes.
function A.ahName(Auction, g)
	local ok, n = pcall(Auction.Name, g)
	return ok and tostring(n):upper() or ""
end
function A.ahClaim()
	local r = A.invoke("Auction", "claim", "all")
	if r and r.ok and (tonumber(r.n) or 0) > 0 then return "auction mail: claimed " .. r.n .. ((tonumber(r.gems) or 0) > 0 and (" (+" .. r.gems .. " gems)") or "") end
end
function A.ahSellOnce()
	local Auction, Pets = A.req(A.Shared, "Auction"), A.req(A.Shared, "Pets")
	local UI = A.req(A.Client, "UI")
	local d = UI and UI.Data and UI.Data()
	if not (Auction and Pets and d) then return 20 end
	if (tonumber(d.level) or 1) < (tonumber(Auction.MinLevel) or 50) then return 300, "auction: needs level 50" end
	local want = tostring(S.ahSellItem):upper():gsub("^%s+", ""):gsub("%s+$", "")
	local price = math.floor(tonumber(S.ahSellPrice) or 0)
	if want == "" or price <= 0 then return 120, "auction sell: type the item name and a start price" end
	local ref, label
	for id in pairs(type(d.gear) == "table" and d.gear or {}) do
		local g = Auction.Pick(d, { k = "gear", id = id })
		if g and A.ahName(Auction, g):find(want, 1, true) then ref, label = { k = "gear", id = id }, A.ahName(Auction, g); break end
	end
	if not ref then
		for _, st in ipairs(Pets.Stacks) do
			local have = math.floor(tonumber(Pets.Eggs(d, st.key)) or 0)
			if have >= 1 and tostring(st.name):upper():find(want, 1, true) and Auction.Pick(d, { k = "stack", n = 1, id = st.key }) then
				local qty = math.max(1, math.min(have, math.floor(tonumber(S.ahSellQty) or have), tonumber(Auction.MaxQty) or 100))
				ref, label = { k = "stack", id = st.key, n = qty }, qty .. " " .. tostring(st.name)
				break
			end
		end
	end
	if not ref then return 120, "auction sell: nothing in the bag matches " .. want end
	local buyout = math.floor(tonumber(S.ahSellBuyout) or 0)
	local r = A.invoke("Auction", "list", ref, { p = price, h = tonumber(S.ahSellHours) or 2, b = buyout > price and buyout or nil })
	if r and r.ok then return 900, "auction: listed " .. label .. " from " .. price end
	local why = tostring(r and r.msg or "no reply")
	-- house full (2000 listings): a slot frees up any moment, so keep trying every few seconds
	if why:lower():find("full", 1, true) then return 3, "auction sell: house full, retrying" end
	return 120, "auction sell: " .. why
end
-- the auction list shows a SHORTENED seller name ("Alukaa" for AlukaaREAL), so a typed username matches when either one starts the other
function A.sellerIs(typed, shown)
	shown = tostring(shown or ""):lower()
	if #shown < 3 then return false end
	return typed == shown or typed:sub(1, #shown) == shown or shown:sub(1, #typed) == typed
end
function A.ahBuyOnce()
	local Auction = A.req(A.Shared, "Auction")
	local UI = A.req(A.Client, "UI")
	local d = UI and UI.Data and UI.Data()
	if not (Auction and d) then return 20 end
	if (tonumber(d.level) or 1) < (tonumber(Auction.MinLevel) or 50) then return 300, "auction: needs level 50" end
	local q, seller, max = tostring(S.ahBuyName), tostring(S.ahBuySeller):lower():gsub("^%s+", ""):gsub("%s+$", ""), math.floor(tonumber(S.ahBuyMax) or 0)
	if q:match("%S") == nil or seller == "" or max <= 0 then return 120, "auction buy: type the seller username, item name and max price" end
	local best, seen
	-- the search box only matches item names, not sellers: newest listings first (a fresh listing is on page 1), then walk every page
	-- (10 rows each, max 15 pages) until the seller's row shows up
	for page = 1, 15 do
		local r = A.invoke("Auction", "browse", { cat = "all", sort = "new", page = page, q = q, buy = true }, nil)
		if not (r and r.ok) then
			if r and r.wait then task.wait(0.6) end
			break
		end
		for _, row in ipairs(r.list or {}) do
			local bo = tonumber(row.bo)
			if not row.mine and A.sellerIs(seller, row.n) then seen = bo or true end -- seller's row exists (for the status text)
			if not row.mine and Auction.CanBuyNow(row) and bo and bo <= max and (tonumber(d.gems) or 0) >= bo
				and A.sellerIs(seller, row.n) and (not best or bo < best.bo) then
				best = { id = row.id, bo = bo, by = tostring(row.n or "?"), name = type(row.g) == "table" and A.ahName(Auction, row.g) or "?" }
			end
		end
		if best or page >= (tonumber(r.pages) or 1) then break end
		task.wait(0.5)
	end
	if not best then -- nothing to buy: look again soon (the scan itself takes a few seconds), and say why
		if seen then return 6, "auction buy: " .. seller .. " listing found but not buyable (gems " .. (tonumber(d.gems) or 0) .. ", price " .. tostring(seen) .. ")" end
		return 6, "auction buy: no " .. seller .. " listing yet"
	end
	local r = A.invoke("Auction", "buynow", best.id, best.bo)
	if r and r.ok and r.won then
		pcall(A.ahClaim)
		return 10, "auction: bought " .. best.name .. " from " .. best.by .. " for " .. best.bo
	end
	return 3, "auction buy: " .. tostring(r and r.msg or "no reply") -- lost the race / refused: try the next listing at once
end
task.spawn(function()
	task.wait(40)
	local sellAt, buyAt, claimAt = 0, 0, 0
	while alive do
		local now = os.clock()
		if S.autoAuction and S.ahRole == "Seller" and now >= sellAt then
			local ok, w, msg = pcall(A.ahSellOnce)
			if not ok then msg, w = "auction error: " .. tostring(w), 60 end
			sellAt = os.clock() + (w or 60)
			if msg then status = msg end
			if msg and msg ~= A.ahLast then A.ahLast = msg; print("[NCL auction] " .. msg) end -- console log, status gets overwritten by other features
		end
		if S.autoAuction and S.ahRole == "Buyer" and now >= buyAt then
			local ok, w, msg = pcall(A.ahBuyOnce)
			if not ok then msg, w = "auction error: " .. tostring(w), 60 end
			buyAt = os.clock() + (w or 8)
			if msg then status = msg end
			if msg and msg ~= A.ahLast then A.ahLast = msg; print("[NCL auction] " .. msg) end -- console log, status gets overwritten by other features
		end
		if S.autoAuction and now >= claimAt then
			claimAt = os.clock() + 120
			local ok, msg = pcall(A.ahClaim)
			if ok and msg then status = msg end
		end
		task.wait(2)
	end
end)
A.lvBlocked = {}
function A.levelOnce()
	local UI = A.req(A.Client, "UI")
	local d = UI and UI.Data and UI.Data()
	local B = A.Defs.Balance
	if not (d and B and B.Scrolls and type(d.scrolls) == "table") then return 0 end
	local calls = 0
	for _, key in ipairs(A.levelTargets(d)) do
		while S.autoLevel and calls < 30 do
			local lv, cap = A.Defs.LevelOf(d, key)
			if lv >= cap or A.lvBlocked[key] == lv then break end
			local id
			for i = #B.Scrolls, 1, -1 do -- large, medium, small
				if (d.scrolls[B.Scrolls[i].id] or 0) > 0 then id = B.Scrolls[i].id; break end
			end
			if not id then return calls end -- no scrolls left at all
			local r = A.invoke("Level", "scroll", key, id, d.scrolls[id] >= 10 and 10 or 1)
			calls += 1
			if not (r and r.ok) then A.lvBlocked[key] = lv; break end -- refused (cap / awaken needed): skip until its level changes
			d.lv = d.lv or {}; d.cxp = d.cxp or {}
			d.lv[key] = r.lv
			d.cxp[key] = (r.cxp or 0) > 0 and r.cxp or nil
			d.scrolls = r.scrolls or d.scrolls
			task.wait(0.4)
		end
	end
	return calls
end
task.spawn(function()
	task.wait(12)
	while alive do
		if S.autoLevel then
			local ok, n = pcall(A.levelOnce)
			if ok and n > 0 then status = "hero level up x" .. n elseif not ok then status = "level error: " .. tostring(n) end
		end
		task.wait(3) -- short, so a hero that just joined the party is levelled right away (a pass with nothing to do costs no server call)
	end
end)

-- WHAT: keep the game's Skip Animation / Hide Summons options at what the toggles say, whether or not Auto Summon or any other
-- feature is on (the other resend sits behind S.running). The game's own summon screen reads them from its local data (opts), so they
-- are set there too, not only sent to the server. Both need the game's auto-skip pass; without it the game ignores them.
task.spawn(function()
	task.wait(5)
	while alive do
		pcall(function()
			local UI = A.req(A.Client, "UI")
			local d = UI and UI.Data and UI.Data()
			if not d then return end
			d.opts = d.opts or {}
			if d.opts.skipSummon ~= S.skipAnim then d.opts.skipSummon = S.skipAnim; A.fire("Setting", "opt", { "skipSummon", S.skipAnim }) end
			if d.opts.hideSummon ~= S.hideSummon then d.opts.hideSummon = S.hideSummon; A.fire("Setting", "opt", { "hideSummon", S.hideSummon }) end
		end)
		task.wait(5)
	end
end)

-- WHAT: does the account own a pet of Mythic rarity or better (pet rarity index 4 = Mythic, 5 Secret, 6 Divine)? Auto Hatch stops once it does.
function A.hasMythicPet(d, Pets)
	for _, it in pairs(d.petBag or {}) do
		local def = Pets.Def(it.k)
		if def and (def.rarity or 1) >= 4 then return true end
	end
	return false
end

-- WHAT: always have the best pet equipped. Best = highest rarity, then most stars, then shiny. Pet "equip" (pet id) is what the game's
-- EQUIP button sends. Only switches when another pet is strictly better, so it never flips between equals.
function A.petOnce()
	local Pets = A.req(A.Shared, "Pets")
	local UI = A.req(A.Client, "UI")
	local d = UI and UI.Data and UI.Data()
	if not (Pets and d and type(d.petBag) == "table") then return end
	local function score(it)
		local def = Pets.Def(it.k)
		return (def and def.rarity or 0) * 1e6 + (tonumber(it.st) or 0) * 1e3 + (it.sh ~= nil and 1 or 0)
	end
	local bestId, best = nil, -1
	for id, it in pairs(d.petBag) do
		local s = score(it)
		if s > best then bestId, best = id, s end
	end
	local cur = d.petBag[d.petId]
	if not bestId or bestId == d.petId or (cur and score(cur) >= best) then return end
	local r = A.invoke("Pet", "equip", bestId)
	if r and r.ok ~= false then
		d.petId = bestId
		local def = Pets.Def(d.petBag[bestId].k)
		return "pet equipped: " .. tostring(def and def.name or bestId)
	end
end

-- WHAT: Kitchen. Cook = Ramen "cook" (meal id, amount), Eat = Ramen "eat" (meal id, replace?). Data: d.ingr (ingredients), d.foods (food bag),
-- d.meal = { k = food id, untilT = end time }. Food lasts 1 h each, the same food stacks up to Ramen.MaxTime (5 h), one food at a time.
-- Cook: for each wanted food (best first) cook as many as the ingredients allow. Eat: keep the chosen food (or the best one in the bag)
-- running, topping it up while a whole extra hour still fits under the 5 h cap; a different food that is still active is never replaced.
function A.cookOnce()
	local Ramen = A.req(A.Shared, "Ramen")
	local UI = A.req(A.Client, "UI")
	local d = UI and UI.Data and UI.Data()
	if not (Ramen and d and type(d.ingr) == "table") then return end
	local want = {}
	for nm in tostring(S.cookFoods):gmatch("[^,]+") do want[A.mealId[nm] or ""] = true end
	local any = next(want) ~= nil
	local cooked = {}
	for i = #Ramen.Meals, 1, -1 do -- best food first
		local m = Ramen.Meals[i]
		if want[m.id] then
			local n = Ramen.MaxCook(d, m.id)
			if n > 0 then
				local r = A.invoke("Ramen", "cook", m.id, n)
				if r and r.ok then
					d.foods = d.foods or {}
					d.foods[m.id] = (d.foods[m.id] or 0) + n
					for ing, c in pairs(m.cost) do d.ingr[ing] = math.max(0, (d.ingr[ing] or 0) - c * n) end -- local copy, next pass sees what is left
					cooked[#cooked + 1] = n .. " " .. m.name
				end
				task.wait(0.5)
			end
		end
	end
	if #cooked > 0 then return "cooked " .. table.concat(cooked, ", ") end
end
-- WHAT: call a game module function at the identity of a normal game script (2). Ramen.Meal / Ramen.Now require other game modules, which
-- throws "Cannot require a non-RobloxScript module" from the executor identity (same issue as Meta.TeamPower in the team code).
function A.game(fn, ...)
	local old = getthreadidentity and getthreadidentity() or 8
	if setthreadidentity then setthreadidentity(2) end
	local out = table.pack(pcall(fn, ...))
	if setthreadidentity then setthreadidentity(old) end
	if not out[1] then error(out[2], 0) end
	return table.unpack(out, 2, out.n)
end
function A.eatOnce()
	local Ramen = A.req(A.Shared, "Ramen")
	local UI = A.req(A.Client, "UI")
	local d = UI and UI.Data and UI.Data()
	if not (Ramen and d) then return end
	local target = A.mealId[S.eatFood]
	if not target or Ramen.Food(d, target) < 1 then return end
	local cur, left = A.game(Ramen.Meal, d)
	if cur and not (cur.id == target and left + Ramen.Duration <= Ramen.MaxTime) then return end
	local r = A.invoke("Ramen", "eat", target, false)
	if r and r.ok then
		d.foods[target] = Ramen.Food(d, target) - 1
		d.meal = { k = target, untilT = A.game(Ramen.Now) + math.min(Ramen.MaxTime, (cur and left or 0) + Ramen.Duration) }
		return "ate " .. Ramen.MealById[target].name
	end
end
task.spawn(function()
	task.wait(16)
	local lastCook = 0
	while alive do
		if S.autoPet then
			local ok, msg = pcall(A.petOnce)
			if not ok then status = "pet error: " .. tostring(msg) elseif msg then status = msg end
		end
		if S.autoEat then
			local ok, msg = pcall(A.eatOnce)
			if not ok then status = "eat error: " .. tostring(msg) elseif msg then status = msg end
		end
		if S.autoCook and os.clock() - lastCook > 30 then
			lastCook = os.clock()
			local ok, msg = pcall(A.cookOnce)
			if not ok then status = "cook error: " .. tostring(msg) elseif msg then status = msg end
		end
		task.wait(10)
	end
end)
-- WHAT: +1 loop, own thread (a hanging claim / summon call in the other loops must not stop it). Works with or without Auto Summon:
-- every 5 s it spends whatever spare copies exist, so a fresh duplicate from a pull gets applied soon after.
task.spawn(function()
	while alive do
		if S.autoApply then
			local ok, n = pcall(A.applyDupes)
			if ok and n > 0 then status = "applied +1 x" .. n elseif not ok then status = "+1 error: " .. tostring(n) end
		end
		task.wait(5)
	end
end)

-- WHAT: everything else, checked once a second with its own timers.
task.spawn(function()
	local sentAt, playAt, claimAt, secretAt = {}, 0, 0, 0
	local playKey, redeemed = nil, false
	while alive do
		if S.running then
			local now = os.clock()
			-- game settings: resend every 20 s so they survive a new run or a reconnect
			if now - (sentAt.game or 0) > 20 then
				sentAt.game = now
				if S.autoSpeed then
					-- 3x needs the game's Speed pass; without it the cap is 2x, so never ask for more than the account may use
					local UI = A.req(A.Client, "UI")
					local cap = tonumber(A.Defs.MaxSpeed and UI and UI.Data and A.Defs.MaxSpeed(UI.Data())) or 2
					A.fire("Setting", "speed", math.min(tonumber(tostring(S.speed):sub(1, 1)) or 1, cap))
				end
				if S.autoBattle then A.fire("Setting", "auto", true) end
				-- the game's own summon-screen options (skipSummon needs the auto-skip pass; the server ignores it otherwise)
				A.fire("Setting", "opt", { "skipSummon", S.skipAnim })
				A.fire("Setting", "opt", { "hideSummon", S.hideSummon })
				local ra = S.resultAction
				A.fire("Setting", "storyAuto", ra == "Auto Retry" and "repeat" or (ra == "Auto Next"))
			end
			if S.secretBoss and now - secretAt > 2 then secretAt = now; A.secret() end
			if (S.autoClaim or S.autoIndex) and now - claimAt > 60 then
				claimAt = now
				if S.autoClaim then
					for _, k in ipairs({ "daily", "bonus", "offline", "all" }) do A.invoke("Claim", k); task.wait(0.5) end
				end
				-- Fighter Index rewards (own 8 / 16 / 32 ... fighters): try each one, the server refuses the ones not reached or already taken
				if S.autoIndex then
					local Meta = A.req(A.Shared, "Meta")
					for _, m in ipairs(Meta and Meta.IndexRewards or {}) do
						local r = A.invoke("Claim", "milestone", m.id)
						if r and r.ok then log("index reward claimed: " .. tostring(m.id)) end
						task.wait(0.4)
					end
				end
			end
			if S.autoRedeem and now - (sentAt.redeem or -30) >= 30 then sentAt.redeem = now; task.spawn(A.redeem) end -- cheap: finished codes are skipped
			if S.autoplay then
				local key = table.concat({ S.mode, S.storyStage, S.storyDiff, S.raidBoss, S.rushId, S.elemKey }, "|")
				local repeating = S.mode ~= "Story" and S.mode ~= "Infinite"
				if key ~= playKey or (repeating and now - playAt > 20) then
					playKey, playAt = key, now
					A.playOnce()
				end
			else
				playKey = nil
			end
		else
			redeemed = false
		end
		task.wait(1)
	end
end)

refresh = function()
	if not alive then return end
	-- no Run switch: the script counts as running while any feature toggle is on (the header pill and the loops read S.running)
	S.running = (S.autoSummon or S.autoplay or S.autoClaim or S.autoIndex or S.autoRedeem or S.autoSpeed or S.autoBattle or S.secretBoss or S.autoApply or S.autoCrest or S.autoHatch or S.autoFuse) and true or false
	for _, f in ipairs(refreshers) do f() end
	if S.autoSave and HttpService:JSONEncode(S) ~= saved then saveConfig() end
	local act = S.running and status or F.activity -- what the script is doing right now
	local col = act and T.green or T.muted
	stateLabel.Text = act or "Idle"
	stateLabel.TextColor3, dot.BackgroundColor3, pill.BackgroundColor3, pillEdge.Color = col, col, col, col
end
switchTab(1)
refresh()
-- redraw loop (state pill, status text, auto save). YOUR CODE: run your feature loop where S.running is true
task.spawn(function()
	while alive do
		if refresh then refresh() end
		task.wait(0.3)
	end
end)

-- MINIMIZE: the window shrinks and fades away, a small NCL icon pops in (drag it anywhere, tap / click to reopen).
-- Its gradient ring spins slowly and the dot pulses green while S.running is on.
local mini = Instance.new("TextButton")
mini.Name = "NCLMiniIcon"; mini.Size = UDim2.fromOffset(64, 64); mini.AnchorPoint = Vector2.new(0.5, 0.5)
mini.Position = UDim2.new(0.5, 0, 0, 50); mini.BackgroundTransparency = 1 -- top centre of the screen; mini.Text = ""; mini.AutoButtonColor = false
mini.Visible = false; mini.ZIndex = 50; mini.Parent = gui
local miniScale = Instance.new("UIScale"); miniScale.Parent = mini
local ring = Instance.new("Frame")
ring.Size = UDim2.fromScale(1, 1); ring.BackgroundColor3 = Color3.new(1, 1, 1); ring.BorderSizePixel = 0; ring.ZIndex = 50; ring.Parent = mini
round(ring, 18)
local ringGrad = Instance.new("UIGradient")
ringGrad.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, T.accent), ColorSequenceKeypoint.new(0.5, T.accent2), ColorSequenceKeypoint.new(1, T.pink) })
ringGrad.Parent = ring
local tile = Instance.new("Frame")
tile.AnchorPoint = Vector2.new(0.5, 0.5); tile.Position = UDim2.fromScale(0.5, 0.5); tile.Size = UDim2.new(1, -6, 1, -6)
tile.BorderSizePixel = 0; tile.BackgroundColor3 = Color3.new(1, 1, 1); tile.ZIndex = 51; tile.Parent = mini
round(tile, 16)
do local g = Instance.new("UIGradient"); g.Rotation = 45; g.Color = ColorSequence.new(Color3.fromRGB(22, 28, 61), Color3.fromRGB(10, 14, 26)); g.Parent = tile end
local miniMark = makeText(tile, "NCL", 19, Color3.new(1, 1, 1), Enum.Font.GothamBlack, Enum.TextXAlignment.Center)
miniMark.Size = UDim2.fromScale(1, 1); miniMark.ZIndex = 52
do local g = Instance.new("UIGradient"); g.Color = ringGrad.Color; g.Parent = miniMark end
local miniDot = Instance.new("Frame")
miniDot.AnchorPoint = Vector2.new(1, 0); miniDot.Position = UDim2.new(1, 2, 0, -2); miniDot.Size = UDim2.fromOffset(14, 14)
miniDot.BackgroundColor3 = T.muted; miniDot.BorderSizePixel = 0; miniDot.ZIndex = 53; miniDot.Parent = mini
round(miniDot, 7); stroke(miniDot, T.bg, 2)

local minimized, hideToken, restScale = false, 0, uiScale.Scale
local function setMinimized(state)
	minimized = state
	hideToken += 1
	local token = hideToken
	closePopup(); searchPanel.Visible = false
	if state then
		restScale = uiScale.Scale
		tween(uiScale, 0.18, { Scale = restScale * 0.85 }, Enum.EasingStyle.Quad)
		local veil = Instance.new("Frame")
		veil.Size = UDim2.fromScale(1, 1); veil.BackgroundColor3 = T.bg; veil.BackgroundTransparency = 1
		veil.BorderSizePixel = 0; veil.ZIndex = 100; veil.Parent = main
		round(veil, 14)
		tween(veil, 0.18, { BackgroundTransparency = 0 })
		task.delay(0.2, function()
			veil:Destroy()
			if hideToken ~= token then return end
			main.Visible = false; uiScale.Scale = restScale
			mini.Visible = true; miniScale.Scale = 0.2
			tween(miniScale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
		end)
	else
		tween(miniScale, 0.15, { Scale = 0.2 }, Enum.EasingStyle.Quad)
		task.delay(0.15, function()
			if hideToken ~= token then return end
			mini.Visible = false
			main.Visible = true; uiScale.Scale = restScale
			popIn()
		end)
	end
end
minimizeBtn.MouseButton1Click:Connect(function() setMinimized(true) end)
-- RESIZE: drag the corner grip (mouse + touch), the size is saved in the config
local grip = Instance.new("TextButton")
grip.Name = "NCLResize"; grip.Size = UDim2.fromOffset(26, 26); grip.AnchorPoint = Vector2.new(1, 1); grip.Position = UDim2.new(1, -2, 1, -2)
grip.BackgroundTransparency = 1; grip.Text = "◢"; grip.TextSize = 18; grip.TextColor3 = T.muted; grip.Font = Enum.Font.GothamBold
grip.AutoButtonColor = false; grip.ZIndex = 90; grip.Parent = main
grip.MouseEnter:Connect(function() tween(grip, 0.12, { TextColor3 = T.accent }) end)
grip.MouseLeave:Connect(function() tween(grip, 0.2, { TextColor3 = T.muted }) end)
local gripFrom, gripScale
grip.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		gripFrom, gripScale = input.Position, uiScale.Scale
		closePopup()
		local c
		c = input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then c:Disconnect(); gripFrom = nil end
		end)
	end
end)
local gripConn = UIS.InputChanged:Connect(function(input)
	if gripFrom and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		local dd = input.Position - gripFrom
		-- the window grows from its top centre, so the corner moves half as far sideways as the window widens
		local s = math.clamp(gripScale + (dd.X * 2 / W + dd.Y / H) / 2, 0.45, 1.5)
		uiScale.Scale = s; restScale = s; S.uiSize = ("%.2f"):format(s)
	end
end)
F.resetSize = function()
	local vp = Workspace.CurrentCamera.ViewportSize
	local s = math.clamp(math.min(vp.X / 940, vp.Y / 600), 0.45, 1)
	uiScale.Scale = s; restScale = s; S.uiSize = ""
end
-- Auto Hide UI: minimize the window a couple of seconds after the script switches on
task.spawn(function()
	local was = false
	while alive do
		if S.running and not was and S.autoHide then
			task.wait(2)
			if alive and S.running and not minimized then setMinimized(true) end
		end
		was = S.running
		task.wait(0.5)
	end
end)

-- icon drag (mouse + touch): a press that moves less than 5px is a click and reopens the window
local miniFrom, miniStart, miniMoved
mini.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		miniFrom, miniStart, miniMoved = input.Position, mini.Position, false
		tween(miniScale, 0.1, { Scale = 0.92 })
		local c
		c = input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				c:Disconnect(); miniFrom = nil
				tween(miniScale, 0.15, { Scale = 1 }, Enum.EasingStyle.Back)
				if not miniMoved then setMinimized(false) end
			end
		end)
	end
end)
mini.MouseEnter:Connect(function() if not miniFrom then tween(miniScale, 0.15, { Scale = 1.08 }) end end)
mini.MouseLeave:Connect(function() if not miniFrom then tween(miniScale, 0.15, { Scale = 1 }) end end)
local miniDragConn = UIS.InputChanged:Connect(function(input)
	if miniFrom and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		local d = input.Position - miniFrom
		if d.Magnitude > 5 then miniMoved = true end
		if miniMoved then mini.Position = UDim2.new(miniStart.X.Scale, miniStart.X.Offset + d.X, miniStart.Y.Scale, miniStart.Y.Offset + d.Y) end
	end
end)
-- ring spin + status pulse, only while the icon is on screen
local miniAnimConn = RunService.Heartbeat:Connect(function()
	if not mini.Visible then return end
	local t = os.clock()
	ringGrad.Rotation = (t * 60) % 360
	if S.running then
		miniDot.BackgroundColor3 = T.green
		miniDot.BackgroundTransparency = 0.25 + 0.25 * math.sin(t * 4)
	else
		miniDot.BackgroundColor3 = T.muted; miniDot.BackgroundTransparency = 0
	end
end)


local keyConn = UIS.InputBegan:Connect(function(input, typing)
	if typing then return end
	if input.KeyCode.Name == S.uiKey then
		setMinimized(not minimized) -- same as the window button: hide to the small icon, or back
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 and popup.Visible then
		-- click outside the open list closes it
		local m, p, s = UIS:GetMouseLocation(), popup.AbsolutePosition, popup.AbsoluteSize
		local ap, as = popupOwner.AbsolutePosition, popupOwner.AbsoluteSize
		local inside = function(pp, ss) return m.X >= pp.X and m.X <= pp.X + ss.X and m.Y >= pp.Y and m.Y <= pp.Y + ss.Y end
		if not inside(p, s) and not inside(ap, as) then closePopup() end
	end
end)

local function destroy()
	alive = false
	for _, c in ipairs(A.conns) do pcall(function() c:Disconnect() end) end
	for _, undo in ipairs(A.wrapped) do pcall(undo) end
	keyConn:Disconnect(); dragConn:Disconnect(); miniDragConn:Disconnect(); miniAnimConn:Disconnect(); gripConn:Disconnect()
	gui:Destroy()
end
closeBtn.MouseButton1Click:Connect(destroy)
unloadBtn.MouseButton1Click:Connect(destroy)
if getgenv then getgenv().NCL_APL = destroy; getgenv().NCL_APL_DEBUG = { S = S, A = A } end -- debug handle: lets a test script flip S.* and read A.pulls
