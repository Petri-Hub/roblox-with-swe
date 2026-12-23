"""The Luau sent to Studio. Every snippet returns one string."""

import json

# So a target or an expression can say `player` and `character`, like any step's code.
PLAYER = (
    'local player = game:GetService("Players").LocalPlayer\n'
    "local character = player.Character\n"
)

# One line, so line 1 of a step's code stays line 1 of the chunk Studio sees.
_PREAMBLE = (
    'local __p = game:GetService("Players") '
    'local player = __p.LocalPlayer or __p:FindFirstChild("Player1") or __p:GetPlayers()[1] '
    'local player2 = __p:FindFirstChild("Player2") '
    "local character = player and player.Character local character2 = player2 and player2.Character "
    "local function __f() "
)
_SHOW = """
end
local function show(v, depth)
    if typeof(v) == "Instance" then return v:GetFullName() end
    if type(v) == "string" then return depth > 0 and string.format("%q", v) or v end
    if type(v) ~= "table" then return tostring(v) end
    if depth > 2 then return "{...}" end
    local out = {}
    for k, item in v do
        if #out == 20 then table.insert(out, "...") break end
        table.insert(out, (type(k) == "number" and "" or tostring(k) .. " = ") .. show(item, depth + 1))
    end
    return "{" .. table.concat(out, ", ") .. "}"
end
local r = table.pack(pcall(__f))
if not r[1] then return "E" .. tostring(r[2]) end
local out = {}
for i = 2, r.n do table.insert(out, show(r[i], 0)) end
return (r[2] and "T" or "F") .. table.concat(out, ", ")
"""


def step(code):
    """Runs a step's code. Returns "E<error>", or "T"/"F" (first value truthy) and the values."""
    return _PREAMBLE + code + _SHOW


def syntax(chunks):
    """Edit datamodel only: loadstring is not available while playing."""
    literals = ", ".join(lua_string(step(c)) for c in chunks)
    return f"""local out = {{}}
for i, source in {{ {literals} }} do
    local ok, message = loadstring(source)
    if not ok then table.insert(out, i .. "\\t" .. tostring(message)) end
end
return table.concat(out, "\\n")"""


def lua_string(text):
    out = text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("\r", "")
    return f'"{out}"'


CHARACTER_READY = """
local p = game:GetService("Players").LocalPlayer
local c = p and p.Character
return tostring(c ~= nil and c:FindFirstChild("HumanoidRootPart") ~= nil and c:FindFirstChildOfClass("Humanoid") ~= nil)
"""

# Where a character stands next to a target, on the side it is already on.
_BESIDE = PLAYER + """
local found, target = pcall(function() return {expression} end)
if not found then return "E" .. tostring(target) end
if typeof(target) ~= "Instance" then return "E{shown} is " .. typeof(target) .. ", not an instance" end
local root = character and character:FindFirstChild("HumanoidRootPart")
if not root then return "Ethe character has not loaded" end
local frame, size
if target:IsA("Model") then frame, size = target:GetBoundingBox()
elseif target:IsA("BasePart") then frame, size = target.CFrame, target.Size
elseif target:IsA("Attachment") then frame, size = target.WorldCFrame, Vector3.zero
else
    local part = target:FindFirstChildWhichIsA("BasePart", true)
    if not part then return "E{shown} has no part to stand beside" end
    frame, size = part.CFrame, part.Size
end
local half = frame:VectorToWorldSpace(Vector3.new(size.X, 0, 0) / 2):Abs()
    + frame:VectorToWorldSpace(Vector3.new(0, size.Y, 0) / 2):Abs()
    + frame:VectorToWorldSpace(Vector3.new(0, 0, size.Z) / 2):Abs()
local away = (root.Position - frame.Position) * Vector3.new(1, 0, 1)
away = if away.Magnitude < 0.1 then Vector3.zAxis else away.Unit
local reach = math.min(half.X / math.max(math.abs(away.X), 0.001), half.Z / math.max(math.abs(away.Z), 0.001))
local spot = frame.Position + away * (reach + 3)
spot = Vector3.new(spot.X, frame.Position.Y - half.Y + 3, spot.Z)
"""


def _beside(expression, shown):
    return _BESIDE.replace("{expression}", expression).replace("{shown}", safe(shown))


def approach(expression, shown):
    """The point beside a target, as "P x y z"."""
    return _beside(expression, shown) + 'return string.format("P %f %f %f", spot.X, spot.Y, spot.Z)'


def teleport_beside(expression, shown):
    return _beside(expression, shown) + """
character:PivotTo(CFrame.lookAt(spot, Vector3.new(frame.Position.X, spot.Y, frame.Position.Z)))
root.AssemblyLinearVelocity = Vector3.zero
return "ok"
"""


def teleport_point(point):
    return f"""local character = game:GetService("Players").LocalPlayer.Character
local root = character and character:FindFirstChild("HumanoidRootPart")
if not root then return "Ethe character has not loaded" end
character:PivotTo(root.CFrame.Rotation + Vector3.new({_vector(point)}))
root.AssemblyLinearVelocity = Vector3.zero
return "ok"
"""


def distance_to(point):
    return f"""local c = game:GetService("Players").LocalPlayer.Character
if not c then return "-1" end
return tostring(((c:GetPivot().Position - Vector3.new({_vector(point)})) * Vector3.new(1, 0, 1)).Magnitude)"""


