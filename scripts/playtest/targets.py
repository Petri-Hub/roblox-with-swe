"""What `use`, `walk` and `teleport` point at, and the Luau that uses a ProximityPrompt."""

import luau

# Installed when Play starts, so a prompt that is already showing is known.
WATCH = """
if _G.playtestShown then return "ok" end
_G.playtestShown, _G.playtestUsed = {}, {}
local service = game:GetService("ProximityPromptService")
service.PromptShown:Connect(function(prompt) _G.playtestShown[prompt] = true end)
service.PromptHidden:Connect(function(prompt) _G.playtestShown[prompt] = nil end)
service.PromptTriggered:Connect(function(prompt) _G.playtestUsed[prompt] = (_G.playtestUsed[prompt] or 0) + 1 end)
return "ok"
"""


def every(args):
    """Luau for the list of instances a target names."""
    if "tag" not in args:
        return f"{{ {args['expression']} }}"
    test = ""
    if args.get("attribute"):
        test = (f" if tostring(item:GetAttribute({luau.lua_string(args['attribute'])})) == "
                f"{luau.lua_string(args['value'])} then table.insert(found, item) end")
    return f"""(function()
    local found = {{}}
    for _, item in game:GetService("CollectionService"):GetTagged({luau.lua_string(args["tag"])}) do
        if item:IsDescendantOf(workspace) then{test or " table.insert(found, item)"} end
    end
    return found
end)()"""


def nearest(args, shown):
    """Luau for the one instance a target names: the closest, when a tag matches several."""
    if "tag" not in args:
        return args["expression"]
    return f"""(function()
    local from = game:GetService("Players").LocalPlayer.Character:GetPivot().Position
    local best, distance = nil, math.huge
    for _, item in {every(args)} do
        local at = item:IsA("PVInstance") and item:GetPivot().Position or item:IsA("Attachment") and item.WorldPosition
        if at and (at - from).Magnitude < distance then best, distance = item, (at - from).Magnitude end
    end
    assert(best, "nothing in the world matches {luau.safe(shown)}")
    return best
end)()"""


def stand_by_prompt(args, shown):
    """Puts the character where the prompt shows. Returns "ok KEY HOLD" or "E<why not>"."""
    return luau.PLAYER + f"""local name = "{luau.safe(shown)}"
local found, list = pcall(function() return {every(args)} end)
if not found then return "E" .. tostring(list) end
if #list == 0 then return "Enothing in the world matches " .. name end
""" + _STAND


_STAND = """
local root = character and character:FindFirstChild("HumanoidRootPart")
local humanoid = character and character:FindFirstChildOfClass("Humanoid")
if not root or not humanoid then return "Ethe character has not loaded" end
local function where(prompt)
    local at = prompt.Parent
    if at:IsA("Attachment") then return at.WorldPosition end
    if at:IsA("PVInstance") then return at:GetPivot().Position end
    return nil
end
if not game:GetService("ProximityPromptService").Enabled then
    return "Eprompts are switched off (ProximityPromptService.Enabled is false): is a panel still open?"
end
local prompts, disabled = {}, nil
for _, item in list do
    local mine = {}
    if item:IsA("ProximityPrompt") then table.insert(mine, item) end
    for _, child in item:GetDescendants() do
        if child:IsA("ProximityPrompt") then table.insert(mine, child) end
    end
    if #mine == 0 and item.Parent and item.Parent ~= workspace then
        for _, child in item.Parent:GetChildren() do
            if child:IsA("ProximityPrompt") then table.insert(mine, child) end
        end
    end
    for _, prompt in mine do
        if not where(prompt) then continue end
        if prompt.Enabled then table.insert(prompts, prompt) else disabled = prompt end
    end
end
if #prompts == 0 then
    if disabled then return "Ethe prompt " .. disabled:GetFullName() .. " is disabled" end
    return "Eno ProximityPrompt in " .. name .. ", its descendants or its parent"
end
-- E first, so a model that opens and hides is opened; name the other prompt to use it
table.sort(prompts, function(a, b)
    local first, second = a.KeyboardKeyCode == Enum.KeyCode.E, b.KeyboardKeyCode == Enum.KeyCode.E
    if first ~= second then return first end
    return (where(a) - root.Position).Magnitude < (where(b) - root.Position).Magnitude
end)
local prompt = prompts[1]
local target, reach = where(prompt), prompt.MaxActivationDistance
local stand = humanoid.HipHeight + root.Size.Y / 2
local ignore = RaycastParams.new()
ignore.FilterType = Enum.RaycastFilterType.Exclude
ignore.FilterDescendantsInstances = { character }
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
overlap.FilterDescendantsInstances = { character }
local side = (root.Position - target) * Vector3.new(1, 0, 1)
local first = side.Magnitude > 0.1 and math.atan2(side.Z, side.X) or 0
local spots, nearestSpot = {}, math.huge
for _, share in { 0.45, 0.65, 0.85, 0.25 } do
    for turn = 0, 7 do
        local angle = first + math.rad(45) * turn
        local flat = target + Vector3.new(math.cos(angle), 0, math.sin(angle)) * math.max(reach * share, 2)
        local ground = workspace:Raycast(Vector3.new(flat.X, target.Y + 2, flat.Z), Vector3.new(0, -30, 0), ignore)
        if not ground then continue end
        local spot = Vector3.new(flat.X, ground.Position.Y + stand, flat.Z)
        local free = true
        for _, part in workspace:GetPartBoundsInBox(CFrame.new(spot + Vector3.new(0, 0.2, 0)), Vector3.new(2, 4, 2), overlap) do
            if part.CanCollide then free = false break end
        end
        if not free then continue end
        nearestSpot = math.min(nearestSpot, (spot - target).Magnitude)
        if (spot - target).Magnitude <= reach - 0.2 then table.insert(spots, spot) end
    end
end
if #spots == 0 then
    if nearestSpot == math.huge then return "Ethere is no free spot to stand around " .. prompt:GetFullName() end
    return string.format("Etoo far: the closest free spot is %.0f studs from the prompt, its MaxActivationDistance is %.0f", nearestSpot, reach)
end
local winner
-- in first person the camera is the eyes, so it looks from there or the prompt is off screen
local eyes = player.CameraMode == Enum.CameraMode.LockFirstPerson
local began = os.clock()
for index, spot in spots do
    if os.clock() - began > 15 then break end
    local look = Vector3.new(target.X, spot.Y, target.Z)
    character:PivotTo(CFrame.lookAt(spot, look))
    root.AssemblyLinearVelocity = Vector3.zero
    local away = (spot - target).Unit
    local from = eyes and spot + Vector3.new(0, 1.5, 0) or spot + away * 4 + Vector3.new(0, 2.5, 0)
    workspace.CurrentCamera.CFrame = CFrame.lookAt(from, target)
    for _ = 1, index == 1 and 10 or 5 do
        task.wait(0.1)
        if _G.playtestShown[prompt] then
            task.wait(0.4) -- the server refuses a prompt until it has the new position too
            _G.playtestPrompt, _G.playtestBefore = prompt, _G.playtestUsed[prompt] or 0
            return "ok " .. prompt.KeyboardKeyCode.Name .. " " .. prompt.HoldDuration
        end
    end
    for other in _G.playtestShown do
        if other ~= prompt and other.KeyboardKeyCode == prompt.KeyboardKeyCode then winner = other end
    end
end
if winner then return "Ethe prompt is never shown: " .. winner:GetFullName() .. " wins the same key" end
return "Ethe prompt " .. prompt:GetFullName() .. " is never shown from " .. #spots .. " free spots in range: line of sight is blocked, or it is off screen"
"""

