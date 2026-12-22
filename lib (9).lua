--[[
	SCUI v2.0  -  sportsclub style UI library (Roblox / Luau)
	Layout: 200px sidebar, 60px topbar, sub-tab chips, two-column collapsible cards.
	Public API is backwards compatible with v1 (CreateWindow / AddTab / AddSection / Add<Element>).
	New: AddRow, Toggle:AddColorPicker / AddKeybind, Label descriptions, collapsible sections.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local GuiService = game:GetService("GuiService")
local CoreGui = game:GetService("CoreGui")

local Library = {
	Version = "2.0.0",
	Flags = {},
	Options = {},
	Windows = {},
	Theme = {},
	ThemeName = "Sportsclub",
	CustomAccent = nil,
	Connections = {},
	Fonts = {},
	UseInter = nil, -- nil = auto detect, true / false = force (also CreateWindow{ Font = "Inter" | "Gotham" })
	SizeAdj = 0,
	SizeBoost = 1, -- +1 on every text size
	IconProvider = {
		DefaultIconPack = "Lucide",
		IconSources = {
			Material = "https://raw.githubusercontent.com/Skinny-yz/NullUI-Assets/main/icons/MaterialIcons.luau",
			Lucide = "https://raw.githubusercontent.com/Skinny-yz/NullUI-Assets/main/icons/LucideIcons.luau",
			Phosphor = "https://raw.githubusercontent.com/Skinny-yz/NullUI-Assets/main/icons/Phosphor.luau",
			["Phosphor-Filled"] = "https://raw.githubusercontent.com/Skinny-yz/NullUI-Assets/main/icons/Phosphor%20Filled.luau",
			SF = "https://raw.githubusercontent.com/Skinny-yz/NullUI-Assets/main/icons/SFSymbols.luau",
		},
	},
}

local Theme = Library.Theme
local F = Library.Fonts
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)

local function initFonts()
	local inter = Library.UseInter
	if inter == nil then
		inter = false
		local TextService = game:GetService("TextService")
		local ok = pcall(function()
			local info = TextService:GetFamilyInfoAsync("rbxasset://fonts/families/Inter.json")
			assert(info ~= nil)
		end)
		if not ok then
			ok = pcall(function()
				local p = Instance.new("GetTextBoundsParams")
				p.Text = "Test"
				p.Font = Font.new("rbxasset://fonts/families/Inter.json", Enum.FontWeight.Medium)
				p.Size = 12
				p.Width = 1000
				TextService:GetTextBoundsAsync(p)
			end)
		end
		inter = ok
	end
	Library.InterActive = inter
	local function mk(weight, enum)
		if inter then
			return Font.new("rbxasset://fonts/families/Inter.json", weight)
		end
		return Font.fromEnum(enum)
	end
	F.Regular = mk(Enum.FontWeight.Medium, Enum.Font.GothamMedium)
	F.Semi = mk(Enum.FontWeight.SemiBold, Enum.Font.GothamBold)
	F.Bold = mk(Enum.FontWeight.Bold, Enum.Font.GothamBold)
	Library.SizeAdj = inter and 0 or 1 -- Gotham is wider than Inter, so shrink by 1px
end

initFonts()

-- layout metrics (design pixels, measured 1:1 from the original screenshot)
local ROW_H = 34 -- tabs, sub tabs, groupbox headers, buttons, dropdowns, inputs: ONE height
local GAP = 12 -- ONE spacing: sidebar margins, tab gap, sub tab gap, sub tab -> groupbox, columns, groupbox padding
local SIDE_W = 176
local ICON_W = ROW_H + GAP * 2 -- compact sidebar: GAP | tile | GAP, so compact tabs are exact squares
local TOP_H = ROW_H + GAP * 2 -- header: GAP | logo tile | GAP (first tab starts right under it)
local TAB_H, SUB_H, HEAD_H = ROW_H, ROW_H, ROW_H -- tab, sub tab and groupbox header all share one height
local PAD_L, PAD_R = GAP, GAP
local COL_GAP = GAP
local BIG_GAP = GAP -- sub tab -> groupbox
local TAB_GAP = GAP -- tab -> tab
local CHIP_GAP = GAP -- sub tab -> sub tab
local REST_T = 0.6 -- only used when CreateWindow{ RestBackground = true }
local OUTLINE_FADE = 0.1 -- every accent outline (button press, focused input, open dropdown, search) fades out in this time
local BODY_GAP = 8 -- gap between elements inside a groupbox
local RAD = { Window = 4, Card = 4, Item = 4, Input = 4, Button = 4, Chip = 4, Popup = 5, Knob = 3, Mini = 3 }
Library.Radius = RAD

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

----------------------------------------------------------------------------------------------------
-- themes
----------------------------------------------------------------------------------------------------

local function derive(bg, accent, o)
	o = o or {}
	local to = o.Light and BLACK or WHITE
	local function s(a)
		return bg:Lerp(to, a)
	end
	local t = {
		Background = bg,
		Sidebar = o.Light and bg:Lerp(BLACK, 0.03) or s(0.017),
		Panel = s(0.042),
		PanelHeader = s(0.05),
		Item = s(0.065),
		Input = s(0.065),
		Stroke = s(0.085),
		Line = s(0.075),
		Accent = accent,
		Text = rgb(244, 244, 244),
		SubText = rgb(175, 175, 175),
		Muted = rgb(93, 93, 93),
		Disabled = rgb(62, 62, 62),
		Track = s(0.058),
		Knob = s(0.135),
		ToggleOff = s(0.13),
		ToggleKnob = s(0.29),
		Success = rgb(52, 199, 89),
		Warning = rgb(255, 204, 0),
		Danger = rgb(255, 69, 58),
	}
	t.Fill = accent:Lerp(t.Track, 0.38)
	for k, v in pairs(o.Overrides or {}) do
		t[k] = v
	end
	return t
end

Library.ThemeOrder = { "Sportsclub", "Midnight", "Amoled", "Ocean", "Rose", "Emerald", "Violet", "Light" }
Library.Themes = {
	Sportsclub = derive(rgb(10, 10, 10), rgb(8, 121, 254)),
	Midnight = derive(rgb(9, 10, 17), rgb(99, 102, 241)),
	Amoled = derive(rgb(0, 0, 0), rgb(8, 121, 254)),
	Ocean = derive(rgb(7, 13, 18), rgb(0, 200, 220)),
	Rose = derive(rgb(13, 9, 11), rgb(255, 69, 110)),
	Emerald = derive(rgb(8, 12, 10), rgb(46, 204, 113)),
	Violet = derive(rgb(11, 9, 14), rgb(168, 85, 247)),
	Light = derive(rgb(240, 240, 243), rgb(10, 132, 255), {
		Light = true,
		Overrides = {
			Sidebar = rgb(232, 232, 236), Panel = rgb(255, 255, 255), PanelHeader = rgb(246, 246, 249),
			Item = rgb(232, 232, 238), Input = rgb(246, 246, 249), Stroke = rgb(214, 214, 222),
			Line = rgb(228, 228, 234), Text = rgb(20, 20, 24), SubText = rgb(70, 70, 78),
			Muted = rgb(120, 120, 128), Disabled = rgb(170, 170, 176), Track = rgb(222, 222, 228),
			Knob = rgb(255, 255, 255), ToggleOff = rgb(214, 214, 222), ToggleKnob = rgb(255, 255, 255),
			Fill = rgb(120, 175, 255),
		},
	}),
}

for k, v in pairs(Library.Themes.Sportsclub) do
	Theme[k] = v
end

local themeRefs, themeFns, spinners = {}, {}, {}

local function bind(o, p, k)
	o[p] = Theme[k]
	themeRefs[#themeRefs + 1] = { o, p, k }
end

local function onTheme(fn)
	fn()
	themeFns[#themeFns + 1] = fn
end

local function refreshTheme()
	for i = #themeRefs, 1, -1 do
		local r = themeRefs[i]
		if not r[1]:IsDescendantOf(game) then
			table.remove(themeRefs, i)
		else
			TweenService:Create(r[1], TweenInfo.new(0.25), { [r[2]] = Theme[r[3]] }):Play()
		end
	end
	for _, fn in ipairs(themeFns) do
		pcall(fn)
	end
end

----------------------------------------------------------------------------------------------------
-- helpers
----------------------------------------------------------------------------------------------------

local function tween(o, t, props, style, dir)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function apply(o, props, anim)
	if anim then
		tween(o, 0.15, props)
	else
		for k, v in pairs(props) do
			o[k] = v
		end
	end
end

local function new(class, props)
	local inst = Instance.new(class)
	local isText = class == "TextLabel" or class == "TextButton" or class == "TextBox"
	if isText then
		inst.BackgroundTransparency = 1
		inst.FontFace = F.Regular
		inst.TextSize = 12 + Library.SizeBoost - Library.SizeAdj
		inst.TextXAlignment = Enum.TextXAlignment.Left
		inst.Text = ""
	end
	if class == "TextButton" or class == "ImageButton" then
		inst.AutoButtonColor = false
	end
	if class == "ImageLabel" or class == "ImageButton" or class == "ScrollingFrame" or class == "CanvasGroup" then
		inst.BackgroundTransparency = 1
	end
	if inst:IsA("GuiObject") then
		inst.BorderSizePixel = 0
	end
	local parent, binds
	props = props or {}
	for k, v in pairs(props) do
		if k == "Parent" then
			parent = v
		elseif k == "Bind" then
			binds = v
		elseif k == "TextSize" then
			inst.TextSize = v + Library.SizeBoost - Library.SizeAdj
		else
			inst[k] = v
		end
	end
	if binds then
		for p, key in pairs(binds) do
			bind(inst, p, key)
		end
	end
	if isText and not props.TextColor3 and not (binds and binds.TextColor3) then
		bind(inst, "TextColor3", "Text")
	end
	if class == "TextBox" and not props.PlaceholderColor3 then
		bind(inst, "PlaceholderColor3", "Muted")
	end
	inst.Parent = parent
	return inst
end

local function corner(o, r)
	return new("UICorner", { CornerRadius = UDim.new(0, r), Parent = o })
end

local function stroke(o, key, th, tr)
	local props = { Thickness = th or 1, Transparency = tr or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = o }
	if key == false then
		props.Color = Theme.Stroke
	else
		props.Bind = { Color = key or "Stroke" }
	end
	return new("UIStroke", props)
end

local function pad(o, l, t, r, b)
	return new("UIPadding", {
		PaddingLeft = UDim.new(0, l), PaddingTop = UDim.new(0, t or l),
		PaddingRight = UDim.new(0, r or l), PaddingBottom = UDim.new(0, b or t or l), Parent = o,
	})
end

local function vlist(o, gap, ha)
	return new("UIListLayout", { Padding = UDim.new(0, gap or 0), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = ha or Enum.HorizontalAlignment.Left, Parent = o })
end

local function hlist(o, gap, va, ha)
	return new("UIListLayout", {
		Padding = UDim.new(0, gap or 0), FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = va or Enum.VerticalAlignment.Center, HorizontalAlignment = ha or Enum.HorizontalAlignment.Left, Parent = o,
	})
end

local function fmt(n, dec)
	local s = string.format("%." .. (dec or 3) .. "f", n)
	if string.find(s, "%.") then
		s = string.gsub(s, "0+$", "")
		s = string.gsub(s, "%.$", "")
	end
	return s
end

local function assetUrl(v)
	if type(v) == "number" or (type(v) == "string" and string.match(v, "^%d+$")) then
		return "rbxassetid://" .. tostring(v)
	end
	return v
end

local function isPress(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

-- group (optional): shared table, only ONE control of the group can be dragged at a time
local function drag(obj, onStart, onMove, onEnd, group)
	obj.InputBegan:Connect(function(input)
		if not isPress(input) then
			return
		end
		if group and group.busy then
			return
		end
		local t = input.UserInputType
		local p = Vector2.new(input.Position.X, input.Position.Y)
		-- input positions and AbsolutePosition can differ by the top bar inset (mobile / topbar): calibrate on the first touch
		local off = Vector2.new(0, 0)
		local ap, as = obj.AbsolutePosition, obj.AbsoluteSize
		local function inside(v)
			return v.X >= ap.X - 3 and v.X <= ap.X + as.X + 3 and v.Y >= ap.Y - 3 and v.Y <= ap.Y + as.Y + 3
		end
		if not inside(p) then
			local gi = GuiService:GetGuiInset()
			if inside(p + gi) then
				off = gi
			elseif inside(p - gi) then
				off = -gi
			end
		end
		p = p + off
		if onStart and onStart(p) == false then
			return
		end
		if group then
			group.busy = true
		end
		local sf = obj:FindFirstAncestorWhichIsA("ScrollingFrame")
		local was = sf and sf.ScrollingEnabled
		if sf then
			sf.ScrollingEnabled = false
		end
		local conns, finished = {}, false
		local function finish()
			if finished then
				return
			end
			finished = true
			for _, c in ipairs(conns) do
				c:Disconnect()
			end
			if sf then
				sf.ScrollingEnabled = was
			end
			if group then
				group.busy = false
			end
			if onEnd then
				onEnd()
			end
		end
		local function ended()
			local st = input.UserInputState
			return st == Enum.UserInputState.End or st == Enum.UserInputState.Cancel
		end
		if t == Enum.UserInputType.Touch then
			-- follow exactly the finger that started the drag (other fingers are ignored)
			conns[#conns + 1] = input.Changed:Connect(function()
				if ended() then
					finish()
				else
					onMove(Vector2.new(input.Position.X, input.Position.Y) + off)
				end
			end)
			conns[#conns + 1] = UserInputService.InputChanged:Connect(function(i)
				if i == input and not finished then
					onMove(Vector2.new(i.Position.X, i.Position.Y) + off)
				end
			end)
		else
			conns[#conns + 1] = UserInputService.InputChanged:Connect(function(i)
				if i.UserInputType == Enum.UserInputType.MouseMovement then
					onMove(Vector2.new(i.Position.X, i.Position.Y) + off)
				end
			end)
			conns[#conns + 1] = input.Changed:Connect(function()
				if ended() then
					finish()
				end
			end)
		end
	end)
end

----------------------------------------------------------------------------------------------------
-- icons
----------------------------------------------------------------------------------------------------

local iconCache, iconWaiting, iconLoading = {}, {}, {}

local function loadPack(pack)
	if iconCache[pack] or iconLoading[pack] then
		return
	end
	iconLoading[pack] = true
	task.spawn(function()
		local url = Library.IconProvider.IconSources[pack]
		local ok, data = pcall(function()
			local body
			local got = pcall(function()
				body = game:HttpGet(url)
			end)
			if not got or not body then
				body = HttpService:GetAsync(url)
			end
			return (loadstring or load)(body)()
		end)
		iconLoading[pack] = nil
		if ok and type(data) == "table" then
			iconCache[pack] = data
			for _, w in ipairs(iconWaiting[pack] or {}) do
				local id = data[w[2]]
				if id and w[1].Parent then
					w[1].Image = "rbxassetid://" .. tostring(id)
				end
			end
			iconWaiting[pack] = nil
		end
	end)
end

local function setIcon(img, name)
	if not name or name == "" then
		img.Image = ""
		return
	end
	if type(name) == "number" or string.find(name, "^rbxasset") or string.find(name, "^https?:") then
		img.Image = assetUrl(name)
		return
	end
	local pack, key = string.match(name, "^([%w%-]+):(.+)$")
	if not pack or not Library.IconProvider.IconSources[pack] then
		pack, key = Library.IconProvider.DefaultIconPack, name
	end
	local data = iconCache[pack]
	if data then
		local id = data[key]
		if id then
			img.Image = "rbxassetid://" .. tostring(id)
		end
	else
		iconWaiting[pack] = iconWaiting[pack] or {}
		table.insert(iconWaiting[pack], { img, key })
		loadPack(pack)
	end
end

local function icon(parent, name, size, key)
	local img = new("ImageLabel", { Name = "Icon", Size = UDim2.fromOffset(size, size), ScaleType = Enum.ScaleType.Fit, Bind = key ~= false and { ImageColor3 = key or "Muted" } or nil, Parent = parent })
	setIcon(img, name)
	return img
end

local function spinner(parent, size, thick)
	local f = new("Frame", { Name = "Spinner", Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, Parent = parent })
	corner(f, size)
	local st = stroke(f, "Accent", thick or 2)
	local g = new("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.6, 0.15),
			NumberSequenceKeypoint.new(0.601, 1), NumberSequenceKeypoint.new(1, 1),
		}),
		Parent = st,
	})
	spinners[#spinners + 1] = g
	return f
end

local function flash(frame)
	local ov = new("Frame", { Name = "Highlight", Position = UDim2.fromOffset(-5, -3), Size = UDim2.new(1, 10, 1, 6), BackgroundTransparency = 0.8, ZIndex = 5, Bind = { BackgroundColor3 = "Accent" }, Parent = frame })
	corner(ov, RAD.Item)
	task.spawn(function()
		for _ = 1, 3 do
			tween(ov, 0.35, { BackgroundTransparency = 0.95 }).Completed:Wait()
			tween(ov, 0.35, { BackgroundTransparency = 0.7 }).Completed:Wait()
		end
		tween(ov, 0.3, { BackgroundTransparency = 1 }).Completed:Wait()
		ov:Destroy()
	end)
end

----------------------------------------------------------------------------------------------------
-- gui root, tooltip, toasts
----------------------------------------------------------------------------------------------------

local tipStamp, tipFollow = 0, false

local function ensureGui()
	if Library.Gui and Library.Gui.Parent then
		return Library.Gui
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "SCUI_" .. string.sub(HttpService:GenerateGUID(false), 1, 8)
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 999
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	pcall(function()
		if syn and syn.protect_gui then
			syn.protect_gui(gui)
		end
	end)
	local parent
	if gethui then
		local ok, r = pcall(gethui)
		if ok then
			parent = r
		end
	end
	local ok = pcall(function()
		gui.Parent = parent or CoreGui
	end)
	if not ok or not gui.Parent then
		gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	end
	Library.Gui = gui

	Library.ToastHolder = new("Frame", { Name = "Toasts", Size = UDim2.fromOffset(340, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, ZIndex = 50, Parent = gui })
	Library.ToastScale = new("UIScale", { Parent = Library.ToastHolder })
	Library.ToastLayout = new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = Library.ToastHolder })
	if not Library.ToastAnchor then
		Library.ToastAnchor = "BottomCenter"
	end
	Library:SetToastPosition(Library.ToastAnchor)

	local tip = new("Frame", { Name = "Tooltip", AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), Visible = false, ZIndex = 100, Bind = { BackgroundColor3 = "Panel" }, Parent = gui })
	corner(tip, RAD.Input)
	stroke(tip, "Stroke")
	pad(tip, 8, 6)
	Library.Tip = tip
	Library.TipLabel = new("TextLabel", { AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), TextWrapped = true, TextSize = 11, Bind = { TextColor3 = "SubText" }, Parent = tip })
	new("UISizeConstraint", { MaxSize = Vector2.new(230, 1000), Parent = Library.TipLabel })

	table.insert(Library.Connections, RunService.RenderStepped:Connect(function()
		local rot = (os.clock() * 360) % 360
		for i = #spinners, 1, -1 do
			local g = spinners[i]
			if g:IsDescendantOf(game) then
				g.Rotation = rot
			else
				table.remove(spinners, i)
			end
		end
		if tipFollow and tip.Visible then
			local m = UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
			local vp = gui.AbsoluteSize
			local s = tip.AbsoluteSize
			tip.Position = UDim2.fromOffset(math.clamp(m.X + 12, 4, math.max(4, vp.X - s.X - 4)), math.clamp(m.Y + 16, 4, math.max(4, vp.Y - s.Y - 4)))
		end
	end))
	return gui
