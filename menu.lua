local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")

local TITLE = "antiwarelol"
local TOGGLE_KEY = Enum.KeyCode.RightShift
local MAX_WINDOW_SIZE = Vector2.new(820, 620)
local SCREEN_MARGIN = 8
local TWO_COLUMN_MIN_WIDTH = 560
local ROW_HEIGHT = 44
local TAP_DISTANCE = 8

local Theme = {
	Font = Enum.Font.Code,
	Text = Color3.fromRGB(255, 255, 255),
	DimText = Color3.fromRGB(160, 160, 160),
	Main = Color3.fromRGB(28, 28, 28),
	Background = Color3.fromRGB(20, 20, 20),
	Outline = Color3.fromRGB(50, 50, 50),
	Accent = Color3.fromRGB(0, 85, 255),
	Black = Color3.new(0, 0, 0),
}

-- Running the script again replaces the menu that is already open.
local env = getgenv and getgenv() or _G
if env.AntiwareMenu then
	env.AntiwareMenu:Unload()
end

local Menu = { Tabs = {}, Options = {}, Open = true }
local connections = {}

local function connect(signal, callback)
	local connection = signal:Connect(callback)
	table.insert(connections, connection)
	return connection
end

local function create(class, properties)
	local instance = Instance.new(class)
	for name, value in pairs(properties) do
		if name ~= "Parent" then
			instance[name] = value
		end
	end
	instance.Parent = properties.Parent
	return instance
end

-- Linoria's double border: a black line outside, a colored line inside.
local function createBox(class, properties, borderColor)
	properties.BorderSizePixel = 1
	properties.BorderColor3 = Theme.Black
	local outer = create(class, properties)
	local inner = create("Frame", {
		Name = "Inner",
		BackgroundColor3 = properties.BackgroundColor3,
		BorderColor3 = borderColor,
		BorderMode = Enum.BorderMode.Inset,
		BorderSizePixel = 1,
		Size = UDim2.fromScale(1, 1),
		Parent = outer,
	})
	return outer, inner
end

local function createLabel(properties)
	properties.BackgroundTransparency = 1
	properties.Font = Theme.Font
	properties.TextColor3 = properties.TextColor3 or Theme.Text
	properties.TextSize = properties.TextSize or 18
	properties.TextStrokeTransparency = 0
	properties.TextXAlignment = properties.TextXAlignment or Enum.TextXAlignment.Left
	properties.TextTruncate = Enum.TextTruncate.AtEnd
	return create("TextLabel", properties)
end

local function getGuiParent()
	if gethui then
		return gethui()
	end
	local canUseCoreGui = pcall(function()
		create("Folder", { Parent = CoreGui }):Destroy()
	end)
	if canUseCoreGui then
		return CoreGui
	end
	return Players.LocalPlayer:WaitForChild("PlayerGui")
end

local screenGui = create("ScreenGui", {
	Name = "AntiwareMenu",
	DisplayOrder = 1000,
	IgnoreGuiInset = true,
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = getGuiParent(),
})

---------------------------------------------------------------- Touch and mouse dragging

local activeDrag

local function onDrag(object, handlers)
	connect(object.InputBegan, function(input)
		-- A finger sliding onto the object also fires InputBegan, but not in the Begin state.
		if activeDrag or input.UserInputState ~= Enum.UserInputState.Begin then
			return
		end
		local inputType = input.UserInputType
		if inputType ~= Enum.UserInputType.Touch and inputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		activeDrag = {
			Input = input,
			IsMouse = inputType == Enum.UserInputType.MouseButton1,
			Start = input.Position,
			Handlers = handlers,
		}
		handlers.Began(input.Position, activeDrag.IsMouse)
	end)
end

connect(UserInputService.InputChanged, function(input)
	local drag = activeDrag
	if not drag then
		return
	end
	if input == drag.Input or (drag.IsMouse and input.UserInputType == Enum.UserInputType.MouseMovement) then
		drag.Handlers.Moved(input.Position - drag.Start, input.Position)
	end
end)

local function endDrag()
	local drag = activeDrag
	activeDrag = nil
	if drag and drag.Handlers.Ended then
		drag.Handlers.Ended()
	end
end