# What a finger on the prompt does, for a phone. It happens after this script has ended: Studio puts
# the camera back when a script returns, which would undo a screen opened while it ran.
TAP = """
local prompt = _G.playtestPrompt
task.delay(0.1, function()
    prompt:InputHoldBegin()
    task.wait(prompt.HoldDuration + 0.3)
    prompt:InputHoldEnd()
end)
return "ok" """

USED = """
local prompt = _G.playtestPrompt
for _ = 1, 10 do
    if (_G.playtestUsed[prompt] or 0) > _G.playtestBefore then return "ok" end
    task.wait(0.1)
end
return "no" """

# Studio's screen capture leaves out a SurfaceGui that is AlwaysOnTop, so it is switched off for the shot.
UNCOVER = """
_G.playtestOnTop = {}
for _, container in { game:GetService("Players").LocalPlayer.PlayerGui, workspace } do
    for _, gui in container:GetDescendants() do
        if gui:IsA("SurfaceGui") and gui.AlwaysOnTop then
            gui.AlwaysOnTop = false
            table.insert(_G.playtestOnTop, gui)
        end
    end
end
if #_G.playtestOnTop > 0 then task.wait(0.2) end
return "ok"
"""

RECOVER = """
for _, gui in _G.playtestOnTop or {} do gui.AlwaysOnTop = true end
return "ok"
"""


def point_on(expression):
    """Where to click the GuiObject an expression returns: "P x y", on a ScreenGui or a SurfaceGui."""
    return luau.PLAYER + f"""local found, object = pcall(function() return {expression} end)
if not found then return "E" .. tostring(object) end
if typeof(object) ~= "Instance" or not object:IsA("GuiObject") then return "Ethere is nothing to click: got " .. tostring(object) end
""" + _POINT


_POINT = """
local root = object:FindFirstAncestorWhichIsA("LayerCollector")
if not root then return "E" .. object:GetFullName() .. " is not on screen" end
local above = object.Parent
while above and above ~= root do
    if above:IsA("ScrollingFrame") then
        local top = object.AbsolutePosition.Y - above.AbsolutePosition.Y
        if top < 0 or top + object.AbsoluteSize.Y > above.AbsoluteWindowSize.Y then
            above.CanvasPosition += Vector2.new(0, top - 4)
            task.wait(0.2)
        end
    end
    above = above.Parent
end
local at = object.AbsolutePosition + object.AbsoluteSize / 2
if root:IsA("SurfaceGui") then
    local part = root.Adornee or root.Parent
    local normal = part.CFrame:VectorToWorldSpace(Vector3.FromNormalId(root.Face))
    local up = part.CFrame.UpVector
    local right = up:Cross(normal)
    local function extent(axis)
        local o = part.CFrame:VectorToObjectSpace(axis):Abs()
        return o.X * part.Size.X + o.Y * part.Size.Y + o.Z * part.Size.Z
    end
    local u, v = at.X / root.AbsoluteSize.X, at.Y / root.AbsoluteSize.Y
    local world = part.Position + normal * extent(normal) / 2 + right * (u - 0.5) * extent(right) + up * (0.5 - v) * extent(up)
    local screen, visible = workspace.CurrentCamera:WorldToScreenPoint(world)
    if not visible then return "E" .. object:GetFullName() .. " is outside the camera's view" end
    at = Vector2.new(screen.X, screen.Y)
elseif not root:IsA("ScreenGui") then
    return "Eonly buttons on a ScreenGui or a SurfaceGui can be clicked"
end
return string.format("P %d %d", at.X, at.Y)
"""