end

local function showTip(text, at, follow)
	if not text or text == "" or not Library.Tip then
		return
	end
	tipStamp = tipStamp + 1
	Library.TipLabel.Text = text
	Library.Tip.Visible = true
	tipFollow = follow
	if at then
		local vp = Library.Gui.AbsoluteSize
		local s = Library.Tip.AbsoluteSize
		Library.Tip.Position = UDim2.fromOffset(math.clamp(at.X, 4, math.max(4, vp.X - s.X - 4)), math.clamp(at.Y + 6, 4, math.max(4, vp.Y - s.Y - 4)))
	end
	return tipStamp
end

local function hideTip()
	tipFollow = false
	if Library.Tip then
		Library.Tip.Visible = false
	end
end

local function attachTip(obj, getText)
	local token = 0
	obj.MouseEnter:Connect(function()
		token = token + 1
		local t = token
		task.delay(0.45, function()
			if t == token then
				showTip(getText(), nil, true)
			end
		end)
	end)
	obj.MouseLeave:Connect(function()
		token = token + 1
		hideTip()
	end)
	obj.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		token = token + 1
		local t = token
		task.delay(0.5, function()
			if t ~= token then
				return
			end
			local text = getText()
			if text then
				local p = obj.AbsolutePosition
				local stamp = showTip(text, Vector2.new(p.X, p.Y + obj.AbsoluteSize.Y), false)
				task.delay(2.5, function()
					if tipStamp == stamp then
						hideTip()
					end
				end)
			end
		end)
	end)
	obj.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			token = token + 1
		end
	end)
end

local toastList = {}
local toastSeq = 0

-- "TopRight" | "TopLeft" | "TopCenter" | "BottomRight" | "BottomLeft" | "BottomCenter"
function Library:SetToastPosition(pos)
	pos = pos or "BottomRight"
	Library.ToastAnchor = pos
	local holder, layout = Library.ToastHolder, Library.ToastLayout
	if not holder then
		return
	end
	local top = string.find(pos, "Top") ~= nil
	local left = string.find(pos, "Left") ~= nil
	local right = string.find(pos, "Right") ~= nil
	local ax = left and 0 or (right and 1 or 0.5)
	holder.AnchorPoint = Vector2.new(ax, top and 0 or 1)
	holder.Position = UDim2.new(ax, left and 16 or (right and -16 or 0), top and 0 or 1, top and 16 or ((left or right) and -16 or -(Library.ToastMargin or 56)))
	layout.VerticalAlignment = top and Enum.VerticalAlignment.Top or Enum.VerticalAlignment.Bottom
	layout.HorizontalAlignment = left and Enum.HorizontalAlignment.Left or (right and Enum.HorizontalAlignment.Right or Enum.HorizontalAlignment.Center)
	Library.ToastTop = top
end

-- toasts use the same scale as the window, so a toast is exactly as tall as a tab / sub tab / button
function Library:_syncToastScale()
	local w = Library.Windows[1]
	if Library.ToastScale then
		Library.ToastScale.Scale = w and w.Scale.Scale or 1
	end
end

function Library:Notify(opts)
	opts = opts or {}
	ensureGui()
	Library:_syncToastScale()
	local kind = opts.Type or "Info"
	local colorKey = ({ Info = "Accent", Success = "Success", Warning = "Warning", Error = "Danger" })[kind] or "Accent"
	local iconName = opts.Icon or ({ Info = "info", Success = "check", Warning = "triangle-alert", Error = "x" })[kind]
	local dur = opts.Duration or 3.5
	toastSeq = toastSeq + 1
	local top = Library.ToastTop
	local anchor = Library.ToastAnchor or "BottomCenter"
	local ax = string.find(anchor, "Left") and 0 or (string.find(anchor, "Right") and 1 or 0.5)

	local wrap = new("Frame", { Name = "ToastSlot", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = top and -toastSeq or toastSeq, Parent = Library.ToastHolder })
	local card = new("CanvasGroup", { Name = "Toast", AnchorPoint = Vector2.new(ax, 0), Position = UDim2.fromScale(ax, 0), Size = UDim2.fromOffset(0, ROW_H), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 0.04, GroupTransparency = 1, Bind = { BackgroundColor3 = "Sidebar" }, Parent = wrap })
	corner(card, 6)
	local sc = new("UIScale", { Scale = 0.94, Parent = card })
	local inner = new("Frame", { Name = "Inner", Size = UDim2.fromOffset(0, ROW_H), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, Parent = card })
	pad(inner, 12, 0, 13, 0) -- one line, same height as tabs / sub tabs / buttons
	hlist(inner, 7)
	local ic = icon(inner, iconName, 13, colorKey)
	ic.LayoutOrder = 1
	new("TextLabel", { Size = UDim2.fromOffset(0, 18), AutomaticSize = Enum.AutomaticSize.X, Text = opts.Title or kind, FontFace = F.Semi, LayoutOrder = 2, Parent = inner })
	if opts.Content and opts.Content ~= "" then
		local c = new("TextLabel", { Size = UDim2.fromOffset(0, 18), AutomaticSize = Enum.AutomaticSize.X, Text = opts.Content, TextTruncate = Enum.TextTruncate.AtEnd, LayoutOrder = 3, Bind = { TextColor3 = "SubText" }, Parent = inner })
		new("UISizeConstraint", { MaxSize = Vector2.new(280, math.huge), Parent = c })
	end
	local hit = new("TextButton", { Name = "Hit", Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = card })

	local dead = false
	local function dismiss()
		if dead then
			return
		end
		dead = true
		tween(card, 0.2, { GroupTransparency = 1 })
		tween(sc, 0.2, { Scale = 0.94 })
		task.delay(0.22, function()
			wrap:Destroy()
		end)
	end
	table.insert(toastList, dismiss)
	if #toastList > 5 then
		table.remove(toastList, 1)()
	end
	tween(card, 0.22, { GroupTransparency = 0 })
	tween(sc, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
	task.delay(dur, dismiss)
	hit.MouseButton1Click:Connect(dismiss)
	return { Dismiss = dismiss }
end

function Library:SetTheme(name)
	local src = Library.Themes[name]
	if not src then
		return false
	end
	Library.ThemeName = name
	Library.CustomAccent = nil
	for k, v in pairs(src) do
		Theme[k] = v
	end
	refreshTheme()
	return true
end

function Library:SetAccent(color)
	Library.CustomAccent = color
	Theme.Accent = color
	Theme.Fill = color:Lerp(Theme.Track, 0.38)
	refreshTheme()
end

function Library:AddTheme(name, tbl)
	local base = {}
	for k, v in pairs(Library.Themes.Sportsclub) do
		base[k] = tbl[k] or v
	end
	if tbl.Background and not tbl.Sidebar then
		base.Sidebar = tbl.Background:Lerp(BLACK, 0.2)
	end
	Library.Themes[name] = base
	table.insert(Library.ThemeOrder, name)
end

local Window, Tab, SubTab, Section, Element = {}, {}, {}, {}, {}
for _, c in ipairs({ Window, Tab, SubTab, Section, Element }) do
	c.__index = c
end

local KIND_ICON = {
	Tab = "layout-grid", Toggle = "toggle-right", Slider = "sliders-horizontal", Dropdown = "list",
	MultiDropdown = "list-checks", Keybind = "keyboard", ColorPicker = "palette", Input = "text-cursor-input",
	Button = "mouse-pointer-click", ProgressBar = "activity", Label = "type", Paragraph = "align-left",
}

local function emptyState(parent, iconName, title, desc, inline)
	local f = new("Frame", { Name = "EmptyState", BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.Y, Parent = parent })
	if inline then
		f.Size = UDim2.new(1, 0, 0, 0)
		pad(f, 0, 10, 0, 10)
	else
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(0.5, 0.5)
		f.Size = UDim2.fromOffset(220, 0)
	end
	vlist(f, 5, Enum.HorizontalAlignment.Center)
	local ic = icon(f, iconName or "inbox", 22, "Muted")
	ic.LayoutOrder = 1
	local t = new("TextLabel", { Size = UDim2.new(1, 0, 0, 15), Text = title or "Nothing here yet", FontFace = F.Bold, TextXAlignment = Enum.TextXAlignment.Center, LayoutOrder = 2, Bind = { TextColor3 = "SubText" }, Parent = f })
	local d = new("TextLabel", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = desc or "", TextSize = 11, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, LayoutOrder = 3, Bind = { TextColor3 = "Muted" }, Parent = f })
	return f, t, d
end

----------------------------------------------------------------------------------------------------
-- element base
----------------------------------------------------------------------------------------------------

function Element:Get()
	return self.Value
end

function Element:Init(v)
	if self.Flag then
		Library.Flags[self.Flag] = v
	end
end

function Element:Fire(v, ...)
	if self.Flag then
		Library.Flags[self.Flag] = v
	end
	if self.Callback then
		local ok, err = pcall(self.Callback, v, ...)
		if not ok then
			warn("[SCUI] " .. tostring(err))
		end
	end
	for _, fn in ipairs(self.Listeners) do
		task.spawn(fn, v, ...)
	end
end

function Element:OnChanged(fn)
	table.insert(self.Listeners, fn)
	return self
end

function Element:SetVisible(v)
	self.Frame.Visible = v
end

function Element:SetTooltip(t)
	self.TipText = t
end

function Element:Destroy()
	if self.Dead then
		return
	end
	self.Dead = true
	if self.Cleanup then
		self.Cleanup()
	end
	if self.Frame then
		self.Frame:Destroy()
	end
	if self.Flag then
		Library.Options[self.Flag] = nil
		Library.Flags[self.Flag] = nil
	end
	if self.Parent then
		return
	end
	local sec = self.Section
	sec.Alive = sec.Alive - 1
	if sec.Alive <= 0 then
		sec.EmptyHint.Visible = true
	end
end

local function makeEl(sec, opts, kind, height, noIndex)
	local el = setmetatable({
		Kind = kind, Title = opts.Title or opts.Name or opts.Text or kind, Section = sec, Window = sec.Window,
		Listeners = {}, Callback = opts.Callback, Flag = opts.Flag, SaveFlag = opts.Save ~= false,
		TipText = opts.Tooltip or (kind ~= "Label" and kind ~= "Paragraph" and opts.Description or nil),
	}, Element)
	sec.Count = sec.Count + 1
	sec.Alive = sec.Alive + 1
	sec.EmptyHint.Visible = false
	el.Frame = new("Frame", { Name = kind .. "_" .. el.Title, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, height), AutomaticSize = height == 0 and Enum.AutomaticSize.Y or Enum.AutomaticSize.None, LayoutOrder = sec.Count, Parent = sec.Body })
	if opts.Flag then
		Library.Options[opts.Flag] = el
	end
	attachTip(el.Frame, function()
		return el.TipText
	end)
	if not noIndex then
		sec.Window:_register(el, opts)
	end
	return el
end


----------------------------------------------------------------------------------------------------
-- keys
----------------------------------------------------------------------------------------------------

local MOUSE_NAME = { MouseButton1 = "LMB", MouseButton2 = "RMB", MouseButton3 = "MMB" }
local MOUSE_FROM = {
	LMB = Enum.UserInputType.MouseButton1, RMB = Enum.UserInputType.MouseButton2, MMB = Enum.UserInputType.MouseButton3,
}
local SHORT = {
	LeftShift = "LShift", RightShift = "RShift", LeftControl = "LCtrl", RightControl = "RCtrl", LeftAlt = "LAlt",
	RightAlt = "RAlt", Backspace = "Bksp", Return = "Enter", Escape = "Esc", Delete = "Del", Insert = "Ins",
	One = "1", Two = "2", Three = "3", Four = "4", Five = "5", Six = "6", Seven = "7", Eight = "8", Nine = "9", Zero = "0",
	Backquote = "`", Minus = "-", Equals = "=", LeftBracket = "[", RightBracket = "]", Semicolon = ";", Quote = "'",
	Comma = ",", Period = ".", Slash = "/", BackSlash = "\\", CapsLock = "Caps",
}

local function keyFrom(v)
	if typeof(v) == "EnumItem" then
		return v
	end
	if type(v) == "string" then
		if MOUSE_FROM[v] then
			return MOUSE_FROM[v]
		end
		local ok, k = pcall(function()
			return Enum.KeyCode[v]
		end)
		if ok and k then
			return k
		end
		ok, k = pcall(function()
			return Enum.UserInputType[v]
		end)
		if ok and k then
			return k
		end
	end
	return nil
end

local function keyName(k)
	if not k then
		return "None"
	end
	return MOUSE_NAME[k.Name] or SHORT[k.Name] or k.Name
end

local function bindMatches(b, input)
	if typeof(b) ~= "EnumItem" then
		return false
	end
	if b.EnumType == Enum.KeyCode then
		return input.KeyCode == b
	end
	return input.UserInputType == b
end

----------------------------------------------------------------------------------------------------
-- right-side attachments (colorpickers / keybinds next to toggles, labels, ...)
----------------------------------------------------------------------------------------------------

local function rightBox(el, off, lbl)
	if el.Right then
		return el.Right
	end
	el.Right = new("Frame", { Name = "Right", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -off, 0, 0), Size = UDim2.fromOffset(0, 18), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, Parent = el.Frame })
	hlist(el.Right, 4)
	el.RightOff, el.Reserve, el.LabelRef, el.RN = off, 0, lbl, 0
	return el.Right
end

local function reserveRight(row, px)
	row.Reserve = row.Reserve + px
	if row.LabelRef then
		row.LabelRef.Size = UDim2.new(1, -(row.RightOff + row.Reserve + 8), row.LabelRef.Size.Y.Scale, row.LabelRef.Size.Y.Offset)
	end
end

local function subEl(parent, kind, opts)
	local el = setmetatable({
		Kind = kind, Title = opts.Title or parent.Title, Section = parent.Section, Window = parent.Window,
		Listeners = {}, Callback = opts.Callback, Flag = opts.Flag, SaveFlag = opts.Save ~= false, Parent = parent,
	}, Element)
	if opts.Flag then
		Library.Options[opts.Flag] = el
	end
	return el
end