connect(UserInputService.InputEnded, function(input)
	local drag = activeDrag
	if not drag then
		return
	end
	if input == drag.Input or (drag.IsMouse and input.UserInputType == Enum.UserInputType.MouseButton1) then
		endDrag()
	end
end)

connect(UserInputService.WindowFocusReleased, endDrag)

local function clampToScreen(position, size)
	local screen = screenGui.AbsoluteSize
	return UDim2.fromOffset(
		math.clamp(position.X, 0, math.max(screen.X - size.X, 0)),
		math.clamp(position.Y, 0, math.max(screen.Y - size.Y, 0))
	)
end

---------------------------------------------------------------- Window

-- Modal frees the mouse in first-person games while the window is visible.
local window, windowInner = createBox("TextButton", {
	Name = "Window",
	AutoButtonColor = false,
	BackgroundColor3 = Theme.Main,
	Modal = true,
	Text = "",
	Parent = screenGui,
}, Theme.Accent)

local titleBar = create("Frame", {
	Name = "TitleBar",
	BackgroundTransparency = 1,
	Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
	Parent = windowInner,
})

createLabel({
	Position = UDim2.fromOffset(12, 0),
	Size = UDim2.new(1, -ROW_HEIGHT - 20, 1, 0),
	Text = TITLE,
	TextSize = 20,
	Parent = titleBar,
})

local closeButton = create("TextButton", {
	Name = "Close",
	AnchorPoint = Vector2.new(1, 0),
	BackgroundTransparency = 1,
	Font = Theme.Font,
	Position = UDim2.fromScale(1, 0),
	Size = UDim2.fromOffset(ROW_HEIGHT + 8, ROW_HEIGHT),
	Text = "X",
	TextColor3 = Theme.Text,
	TextSize = 22,
	Parent = titleBar,
})

local _, body = createBox("Frame", {
	Name = "Body",
	BackgroundColor3 = Theme.Background,
	Position = UDim2.fromOffset(8, ROW_HEIGHT),
	Size = UDim2.new(1, -16, 1, -ROW_HEIGHT - 8),
	Parent = windowInner,
}, Theme.Outline)

local tabBar = create("Frame", {
	Name = "TabBar",
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(8, 8),
	Size = UDim2.new(1, -16, 0, ROW_HEIGHT),
	Parent = body,
})

local _, pages = createBox("Frame", {
	Name = "Pages",
	BackgroundColor3 = Theme.Main,
	Position = UDim2.fromOffset(8, 8 + ROW_HEIGHT),
	Size = UDim2.new(1, -16, 1, -ROW_HEIGHT - 16),
	Parent = body,
}, Theme.Outline)

local openButton, openButtonInner = createBox("TextButton", {
	Name = "Open",
	AutoButtonColor = false,
	BackgroundColor3 = Theme.Main,
	Position = UDim2.fromOffset(12, 80),
	Size = UDim2.fromOffset(96, 52),
	Text = "",
	Visible = false,
	Parent = screenGui,
}, Theme.Accent)

createLabel({
	Size = UDim2.fromScale(1, 1),
	Text = "MENU",
	TextSize = 20,
	TextXAlignment = Enum.TextXAlignment.Center,
	Parent = openButtonInner,
})

function Menu:SetOpen(open)
	self.Open = open
	window.Visible = open
	openButton.Visible = not open
end

function Menu:Unload()
	for _, connection in ipairs(connections) do
		connection:Disconnect()
	end
	table.clear(connections)
	activeDrag = nil
	screenGui:Destroy()
	if env.AntiwareMenu == self then
		env.AntiwareMenu = nil
	end
end

local windowMoved = false
local windowStart

onDrag(titleBar, {
	Began = function()
		windowStart = Vector2.new(window.Position.X.Offset, window.Position.Y.Offset)
	end,
	Moved = function(delta)
		windowMoved = true
		window.Position = clampToScreen(windowStart + Vector2.new(delta.X, delta.Y), window.AbsoluteSize)
	end,
})

local openButtonStart
local openButtonDragged = false

onDrag(openButton, {
	Began = function()
		openButtonDragged = false
		openButtonStart = Vector2.new(openButton.Position.X.Offset, openButton.Position.Y.Offset)
	end,
	Moved = function(delta)
		if not openButtonDragged and delta.Magnitude < TAP_DISTANCE then
			return
		end
		openButtonDragged = true
		openButton.Position = clampToScreen(openButtonStart + Vector2.new(delta.X, delta.Y), openButton.AbsoluteSize)
	end,
})