def find_gui(path):
    """"ok X Y", the viewport point to click, when the GUI object is there and visible; otherwise
    what is wrong with it. On a SurfaceGui the point is projected from the part it is drawn on."""
    names = ", ".join(lua_string(n) for n in path)
    return f"""local at = game:GetService("Players").LocalPlayer.PlayerGui
local seen = "PlayerGui"
for _, name in {{ {names} }} do
    local nxt = at:FindFirstChild(name)
    if not nxt then
        local children = {{}}
        for _, child in at:GetChildren() do table.insert(children, child.Name) end
        return name .. " is not in " .. seen .. ", which has: " .. table.concat(children, ", ", 1, math.min(#children, 12))
    end
    at, seen = nxt, seen .. "." .. name
    if (at:IsA("GuiObject") and not at.Visible) or (at:IsA("ScreenGui") and not at.Enabled) then
        return seen .. " is hidden"
    end
end
if not at:IsA("GuiObject") then return seen .. " is a " .. at.ClassName .. ", not something to click" end
local gui = at:FindFirstAncestorOfClass("SurfaceGui")
if not gui then
    local at2 = at.AbsolutePosition + at.AbsoluteSize / 2 + game:GetService("GuiService"):GetGuiInset()
    return string.format("ok %d %d", at2.X, at2.Y)
end
local part = gui.Adornee or gui.Parent
local normal = part.CFrame:VectorToWorldSpace(Vector3.FromNormalId(gui.Face))
local up = part.CFrame.UpVector
if gui.Face == Enum.NormalId.Top or gui.Face == Enum.NormalId.Bottom then
    up = part.CFrame.LookVector * (gui.Face == Enum.NormalId.Top and 1 or -1)
end
local right = up:Cross(normal)
local function extent(axis)
    local o = part.CFrame:VectorToObjectSpace(axis):Abs()
    return o.X * part.Size.X + o.Y * part.Size.Y + o.Z * part.Size.Z
end
local middle = (at.AbsolutePosition + at.AbsoluteSize / 2) / gui.AbsoluteSize
local point = part.Position + normal * extent(normal) / 2 + right * (middle.X - 0.5) * extent(right)
    + up * (0.5 - middle.Y) * extent(up)
local seenAt, visible = workspace.CurrentCamera:WorldToViewportPoint(point)
if not visible then return seen .. " is off screen" end
return string.format("ok %d %d", seenAt.X, seenAt.Y) """


def aim(x, y):
    """Marks where to click so Studio lands on viewport point x y. A simulated phone shifts every
    click back by its device insets, so the mark is moved forward by them. A click on an inactive
    frame reaches what is behind it."""
    return f"""local gui = Instance.new("ScreenGui")
gui.Name = "PlaytestAim"
gui.ScreenInsets = Enum.ScreenInsets.None
gui.DisplayOrder = 1000
local point = Instance.new("Frame")
point.Name = "Point"
point.AnchorPoint = Vector2.new(0.5, 0.5)
point.BackgroundTransparency = 1
point.Size = UDim2.fromOffset(2, 2)
point.Parent = gui
gui.Parent = game:GetService("Players").LocalPlayer.PlayerGui
task.wait(0.1)
local device = -gui.AbsolutePosition - game:GetService("GuiService"):GetGuiInset()
point.Position = UDim2.fromOffset({x} + 2 * device.X, {y} + 2 * device.Y)
task.wait(0.1)
return "ok" """


AIMED = """
game:GetService("Players").LocalPlayer.PlayerGui.PlaytestAim:Destroy()
return "ok" """


PHONE = """
local service = game:GetService("StudioDeviceSimulatorService")
local chosen
for _, id in service:GetDeviceListAsync() do
    if id == "iphone_17_pro" then chosen = id break end
    if not chosen and service:GetDeviceInfoAsync(id).DeviceForm == Enum.DeviceForm.Phone then chosen = id end
end
service:SetDeviceAsync(chosen)
task.wait(0.2)
service:SetOrientationAsync(Enum.ScreenOrientation.LandscapeRight)
task.wait(1)
return "ok"
"""

DESKTOP = """
game:GetService("StudioDeviceSimulatorService"):StopSimulationAsync()
task.wait(0.5)
return "ok"
"""

# Studio's console tool has no message types, so the history is read from LogService.
HISTORY = """
local out = {}
for _, m in game:GetService("LogService"):GetLogHistory() do
    table.insert(out, { m.messageType.Name, m.message })
end
return game:GetService("HttpService"):JSONEncode(out)
"""

WORLD = """
local Players = game:GetService("Players")
local parts, lights = 0, 0
for _, item in workspace:GetDescendants() do
    local model = item:FindFirstAncestorOfClass("Model")
    while model and not Players:GetPlayerFromCharacter(model) do model = model:FindFirstAncestorOfClass("Model") end
    if not model then
        if item:IsA("BasePart") and not item:IsA("Terrain") then parts += 1 end
        if item:IsA("Light") then lights += 1 end
    end
end
return parts .. " " .. lights
"""

FRAME_TIME = """
local Heartbeat = game:GetService("RunService").Heartbeat
Heartbeat:Wait()
local total = 0
for _ = 1, 60 do total += Heartbeat:Wait() end
return tostring(total / 60 * 1000)
"""


def decode_history(text):
    return [(kind, message) for kind, message in json.loads(text)]


def _vector(point):
    return ", ".join(repr(float(n)) for n in point)


def safe(text):
    return text.replace("\\", "").replace('"', "'")