local function buildColor(host, W, holder, opts, order)
	local SQ = 150 -- the palette is an exact square
	local h, s, v = (opts.Default or rgb(255, 255, 255)):ToHSV()
	local alpha = math.clamp(opts.Transparency or 0, 0, 1) -- 0 = opaque, 1 = invisible (Roblox convention)
	host.Value = Color3.fromHSV(h, s, v)
	host.Alpha = alpha
	local hitbtn = new("TextButton", { Name = "Swatch", Size = UDim2.fromOffset(21, 22), LayoutOrder = order, Parent = holder })
	-- swatch: diagonal checker underneath, the colour on top (its transparency = the alpha), so alpha shows on the button
	local sw = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(17, 17), BackgroundColor3 = rgb(86, 86, 86), Parent = hitbtn })
	corner(sw, 4)
	local c1, c2 = rgb(86, 86, 86), rgb(132, 132, 132)
	new("UIGradient", { Rotation = 45, Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, c1), ColorSequenceKeypoint.new(0.25, c1), ColorSequenceKeypoint.new(0.2501, c2), ColorSequenceKeypoint.new(0.5, c2),
		ColorSequenceKeypoint.new(0.5001, c1), ColorSequenceKeypoint.new(0.75, c1), ColorSequenceKeypoint.new(0.7501, c2), ColorSequenceKeypoint.new(1, c2),
	}), Parent = sw })
	local swc = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = host.Value, BackgroundTransparency = alpha, Parent = sw })
	corner(swc, 4)

	local pop = new("Frame", { Name = "ColorPopup", Active = true, Size = UDim2.fromOffset(210, 20 + SQ + 8 + ROW_H), Visible = false, ZIndex = 2, Bind = { BackgroundColor3 = "PanelHeader" }, Parent = W.Overlay })
	corner(pop, RAD.Popup)
	stroke(pop, "Stroke")
	pad(pop, 10)

	-- palette
	local sv = new("Frame", { Size = UDim2.fromOffset(SQ, SQ), BackgroundColor3 = WHITE, Parent = pop })
	corner(sv, RAD.Mini)
	local whiteL = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, Parent = sv })
	corner(whiteL, RAD.Mini)
	new("UIGradient", { Transparency = NumberSequence.new(0, 1), Parent = whiteL })
	local blackL = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = BLACK, Parent = sv })
	corner(blackL, RAD.Mini)
	new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0), Parent = blackL })
	local cur = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(10, 10), BackgroundTransparency = 1, ZIndex = 3, Parent = sv })
	corner(cur, 5)
	new("UIStroke", { Color = WHITE, Thickness = 1.5, Parent = cur })

	-- colour (hue) slider, to the right of the palette
	local hue = new("Frame", { Position = UDim2.fromOffset(SQ + 8, 0), Size = UDim2.fromOffset(12, SQ), BackgroundColor3 = WHITE, Parent = pop })
	corner(hue, 3)
	local seq = {}
	for i = 0, 6 do
		seq[#seq + 1] = ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6, 1, 1))
	end
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(seq), Parent = hue })

	-- transparency slider, right of the colour slider (CanvasGroup => the checkerboard is clipped to the rounded corners)
	local alp = new("CanvasGroup", { Position = UDim2.fromOffset(SQ + 28, 0), Size = UDim2.fromOffset(12, SQ), BackgroundTransparency = 0, BackgroundColor3 = rgb(86, 86, 86), Parent = pop })
	corner(alp, 3)
	local afill = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = host.Value, ZIndex = 2, Parent = alp })
	new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0, 1), Parent = afill })
	local checkerBuilt = false
	local function buildChecker() -- built on first open (50 tiny frames per picker)
		if checkerBuilt then
			return
		end
		checkerBuilt = true
		for r = 0, math.ceil(SQ / 6) - 1 do
			for c = 0, 1 do
				new("Frame", { Position = UDim2.fromOffset(c * 6, r * 6), Size = UDim2.fromOffset(6, 6), BackgroundColor3 = (r + c) % 2 == 0 and rgb(86, 86, 86) or rgb(132, 132, 132), Parent = alp })
			end
		end
	end

	-- thumbs: identical to the thumb of the normal sliders (they live outside the clipped bar so they can overhang)
	local hm = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(18, 10), ZIndex = 4, Bind = { BackgroundColor3 = "Knob" }, Parent = pop })
	corner(hm, RAD.Knob)
	local am = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(18, 10), ZIndex = 4, Bind = { BackgroundColor3 = "Knob" }, Parent = pop })
	corner(am, RAD.Knob)

	-- finger-sized touch areas (they do not overlap), all controls share one lock
	local lock = {}
	local hueHit = new("Frame", { Name = "HueHit", Position = UDim2.fromOffset(SQ + 4, -6), Size = UDim2.fromOffset(20, SQ + 12), BackgroundTransparency = 1, ZIndex = 5, Parent = pop })
	local alpHit = new("Frame", { Name = "AlphaHit", Position = UDim2.fromOffset(SQ + 24, -6), Size = UDim2.fromOffset(20, SQ + 12), BackgroundTransparency = 1, ZIndex = 5, Parent = pop })

	-- two inputs below the palette: "255, 255, 255" and the hex code
	local function inputBox(pos, size)
		local box = new("Frame", { Position = pos, Size = size, Bind = { BackgroundColor3 = "Input" }, Parent = pop })
		corner(box, RAD.Input)
		local st = stroke(box, false, 1, 1)
		local tb = new("TextBox", { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, ClearTextOnFocus = false, TextSize = 11, Parent = box })
		tb.Focused:Connect(function()
			tween(st, OUTLINE_FADE, { Color = Theme.Accent, Transparency = 0 })
		end)
		tb.FocusLost:Connect(function()
			tween(st, OUTLINE_FADE, { Color = Theme.Stroke, Transparency = 1 })
		end)
		return tb
	end
	local rgbIn = inputBox(UDim2.fromOffset(0, SQ + 8), UDim2.new(0.5, -3, 0, ROW_H))
	local hexIn = inputBox(UDim2.new(0.5, 3, 0, SQ + 8), UDim2.new(0.5, -3, 0, ROW_H))

	local function round(n)
		return math.floor(n * 255 + 0.5)
	end
	local function paint(silent)
		local c = Color3.fromHSV(h, s, v)
		host.Value, host.Alpha = c, alpha
		swc.BackgroundColor3 = c
		swc.BackgroundTransparency = alpha
		sv.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
		cur.Position = UDim2.fromScale(s, 1 - v)
		hm.Position = UDim2.fromOffset(SQ + 8 + 6, h * SQ)
		afill.BackgroundColor3 = c
		am.Position = UDim2.fromOffset(SQ + 28 + 6, alpha * SQ)
		if not rgbIn:IsFocused() then
			rgbIn.Text = round(c.R) .. ", " .. round(c.G) .. ", " .. round(c.B)
		end
		if not hexIn:IsFocused() then
			hexIn.Text = "#" .. string.upper(c:ToHex())
		end
		if not silent then
			host:Fire(c, alpha)
		end
	end
	local function setColor(c)
		local nh, ns, nv = c:ToHSV()
		if ns > 0 and nv > 0 then
			h = nh
		end
		s, v = ns, nv
	end
	local function setSV(p)
		s = math.clamp((p.X - sv.AbsolutePosition.X) / math.max(1, sv.AbsoluteSize.X), 0, 1)
		v = 1 - math.clamp((p.Y - sv.AbsolutePosition.Y) / math.max(1, sv.AbsoluteSize.Y), 0, 1)
		paint()
	end
	local function setH(p)
		h = math.clamp((p.Y - hue.AbsolutePosition.Y) / math.max(1, hue.AbsoluteSize.Y), 0, 0.999)
		paint()
	end
	local function setA(p)
		alpha = math.clamp((p.Y - alp.AbsolutePosition.Y) / math.max(1, alp.AbsoluteSize.Y), 0, 1)
		paint()
	end
	drag(sv, setSV, setSV, nil, lock)
	drag(hueHit, setH, setH, nil, lock)
	drag(alpHit, setA, setA, nil, lock)
	rgbIn.FocusLost:Connect(function()
		local nums = {}
		for n in string.gmatch(rgbIn.Text, "%d+%.?%d*") do
			nums[#nums + 1] = math.clamp(tonumber(n) or 0, 0, 255)
		end
		if #nums >= 3 then
			setColor(Color3.fromRGB(nums[1], nums[2], nums[3]))
		end
		paint()
	end)
	hexIn.FocusLost:Connect(function()
		local ok, c = pcall(Color3.fromHex, hexIn.Text)
		if ok and c then
			setColor(c)
		end
		paint()
	end)
	hitbtn.MouseButton1Click:Connect(function()
		if W.PopupFrame == pop then
			W:_closePopup()
		else
			buildChecker()
			W:_openPopup(pop, sw)
		end
	end)
	function host:Set(c, silent, a)
		setColor(c)
		if a then
			alpha = math.clamp(a, 0, 1)
		end
		paint(silent)
	end
	function host:SetAlpha(a, silent)
		alpha = math.clamp(a, 0, 1)
		paint(silent)
	end
	function host:GetAlpha()
		return alpha
	end
	host.Cleanup = function()
		if W.PopupFrame == pop then
			W:_closePopup()
		end
		pop:Destroy()
	end
	paint(true)
	host:Init(host.Value)
	return hitbtn
end

local function buildKeybind(host, W, holder, opts, order)
	host.Value = keyFrom(opts.Default)
	local mode = opts.Mode or "Press"
	local listening, active = false, false
	local btn = new("TextButton", { Name = "Key", Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Theme.Muted, LayoutOrder = order, Parent = holder })
	local function render()
		btn.Text = "[" .. (listening and "..." or keyName(host.Value)) .. "]"
		btn.TextColor3 = listening and Theme.Accent or Theme.Muted
	end
	onTheme(render)
	btn.MouseEnter:Connect(function()
		if not listening then
			tween(btn, 0.1, { TextColor3 = Theme.Text })
		end
	end)
	btn.MouseLeave:Connect(function()
		if not listening then
			tween(btn, 0.1, { TextColor3 = Theme.Muted })
		end
	end)
	local function press(state)
		if opts.Callback then
			local ok, err = pcall(opts.Callback, state)
			if not ok then
				warn("[SCUI] " .. tostring(err))
			end
		end
	end
	local function setKey(k, silent)
		host.Value = k
		if host.Flag then
			Library.Flags[host.Flag] = k and k.Name or nil
		end
		render()
		if not silent then
			if opts.Changed then
				pcall(opts.Changed, k)
			end
			for _, fn in ipairs(host.Listeners) do
				task.spawn(fn, k)
			end
		end
	end
	btn.MouseButton1Click:Connect(function()
		listening = true
		render()
	end)
	W:Connect(UserInputService.InputBegan, function(input, gp)
		if listening then
			local t = input.UserInputType
			if t == Enum.UserInputType.Keyboard then
				listening = false
				if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.Backspace then
					setKey(nil)
				else
					setKey(input.KeyCode)
				end
			elseif t == Enum.UserInputType.MouseButton2 or t == Enum.UserInputType.MouseButton3 then
				listening = false
				setKey(t)
			elseif t == Enum.UserInputType.MouseButton1 then
				task.defer(function()
					listening = false
					render()
				end)
			end
			return
		end
		if gp or not host.Value or not bindMatches(host.Value, input) then
			return
		end
		if mode == "Toggle" then
			active = not active
			host.State = active
			press(active)
		else
			host.State = true
			press(true)
		end
	end)
	W:Connect(UserInputService.InputEnded, function(input)
		if host.Value and bindMatches(host.Value, input) then
			if mode == "Hold" then
				host.State = false
				press(false)
			elseif mode == "Press" then
				host.State = false
			end
		end
	end)
	function host:Set(k, silent)
		setKey(keyFrom(k), silent)
	end
	function host:IsActive()
		return host.State == true
	end
	host.Cleanup = nil
	render()
	host:Init(host.Value and host.Value.Name)
	return btn
end

function Element:AddColorPicker(opts)
	opts = opts or {}
	local row = self.Parent or self
	if not row.Right then
		warn("[SCUI] " .. tostring(row.Kind) .. " does not support attachments")
		return self
	end
	row.RN = row.RN + 1
	local host = subEl(row, "ColorPicker", opts)
	host.Frame = buildColor(host, row.Window, row.Right, opts, row.RN)
	reserveRight(row, 26)
	return host
end

function Element:AddKeybind(opts)
	opts = opts or {}
	local row = self.Parent or self
	if not row.Right then
		warn("[SCUI] " .. tostring(row.Kind) .. " does not support attachments")
		return self
	end
	row.RN = row.RN + 1
	local host = subEl(row, "Keybind", opts)
	host.Frame = buildKeybind(host, row.Window, row.Right, opts, row.RN)
	reserveRight(row, 44)
	return host
end

----------------------------------------------------------------------------------------------------
-- elements
----------------------------------------------------------------------------------------------------

local Elements = {}

function Elements.Toggle(sec, opts)
	local el = makeEl(sec, opts, "Toggle", 18)
	-- the button is taller than the row so it is easy to hit on touch screens
	local btn = new("TextButton", { Position = UDim2.fromOffset(0, -3), Size = UDim2.new(1, 0, 1, 6), Parent = el.Frame })
	local lbl = new("TextLabel", { Position = UDim2.fromOffset(0, 3), Size = UDim2.new(1, -44, 0, 18), Text = el.Title, TextTruncate = Enum.TextTruncate.AtEnd, TextColor3 = Theme.Muted, Parent = btn })
	local trk = new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(27, 16), BackgroundColor3 = Theme.ToggleOff, Parent = btn })
	corner(trk, 8)
	local knob = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 2, 0.5, 0), Size = UDim2.fromOffset(12, 12), BackgroundColor3 = Theme.ToggleKnob, Parent = trk })
	corner(knob, 6)
	rightBox(el, 36, lbl)
	el.Value = opts.Default == true
	local function paint(anim)
		local on = el.Value
		apply(trk, { BackgroundColor3 = on and Theme.Accent or Theme.ToggleOff }, anim)
		apply(knob, { Position = UDim2.new(0, on and 13 or 2, 0.5, 0), BackgroundColor3 = on and WHITE or Theme.ToggleKnob }, anim)
		apply(lbl, { TextColor3 = on and Theme.Text or Theme.Muted }, anim)
	end
	onTheme(function()
		paint(false)
	end)
	function el:Set(v, silent)
		v = v and true or false
		local changed = v ~= self.Value
		self.Value = v
		paint(true)
		if changed and not silent then
			self:Fire(v)
		end
	end
	btn.MouseButton1Click:Connect(function()
		el:Set(not el.Value)
	end)
	el:Init(el.Value)
	return el
end

function Elements.Slider(sec, opts)
	local el = makeEl(sec, opts, "Slider", 32)
	local f = el.Frame
	local KW = 18
	local min, max, inc = opts.Min or 0, opts.Max or 100, opts.Increment or opts.Step or 1
	local suffix = opts.Suffix or ""
	new("TextLabel", { Size = UDim2.new(1, -56, 0, 16), Text = el.Title, TextTruncate = Enum.TextTruncate.AtEnd, Bind = { TextColor3 = "Text" }, Parent = f })
	local val = new("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(56, 16), TextXAlignment = Enum.TextXAlignment.Right, Bind = { TextColor3 = "Muted" }, Parent = f })
	-- touch area covers the lower half of the label too
	local hit = new("Frame", { Position = UDim2.fromOffset(0, 9), Size = UDim2.new(1, 0, 0, 23), BackgroundTransparency = 1, Parent = f })
	local bar = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(0, 16), Size = UDim2.new(1, 0, 0, 4), Bind = { BackgroundColor3 = "Track" }, Parent = hit })
	corner(bar, 2)
	local fill = new("Frame", { Size = UDim2.new(0, 0, 1, 0), Bind = { BackgroundColor3 = "Fill" }, Parent = bar })
	corner(fill, 2)
	local knob = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.fromOffset(KW, 12), Bind = { BackgroundColor3 = "Knob" }, Parent = hit })
	corner(knob, RAD.Knob)
	local function snap(v)
		v = math.clamp(v, min, max)
		if inc > 0 then
			v = min + math.floor((v - min) / inc + 0.5) * inc
		end
		return math.clamp(tonumber(fmt(v, 4)), min, max)
	end
	local function render(anim)
		local t = max > min and (el.Value - min) / (max - min) or 0
		local kp = UDim2.new(t, -t * KW, 0, 16)
		local fs = UDim2.new(t, KW * (0.5 - t), 1, 0)
		if anim then
			tween(knob, 0.1, { Position = kp })
			tween(fill, 0.1, { Size = fs })
		else
			knob.Position = kp
			fill.Size = fs
		end
		val.Text = fmt(el.Value, 4) .. suffix
	end
	el.Value = snap(opts.Default or min)
	render(false)
	function el:Set(v, silent)
		v = snap(tonumber(v) or min)
		local changed = v ~= self.Value
		self.Value = v
		render(true)
		if changed and not silent then
			self:Fire(v)
		end
	end
	local function fromX(x)
		local w = hit.AbsoluteSize.X - knob.AbsoluteSize.X
		if w <= 0 then
			return
		end
		local t = math.clamp((x - hit.AbsolutePosition.X - knob.AbsoluteSize.X / 2) / w, 0, 1)
		local v = snap(min + (max - min) * t)
		if v ~= el.Value then
			el.Value = v
			render(false)
			el:Fire(v)
		end
	end
	drag(hit, function(p)
		fromX(p.X)
	end, function(p)
		fromX(p.X)
	end)
	el:Init(el.Value)
	return el
end