connect(openButton.Activated, function()
	if not openButtonDragged then
		Menu:SetOpen(true)
	end
	openButtonDragged = false
end)

connect(closeButton.Activated, function()
	Menu:SetOpen(false)
end)

connect(UserInputService.InputBegan, function(input, gameProcessed)
	if not gameProcessed and input.KeyCode == TOGGLE_KEY then
		Menu:SetOpen(not Menu.Open)
	end
end)

---------------------------------------------------------------- Controls

local Groupbox = {}
Groupbox.__index = Groupbox

function Groupbox:_row(height)
	self.RowCount += 1
	return create("Frame", {
		BackgroundTransparency = 1,
		LayoutOrder = self.RowCount,
		Size = UDim2.new(1, 0, 0, height),
		Parent = self.Container,
	})
end

local function newOption(id, value, render, callback)
	assert(Menu.Options[id] == nil, "duplicate option id: " .. id)
	local option = { Value = value, Callback = callback }
	function option:SetValue(newValue)
		if newValue == self.Value then
			return
		end
		self.Value = newValue
		render(newValue)
		if self.Callback then
			task.spawn(self.Callback, newValue)
		end
	end
	function option:OnChanged(newCallback)
		self.Callback = newCallback
	end
	render(value)
	Menu.Options[id] = option
	return option
end

function Groupbox:AddLabel(text)
	return createLabel({
		Size = UDim2.fromScale(1, 1),
		Text = text,
		TextColor3 = Theme.DimText,
		Parent = self:_row(28),
	})
end

function Groupbox:AddButton(text, callback)
	local button, inner = createBox("TextButton", {
		AutoButtonColor = false,
		BackgroundColor3 = Theme.Main,
		Position = UDim2.fromOffset(1, 1),
		Size = UDim2.new(1, -2, 1, -2),
		Text = "",
		Parent = self:_row(ROW_HEIGHT),
	}, Theme.Outline)
	createLabel({
		Size = UDim2.fromScale(1, 1),
		Text = text,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = inner,
	})
	connect(button.MouseButton1Down, function()
		inner.BorderColor3 = Theme.Accent
	end)
	connect(button.InputEnded, function()
		inner.BorderColor3 = Theme.Outline
	end)
	connect(button.Activated, function()
		inner.BorderColor3 = Theme.Outline
		if callback then
			task.spawn(callback)
		end
	end)
	return button
end

function Groupbox:AddToggle(id, info)
	-- The whole row is the click target, not only the checkbox.
	local button = create("TextButton", {
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		Parent = self:_row(ROW_HEIGHT),
	})
	local _, fill = createBox("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = Theme.Main,
		Position = UDim2.new(0, 1, 0.5, 0),
		Size = UDim2.fromOffset(26, 26),
		Parent = button,
	}, Theme.Outline)
	local label = createLabel({
		Position = UDim2.fromOffset(38, 0),
		Size = UDim2.new(1, -38, 1, 0),
		Text = info.Text,
		Parent = button,
	})
	local option = newOption(id, info.Default == true, function(value)
		fill.BackgroundColor3 = value and Theme.Accent or Theme.Main
		label.TextColor3 = value and Theme.Text or Theme.DimText
	end, info.Callback)
	connect(button.Activated, function()
		option:SetValue(not option.Value)
	end)
	return option
end