function Elements.Dropdown(sec, opts)
	local multi = opts.Multi == true
	local BASE = 24 + ROW_H
	local el = makeEl(sec, opts, multi and "MultiDropdown" or "Dropdown", BASE)
	local f = el.Frame
	local values = opts.Values or opts.Options or {}
	local selected = {}
	local open = false
	local optBtns = {}
	new("TextLabel", { Size = UDim2.new(1, 0, 0, 16), Text = el.Title, Parent = f })
	local box = new("TextButton", { Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 0, ROW_H), BackgroundTransparency = 0, Bind = { BackgroundColor3 = "Input" }, Parent = f })
	corner(box, RAD.Input)
	local bs = stroke(box, false, 1, 1)
	local valueLbl = new("TextLabel", { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -34, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd, Parent = box })
	local chev = icon(box, "chevron-down", 13, "Muted")
	chev.AnchorPoint = Vector2.new(1, 0.5)
	chev.Position = UDim2.new(1, -10, 0.5, 0)
	local panel = new("ScrollingFrame", { Position = UDim2.fromOffset(0, BASE + 4), Size = UDim2.new(1, 0, 0, 0), Visible = false, ScrollBarThickness = 2, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, BackgroundTransparency = 0, Bind = { BackgroundColor3 = "Input", ScrollBarImageColor3 = "Stroke" }, Parent = f })
	corner(panel, RAD.Input)
	stroke(panel, "Line")
	pad(panel, 0, 4, 0, 4)
	vlist(panel, 0)

	local function getValue()
		if not multi then
			for _, v in ipairs(values) do
				if selected[v] then
					return v
				end
			end
			return nil
		end
		local out = {}
		for _, v in ipairs(values) do
			if selected[v] then
				out[#out + 1] = v
			end
		end
		return out
	end
	local function render()
		for name, b in pairs(optBtns) do
			local on = selected[name] == true
			b.Label.TextColor3 = on and Theme.Accent or Theme.SubText
			b.Check.Visible = on
		end
		local v = getValue()
		if multi then
			valueLbl.Text = #v > 0 and table.concat(v, ", ") or (opts.Placeholder or "None")
		else
			valueLbl.Text = v and tostring(v) or (opts.Placeholder or "Select...")
		end
		valueLbl.TextColor3 = (multi and #v == 0 or (not multi and not v)) and Theme.Muted or Theme.Text
		el.Value = v
	end
	local function panelH()
		return math.min(#values, 6) * 26 + 8
	end
	local function setOpen(v, instant)
		open = v
		local h = panelH()
		local goal = UDim2.new(1, 0, 0, v and (BASE + 4 + h) or BASE)
		local pgoal = UDim2.new(1, 0, 0, v and h or 0)
		if v then
			panel.Visible = true
		end
		if instant then
			f.Size = goal
			panel.Size = pgoal
			panel.Visible = v
			bs.Color = v and Theme.Accent or Theme.Stroke
			bs.Transparency = v and 0 or 1
		else
			tween(f, 0.2, { Size = goal })
			tween(panel, 0.2, { Size = pgoal })
			tween(bs, OUTLINE_FADE, { Color = v and Theme.Accent or Theme.Stroke, Transparency = v and 0 or 1 })
			if not v then
				task.delay(0.22, function()
					if not open then
						panel.Visible = false
					end
				end)
			end
		end
		setIcon(chev, v and "chevron-up" or "chevron-down")
	end
	local function build()
		for _, b in pairs(optBtns) do
			b.Btn:Destroy()
		end
		optBtns = {}
		for i, v in ipairs(values) do
			local b = new("TextButton", { Name = tostring(v), Size = UDim2.new(1, 0, 0, 26), LayoutOrder = i, BackgroundTransparency = 1, Bind = { BackgroundColor3 = "Item" }, Parent = panel })
			local l = new("TextLabel", { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -34, 1, 0), Text = tostring(v), TextColor3 = Theme.SubText, Parent = b })
			local c = icon(b, "check", 12, "Accent")
			c.AnchorPoint = Vector2.new(1, 0.5)
			c.Position = UDim2.new(1, -10, 0.5, 0)
			c.Visible = false
			optBtns[v] = { Btn = b, Label = l, Check = c }
			b.MouseEnter:Connect(function()
				tween(b, 0.1, { BackgroundTransparency = 0.5 })
			end)
			b.MouseLeave:Connect(function()
				tween(b, 0.1, { BackgroundTransparency = 1 })
			end)
			b.MouseButton1Click:Connect(function()
				if multi then
					selected[v] = not selected[v] or nil
				else
					selected = { [v] = true }
					setOpen(false)
				end
				render()
				el:Fire(getValue())
			end)
		end
	end
	local def = opts.Default
	if multi and type(def) == "table" then
		for _, n in ipairs(def) do
			selected[n] = true
		end
	elseif not multi and def ~= nil then
		selected[def] = true
	end
	build()
	render()
	onTheme(function()
		render()
		bs.Color = open and Theme.Accent or Theme.Stroke
	end)
	box.MouseButton1Click:Connect(function()
		setOpen(not open)
	end)
	function el:Set(v, silent)
		selected = {}
		if multi then
			for _, n in ipairs(type(v) == "table" and v or {}) do
				selected[n] = true
			end
		elseif v ~= nil then
			selected[v] = true
		end
		render()
		if not silent then
			self:Fire(getValue())
		end
	end
	function el:Get()
		return getValue()
	end
	function el:SetValues(list)
		values = list
		for k in pairs(selected) do
			if not table.find(values, k) then
				selected[k] = nil
			end
		end
		build()
		render()
		if open then
			setOpen(true)
		end
	end
	function el:Open(v)
		setOpen(v ~= false)
	end
	if opts.Open then
		setOpen(true, true)
	end
	el:Init(getValue())
	return el
end

function Elements.MultiDropdown(sec, opts)
	opts.Multi = true
	return Elements.Dropdown(sec, opts)
end

function Elements.Keybind(sec, opts)
	local el = makeEl(sec, opts, "Keybind", 18)
	local lbl = new("TextLabel", { Size = UDim2.new(1, -60, 1, 0), Text = el.Title, TextTruncate = Enum.TextTruncate.AtEnd, Bind = { TextColor3 = "Text" }, Parent = el.Frame })
	local box = rightBox(el, 0, lbl)
	el.RN = el.RN + 1
	el.Reserve = 44
	buildKeybind(el, sec.Window, box, opts, el.RN)
	return el
end

function Elements.ColorPicker(sec, opts)
	local el = makeEl(sec, opts, "ColorPicker", 18)
	local lbl = new("TextLabel", { Size = UDim2.new(1, -34, 1, 0), Text = el.Title, TextTruncate = Enum.TextTruncate.AtEnd, Bind = { TextColor3 = "Text" }, Parent = el.Frame })
	local box = rightBox(el, 0, lbl)
	el.RN = el.RN + 1
	el.Reserve = 27
	buildColor(el, sec.Window, box, opts, el.RN)
	return el
end

function Elements.Input(sec, opts)
	local el = makeEl(sec, opts, "Input", 24 + ROW_H)
	local f = el.Frame
	new("TextLabel", { Size = UDim2.new(1, 0, 0, 16), Text = el.Title, Parent = f })
	local box = new("Frame", { Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 0, ROW_H), Bind = { BackgroundColor3 = "Input" }, Parent = f })
	corner(box, RAD.Input)
	local bs = stroke(box, false, 1, 1)
	local tb = new("TextBox", { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 1, 0), PlaceholderText = opts.Placeholder or "Type here...", Text = tostring(opts.Default or ""), ClearTextOnFocus = false, TextTruncate = Enum.TextTruncate.AtEnd, Parent = box })
	el.Value = opts.Numeric and tonumber(tb.Text) or tb.Text
	local function commit()
		local t = tb.Text
		if opts.Numeric then
			local n = tonumber(t)
			if not n then
				tb.Text = tostring(el.Value or "")
				return
			end
			if opts.Min then
				n = math.max(n, opts.Min)
			end
			if opts.Max then
				n = math.min(n, opts.Max)
			end
			tb.Text = tostring(n)
			t = n
		end
		el.Value = t
		el:Fire(t)
	end
	onTheme(function()
		bs.Color = tb:IsFocused() and Theme.Accent or Theme.Stroke
	end)
	tb.Focused:Connect(function()
		tween(bs, OUTLINE_FADE, { Color = Theme.Accent, Transparency = 0 })
	end)
	tb.FocusLost:Connect(function()
		tween(bs, OUTLINE_FADE, { Color = Theme.Stroke, Transparency = 1 })
		commit()
	end)
	if opts.Live then
		tb:GetPropertyChangedSignal("Text"):Connect(function()
			el.Value = tb.Text
			el:Fire(tb.Text)
		end)
	end
	function el:Set(val, silent)
		tb.Text = tostring(val)
		self.Value = opts.Numeric and tonumber(tb.Text) or tb.Text
		if not silent then
			self:Fire(self.Value)
		end
	end
	el:Init(el.Value)
	return el
end

function Elements.Button(sec, opts)
	local el = makeEl(sec, opts, "Button", ROW_H)
	local btn = new("TextButton", { Size = UDim2.fromScale(1, 1), Text = el.Title, TextXAlignment = Enum.TextXAlignment.Center, BackgroundTransparency = 0, TextColor3 = Theme.Muted, BackgroundColor3 = Theme.Input, Parent = el.Frame })
	corner(btn, RAD.Button)
	-- accent outline that flashes for a moment when the button is pressed (inset, so the size never changes)
	local edge = new("Frame", { Name = "Press", Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2), BackgroundTransparency = 1, ZIndex = 2, Parent = btn })
	corner(edge, RAD.Button - 1)
	local es = new("UIStroke", { Color = Theme.Accent, Thickness = 1.5, Transparency = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = edge })
	local spin = spinner(btn, 14, 2)
	spin.AnchorPoint = Vector2.new(0.5, 0.5)
	spin.Position = UDim2.fromScale(0.5, 0.5)
	spin.Visible = false
	local function paint(hover, anim)
		apply(btn, { BackgroundColor3 = hover and Theme.Input:Lerp(WHITE, 0.05) or Theme.Input, TextColor3 = hover and Theme.Text or Theme.Muted }, anim)
	end
	onTheme(function()
		paint(false, false)
		es.Color = Theme.Accent
	end)
	btn.MouseEnter:Connect(function()
		paint(true, true)
	end)
	btn.MouseLeave:Connect(function()
		paint(false, true)
	end)
	local pulseTween, pulseId = nil, 0
	local function pulse() -- appears at once, holds a moment, then fades in OUTLINE_FADE seconds
		pulseId = pulseId + 1
		local id = pulseId
		if pulseTween then
			pulseTween:Cancel()
		end
		es.Transparency = 0
		task.delay(0.1, function()
			if id == pulseId then
				pulseTween = tween(es, OUTLINE_FADE, { Transparency = 1 })
			end
		end)
	end
	local function run()
		el:Fire(nil)
	end
	btn.MouseButton1Click:Connect(function()
		if el.Loading then
			return
		end
		pulse()
		if opts.Confirm then
			local c = type(opts.Confirm) == "table" and opts.Confirm or {}
			sec.Window:Dialog({
				Title = c.Title or "Are you sure?", Content = c.Content or "This action will be executed immediately.",
				ConfirmText = c.ConfirmText, CancelText = c.CancelText,
				Callback = function(ok)
					if ok then
						run()
					end
				end,
			})
		else
			run()
		end
	end)
	function el:SetText(t)
		self.Title = t
		btn.Text = t
	end
	function el:SetLoading(b)
		self.Loading = b
		spin.Visible = b
		btn.TextTransparency = b and 1 or 0
	end
	return el
end

function Elements.Divider(sec, opts)
	local el = makeEl(sec, opts, "Divider", opts.Text and 18 or 1, true)
	local f = el.Frame
	new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, 0, 0, 1), Bind = { BackgroundColor3 = "Line" }, Parent = f })
	if opts.Text then
		local t = new("TextLabel", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 7, 0.5, 0), AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 18), Text = opts.Text, ZIndex = 2, BackgroundTransparency = 0, Bind = { TextColor3 = "Text", BackgroundColor3 = "Panel" }, Parent = f })
		pad(t, 6, 0, 6, 0)
	end
	return el
end

function Elements.Label(sec, opts)
	local el = makeEl(sec, opts, "Label", 0)
	local f = el.Frame
	local hasDesc = opts.Description and opts.Description ~= ""
	local col = new("Frame", { Name = "Column", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = f })
	vlist(col, 2)
	local lbl = new("TextLabel", { Size = UDim2.new(1, 0, 0, hasDesc and 14 or 18), Text = el.Title, TextTruncate = Enum.TextTruncate.AtEnd, RichText = opts.RichText == true, LayoutOrder = 1, Bind = { TextColor3 = "Text" }, Parent = col })
	if opts.Wrap then
		lbl.AutomaticSize = Enum.AutomaticSize.Y
		lbl.TextWrapped = true
		lbl.TextTruncate = Enum.TextTruncate.None
	end
	local desc
	if hasDesc then
		desc = new("TextLabel", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = opts.Description, TextSize = 11, TextWrapped = true, LineHeight = 1.15, LayoutOrder = 2, Bind = { TextColor3 = "Muted" }, Parent = col })
	end
	if opts.Separator then
		local sp = new("Frame", { Size = UDim2.new(1, 0, 0, 6), BackgroundTransparency = 1, LayoutOrder = 3, Parent = col })
		new("Frame", { Position = UDim2.fromOffset(0, 5), Size = UDim2.new(1, 0, 0, 1), Bind = { BackgroundColor3 = "Line" }, Parent = sp })
	end
	rightBox(el, 0, lbl)
	function el:SetText(t)
		self.Title = t
		lbl.Text = t
	end
	function el:SetDescription(t)
		if desc then
			desc.Text = t
		end
	end
	return el
end

function Elements.Paragraph(sec, opts)
	local el = makeEl(sec, opts, "Paragraph", 0)
	local f = el.Frame
	vlist(f, 3)
	local t = new("TextLabel", { Size = UDim2.new(1, 0, 0, 16), Text = el.Title, FontFace = F.Bold, LayoutOrder = 1, Parent = f })
	local c = new("TextLabel", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = opts.Content or "", TextSize = 11, TextWrapped = true, LayoutOrder = 2, Bind = { TextColor3 = "Muted" }, Parent = f })
	function el:SetTitle(x)
		self.Title = x
		t.Text = x
	end
	function el:SetContent(x)
		c.Text = x
	end
	return el
end

function Elements.ProgressBar(sec, opts)
	local el = makeEl(sec, opts, "ProgressBar", 30)
	local f = el.Frame
	local min, max = opts.Min or 0, opts.Max or 100
	new("TextLabel", { Size = UDim2.new(1, -56, 0, 14), Text = el.Title, TextTruncate = Enum.TextTruncate.AtEnd, Parent = f })
	local val = new("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(56, 14), TextXAlignment = Enum.TextXAlignment.Right, Bind = { TextColor3 = "Muted" }, Parent = f })
	local bar = new("Frame", { Position = UDim2.fromOffset(0, 22), Size = UDim2.new(1, 0, 0, 4), Bind = { BackgroundColor3 = "Track" }, Parent = f })
	corner(bar, 2)
	local fill = new("Frame", { Size = UDim2.new(0, 0, 1, 0), Bind = { BackgroundColor3 = "Accent" }, Parent = bar })
	corner(fill, 2)
	function el:Set(x, silent)
		x = math.clamp(tonumber(x) or min, min, max)
		self.Value = x
		local t = max > min and (x - min) / (max - min) or 0
		tween(fill, 0.25, { Size = UDim2.new(t, 0, 1, 0) })
		if opts.ShowValue == false then
			val.Text = ""
		elseif opts.Suffix then
			val.Text = fmt(x, 2) .. opts.Suffix
		else
			val.Text = fmt(t * 100, 0) .. "%"
		end
		if not silent then
			self:Fire(x)
		end
	end
	el:Set(opts.Default or min, true)
	el:Init(el.Value)
	return el
end

function Elements.EmptyState(sec, opts)
	local el = makeEl(sec, opts, "EmptyState", 0, true)
	emptyState(el.Frame, opts.Icon, opts.Title, opts.Content or opts.Description, true)
	return el
end

for _, n in ipairs({ "Toggle", "Slider", "Dropdown", "MultiDropdown", "Keybind", "ColorPicker", "Input", "Button", "Divider", "Label", "Paragraph", "ProgressBar", "EmptyState" }) do
	Section["Add" .. n] = function(self, opts)
		return Elements[n](self, opts or {})
	end
end

-- AddRow(n): splits the section into n equal cells that accept every Add<Element> call.
-- local a, b = section:AddRow(2); a:AddSlider{...}; b:AddSlider{...}
function Section:AddRow(n, opts)
	opts = opts or {}
	n = math.max(1, n or 2)
	local gap = opts.Gap or 8
	local row = makeEl(self, { Title = "Row" }, "Row", 0, true)
	hlist(row.Frame, gap, Enum.VerticalAlignment.Top)
	local groups = {}
	for i = 1, n do
		local cell = new("Frame", { Name = "Cell" .. i, Size = UDim2.new(1 / n, -(gap * (n - 1)) / n, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = i, Parent = row.Frame })
		vlist(cell, self.Gap or 6)
		groups[i] = setmetatable({
			Window = self.Window, Sub = self.Sub, Tab = self.Tab, Title = self.Title, Count = 0, Alive = 0,
			Body = cell, EmptyHint = { Visible = false }, Parent = self, Cell = true,
		}, Section)
	end
	return table.unpack(groups)
end

----------------------------------------------------------------------------------------------------
-- sections / sub tabs / tabs
----------------------------------------------------------------------------------------------------

local function esc(s)
	s = string.gsub(s, "&", "&amp;")
	s = string.gsub(s, "<", "&lt;")
	s = string.gsub(s, ">", "&gt;")
	return s
end

local function highlight(text, q)
	if q == "" then
		return esc(text)
	end
	local s, e = string.find(string.lower(text), string.lower(q), 1, true)
	if not s then
		return esc(text)
	end
	return esc(string.sub(text, 1, s - 1)) .. '<font color="#' .. Theme.Accent:ToHex() .. '"><b>' .. esc(string.sub(text, s, e)) .. "</b></font>" .. esc(string.sub(text, e + 1))
end

local function serialize(v)
	if typeof(v) == "Color3" then
		return { __c = v:ToHex() }
	end
	if typeof(v) == "EnumItem" then
		return { __k = v.Name }
	end
	return v
end

local function deserialize(v)
	if type(v) == "table" then
		if v.__c then
			return Color3.fromHex(v.__c)
		end
		if v.__k then
			return keyFrom(v.__k)
		end
	end
	return v
end

local function buildAvatar(parent, custom, userId)
	for _, c in ipairs(parent:GetChildren()) do
		c:Destroy()
	end
	local base = new("Frame", { Name = "AvatarBase", Size = UDim2.fromScale(1, 1), Bind = { BackgroundColor3 = "Track" }, Parent = parent })
	corner(base, 14)
	local url
	if custom then
		url = assetUrl(custom)
	else
		local lp = Players.LocalPlayer
		local id = userId or (lp and lp.UserId) or 1
		url = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(id) .. "&w=150&h=150"
	end
	local img = new("ImageLabel", { Name = "Picture", Size = UDim2.fromScale(1, 1), Image = url, ScaleType = Enum.ScaleType.Crop, Parent = base })
	corner(img, 14)
end

function SubTab:_paint(anim)
	if not self.Chip then
		return
	end
	local on = self.Tab.ActiveSub == self
	apply(self.Chip, { BackgroundColor3 = Theme.Item, BackgroundTransparency = on and 0 or (self.Window.Cfg.RestBackground == true and REST_T or 1) }, anim)
	apply(self.ChipText, { TextColor3 = on and Theme.Text or Theme.Muted }, anim)
	if self.ChipIcon then
		apply(self.ChipIcon, { ImageColor3 = on and Theme.Accent or Theme.Muted }, anim)
	end
end

function SubTab:_empty()
	self.Empty.Visible = #self.Sections == 0 and self.Tab.ActiveSub == self
end

function SubTab:SetEmptyText(title, desc)
	self.EmptyTitle.Text = title or self.EmptyTitle.Text
	self.EmptyDesc.Text = desc or self.EmptyDesc.Text
end

function SubTab:_destroy()
	self.Holder:Destroy()
	self.Empty:Destroy()
	if self.Chip then
		self.Chip:Destroy()
	end
	local subs = self.Tab.Subs
	table.remove(subs, table.find(subs, self))
	if self.Tab.ActiveSub == self then
		self.Tab.ActiveSub = nil
	end
end

function SubTab:AddSection(opts)
	opts = opts or {}
	local W = self.Window
	local sec = setmetatable({ Window = W, Sub = self, Tab = self.Tab, Title = opts.Title or "Section", Count = 0, Alive = 0, Gap = BODY_GAP }, Section)
	local side = opts.Side or ((#self.Sections % 2 == 0) and "Left" or "Right")
	local col = side == "Right" and self.ColR or self.ColL
	local card = new("Frame", { Name = "Section_" .. sec.Title, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ClipsDescendants = true, LayoutOrder = #self.Sections + 1, Bind = { BackgroundColor3 = "Panel" }, Parent = col })
	corner(card, RAD.Card)
	vlist(card, 0)

	local header = new("TextButton", { Name = "Header", Size = UDim2.new(1, 0, 0, HEAD_H), LayoutOrder = 0, BackgroundTransparency = 0, Bind = { BackgroundColor3 = "PanelHeader" }, Parent = card })
	corner(header, RAD.Card)
	sec.Fill = new("Frame", { Name = "Fill", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, RAD.Card + 1), Bind = { BackgroundColor3 = "PanelHeader" }, Parent = header })
	local tx = 12
	if opts.Icon then
		local ic = icon(header, opts.Icon, 14, "Accent")
		ic.AnchorPoint = Vector2.new(0, 0.5)
		ic.Position = UDim2.new(0, 12, 0.5, 0)
		tx = 34
	end
	sec.TitleLabel = new("TextLabel", { Position = UDim2.fromOffset(tx, 0), Size = UDim2.new(1, -tx - 34, 1, 0), Text = sec.Title, FontFace = F.Semi, TextTruncate = Enum.TextTruncate.AtEnd, Parent = header })
	local collapsible = opts.Collapsible ~= false
	sec.Chev = icon(header, "chevron-down", 14, "Muted")
	sec.Chev.AnchorPoint = Vector2.new(0.5, 0.5)
	sec.Chev.Position = UDim2.new(1, -17, 0.5, 0)
	sec.Chev.Visible = collapsible

	sec.Clip = new("Frame", { Name = "Clip", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, ClipsDescendants = true, LayoutOrder = 1, Parent = card })
	sec.Body = new("Frame", { Name = "Body", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = sec.Clip })
	local bp = pad(sec.Body, GAP, GAP, GAP, GAP)
	local bl = vlist(sec.Body, BODY_GAP)
	sec.EmptyHint = new("TextLabel", { Name = "EmptyHint", Size = UDim2.new(1, 0, 0, 26), Text = "Nothing here yet", TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center, LayoutOrder = 0, Bind = { TextColor3 = "Muted" }, Parent = sec.Body })
	sec.Card = card


	if collapsible then
		header.MouseButton1Click:Connect(function()
			sec:SetCollapsed(not sec.Collapsed)
		end)
	end
	W:_compact(function(on)
		sec.Gap = on and 4 or BODY_GAP
		bl.Padding = UDim.new(0, sec.Gap)
		bp.PaddingTop = UDim.new(0, on and 8 or GAP)
		bp.PaddingBottom = UDim.new(0, on and 8 or GAP)
		header.Size = UDim2.new(1, 0, 0, on and 26 or HEAD_H)
	end)
	table.insert(self.Sections, sec)
	self:_empty()
	if opts.Collapsed then
		sec:SetCollapsed(true, true)
	end
	return sec
end

function Section:SetTitle(t)
	self.Title = t
	self.TitleLabel.Text = t
end

function Section:SetCollapsed(b, instant)
	b = b and true or false
	if self.Collapsed == b or (self.Collapsed == nil and not b) then
		self.Collapsed = b
		return
	end
	self.Collapsed = b
	self.AnimId = (self.AnimId or 0) + 1
	local id = self.AnimId
	local clip = self.Clip
	if instant then
		self.Chev.Rotation = b and -90 or 0
		clip.Visible = not b
		return
	end
	tween(self.Chev, 0.2, { Rotation = b and -90 or 0 })
	local k = math.max(self.Window.Scale.Scale, 0.01)
	if b then
		local full = self.Body.AbsoluteSize.Y / k
		clip.AutomaticSize = Enum.AutomaticSize.None
		clip.Size = UDim2.new(1, 0, 0, full)
		local tw = tween(clip, 0.2, { Size = UDim2.new(1, 0, 0, 0) })
		tw.Completed:Connect(function()
			if self.AnimId == id and self.Collapsed then
				clip.Visible = false
			end
		end)
	else
		clip.AutomaticSize = Enum.AutomaticSize.None
		clip.Size = UDim2.new(1, 0, 0, 0)
		clip.Visible = true
		task.spawn(function()
			RunService.Heartbeat:Wait()
			if self.AnimId ~= id then
				return
			end
			local full = self.Body.AbsoluteSize.Y / k
			local tw = tween(clip, 0.22, { Size = UDim2.new(1, 0, 0, full) })
			tw.Completed:Connect(function()
				if self.AnimId == id and not self.Collapsed then
					clip.AutomaticSize = Enum.AutomaticSize.Y
					clip.Size = UDim2.new(1, 0, 0, 0)
				end
			end)
		end)
	end
end

function Section:Destroy()
	self.Card:Destroy()
	table.remove(self.Sub.Sections, table.find(self.Sub.Sections, self))
	self.Sub:_empty()
end

function Tab:_layout()
	local hasBar = false
	for _, s in ipairs(self.Subs) do
		if s.Explicit then
			hasBar = true
		end
	end
	self.Bar.Visible = hasBar
	local top = hasBar and SUB_H or 0
	for _, s in ipairs(self.Subs) do
		s.Holder.Position = UDim2.fromOffset(0, top)
		s.Holder.Size = UDim2.new(1, 0, 1, -top)
		s.Pad.PaddingTop = UDim.new(0, GAP)
	end
end

function Tab:_newSub(title, iconName, explicit)
	local W = self.Window
	local sub = setmetatable({ Window = W, Tab = self, Title = title, Icon = iconName, Sections = {}, Explicit = explicit }, SubTab)
	sub.Holder = new("ScrollingFrame", { Name = "Sub_" .. title, Size = UDim2.fromScale(1, 1), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 3, ScrollBarImageTransparency = 0.35, ScrollingDirection = Enum.ScrollingDirection.Y, Visible = false, Bind = { ScrollBarImageColor3 = "Stroke" }, Parent = self.Page })
	-- both columns live in ONE scroll frame so they always scroll down together
	sub.Wrap = new("Frame", { Name = "Wrap", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = sub.Holder })
	sub.Pad = pad(sub.Wrap, PAD_L, GAP, PAD_R, GAP)
	sub.Cols = new("Frame", { Name = "Columns", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = sub.Wrap })
	hlist(sub.Cols, COL_GAP, Enum.VerticalAlignment.Top)
	sub.ColL = new("Frame", { Name = "Left", Size = UDim2.new(0.5, -COL_GAP / 2, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 1, Parent = sub.Cols })
	sub.ColR = new("Frame", { Name = "Right", Size = UDim2.new(0.5, -COL_GAP / 2, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 2, Parent = sub.Cols })
	local l1, l2 = vlist(sub.ColL, COL_GAP), vlist(sub.ColR, COL_GAP)
	W:_compact(function(on)
		l1.Padding = UDim.new(0, on and 8 or COL_GAP)
		l2.Padding = UDim.new(0, on and 8 or COL_GAP)
	end)
	sub.Empty, sub.EmptyTitle, sub.EmptyDesc = emptyState(self.Page, "inbox", "Nothing here yet", "This section has no content.")
	sub.Empty.Visible = false
	if explicit then
		local chip = new("TextButton", { Name = "Chip_" .. title, Size = UDim2.fromOffset(0, SUB_H), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, BackgroundColor3 = Theme.Item, LayoutOrder = #self.Subs + 1, Parent = self.Bar })
		corner(chip, RAD.Chip)
		pad(chip, 11, 0, 12, 0)
		hlist(chip, 7)
		sub.Chip = chip
		if iconName then
			sub.ChipIcon = icon(chip, iconName, 14, false)
			sub.ChipIcon.LayoutOrder = 1
		end
		sub.ChipText = new("TextLabel", { Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Text = title, TextColor3 = Theme.Muted, LayoutOrder = 2, Parent = chip })
		chip.MouseButton1Click:Connect(function()
			self:SelectSub(sub)
		end)
		chip.MouseEnter:Connect(function()
			if self.ActiveSub ~= sub then
				tween(sub.ChipText, 0.1, { TextColor3 = Theme.SubText })
			end
		end)
		chip.MouseLeave:Connect(function()
			sub:_paint(true)
		end)
		onTheme(function()
			sub:_paint(false)
		end)
	end
	table.insert(self.Subs, sub)
	self.Empty.Visible = false
	self:_layout()
	if not self.ActiveSub then
		self:SelectSub(sub)
	end
	return sub
end

function Tab:AddSubTab(opts)
	opts = opts or {}
	local first = self.Subs[1]
	if first and #self.Subs == 1 and not first.Explicit and #first.Sections == 0 then
		first:_destroy()
	end
	return self:_newSub(opts.Title or opts.Name or "Section", opts.Icon, true)
end

function Tab:AddSection(opts)
	local sub = self.Subs[#self.Subs]
	if not sub then
		sub = self:_newSub(self.Title, nil, false)
	end
	return sub:AddSection(opts)
end

function Tab:SelectSub(sub)
	if type(sub) == "string" then
		for _, s in ipairs(self.Subs) do
			if s.Title == sub then
				sub = s
				break
			end
		end
	end
	if type(sub) ~= "table" then
		return
	end
	self.ActiveSub = sub
	for _, s in ipairs(self.Subs) do
		s.Holder.Visible = s == sub
		s:_paint(true)
		s:_empty()
	end
end

function Tab:SetEmptyText(title, desc)
	self.EmptyTitle.Text = title or self.EmptyTitle.Text
	self.EmptyDesc.Text = desc or self.EmptyDesc.Text
end

function Tab:_paint(anim)
	local on = self.Window.Active == self
	apply(self.Item, { BackgroundColor3 = Theme.Item, BackgroundTransparency = on and 0 or (self.Window.Cfg.RestBackground == true and REST_T or 1) }, anim)
	apply(self.Label, { TextColor3 = on and Theme.Text or Theme.SubText }, anim)
	apply(self.IconImg, { ImageColor3 = Theme.Accent, ImageTransparency = on and 0 or 0.2 }, anim)
	self.Indicator.Visible = on and self.Window.Cfg.ActiveIndicator == true
end

----------------------------------------------------------------------------------------------------
-- window construction
----------------------------------------------------------------------------------------------------

local function buildRoot(W)
	local cfg = W.Cfg
	local size = cfg.Size or UDim2.fromOffset(SIDE_W + 496, 513)
	local root = new("Frame", { Name = "Window", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = size, ClipsDescendants = true, Bind = { BackgroundColor3 = "Background" }, Parent = Library.Gui })
	corner(root, RAD.Window)
	W.Root = root
	W.Scale = new("UIScale", { Parent = root })
	W.Size = Vector2.new(size.X.Offset, size.Y.Offset)
	W.Bg = new("ImageLabel", { Name = "Background", Size = UDim2.fromScale(1, 1), ImageTransparency = 1, ScaleType = Enum.ScaleType.Crop, ZIndex = 0, Parent = root })
	-- popups live here; hidden (so it can never swallow touches) unless a popup is open
	W.Overlay = new("Frame", { Name = "Overlay", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 20, Visible = false, Parent = root })
	W.Blocker = new("TextButton", { Name = "Blocker", Size = UDim2.fromScale(1, 1), ZIndex = 1, Parent = W.Overlay })
	W.Blocker.MouseButton1Click:Connect(function()
		W:_closePopup()
	end)
	W:ApplyScale()
end

local function initials(cfg)
	local a = string.upper(string.sub(cfg.TitleAccent or cfg.Title or "S", 1, 1))
	local b = ""
	if cfg.TitleAccent then
		b = string.upper(string.sub(cfg.Title or "", 1, 1))
	end
	return a, b
end

local function buildSidebar(W)
	local cfg = W.Cfg
	local sb = new("Frame", { Name = "Sidebar", Size = UDim2.new(0, SIDE_W, 1, 0), ClipsDescendants = true, Bind = { BackgroundColor3 = "Sidebar" }, Parent = W.Root })
	corner(sb, RAD.Window)
	new("Frame", { Name = "Square", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, RAD.Window * 2, 1, 0), Bind = { BackgroundColor3 = "Sidebar" }, Parent = sb })
	W.Sidebar = sb
	local head = new("Frame", { Name = "Header", Size = UDim2.new(1, 0, 0, TOP_H), BackgroundTransparency = 1, Parent = sb })
	W.SideHead = head
	-- square logo tile (ROW_H x ROW_H): transparent in the full sidebar, a tab-like tile in compact mode
	W.LogoTile = new("Frame", { Name = "LogoTile", Size = UDim2.fromOffset(ROW_H, ROW_H), Position = UDim2.fromOffset(GAP, GAP), BackgroundTransparency = 1, Bind = { BackgroundColor3 = "Item" }, Parent = head })
	corner(W.LogoTile, RAD.Item)
	if cfg.Logo then
		W.Logo = new("ImageLabel", { Name = "Logo", Image = assetUrl(cfg.Logo), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(28, 28), ScaleType = Enum.ScaleType.Fit, Parent = W.LogoTile })
	else
		W.LogoText = new("TextLabel", { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, FontFace = F.Bold, TextSize = 14, RichText = true, Visible = false, Parent = W.LogoTile })
		onTheme(function()
			local a, b = initials(cfg)
			W.LogoText.Text = '<font color="#' .. Theme.Accent:ToHex() .. '">' .. esc(a) .. "</font>" .. esc(b)
		end)
	end
	local tx = cfg.Logo and (GAP + ROW_H + 8) or GAP + 2
	W.Title = new("TextLabel", { Position = UDim2.fromOffset(tx, 10), Size = UDim2.new(1, -(tx + 6), 0, 19), FontFace = F.Bold, TextSize = 14, RichText = true, TextTruncate = Enum.TextTruncate.AtEnd, Parent = head })
	W.TitleX = tx
	onTheme(function()
		if cfg.TitleAccent then
			W.Title.Text = '<font color="#' .. Theme.Accent:ToHex() .. '">' .. esc(cfg.TitleAccent) .. "</font>" .. esc(cfg.Title or "")
		else
			W.Title.Text = cfg.Title or "SCUI"
		end
	end)
	W.Subtitle = new("TextLabel", { Position = UDim2.fromOffset(tx, 30), Size = UDim2.new(1, -(tx + 6), 0, 15), Text = cfg.Subtitle or "", TextSize = 11, TextTruncate = Enum.TextTruncate.AtEnd, Bind = { TextColor3 = "Muted" }, Parent = head })
	-- first tab sits on the same row as the sub tab chips (y = TOP_H)
	W.TabList = new("ScrollingFrame", { Name = "Tabs", Position = UDim2.fromOffset(12, TOP_H), Size = UDim2.new(1, -24, 1, -(TOP_H + 12)), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 0, Parent = sb })
	vlist(W.TabList, TAB_GAP, Enum.HorizontalAlignment.Center)

	local u = cfg.User or {}
	local card = new("Frame", { Name = "User", Position = UDim2.new(0, 12, 1, -54), Size = UDim2.new(1, -24, 0, 42), Visible = cfg.User ~= nil, Bind = { BackgroundColor3 = "Input" }, Parent = sb })
	corner(card, RAD.Item)
	W.UserCard = card
	W.Avatar = new("Frame", { Name = "Avatar", Position = UDim2.fromOffset(8, 7), Size = UDim2.fromOffset(28, 28), BackgroundTransparency = 1, Parent = card })
	buildAvatar(W.Avatar, u.Avatar, u.UserId)
	W.UserName = new("TextLabel", { Position = UDim2.fromOffset(44, 7), Size = UDim2.new(1, -50, 0, 14), Text = u.Name or "User", FontFace = F.Semi, TextTruncate = Enum.TextTruncate.AtEnd, Parent = card })
	W.UserInfo = new("TextLabel", { Position = UDim2.fromOffset(44, 22), Size = UDim2.new(1, -50, 0, 13), Text = u.Info or "", TextSize = 11, TextTruncate = Enum.TextTruncate.AtEnd, Bind = { TextColor3 = "Muted" }, Parent = card })

	local function dragWindow(handle)
		local startPos, startCenter
		drag(handle, function(p)
			startPos = p
			startCenter = W.Root.AbsolutePosition + W.Root.AbsoluteSize / 2
		end, function(p)
			local vp = Library.Gui.AbsoluteSize
			local c = startCenter + (p - startPos)
			c = Vector2.new(math.clamp(c.X, 40, vp.X - 40), math.clamp(c.Y, 20, vp.Y - 20))
			W.Root.Position = UDim2.fromScale(c.X / vp.X, c.Y / vp.Y)
		end)
	end
	W.DragHandle = dragWindow
	dragWindow(head)
end

local function buildMain(W)
	local main = new("Frame", { Name = "Main", Position = UDim2.new(0, SIDE_W, 0, 0), Size = UDim2.new(1, -SIDE_W, 1, 0), BackgroundTransparency = 1, ClipsDescendants = true, Parent = W.Root })
	W.Main = main
	local top = new("Frame", { Name = "Topbar", Size = UDim2.new(1, 0, 0, TOP_H), BackgroundTransparency = 1, Parent = main })
	W.Top = top
	W.DragHandle(top)
	local menu = new("TextButton", { Name = "Menu", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0, 29), Size = UDim2.fromOffset(28, 28), BackgroundTransparency = 0, Visible = false, Bind = { BackgroundColor3 = "Input" }, Parent = top })
	corner(menu, RAD.Item)
	local mi = icon(menu, "panel-left", 14, "SubText")
	mi.AnchorPoint = Vector2.new(0.5, 0.5)
	mi.Position = UDim2.fromScale(0.5, 0.5)
	menu.MouseButton1Click:Connect(function()
		W:SetSidebarCollapsed(false)
	end)
	W.MenuBtn = menu
	local group = new("Frame", { Name = "Title", Size = UDim2.new(1, -250, 1, 0), BackgroundTransparency = 1, Parent = top })
	W.TitleGroup = group
	W.TopIcon = icon(group, nil, 18, "Accent")
	W.TopIcon.AnchorPoint = Vector2.new(0, 0.5)
	W.TopIcon.Position = UDim2.new(0, 19, 0, 29)
	W.TopTitle = new("TextLabel", { Position = UDim2.fromOffset(50, 10), Size = UDim2.new(1, -50, 0, 19), FontFace = F.Semi, TextSize = 14, TextTruncate = Enum.TextTruncate.AtEnd, Parent = group })
	W.TopSub = new("TextLabel", { Position = UDim2.fromOffset(50, 30), Size = UDim2.new(1, -50, 0, 15), TextSize = 11, TextTruncate = Enum.TextTruncate.AtEnd, Bind = { TextColor3 = "Muted" }, Parent = group })
	W.Pages = new("Frame", { Name = "Pages", Position = UDim2.fromOffset(0, TOP_H), Size = UDim2.new(1, 0, 1, -TOP_H), BackgroundTransparency = 1, Parent = main })
end

local function buildSearch(W)
	local box = new("Frame", { Name = "Search", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -57, 0, 29), Size = UDim2.fromOffset(148, ROW_H), Bind = { BackgroundColor3 = "Input" }, Parent = W.Top })
	corner(box, RAD.Input)
	local bs = stroke(box, false, 1, 1)
	local si = icon(box, "search", 14, "Muted")
	si.AnchorPoint = Vector2.new(0, 0.5)
	si.Position = UDim2.new(0, 11, 0.5, 0)
	local tb = new("TextBox", { Position = UDim2.fromOffset(34, 0), Size = UDim2.new(1, -40, 1, 0), PlaceholderText = "Search... (Ctrl + K)", ClearTextOnFocus = false, TextSize = 11, TextTruncate = Enum.TextTruncate.AtEnd, Parent = box })
	onTheme(function()
		bs.Color = tb:IsFocused() and Theme.Accent or Theme.Stroke
	end)
	local sblock = new("TextButton", { Name = "SearchBlocker", Position = UDim2.fromOffset(0, TOP_H), Size = UDim2.new(1, 0, 1, -TOP_H), Visible = false, ZIndex = 28, Parent = W.Main })
	local pop = new("Frame", { Name = "SearchResults", Active = true, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -13, 0, 52), Size = UDim2.fromOffset(280, 60), Visible = false, ZIndex = 30, Bind = { BackgroundColor3 = "Panel" }, Parent = W.Main })
	corner(pop, RAD.Popup)
	stroke(pop, "Stroke")
	local list = new("ScrollingFrame", { Size = UDim2.fromScale(1, 1), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 2, Bind = { ScrollBarImageColor3 = "Stroke" }, Parent = pop })
	pad(list, 0, 4, 0, 4)
	vlist(list, 2, Enum.HorizontalAlignment.Center)
	local empty, emptyTitle, emptyDesc = emptyState(pop, "search", "No results", "Try a different keyword.")
	empty.Visible = false
	W.Search = { Box = tb, Frame = box, Blocker = sblock, Stroke = bs, Pop = pop, List = list, Empty = empty, EmptyTitle = emptyTitle, EmptyDesc = emptyDesc, Rows = {}, Items = {}, Sel = 1 }
	tb.Focused:Connect(function()
		W:_openSearch()
	end)
	tb:GetPropertyChangedSignal("Text"):Connect(function()
		W:_renderSearch(tb.Text)
	end)
	tb.FocusLost:Connect(function(enter)
		-- the results stay open (so they can be scrolled); they close on tap outside, Esc or picking a result
		if enter then
			W:_pickSearch()
		end
	end)
	sblock.MouseButton1Click:Connect(function()
		tb:ReleaseFocus()
		W:_closeSearch()
	end)

	local qb = new("TextButton", { Name = "Quick", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -13, 0, 29), Size = UDim2.fromOffset(ROW_H, ROW_H), BackgroundTransparency = 0, Bind = { BackgroundColor3 = "Input" }, Parent = W.Top })
	corner(qb, RAD.Input)
	local qi = icon(qb, "folder-cog", 15, "SubText")
	qi.AnchorPoint = Vector2.new(0.5, 0.5)
	qi.Position = UDim2.fromScale(0.5, 0.5)
	local menu = new("Frame", { Name = "QuickMenu", Active = true, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -13, 0, 52), Size = UDim2.fromOffset(180, 0), AutomaticSize = Enum.AutomaticSize.Y, Visible = false, ZIndex = 31, Bind = { BackgroundColor3 = "Panel" }, Parent = W.Main })
	corner(menu, RAD.Popup)
	stroke(menu, "Stroke")
	pad(menu, 4)
	vlist(menu, 2)
	local blocker = new("TextButton", { Name = "Blocker", Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 29, Parent = W.Main })
	W.Quick = { Frame = menu, Blocker = blocker, Rows = {} }
	local entries = {
		{ "Compact mode", "layout-grid", function() W:SetCompact(not W.State.IconsOnly) end, function() return W.State.IconsOnly end },
		{ "Minimize", "minus", function() W:Minimize() end },
		{ "Search", "search", function() W:FocusSearch() end },
	}
	for i, e in ipairs(entries) do
		local row = new("TextButton", { Size = UDim2.new(1, 0, 0, 26), LayoutOrder = i, ZIndex = 32, BackgroundTransparency = 1, BackgroundColor3 = Theme.Item, Parent = menu })
		corner(row, RAD.Input)
		local ri = icon(row, e[2], 13, "SubText")
		ri.AnchorPoint = Vector2.new(0, 0.5)
		ri.Position = UDim2.new(0, 9, 0.5, 0)
		ri.ZIndex = 33
		new("TextLabel", { Position = UDim2.fromOffset(31, 0), Size = UDim2.new(1, -52, 1, 0), Text = e[1], ZIndex = 33, Parent = row })
		local dot
		if e[4] then
			dot = new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(6, 6), ZIndex = 33, Bind = { BackgroundColor3 = "Accent" }, Parent = row })
			corner(dot, 3)
		end
		row.MouseEnter:Connect(function()
			tween(row, 0.1, { BackgroundTransparency = 0 })
		end)
		row.MouseLeave:Connect(function()
			tween(row, 0.1, { BackgroundTransparency = 1 })
		end)
		row.MouseButton1Click:Connect(function()
			W:_toggleQuick(false)
			e[3]()
		end)
		W.Quick.Rows[i] = function()
			if dot then
				dot.Visible = e[4]()
			end
			row.BackgroundColor3 = Theme.Item
		end
	end
	qb.MouseButton1Click:Connect(function()
		W:_toggleQuick(not menu.Visible)
	end)
	blocker.MouseButton1Click:Connect(function()
		W:_toggleQuick(false)
	end)
end

local function buildFloat(W)
	-- same size, corners and background as a notification: ROW_H high, auto width, icon + text
	local btn = new("TextButton", { Name = "Float", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.08, 0.2), Size = UDim2.fromOffset(0, ROW_H), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 0.04, Visible = false, ZIndex = 5, Bind = { BackgroundColor3 = "Sidebar" }, Parent = Library.Gui })
	corner(btn, 6)
	W.FloatScale = new("UIScale", { Scale = W.Scale.Scale, Parent = btn }) -- same scale as the window / notifications
	local inner = new("Frame", { Name = "Inner", Size = UDim2.fromOffset(0, ROW_H), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, Parent = btn })
	pad(inner, 12, 0, 13, 0)
	hlist(inner, 7)
	local ic = icon(inner, "menu", 13, "Accent")
	ic.LayoutOrder = 1
	new("TextLabel", { Size = UDim2.fromOffset(0, 18), AutomaticSize = Enum.AutomaticSize.X, Text = "Menu", FontFace = F.Semi, LayoutOrder = 2, Parent = inner })
	-- accent outline = "menu is open" (the only state indicator)
	local edge = new("Frame", { Name = "Edge", Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2), BackgroundTransparency = 1, ZIndex = 2, Parent = btn })
	corner(edge, 5)
	W.FloatStroke = new("UIStroke", { Color = Theme.Accent, Thickness = 1.5, Transparency = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = edge })
	onTheme(function()
		W.FloatStroke.Color = Theme.Accent
	end)
	W.Float = btn
	local startPos, startCenter, moved = nil, nil, false
	drag(btn, function(p)
		startPos = p
		startCenter = btn.AbsolutePosition + btn.AbsoluteSize / 2
		moved = false
	end, function(p)
		if (p - startPos).Magnitude > 6 then
			moved = true
		end
		if moved then
			local vp = Library.Gui.AbsoluteSize
			local c = startCenter + (p - startPos)
			btn.Position = UDim2.fromScale(math.clamp(c.X / vp.X, 0.02, 0.98), math.clamp(c.Y / vp.Y, 0.03, 0.97))
			W.FloatMoved = true
		end
	end, function()
		if not moved then
			if W.State.Minimized or W.State.Hidden then
				W:Restore()
			else
				W:Minimize()
			end
		end
	end)