function Groupbox:AddSlider(id, info)
	assert(info.Max > info.Min, "slider Max must be above Min: " .. id)
	local decimals = info.Rounding or 0
	local row = self:_row(66)
	createLabel({
		Size = UDim2.new(1, 0, 0, 24),
		Text = info.Text,
		Parent = row,
	})
	local bar, barInner = createBox("Frame", {
		BackgroundColor3 = Theme.Main,
		Position = UDim2.fromOffset(1, 27),
		Size = UDim2.new(1, -2, 0, 36),
		Parent = row,
	}, Theme.Outline)
	local fill = create("Frame", {
		BackgroundColor3 = Theme.Accent,
		BorderSizePixel = 0,
		Parent = barInner,
	})
	local valueLabel = createLabel({
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 2,
		Parent = barInner,
	})

	local function round(value)
		local power = 10 ^ decimals
		return math.clamp(math.floor(value * power + 0.5) / power, info.Min, info.Max)
	end

	local format = "%." .. decimals .. "f%s / %." .. decimals .. "f%s"
	local suffix = info.Suffix or ""
	local option = newOption(id, round(info.Default or info.Min), function(value)
		fill.Size = UDim2.fromScale((value - info.Min) / (info.Max - info.Min), 1)
		valueLabel.Text = string.format(format, value, suffix, info.Max, suffix)
	end, info.Callback)

	local setValue = option.SetValue
	function option:SetValue(value)
		setValue(self, round(value))
	end

	local function setFromX(x)
		local alpha = math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
		option:SetValue(info.Min + (info.Max - info.Min) * alpha)
	end

	-- A touch may be the start of a page scroll, so it only grabs the slider once it moves sideways.
	local page = self.Page
	local state, startX
	onDrag(bar, {
		Began = function(position, isMouse)
			startX = position.X
			state = isMouse and "sliding" or "undecided"
			if isMouse then
				setFromX(startX)
			end
		end,
		Moved = function(delta, position)
			if state == "undecided" and delta.Magnitude >= TAP_DISTANCE then
				state = math.abs(delta.X) >= math.abs(delta.Y) and "sliding" or "scrolling"
				page.ScrollingEnabled = state ~= "sliding"
			end
			if state == "sliding" then
				setFromX(position.X)
			end
		end,
		Ended = function()
			if state == "undecided" then
				setFromX(startX)
			end
			page.ScrollingEnabled = true
		end,
	})
	return option
end