end

function Window:_paintFloat()
	if not self.FloatStroke then
		return
	end
	local open = not (self.State.Minimized or self.State.Hidden)
	tween(self.FloatStroke, OUTLINE_FADE, { Transparency = open and 0 or 1 })
end

local function buildGrip(W)
	local grip = new("TextButton", { Name = "Grip", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -3, 1, -3), Size = UDim2.fromOffset(16, 16), ZIndex = 8, Parent = W.Root })
	local gi = icon(grip, "move-diagonal-2", 10, "Muted")
	gi.AnchorPoint = Vector2.new(0.5, 0.5)
	gi.Position = UDim2.fromScale(0.5, 0.5)
	gi.ImageTransparency = 0.5
	local start
	drag(grip, function(p)
		if W.Cfg.Resizable == false then
			return false
		end
		start = { p = p, size = W.Root.AbsoluteSize, tl = W.Root.AbsolutePosition }
	end, function(p)
		local s = W.Scale.Scale
		local vp = Library.Gui.AbsoluteSize
		local min = W.Cfg.MinSize or Vector2.new(520, 380)
		local max = W.Cfg.MaxSize or Vector2.new(1200, 900)
		local ns = start.size + (p - start.p)
		local design = Vector2.new(math.clamp(ns.X / s, min.X, math.min(max.X, (vp.X - 8) / s)), math.clamp(ns.Y / s, min.Y, math.min(max.Y, (vp.Y - 8) / s)))
		W.Size = design
		W.Root.Size = UDim2.fromOffset(design.X, design.Y)
		local c = start.tl + design * s / 2
		W.Root.Position = UDim2.fromScale(c.X / vp.X, c.Y / vp.Y)
	end)
	grip.MouseEnter:Connect(function()
		tween(gi, 0.15, { ImageTransparency = 0 })
	end)
	grip.MouseLeave:Connect(function()
		tween(gi, 0.15, { ImageTransparency = 0.5 })
	end)
end

----------------------------------------------------------------------------------------------------
-- window methods
----------------------------------------------------------------------------------------------------

function Window:Connect(signal, fn)
	local c = signal:Connect(fn)
	table.insert(self.Conns, c)
	return c
end

function Window:ApplyScale()
	local vp = Library.Gui.AbsoluteSize
	local fit = 1
	if self.Cfg.AutoScale ~= false and vp.X > 0 and vp.Y > 0 then
		fit = math.max(0.35, math.min(1, (vp.X - 24) / self.Size.X, (vp.Y - 24) / self.Size.Y))
	end
	self.State.Fit = fit
	self.Scale.Scale = self.State.UserScale * fit
	if self.FloatScale then
		self.FloatScale.Scale = self.Scale.Scale
	end
	Library:_syncToastScale()
end

function Window:SetScale(n)
	self.State.UserScale = math.clamp(n, 0.5, 2)
	self:ApplyScale()
	self:_syncSettings()
end

function Window:_compact(fn)
	-- legacy spacing hook: spacing no longer changes (all heights are fixed so compact tabs stay square)
	table.insert(self.Compactables, fn)
	fn(false)
end

-- Compact mode = icons-only sidebar (tabs become exact squares)
function Window:SetCompact(b)
	self.State.IconsOnly = b and true or false
	self:_layoutSide(true)
	self:_syncSettings()
end

function Window:_syncSettings()
	local R = self.SettingsRefs
	if not R or not R.Ready then
		return
	end
	R.Theme:Set(Library.ThemeName, true)
	R.Accent:Set(Theme.Accent, true)
	R.Compact:Set(self.State.IconsOnly, true)
	R.Scale:Set(self.State.UserScale, true)
end

function Window:_openPopup(frame, anchor)
	self:_closePopup()
	local k = math.max(self.Scale.Scale, 0.01)
	local rp = self.Root.AbsolutePosition
	local rs = self.Root.AbsoluteSize / k
	local ap, asz = anchor.AbsolutePosition, anchor.AbsoluteSize
	local w, h = frame.Size.X.Offset, frame.Size.Y.Offset
	local x = (ap.X - rp.X + asz.X) / k - w
	local y = (ap.Y - rp.Y + asz.Y) / k + 6
	if y + h > rs.Y - 6 then
		y = (ap.Y - rp.Y) / k - h - 6
	end
	x = math.clamp(x, 6, math.max(6, rs.X - w - 6))
	y = math.clamp(y, 6, math.max(6, rs.Y - h - 6))
	frame.Position = UDim2.fromOffset(x, y)
	frame.Visible = true
	self.Overlay.Visible = true
	self.PopupFrame = frame
end

function Window:_closePopup()
	if self.PopupFrame then
		self.PopupFrame.Visible = false
		self.PopupFrame = nil
	end
	self.Overlay.Visible = false
end

function Window:_itemMode(tab)
	local io = self.State.IconsOnly
	tab.Label.Visible = not io
	tab.Item.Size = io and UDim2.fromOffset(ROW_H, ROW_H) or UDim2.new(1, 0, 0, TAB_H)
	-- the icon sits in the centre of the 32x32 square in both modes, so compact mode only hides the label
	tab.IconImg.AnchorPoint = Vector2.new(0, 0.5)
	tab.IconImg.Position = UDim2.new(0, (ROW_H - 16) / 2, 0.5, 0)
end

function Window:_layoutSide(animate)
	local st = self.State
	local io = st.IconsOnly
	local w = st.Collapsed and 0 or (io and ICON_W or SIDE_W)
	st.SideW = w
	local t = animate and 0.22 or 0
	if self.LastCompact ~= io then
		self.LastCompact = io
		local dx = (io and -1 or 1) * (SIDE_W - ICON_W)
		self.Size = Vector2.new(self.Size.X + dx, self.Size.Y)
		local vp = Library.Gui.AbsoluteSize
		local shift = dx * self.Scale.Scale / 2 / math.max(vp.X, 1) -- keep the left edge where it is
		tween(self.Root, t, { Size = UDim2.fromOffset(self.Size.X, self.Size.Y), Position = UDim2.new(self.Root.Position.X.Scale + shift, 0, self.Root.Position.Y.Scale, 0) })
		self:ApplyScale()
	end
	tween(self.Sidebar, t, { Size = UDim2.new(0, w, 1, 0) })
	tween(self.Main, t, { Position = UDim2.fromOffset(w, 0), Size = UDim2.new(1, -w, 1, 0) })
	self.Title.Visible = not io
	self.Subtitle.Visible = not io
	self.LogoTile.BackgroundTransparency = io and 0 or 1
	if self.LogoText then
		self.LogoText.Visible = io
	end
	local m = GAP
	local bottom = self.UserCard.Visible and 66 or 12
	self.TabList.Position = UDim2.fromOffset(m, TOP_H)
	self.TabList.Size = UDim2.new(1, -m * 2, 1, -(TOP_H + bottom))
	self.UserCard.Position = UDim2.new(0, m, 1, -54)
	self.UserCard.Size = UDim2.new(1, -m * 2, 0, 42)
	self.UserName.Visible = not io
	self.UserInfo.Visible = not io
	self.Avatar.AnchorPoint = io and Vector2.new(0.5, 0.5) or Vector2.new(0, 0)
	self.Avatar.Position = io and UDim2.fromScale(0.5, 0.5) or UDim2.fromOffset(8, 7)
	for _, row in ipairs(self.Rows) do
		if row.Tab then
			self:_itemMode(row.Tab)
		elseif row.Kind == "cat" and row.Label then
			row.Label.Visible = not io
			row.Frame.Size = UDim2.new(1, 0, 0, io and 10 or 30)
		end
	end
	local shift = st.Collapsed and 40 or 0
	self.MenuBtn.Visible = st.Collapsed
	self.TitleGroup.Position = UDim2.fromOffset(shift, 0)
	self.TitleGroup.Size = UDim2.new(1, -(250 + shift), 1, 0)
end

function Window:SetSidebarCollapsed(b)
	self.State.Collapsed = b
	self:_layoutSide(true)
	self:_syncSettings()
end

function Window:SetIconsOnly(b)
	self:SetCompact(b)
end