function Groupbox:AddDropdown(id, info)
	assert(#info.Values > 0, "dropdown needs at least one value: " .. id)
	local closedHeight = 26 + ROW_HEIGHT
	local row = self:_row(closedHeight)
	createLabel({
		Size = UDim2.new(1, 0, 0, 24),
		Text = info.Text,
		Parent = row,
	})
	local button, inner = createBox("TextButton", {
		AutoButtonColor = false,
		BackgroundColor3 = Theme.Main,
		Position = UDim2.fromOffset(1, 27),
		Size = UDim2.new(1, -2, 0, ROW_HEIGHT - 2),
		Text = "",
		Parent = row,
	}, Theme.Outline)
	local valueLabel = createLabel({
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(1, -44, 1, 0),
		Parent = inner,
	})
	local arrow = createLabel({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, 34, 1, 0),
		Text = "+",
		TextSize = 22,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = inner,
	})

	-- The list expands in place and pushes later controls down, so it can't be clipped on a small screen.
	local list = create("Frame", {
		BackgroundColor3 = Theme.Main,
		BorderColor3 = Theme.Outline,
		BorderSizePixel = 1,
		Position = UDim2.fromOffset(1, closedHeight + 1),
		Size = UDim2.new(1, -2, 0, #info.Values * ROW_HEIGHT),
		Visible = false,
		Parent = row,
	})

	local function setExpanded(expanded)
		list.Visible = expanded
		arrow.Text = expanded and "-" or "+"
		inner.BorderColor3 = expanded and Theme.Accent or Theme.Outline
		local listHeight = expanded and #info.Values * ROW_HEIGHT + 2 or 0
		row.Size = UDim2.new(1, 0, 0, closedHeight + listHeight)
	end

	local option
	local entries = {}
	for index, value in ipairs(info.Values) do
		local entry = create("TextButton", {
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(0, (index - 1) * ROW_HEIGHT),
			Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
			Text = "",
			Parent = list,
		})
		entries[value] = createLabel({
			Position = UDim2.fromOffset(10, 0),
			Size = UDim2.new(1, -20, 1, 0),
			Text = value,
			Parent = entry,
		})
		connect(entry.Activated, function()
			option:SetValue(value)
			setExpanded(false)
		end)
	end

	option = newOption(id, info.Default or info.Values[1], function(selected)
		valueLabel.Text = selected
		for value, label in pairs(entries) do
			label.TextColor3 = value == selected and Theme.Accent or Theme.Text
		end
	end, info.Callback)

	connect(button.Activated, function()
		setExpanded(not list.Visible)
	end)
	return option
end

function Groupbox:AddInput(id, info)
	local row = self:_row(26 + ROW_HEIGHT)
	createLabel({
		Size = UDim2.new(1, 0, 0, 24),
		Text = info.Text,
		Parent = row,
	})
	local _, inner = createBox("Frame", {
		BackgroundColor3 = Theme.Main,
		Position = UDim2.fromOffset(1, 27),
		Size = UDim2.new(1, -2, 0, ROW_HEIGHT - 2),
		Parent = row,
	}, Theme.Outline)
	local box = create("TextBox", {
		BackgroundTransparency = 1,
		ClearTextOnFocus = false,
		ClipsDescendants = true,
		Font = Theme.Font,
		PlaceholderColor3 = Theme.DimText,
		PlaceholderText = info.Placeholder or "",
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(1, -20, 1, 0),
		TextColor3 = Theme.Text,
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = inner,
	})
	local option = newOption(id, info.Default or "", function(value)
		box.Text = value
	end, info.Callback)
	connect(box.Focused, function()
		inner.BorderColor3 = Theme.Accent
	end)
	connect(box.FocusLost, function()
		inner.BorderColor3 = Theme.Outline
		option:SetValue(box.Text)
	end)
	return option
end

---------------------------------------------------------------- Tabs and layout

local tabs = {}
local twoColumns = true

local Tab = {}
Tab.__index = Tab

function Tab:_layout()
	local leftHeight = self.Left.List.AbsoluteContentSize.Y
	local rightHeight = self.Right.List.AbsoluteContentSize.Y
	local left, right = self.Left.Frame, self.Right.Frame
	local contentHeight
	if twoColumns then
		left.Position = UDim2.fromOffset(8, 8)
		left.Size = UDim2.new(0.5, -14, 0, leftHeight)
		right.Position = UDim2.new(0.5, 2, 0, 8)
		right.Size = UDim2.new(0.5, -14, 0, rightHeight)
		contentHeight = math.max(leftHeight, rightHeight)
	else
		local gap = leftHeight > 0 and rightHeight > 0 and 10 or 0
		left.Position = UDim2.fromOffset(8, 8)
		left.Size = UDim2.new(1, -20, 0, leftHeight)
		right.Position = UDim2.fromOffset(8, 8 + leftHeight + gap)
		right.Size = UDim2.new(1, -20, 0, rightHeight)
		contentHeight = leftHeight + gap + rightHeight
	end
	self.Page.CanvasSize = UDim2.fromOffset(0, contentHeight + 16)
end

function Tab:Select()
	for _, tab in ipairs(tabs) do
		local selected = tab == self
		tab.Page.Visible = selected
		tab.ButtonInner.BackgroundColor3 = selected and Theme.Main or Theme.Background
		tab.Label.TextColor3 = selected and Theme.Text or Theme.DimText
		tab.Underline.Visible = selected
	end
end

function Tab:_addGroupbox(column, title)
	column.Count += 1
	local outer, inner = createBox("Frame", {
		Name = title,
		BackgroundColor3 = Theme.Background,
		LayoutOrder = column.Count,
		Parent = column.Frame,
	}, Theme.Outline)
	create("Frame", {
		BackgroundColor3 = Theme.Accent,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 2),
		Parent = inner,
	})
	createLabel({
		Position = UDim2.fromOffset(10, 4),
		Size = UDim2.new(1, -20, 0, 28),
		Text = title,
		Parent = inner,
	})
	local container = create("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(10, 36),
		Size = UDim2.new(1, -20, 1, -46),
		Parent = inner,
	})
	local list = create("UIListLayout", {
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = container,
	})
	local function resize()
		outer.Size = UDim2.new(1, 0, 0, list.AbsoluteContentSize.Y + 48)
	end
	connect(list:GetPropertyChangedSignal("AbsoluteContentSize"), resize)
	resize()
	return setmetatable({ Container = container, Page = self.Page, RowCount = 0 }, Groupbox)
end

function Tab:AddLeftGroupbox(title)
	return self:_addGroupbox(self.Left, title)
end

function Tab:AddRightGroupbox(title)
	return self:_addGroupbox(self.Right, title)
end

function Menu:AddTab(name)
	local button, buttonInner = createBox("TextButton", {
		Name = name,
		AutoButtonColor = false,
		BackgroundColor3 = Theme.Background,
		Text = "",
		Parent = tabBar,
	}, Theme.Outline)
	local label = createLabel({
		Size = UDim2.fromScale(1, 1),
		Text = name,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = buttonInner,
	})
	local underline = create("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		BackgroundColor3 = Theme.Accent,
		BorderSizePixel = 0,
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 3),
		Parent = buttonInner,
	})
	local page = create("ScrollingFrame", {
		Name = name,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.fromOffset(0, 0),
		ScrollBarImageColor3 = Theme.Accent,
		ScrollBarThickness = 6,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Size = UDim2.fromScale(1, 1),
		Parent = pages,
	})

	local tab = setmetatable({
		Button = button,
		ButtonInner = buttonInner,
		Label = label,
		Underline = underline,
		Page = page,
	}, Tab)

	for _, side in ipairs({ "Left", "Right" }) do
		local frame = create("Frame", {
			Name = side,
			BackgroundTransparency = 1,
			Parent = page,
		})
		local list = create("UIListLayout", {
			Padding = UDim.new(0, 10),
			SortOrder = Enum.SortOrder.LayoutOrder,
			Parent = frame,
		})
		tab[side] = { Frame = frame, List = list, Count = 0 }
	end
	for _, side in ipairs({ "Left", "Right" }) do
		connect(tab[side].List:GetPropertyChangedSignal("AbsoluteContentSize"), function()
			tab:_layout()
		end)
	end

	table.insert(tabs, tab)
	self.Tabs[name] = tab
	for index, other in ipairs(tabs) do
		other.Button.Position = UDim2.new((index - 1) / #tabs, 1, 0, 0)
		other.Button.Size = UDim2.new(1 / #tabs, -2, 1, 0)
	end
	connect(button.Activated, function()
		tab:Select()
	end)
	tab:_layout()
	tabs[1]:Select()
	return tab
end

local function fitToScreen()
	local screen = screenGui.AbsoluteSize
	local size = Vector2.new(
		math.max(math.min(screen.X - SCREEN_MARGIN * 2, MAX_WINDOW_SIZE.X), 0),
		math.max(math.min(screen.Y - SCREEN_MARGIN * 2, MAX_WINDOW_SIZE.Y), 0)
	)
	local position = Vector2.new(window.Position.X.Offset, window.Position.Y.Offset)
	if not windowMoved then
		position = (screen - size) / 2
	end
	window.Size = UDim2.fromOffset(size.X, size.Y)
	window.Position = clampToScreen(position, size)
	openButton.Position = clampToScreen(
		Vector2.new(openButton.Position.X.Offset, openButton.Position.Y.Offset),
		Vector2.new(openButton.Size.X.Offset, openButton.Size.Y.Offset)
	)
	twoColumns = size.X >= TWO_COLUMN_MIN_WIDTH
	for _, tab in ipairs(tabs) do
		tab:_layout()
	end
end

connect(screenGui:GetPropertyChangedSignal("AbsoluteSize"), fitToScreen)
fitToScreen()

---------------------------------------------------------------- Menu content (controls only, nothing is attached to them)

local main = Menu:AddTab("Main")

local left = main:AddLeftGroupbox("Left")
left:AddToggle("Toggle1", { Text = "Toggle 1" })
left:AddToggle("Toggle2", { Text = "Toggle 2", Default = true })
left:AddSlider("Slider1", { Text = "Slider", Min = 0, Max = 100, Default = 50 })
left:AddButton("Button")

local right = main:AddRightGroupbox("Right")
right:AddDropdown("Dropdown1", { Text = "Dropdown", Values = { "Option 1", "Option 2", "Option 3" } })
right:AddInput("Input1", { Text = "Text input", Placeholder = "Type here" })
right:AddLabel("Label")

local settings = Menu:AddTab("Settings"):AddLeftGroupbox("Menu")
settings:AddLabel("PC key: " .. TOGGLE_KEY.Name)
settings:AddButton("Unload", function()
	Menu:Unload()
end)

env.AntiwareMenu = Menu
return Menu