-- Window:AddSeparator("Main")  -> category label (a divider line is added automatically after a tab)
-- Window:AddSeparator()        -> plain divider line
function Window:AddSeparator(text)
	local fr = new("Frame", { Name = "Category", Size = UDim2.new(1, 0, 0, text and 30 or 15), BackgroundTransparency = 1, LayoutOrder = #self.Rows + 1, Parent = self.TabList })
	local lbl
	if text then
		lbl = new("TextLabel", { Position = UDim2.fromOffset(10, 8), Size = UDim2.new(1, -10, 0, 16), Text = text, TextSize = 11, Bind = { TextColor3 = "Muted" }, Parent = fr })
	else
		new("Frame", { Position = UDim2.fromOffset(0, 7), Size = UDim2.new(1, 0, 0, 1), Bind = { BackgroundColor3 = "Line" }, Parent = fr })
	end
	table.insert(self.Rows, { Kind = "cat", Frame = fr, Label = lbl })
	self:_layoutSide(false)
end
Window.AddCategory = Window.AddSeparator

function Window:_seps()
end

function Window:AddTab(opts)
	opts = opts or {}
	local tab = setmetatable({ Window = self, Title = opts.Title or opts.Name or "Tab", Icon = opts.Icon, TopIcon = opts.TopIcon, Description = opts.Description or opts.Subtitle or "", Subs = {} }, Tab)
	local item = new("TextButton", { Name = "Tab_" .. tab.Title, Size = UDim2.new(1, 0, 0, TAB_H), BackgroundTransparency = 1, BackgroundColor3 = Theme.Item, LayoutOrder = #self.Rows + 1, Parent = self.TabList })
	corner(item, RAD.Item)
	tab.Item = item
	tab.Indicator = new("Frame", { Name = "Indicator", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(2, 14), Visible = false, Bind = { BackgroundColor3 = "Accent" }, Parent = item })
	corner(tab.Indicator, 1)
	tab.IconImg = icon(item, tab.Icon, 16, false)
	tab.IconImg.ImageColor3 = Theme.Accent
	tab.Label = new("TextLabel", { Position = UDim2.fromOffset(ROW_H + 4, 0), Size = UDim2.new(1, -(ROW_H + 18), 1, 0), Text = tab.Title, TextSize = 13, TextColor3 = Theme.SubText, TextTruncate = Enum.TextTruncate.AtEnd, Parent = item })
	tab.Page = new("CanvasGroup", { Name = "Page_" .. tab.Title, Size = UDim2.fromScale(1, 1), Visible = false, GroupTransparency = 1, Parent = self.Pages })
	tab.Bar = new("ScrollingFrame", { Name = "SubTabs", Position = UDim2.fromOffset(PAD_L, 0), Size = UDim2.new(1, -(PAD_L + PAD_R), 0, SUB_H), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.X, ScrollBarThickness = 0, ScrollingDirection = Enum.ScrollingDirection.X, Visible = false, Parent = tab.Page })
	hlist(tab.Bar, CHIP_GAP)
	tab.Empty, tab.EmptyTitle, tab.EmptyDesc = emptyState(tab.Page, "inbox", "Nothing here yet", "This tab has no content.")
	table.insert(self.Tabs, tab)
	table.insert(self.Rows, { Kind = "tab", Tab = tab })
	table.insert(self.Index, { Title = tab.Title, Kind = "Tab", Path = "Navigation", Tab = tab, Frame = item, Tags = string.lower(tab.Title) })
	self:_compact(function(on)
		item.Size = UDim2.new(1, 0, 0, on and 26 or TAB_H)
	end)
	onTheme(function()
		tab:_paint(false)
	end)
	item.MouseEnter:Connect(function()
		if self.Active ~= tab then
			tween(tab.Label, 0.12, { TextColor3 = Theme.Text })
			tween(tab.IconImg, 0.12, { ImageTransparency = 0.15 })
		end
	end)
	item.MouseLeave:Connect(function()
		if self.Active ~= tab then
			tab:_paint(true)
		end
	end)
	item.MouseButton1Click:Connect(function()
		self:SelectTab(tab)
	end)
	attachTip(item, function()
		return self.State.IconsOnly and tab.Title or nil
	end)
	self:_itemMode(tab)
	if not self.Active then
		self:SelectTab(tab, true)
	end
	return tab
end

function Window:GetTab(name)
	for _, t in ipairs(self.Tabs) do
		if t.Title == name then
			return t
		end
	end
end

function Window:SelectTab(tab, instant)
	if type(tab) == "string" then
		tab = self:GetTab(tab)
	end
	if type(tab) ~= "table" or tab == self.Active then
		return
	end
	self:_closePopup()
	local prev = self.Active
	self.Active = tab
	for _, t in ipairs(self.Tabs) do
		t:_paint(true)
	end
	self:_seps()
	if prev then
		local pp = prev.Page
		tween(pp, 0.12, { GroupTransparency = 1 })
		task.delay(0.13, function()
			if self.Active ~= prev then
				pp.Visible = false
			end
		end)
	end
	local pg = tab.Page
	pg.Visible = true
	if instant then
		pg.GroupTransparency = 0
		pg.Position = UDim2.new()
	else
		pg.GroupTransparency = 1
		pg.Position = UDim2.fromOffset(0, 10)
		tween(pg, 0.24, { GroupTransparency = 0, Position = UDim2.new() })
	end
	for _, s in ipairs(tab.Subs) do
		s:_empty()
	end
	self.TopTitle.Text = tab.Title
	self.TopSub.Text = tab.Description
	self.TopSub.Visible = tab.Description ~= ""
	self.TopTitle.Position = UDim2.fromOffset(50, tab.Description ~= "" and 10 or 20)
	setIcon(self.TopIcon, tab.TopIcon or tab.Icon)
	local r = self.Recent
	local at = table.find(r, tab)
	if at then
		table.remove(r, at)
	end
	table.insert(r, 1, tab)
	if #r > 5 then
		table.remove(r)
	end
end

function Window:_register(el, opts)
	local sec = el.Section
	local sub = sec.Sub
	local tab = sub.Tab
	local entry = {
		Title = el.Title, Kind = el.Kind, Tab = tab, Sub = sub, Frame = el.Frame,
		Path = tab.Title .. "  >  " .. sub.Title .. "  >  " .. sec.Title,
		Tags = string.lower(table.concat({ el.Title, sec.Title, tab.Title, opts.Keywords or "", opts.Tooltip or "" }, " ")),
	}
	el.Entry = entry
	table.insert(self.Index, entry)
end

function Window:Goto(e)
	self:SelectTab(e.Tab)
	if e.Kind == "Tab" or not e.Sub then
		return
	end
	e.Tab:SelectSub(e.Sub)
	task.delay(0.15, function()
		local h = e.Sub.Holder
		if e.Frame.Parent then
			local y = e.Frame.AbsolutePosition.Y - h.AbsolutePosition.Y + h.CanvasPosition.Y
			tween(h, 0.25, { CanvasPosition = Vector2.new(0, math.max(0, y - 20)) })
			flash(e.Frame)
		end
	end)
end

function Window:_openSearch()
	local S = self.Search
	S.Blocker.Visible = true
	tween(S.Stroke, OUTLINE_FADE, { Color = Theme.Accent, Transparency = 0 })
	S.Pop.Visible = true
	self:_renderSearch(S.Box.Text)
end

function Window:_closeSearch()
	local S = self.Search
	S.Blocker.Visible = false
	tween(S.Stroke, OUTLINE_FADE, { Color = Theme.Stroke, Transparency = 1 })
	S.Pop.Visible = false
end

function Window:FocusSearch()
	if self.State.Hidden or self.State.Minimized then
		self:Restore()
	end
	local tb = self.Search.Box
	tb.Text = ""
	tb:CaptureFocus()
	task.delay(0.03, function()
		if string.lower(tb.Text) == "k" then
			tb.Text = ""
		end
	end)
end

function Window:_paintSearch(scroll)
	local S = self.Search
	for i, r in ipairs(S.Rows) do
		r.Frame.BackgroundTransparency = i == S.Sel and 0 or 1
	end
	local r = S.Rows[S.Sel]
	if scroll and r then
		local y = r.Frame.AbsolutePosition.Y - S.List.AbsolutePosition.Y + S.List.CanvasPosition.Y
		S.List.CanvasPosition = Vector2.new(0, math.max(0, y - 40))
	end
end

function Window:_pickSearch(it)
	local S = self.Search
	it = it or S.Items[S.Sel]
	if not it then
		return
	end
	S.Box.Text = ""
	S.Box:ReleaseFocus()
	self:_closeSearch()
	it.Go()
end

function Window:_renderSearch(q)
	local S = self.Search
	if not S.Pop.Visible then
		return
	end
	for _, r in ipairs(S.Rows) do
		r.Frame:Destroy()
	end
	S.Rows, S.Items = {}, {}
	local items = S.Items
	if q == "" then
		for _, t in ipairs(self.Recent) do
			if t ~= self.Active then
				items[#items + 1] = { Title = t.Title, Kind = "Tab", Path = "Recent", Go = function() self:SelectTab(t) end }
			end
		end
	else
		local lq = string.lower(q)
		local found = {}
		for _, e in ipairs(self.Index) do
			if e.Frame.Parent then
				local lt = string.lower(e.Title)
				local score
				if lt == lq then
					score = 1
				elseif string.sub(lt, 1, #lq) == lq then
					score = 2
				elseif string.find(lt, lq, 1, true) then
					score = 3
				elseif string.find(e.Tags, lq, 1, true) then
					score = 4
				end
				if score then
					found[#found + 1] = { e = e, score = score }
				end
			end
		end
		table.sort(found, function(a, b)
			if a.score ~= b.score then
				return a.score < b.score
			end
			return a.e.Title < b.e.Title
		end)
		for i = 1, math.min(#found, 12) do
			local e = found[i].e
			items[i] = { Title = e.Title, Kind = e.Kind, Path = e.Path, Go = function() self:Goto(e) end }
		end
	end
	S.Sel = 1
	S.EmptyTitle.Text = q == "" and "Search everything" or "No results"
	S.EmptyDesc.Text = q == "" and "Find settings, tabs and options." or "Try a different keyword."
	S.Empty.Visible = #items == 0
	S.List.Visible = #items > 0
	S.Pop.Size = UDim2.fromOffset(280, #items == 0 and 100 or math.clamp(#items * 36 + 8, 60, 280))
	for i, it in ipairs(items) do
		local row = new("TextButton", { Name = "Row", Size = UDim2.new(1, -8, 0, 34), LayoutOrder = i, BackgroundTransparency = 1, BackgroundColor3 = Theme.Item, Parent = S.List })
		corner(row, RAD.Input)
		local ic = icon(row, KIND_ICON[it.Kind] or "search", 13, "Muted")
		ic.AnchorPoint = Vector2.new(0, 0.5)
		ic.Position = UDim2.new(0, 9, 0.5, 0)
		new("TextLabel", { Position = UDim2.fromOffset(32, 4), Size = UDim2.new(1, -38, 0, 14), RichText = true, Text = highlight(it.Title, q), Parent = row })
		new("TextLabel", { Position = UDim2.fromOffset(32, 19), Size = UDim2.new(1, -38, 0, 12), Text = it.Path, TextSize = 10, TextTruncate = Enum.TextTruncate.AtEnd, Bind = { TextColor3 = "Muted" }, Parent = row })
		row.MouseEnter:Connect(function()
			S.Sel = i
			self:_paintSearch(false)
		end)
		row.MouseButton1Click:Connect(function()
			self:_pickSearch(it)
		end)
		S.Rows[i] = { Frame = row }
	end
	self:_paintSearch(false)
end

function Window:_toggleQuick(v)
	local Q = self.Quick
	Q.Frame.Visible = v
	Q.Blocker.Visible = v
	if v then
		for _, f in ipairs(Q.Rows) do
			f()
		end
	end
end

function Window:_hideRoot()
	tween(self.Scale, 0.15, { Scale = self.Scale.Scale * 0.92 })
	task.delay(0.16, function()
		if self.State.Hidden or self.State.Minimized then
			self.Root.Visible = false
			self:ApplyScale()
		end
	end)
end

function Window:_showRoot()
	local target = self.State.UserScale * self.State.Fit
	self.Root.Visible = true
	self.Scale.Scale = target * 0.92
	tween(self.Scale, 0.2, { Scale = target })
end

function Window:Minimize()
	local st = self.State
	if st.Minimized then
		return
	end
	st.Minimized = true
	self:_closePopup()
	self:_hideRoot()
	local fb = self.Float
	if not self.FloatMoved then
		local p = self.Root.AbsolutePosition
		local vp = Library.Gui.AbsoluteSize
		fb.Position = UDim2.fromScale(math.clamp((p.X + 30) / vp.X, 0.03, 0.97), math.clamp((p.Y + 30) / vp.Y, 0.05, 0.95))
	end
	fb.Visible = true
	self:_paintFloat()
end

function Window:Restore()
	local st = self.State
	st.Minimized = false
	st.Hidden = false
	self:_showRoot()
	if not self.AlwaysFloat then
		self.Float.Visible = false
	end
	self:_paintFloat()
end

function Window:Toggle()
	local st = self.State
	if st.Minimized or st.Hidden then
		self:Restore()
	else
		st.Hidden = true
		self:_closePopup()
		self:_hideRoot()
		if self.AlwaysFloat then
			self.Float.Visible = true
		end
		self:_paintFloat()
	end
end

function Window:Notify(opts)
	return Library:Notify(opts)
end

function Window:Dialog(opts)
	opts = opts or {}
	local overlay = new("TextButton", { Name = "Dialog", Size = UDim2.fromScale(1, 1), BackgroundColor3 = BLACK, BackgroundTransparency = 1, ZIndex = 60, Parent = self.Root })
	tween(overlay, 0.2, { BackgroundTransparency = 0.45 })
	local card = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(290, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 61, Bind = { BackgroundColor3 = "Panel" }, Parent = overlay })
	corner(card, RAD.Popup)
	stroke(card, "Stroke")
	pad(card, 16)
	vlist(card, 10)
	local sc = new("UIScale", { Scale = 0.92, Parent = card })
	tween(sc, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
	new("TextLabel", { Size = UDim2.new(1, 0, 0, 16), Text = opts.Title or "Confirm", FontFace = F.Bold, TextSize = 14, LayoutOrder = 1, Parent = card })
	if opts.Content and opts.Content ~= "" then
		new("TextLabel", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = opts.Content, TextSize = 12, TextWrapped = true, LayoutOrder = 2, Bind = { TextColor3 = "Muted" }, Parent = card })
	end
	local row = new("Frame", { Size = UDim2.new(1, 0, 0, ROW_H), BackgroundTransparency = 1, LayoutOrder = 3, Parent = card })
	hlist(row, 8)
	local closed = false
	local function close(res)
		if closed then
			return
		end
		closed = true
		local at = table.find(self.Dialogs, close)
		if at then
			table.remove(self.Dialogs, at)
		end
		tween(overlay, 0.15, { BackgroundTransparency = 1 })
		tween(sc, 0.15, { Scale = 0.92 })
		task.delay(0.16, function()
			overlay:Destroy()
		end)
		if opts.Callback then
			pcall(opts.Callback, res)
		end
		if res and opts.OnConfirm then
			pcall(opts.OnConfirm)
		elseif not res and opts.OnCancel then
			pcall(opts.OnCancel)
		end
	end
	table.insert(self.Dialogs, close)
	local cancel = new("TextButton", { Size = UDim2.new(0.5, -4, 1, 0), Text = opts.CancelText or "Cancel", TextXAlignment = Enum.TextXAlignment.Center, BackgroundTransparency = 0, LayoutOrder = 1, ZIndex = 62, Bind = { BackgroundColor3 = "Input", TextColor3 = "SubText" }, Parent = row })
	corner(cancel, RAD.Button)
	local ok = new("TextButton", { Size = UDim2.new(0.5, -4, 1, 0), Text = opts.ConfirmText or "Confirm", TextXAlignment = Enum.TextXAlignment.Center, BackgroundTransparency = 0, LayoutOrder = 2, ZIndex = 62, Bind = { BackgroundColor3 = "Input", TextColor3 = "Text" }, Parent = row })
	corner(ok, RAD.Button)
	cancel.MouseButton1Click:Connect(function()
		close(false)
	end)
	ok.MouseButton1Click:Connect(function()
		close(true)
	end)
	return { Close = close }
end

function Window:Loading(text)
	local ov = new("Frame", { Name = "Loading", Size = UDim2.fromScale(1, 1), BackgroundColor3 = BLACK, BackgroundTransparency = 1, ZIndex = 70, Active = true, Parent = self.Root })
	tween(ov, 0.2, { BackgroundTransparency = 0.4 })
	local box = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(0, 0), AutomaticSize = Enum.AutomaticSize.XY, BackgroundTransparency = 1, Parent = ov })
	vlist(box, 8, Enum.HorizontalAlignment.Center)
	local sp = spinner(box, 26, 3)
	sp.LayoutOrder = 1
	local lbl = new("TextLabel", { Size = UDim2.fromOffset(0, 14), AutomaticSize = Enum.AutomaticSize.X, Text = text or "Loading...", TextXAlignment = Enum.TextXAlignment.Center, LayoutOrder = 2, Bind = { TextColor3 = "SubText" }, Parent = box })
	return {
		Stop = function()
			tween(ov, 0.15, { BackgroundTransparency = 1 })
			task.delay(0.16, function()
				ov:Destroy()
			end)
		end,
		SetText = function(t)
			lbl.Text = t
		end,
	}
end

function Window:SetTheme(name)
	if Library:SetTheme(name) then
		self:_syncSettings()
		return true
	end
	return false
end

function Window:SetAccent(color)
	Library:SetAccent(color)
	self:_syncSettings()
end

function Window:SetBackground(img, transparency)
	local bg = self.Bg
	if not img or img == "" then
		bg.Image = ""
		bg.ImageTransparency = 1
		return
	end
	local direct = type(img) == "number" or string.match(img, "^%d+$") or string.find(img, "^rbxasset") or string.find(img, "^https?:")
	if direct then
		bg.ScaleType = Enum.ScaleType.Crop
		bg.ImageColor3 = WHITE
		bg.Image = assetUrl(img)
	else
		bg.ScaleType = Enum.ScaleType.Tile
		bg.TileSize = UDim2.fromOffset(72, 72)
		bg.ImageColor3 = Theme.Accent
		setIcon(bg, img)
	end
	bg.ImageTransparency = transparency or 0.92
end

function Window:SetUser(info)
	info = info or {}
	self.UserCard.Visible = true
	if info.Name then
		self.UserName.Text = info.Name
	end
	if info.Info then
		self.UserInfo.Text = info.Info
	end
	if info.Avatar ~= nil or info.UserId then
		buildAvatar(self.Avatar, info.Avatar, info.UserId)
	end
	self:_layoutSide(false)
end

function Window:SetToggleKey(k)
	self.ToggleKey = keyFrom(k) or self.ToggleKey
end

function Window:SetTitle(title, subtitle)
	if title then
		self.Cfg.Title = title
		refreshTheme()
	end
	if subtitle then
		self.Subtitle.Text = subtitle
	end
end

function Window:ListConfigs()
	local out = {}
	pcall(function()
		local folder = self.Cfg.ConfigFolder or "SCUI"
		if listfiles and isfolder and isfolder(folder) then
			for _, p in ipairs(listfiles(folder)) do
				local n = string.match(p, "([^/\\]+)%.json$")
				if n then
					out[#out + 1] = n
				end
			end
		end
	end)
	return out
end

function Window:SaveConfig(name)
	name = name or "default"
	local ok, err = pcall(function()
		local folder = self.Cfg.ConfigFolder or "SCUI"
		if makefolder and isfolder and not isfolder(folder) then
			makefolder(folder)
		end
		local st = self.State
		local data = {
			Theme = Library.ThemeName, Accent = Library.CustomAccent and Library.CustomAccent:ToHex() or nil,
			UI = { Scale = st.UserScale, Compact = st.IconsOnly },
			Flags = {},
		}
		for flag, el in pairs(Library.Options) do
			if el.SaveFlag then
				local v = el:Get()
				if v ~= nil then
					local sv = serialize(v)
					if el.Kind == "ColorPicker" and type(sv) == "table" and el.Alpha and el.Alpha > 0 then
						sv.__a = el.Alpha
					end
					data.Flags[flag] = sv
				end
			end
		end
		writefile(folder .. "/" .. name .. ".json", HttpService:JSONEncode(data))
	end)
	return ok, err
end

function Window:LoadConfig(name)
	name = name or "default"
	local ok, err = pcall(function()
		local path = (self.Cfg.ConfigFolder or "SCUI") .. "/" .. name .. ".json"
		if not (isfile and isfile(path)) then
			error("config not found: " .. name)
		end
		local data = HttpService:JSONDecode(readfile(path))
		if data.Theme then
			Library:SetTheme(data.Theme)
		end
		if data.Accent then
			Library:SetAccent(Color3.fromHex(data.Accent))
		end
		for flag, val in pairs(data.Flags or {}) do
			local el = Library.Options[flag]
			if el and el.Set then
				pcall(el.Set, el, deserialize(val), nil, type(val) == "table" and val.__a or nil)
			end
		end
		local ui = data.UI or {}
		if ui.Scale then
			self.State.UserScale = ui.Scale
			self:ApplyScale()
		end
		if ui.Compact ~= nil then
			self.State.IconsOnly = ui.Compact
		elseif ui.IconsOnly ~= nil then
			self.State.IconsOnly = ui.IconsOnly
		end
		self:_layoutSide(true)
		self:_syncSettings()
	end)
	return ok, err
end

function Window:BuildSettingsTab(opts)
	opts = opts or {}
	local tab = self:AddTab({ Title = opts.Title or "Settings", Icon = opts.Icon or "settings", Description = opts.Description or "Interface, theme and configs" })
	local ui = tab:AddSubTab({ Title = opts.SubTitle or "Interface", Icon = "sliders-horizontal" })
	local R = {}
	self.SettingsRefs = R
	local th = ui:AddSection({ Title = "Theme", Icon = "palette", Side = "Left" })
	R.Theme = th:AddDropdown({ Title = "Theme", Values = Library.ThemeOrder, Default = Library.ThemeName, Tooltip = "Switch the interface theme.", Save = false, Callback = function(v) self:SetTheme(v) end })
	R.Accent = th:AddColorPicker({ Title = "Accent color", Default = Theme.Accent, Tooltip = "Pick a custom accent color.", Save = false, Callback = function(c) self:SetAccent(c) end })
	local win = ui:AddSection({ Title = "Window", Icon = "layout-grid", Side = "Left" })
	R.Scale = win:AddSlider({ Title = "UI scale", Min = 0.6, Max = 1.5, Increment = 0.05, Default = self.State.UserScale, Save = false, Tooltip = "Scale the whole interface.", Callback = function(v) self:SetScale(v) end })
	R.Compact = win:AddToggle({ Title = "Compact mode", Default = self.State.IconsOnly, Save = false, Tooltip = "Icons-only sidebar.", Callback = function(v) self:SetCompact(v) end })
	R.Key = win:AddKeybind({ Title = "Menu key", Default = self.ToggleKey, Save = false, Tooltip = "Show or hide the window.", Changed = function(k) if k then self:SetToggleKey(k) end end })
	win:AddButton({ Title = "Minimize to floating button", Callback = function() self:Minimize() end })
	local bgS = ui:AddSection({ Title = "Background", Icon = "palette", Side = "Right" })
	R.BgInput = bgS:AddInput({ Title = "Image or icon", Placeholder = "rbxassetid or icon name", Save = false, Tooltip = "Use an asset id, or an icon name from the icon provider.", Callback = function(t) self:SetBackground(t, 1 - R.Opacity:Get() / 100) end })
	R.Opacity = bgS:AddSlider({ Title = "Opacity", Min = 0, Max = 100, Default = 8, Suffix = "%", Save = false, Callback = function(v) self:SetBackground(R.BgInput:Get(), 1 - v / 100) end })
	bgS:AddButton({ Title = "Clear background", Callback = function() R.BgInput:Set("", true) self:SetBackground(nil) end })
	local cfgS = ui:AddSection({ Title = "Config", Icon = "folder-cog", Side = "Right" })
	R.CfgName = cfgS:AddInput({ Title = "Config name", Default = "default", Save = false })
	R.CfgList = cfgS:AddDropdown({ Title = "Saved configs", Values = self:ListConfigs(), Placeholder = "None found", Save = false, Callback = function(v) if v then R.CfgName:Set(v, true) end end })
	cfgS:AddButton({ Title = "Save config", Style = "Accent", Callback = function()
		local ok, err = self:SaveConfig(R.CfgName:Get())
		R.CfgList:SetValues(self:ListConfigs())
		Library:Notify({ Title = ok and "Config saved" or "Save failed", Content = ok and tostring(R.CfgName:Get()) or tostring(err), Type = ok and "Success" or "Error" })
	end })
	cfgS:AddButton({ Title = "Load config", Callback = function()
		local ok, err = self:LoadConfig(R.CfgName:Get())
		Library:Notify({ Title = ok and "Config loaded" or "Load failed", Content = ok and tostring(R.CfgName:Get()) or tostring(err), Type = ok and "Success" or "Error" })
	end })
	R.Ready = true
	return tab
end

function Window:Destroy()
	for _, c in ipairs(self.Conns) do
		c:Disconnect()
	end
	self.Root:Destroy()
	self.Float:Destroy()
	local at = table.find(Library.Windows, self)
	if at then
		table.remove(Library.Windows, at)
	end
end

local function bindInput(W)
	local st = W.State
	W:Connect(W.Root.MouseEnter, function()
		st.Hover = true
	end)
	W:Connect(W.Root.MouseLeave, function()
		st.Hover = false
	end)
	W:Connect(UserInputService.InputBegan, function(input)
		if input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end
		local k = input.KeyCode
		local typing = UserInputService:GetFocusedTextBox() ~= nil
		local ctrl = UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl) or UserInputService:IsKeyDown(Enum.KeyCode.LeftMeta) or UserInputService:IsKeyDown(Enum.KeyCode.RightMeta)
		if k == W.ToggleKey and not typing then
			W:Toggle()
			return
		end
		if st.Hidden or st.Minimized then
			return
		end
		if ctrl and k == Enum.KeyCode.K then
			W:FocusSearch()
			return
		end
		local S = W.Search
		if k == Enum.KeyCode.Escape then
			if #W.Dialogs > 0 then
				W.Dialogs[#W.Dialogs](false)
			elseif W.PopupFrame then
				W:_closePopup()
			elseif S.Pop.Visible then
				S.Box:ReleaseFocus()
				W:_closeSearch()
			elseif W.Quick.Frame.Visible then
				W:_toggleQuick(false)
			end
			return
		end
		if S.Box:IsFocused() then
			local n = #S.Items
			if n > 0 and (k == Enum.KeyCode.Down or k == Enum.KeyCode.Up) then
				S.Sel = ((S.Sel - 1 + (k == Enum.KeyCode.Down and 1 or -1)) % n) + 1
				W:_paintSearch(true)
			end
			return
		end
		if typing or not st.Hover or #W.Tabs == 0 then
			return
		end
		local tabs = W.Tabs
		local i = table.find(tabs, W.Active) or 1
		if k == Enum.KeyCode.Up then
			W:SelectTab(tabs[(i - 2) % #tabs + 1])
		elseif k == Enum.KeyCode.Down then
			W:SelectTab(tabs[i % #tabs + 1])
		elseif (k == Enum.KeyCode.Left or k == Enum.KeyCode.Right) and W.Active then
			local subs = {}
			for _, s in ipairs(W.Active.Subs) do
				if s.Explicit then
					subs[#subs + 1] = s
				end
			end
			if #subs > 1 then
				local j = table.find(subs, W.Active.ActiveSub) or 1
				W.Active:SelectSub(subs[(j - 1 + (k == Enum.KeyCode.Right and 1 or -1)) % #subs + 1])
			end
		end
	end)
end

function Library:CreateWindow(cfg)
	cfg = cfg or {}
	if cfg.ToastPosition then
		Library.ToastAnchor = cfg.ToastPosition
	end
	if cfg.Font then
		Library.UseInter = string.lower(tostring(cfg.Font)) == "inter"
		initFonts()
	end
	ensureGui()
	if cfg.IconPack then
		Library.IconProvider.DefaultIconPack = cfg.IconPack
	end
	if cfg.Theme then
		Library:SetTheme(cfg.Theme)
	end
	if cfg.Accent then
		Library:SetAccent(cfg.Accent)
	end
	local W = setmetatable({
		Cfg = cfg, LastCompact = false, Tabs = {}, Rows = {}, Index = {}, Recent = {}, Conns = {}, Compactables = {}, Dialogs = {},
		ToggleKey = keyFrom(cfg.ToggleKey) or Enum.KeyCode.RightShift,
		State = {
			Collapsed = false, IconsOnly = cfg.Compact == true or cfg.IconsOnly == true, Compact = false,
			Minimized = false, Hidden = false, UserScale = cfg.Scale or 1, Fit = 1, Hover = false, SideW = SIDE_W,
		},
	}, Window)
	buildRoot(W)
	buildSidebar(W)
	buildMain(W)
	buildSearch(W)
	buildFloat(W)
	buildGrip(W)
	bindInput(W)
	if cfg.Background then
		W:SetBackground(cfg.Background, cfg.BackgroundTransparency)
	end
	W:Connect(Library.Gui:GetPropertyChangedSignal("AbsoluteSize"), function()
		W:ApplyScale()
	end)
	W.AlwaysFloat = cfg.FloatingButton == true or (cfg.FloatingButton == nil and UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled)
	W.Float.Visible = W.AlwaysFloat
	W:_layoutSide(false)
	table.insert(Library.Windows, W)
	Library:_syncToastScale()
	W:_paintFloat()
	return W
end

function Library:Unload()
	for _, w in ipairs(Library.Windows) do
		for _, c in ipairs(w.Conns) do
			c:Disconnect()
		end
	end
	for _, c in ipairs(Library.Connections) do
		c:Disconnect()
	end
	Library.Windows = {}
	if Library.Gui then
		Library.Gui:Destroy()
	end
end

return Library
