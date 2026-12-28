if game.GameId == 6739698191 then

local generatorColor = Color3.fromRGB(157, 159, 255)
local palletColor = Color3.fromRGB(255, 140, 0)
local windowColor = Color3.fromRGB(204, 184, 184)
local completedColor = Color3.fromRGB(80, 220, 100)
local repairingColor = Color3.fromRGB(255, 220, 60)
local regressingColor = Color3.fromRGB(255, 60, 60)
local textSize = 14
local textFont = Drawing.Fonts and (Drawing.Fonts.SystemBold or Drawing.Fonts.System)
local bGeneratorESP = false
local bPalletESP = false
local bWindowESP = false
local bAutoSkillCheck = false
local bDaggerTrajectory = false
local daggerColor = Color3.fromRGB(170, 120, 255)
local daggerEndColor = Color3.fromRGB(255, 80, 80)
local bTrapESP = false
local bZombieESP = false
local bAutoCrouch = false
local VD = {}
VD.bAutoParry = false
VD.bSkillLog = false
VD.bSkillRandomDelay = true
VD.bSkillFixedDelay = 0
VD.SkillHistory = {}
function VD.SkillLog(...)
    if VD.bSkillLog then print("[MatchaVD][skill] " .. string.format(...)) end
end
VD.bShowParryRange = false
VD.parryRangeColor = Color3.fromRGB(0, 255, 170)
VD.parryAttackColor = Color3.fromRGB(255, 70, 70)
local bInfoHud = false
local bGenRepairEta = true
local bKickedColor = true
local bHighlightFill = true
local bHighlightOutline = true
local highlightDistance = 1000
local fillOpacity = .35
local trapColor = Color3.fromRGB(255, 70, 70)
local zombieColor = Color3.fromRGB(120, 255, 120)
local skillCheckAngle = 108
local outlineThickness = 1.5
local palletNearDistance = 150
local progressPollInterval = .5
local progressStateTime = 1.5
local palletSize = Vector3.new(6.0, 7.4, 1.3)
local generatorSize = Vector3.new(8.19, 5.24, 5.10)
local generatorFolders = {"Gens", "Generators", "newGenerators", "new Generators", "Generator"}
local palletFolders = {"Pallets", "pallets"}
local windowScanInterval = 2
local windowStableScans = 1
local minimumWindows = 3
local palletPollInterval = .125
local loopInterval = 1 / 60
local bDebugStats = false
local vault = {Enabled = false, Distance = 0, Angle = 180, Speed = 0}
local uiWindow
local bGiftESP = false
local giftColor = Color3.fromRGB(255, 211, 128)

local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local function JsonDecode(str)
    if HttpService then
        local ok, res = pcall(HttpService.JSONDecode, HttpService, str)
        if ok then return res end
    end
    local pos = 1
    local function Skip() pos = string.match(str, "^%s*()", pos) end
    local ParseValue
    local function ParseString()
        pos += 1
        local out = {}
        while pos <= #str do
            local ch = string.sub(str, pos, pos)
            if ch == '"' then pos += 1; return table.concat(out) end
            if ch == "\\" then
                pos += 1
                local esc = string.sub(str, pos, pos)
                local map = {['"'] = '"', ["\\"] = "\\", ["/"] = "/", b = "\b", f = "\f", n = "\n", r = "\r", t = "\t"}
                out[#out + 1] = map[esc] or esc
                pos += 1
            else
                local nextPos = string.find(str, '["\\]', pos) or (#str + 1)
                out[#out + 1] = string.sub(str, pos, nextPos - 1)
                pos = nextPos
            end
        end
    end
    local function ParseArray()
        pos += 1; Skip()
        local arr = {}
        if string.sub(str, pos, pos) == "]" then pos += 1; return arr end
        while pos <= #str do
            arr[#arr + 1] = ParseValue(); Skip()
            local ch = string.sub(str, pos, pos)
            if ch == "," then pos += 1; Skip() elseif ch == "]" then pos += 1; return arr else return arr end
        end
        return arr
    end
    local function ParseObject()
        pos += 1; Skip()
        local obj = {}
        if string.sub(str, pos, pos) == "}" then pos += 1; return obj end
        while pos <= #str do
            if string.sub(str, pos, pos) ~= '"' then return obj end
            local k = ParseString(); Skip()
            if string.sub(str, pos, pos) ~= ":" then return obj end
            pos += 1; Skip()
            obj[k] = ParseValue(); Skip()
            local ch = string.sub(str, pos, pos)
            if ch == "," then pos += 1; Skip() elseif ch == "}" then pos += 1; return obj else return obj end
        end
        return obj
    end
    ParseValue = function()
        Skip()
        local ch = string.sub(str, pos, pos)
        if ch == '"' then return ParseString()
        elseif ch == "{" then return ParseObject()
        elseif ch == "[" then return ParseArray()
        elseif string.sub(str, pos, pos + 3) == "true" then pos += 4; return true
        elseif string.sub(str, pos, pos + 4) == "false" then pos += 5; return false
        elseif string.sub(str, pos, pos + 3) == "null" then pos += 4; return nil
        else
            local num = string.match(str, "^%-?%d+%.?%d*[eE]?[%+%-]?%d*", pos)
            if num and #num > 0 then pos += #num; return tonumber(num) end
        end
    end
    local ok, res = pcall(ParseValue)
    return if ok then res else nil
end

local function JsonEncode(val)
    local t = type(val)
    if t == "nil" then return "null"
    elseif t == "boolean" then return val and "true" or "false"
    elseif t == "number" then return (val == val and val ~= math.huge and val ~= -math.huge) and tostring(val) or "0"
    elseif t == "string" then
        local esc = string.gsub(val, '[\\"\n\r\t]', {["\\"] = "\\\\", ['"'] = '\\"', ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t"})
        return '"' .. esc .. '"'
    elseif t == "table" then
        local isArr, n = true, 0
        for k in pairs(val) do
            if type(k) ~= "number" or k < 1 or math.floor(k) ~= k then isArr = false; break end
            if k > n then n = k end
        end
        if isArr then
            for i = 1, n do if val[i] == nil then isArr = false; break end end
        end
        local parts = {}
        if isArr then
            for i = 1, n do parts[i] = JsonEncode(val[i]) end
            return "[" .. table.concat(parts, ",") .. "]"
        else
            for k, v in pairs(val) do
                if type(k) == "string" then
                    parts[#parts + 1] = JsonEncode(k) .. ":" .. JsonEncode(v)
                end
            end
            return "{" .. table.concat(parts, ",") .. "}"
        end
    end
    return "null"
end
_G.__vdJsonDecode = JsonDecode
_G.__vdJsonEncode = JsonEncode

-- Built-in offsets (no external server). Verified live on version-52ce6b53b208434f.
-- Animator.ActiveAnimations moves between Roblox builds, so it is re-verified/auto-detected at runtime (see VD.VerifyAnimationOffset).
local function FetchOffsets()
    return {
        Animator = {ActiveAnimations = 2368},
        AnimationTrack = {Animation = 160, TimePosition = 192},
        Misc = {AnimationId = 168},
        Instance = {ChildrenStart = 112, ChildrenEnd = 8},
        BasePart = {Primitive = 376},
        Primitive = {Position = 212},
        GuiObject = {Visible = 837, Rotation = 208},
    }
end
local O = FetchOffsets()
local visibleOffset = 0x345
local activeAnimationsOffset = tonumber(O.Animator and O.Animator.ActiveAnimations)
local trackAnimationOffset = tonumber(O.AnimationTrack and O.AnimationTrack.Animation)
local trackTimePosOffset = tonumber(O.AnimationTrack and O.AnimationTrack.TimePosition) or 0xC0
local animationIdOffset = tonumber(O.Misc and O.Misc.AnimationId)
local childrenStartOffset = tonumber(O.Instance and O.Instance.ChildrenStart)
local childrenEndOffset = tonumber(O.Instance and O.Instance.ChildrenEnd)
local nameOffset = 0x68
local primitiveOffset = tonumber(O.BasePart and O.BasePart.Primitive)
local primitivePositionOffset = tonumber(O.Primitive and O.Primitive.Position)

-- Auto-healing offsets: each offset is checked against the live game API (child counts, part positions)
-- and re-discovered by scanning memory when a Roblox update shifts it. Results are cached per Roblox version.
do
    local function ValidPtr(p) return type(p) == "number" and p > 0x10000 and p < 0x7FFFFFFFFFFF end
    local okVersion, version = pcall(getrbxversion)
    version = tostring(okVersion and version or "?")
    local cacheName = "vd_offsets_auto.json"
    local cache
    do
        local okRead, raw = pcall(readfile, cacheName)
        local decoded = okRead and type(raw) == "string" and JsonDecode(raw)
        if type(decoded) == "table" and decoded.Version == version then cache = decoded end
    end
    local function Save(key, value)
        cache = cache or {Version = version}
        cache[key] = value
        pcall(writefile, cacheName, _G.__vdJsonEncode(cache))
    end
    if cache then
        childrenStartOffset = tonumber(cache.ChildrenStart) or childrenStartOffset
        childrenEndOffset = tonumber(cache.ChildrenEnd) or childrenEndOffset
        primitiveOffset = tonumber(cache.Primitive) or primitiveOffset
        primitivePositionOffset = tonumber(cache.PrimitivePosition) or primitivePositionOffset
        activeAnimationsOffset = tonumber(cache.ActiveAnimations) or activeAnimationsOffset
    end
    _G.__vdSaveOffset = Save

    local function ChildCountAt(instance, startOffset, endOffset)
        local container = memory_read("uintptr_t", instance.Address + startOffset)
        if not ValidPtr(container) then return nil end
        local first, last = memory_read("uintptr_t", container), memory_read("uintptr_t", container + endOffset)
        if not ValidPtr(first) or not ValidPtr(last) or last < first then return nil end
        return (last - first) / 16
    end

    local okLocal, localPlayer = pcall(function() return game:GetService("Players").LocalPlayer end)
    local character = okLocal and localPlayer and localPlayer.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")
    if character and root then
        local playersService = game:GetService("Players")
        local wanted, wantedPlayers = #character:GetChildren(), #playersService:GetChildren()
        if not (childrenStartOffset and childrenEndOffset and ChildCountAt(character, childrenStartOffset, childrenEndOffset) == wanted) then
            local found = false
            for start = 0, 0x200, 8 do
                for finish = 8, 0x20, 8 do
                    if ChildCountAt(character, start, finish) == wanted and ChildCountAt(playersService, start, finish) == wantedPlayers then
                        childrenStartOffset, childrenEndOffset, found = start, finish, true
                        Save("ChildrenStart", start); Save("ChildrenEnd", finish)
                        print(string.format("[MatchaVD] Instance.ChildrenStart auto-detected: 0x%X (end +0x%X)", start, finish))
                        break
                    end
                end
                if found then break end
            end
            if not found then print("[MatchaVD] could not auto-detect Instance.Children offsets") end
        end
        local function PositionMatches(primitiveOff, positionOff)
            local prim = memory_read("uintptr_t", root.Address + primitiveOff)
            if not ValidPtr(prim) then return false end
            local pos = root.Position
            local x, y, z = memory_read("float", prim + positionOff), memory_read("float", prim + positionOff + 4), memory_read("float", prim + positionOff + 8)
            return x ~= nil and y ~= nil and z ~= nil and math.abs(x - pos.X) < .5 and math.abs(y - pos.Y) < .5 and math.abs(z - pos.Z) < .5
        end
        if not (primitiveOffset and primitivePositionOffset and PositionMatches(primitiveOffset, primitivePositionOffset)) then
            local found = false
            for primOff = 0, 0x300, 8 do
                if ValidPtr(memory_read("uintptr_t", root.Address + primOff)) then
                    for posOff = 0, 0x400, 4 do
                        if PositionMatches(primOff, posOff) then
                            primitiveOffset, primitivePositionOffset, found = primOff, posOff, true
                            Save("Primitive", primOff); Save("PrimitivePosition", posOff)
                            print(string.format("[MatchaVD] BasePart.Primitive auto-detected: 0x%X, Primitive.Position 0x%X", primOff, posOff))
                            break
                        end
                    end
                end
                if found then break end
            end
            if not found then print("[MatchaVD] could not auto-detect Primitive offsets") end
        end
    end
end
local memoryReady = childrenStartOffset and childrenEndOffset and nameOffset and primitiveOffset and primitivePositionOffset and true or false

local Players = game:GetService("Players")
VD.attackAnimations = {
    ["129626174716003"] = {Name = "Slasher"},
    ["135002183282873"] = {Name = "Cure"},
    ["125430111937587"] = {Name = "Abysswalker"},
    ["104540716539347"] = {Name = "Killer special"},
    ["93902163029544"] = {Name = "Killer"},
    ["83333467665074"] = {Name = "Butcher"},
    ["105374834496520"] = {Name = "Masked bat"},
    ["115244153053858"] = {Name = "Masked knife"},
    ["117042998468241"] = {Name = "Stalker"},
    ["108286715411226"] = {Name = "Stalker lunge"},
    ["84926129581106"] = {Name = "Veil"},
    ["113255068724446"] = {Name = "Hidden"},
    ["74968262036854"] = {Name = "Slash 2"},
    ["110355011987939"] = {Name = "Slash 3"},
    ["139369275981139"] = {Name = "Slash 4"},
    ["132817836308238"] = {Name = "Slash 5"},
    ["129784271201071"] = {Name = "Heavy 1"},
    ["133963973694098"] = {Name = "Heavy 2"},
    ["111920872708571"] = {Name = "Attack 10"},
    ["78432063483146"] = {Name = "Attack 11"},
    ["118907603246885"] = {Name = "Attack 12"},
    ["138720291317243"] = {Name = "Attack 13"},
    ["130593238885843"] = {Name = "Attack 15"},
    ["122812055447896"] = {Name = "Attack 16"},
    ["78935059863801"] = {Name = "Attack 17"},
    ["121216847022485"] = {Name = "Attack 19"},
}
VD.ignoreAnimations = {
    ["74532620598483"] = true, ["96199016084581"] = true, ["87833180786200"] = true,
    ["4764828935"] = true, ["4611813021"] = true, ["4639817538"] = true,
    ["6786106507"] = true, ["180435571"] = true, ["7479225627"] = true,
    ["7261701036"] = true, ["9377853166"] = true, ["9377852354"] = true,
    ["9377851344"] = true, ["6789165310"] = true, ["6789231619"] = true,
}
VD.learnedAttacks = {}
do
    local ok, raw = pcall(readfile, "vd_learned_attacks.json")
    local decoded = ok and type(raw) == "string" and JsonDecode(raw)
    if type(decoded) == "table" then
        for id, name in decoded do
            if type(id) == "string" and type(name) == "string" and not VD.ignoreAnimations[id] then
                VD.learnedAttacks[id] = name
                if not VD.attackAnimations[id] then VD.attackAnimations[id] = {Name = name} end
            end
        end
    end
end
function VD.LearnAttack(id, killerType)
    if not id or id == "" or VD.attackAnimations[id] or VD.ignoreAnimations[id] then return end
    local label = tostring(killerType or "Killer") .. " (auto)"
    VD.attackAnimations[id] = {Name = label}
    VD.learnedAttacks[id] = label
    pcall(writefile, "vd_learned_attacks.json", _G.__vdJsonEncode(VD.learnedAttacks))
    print(string.format("[MatchaVD][parry] auto-learned attack: %s (%s)", id, label))
end
VD.attackDefaults = {Windup = 0, Linger = .8, Height = 7}
VD.parrySafety = .1
VD.localRadius = 1.5
VD.localHalfHeight = 2.5
VD.parryCooldown = 1
VD.parryTuning = {Prediction = .1, Range = 6.9, HumanizeMs = 40, PastTime = .3, ViewAngle = 150, KeyOn = false, WasDown = false}
function VD.parryTuning.Key()
    local key = uiWindow and uiWindow:get("vd_parry_kb")
    return if key and key ~= 0 then key else nil
end
function VD.parryTuning.Poll()
    local tuning = VD.parryTuning
    local key = tuning.Key()
    if key == nil then tuning.Down = false return end
    local down = false
    if uiWindow then
        local ok, held = pcall(uiWindow.keyHeld, uiWindow, "vd_parry_kb")
        down = ok and held == true
    end
    if not down and type(key) == "number" then down = iskeypressed(key) == true end
    tuning.Down = down
    if down and not tuning.WasDown then tuning.KeyOn = not tuning.KeyOn end
    tuning.WasDown = down
end
function VD.parryTuning.Active()
    local tuning = VD.parryTuning
    if tuning.Key() == nil then return true end
    if tuning.Hold then return tuning.Down == true end
    return tuning.KeyOn
end
function VD.PingSeconds()
    local ok, value = pcall(GetPingValue)
    return ok and (tonumber(value) or 0) / 1000 or 0
end

if type(_G.MatchaVDUnload) == "function" then
    pcall(_G.MatchaVDUnload, "restarted")
end
if _G.MatchaUIWindows and _G.MatchaUIWindows["AndrisMatchaVD"] then
    pcall(function() _G.MatchaUIWindows["AndrisMatchaVD"]:destroy() end)
end

local runId = tick()
_G.MatchaVDRunId = runId
if _G.MatchaVDConnection then _G.MatchaVDConnection:Disconnect() end
if _G.MatchaVDBlindRestore then _G.MatchaVDBlindRestore() end
for _, object in _G.MatchaVDDrawings or {} do
    if type(object) == "table" then (object.Square or object.Object):Remove() else object:Remove() end
end
local allDrawings = {}
_G.MatchaVDDrawings = allDrawings

local frame = {}
local stats = {Loops = 0, LoopTime = 0, Renders = 0, RenderTime = 0, Writes = 0, Lines = 0, Next = 0, Skill = 0, Scans = 0, ScanTime = 0, ScanMax = 0}
local windows = {}
local windowPaths = {Parents = {}}

local function Running()
    return _G.MatchaVDRunId == runId
end

local guard = {JobId = game.JobId}
guard.Addresses = {
    Workspace = workspace.Address,
    Players = Players.Address,
    RunService = RunService.Address,
    LocalPlayer = Players.LocalPlayer and Players.LocalPlayer.Address,
}

function guard.SameServer()
    local ok, jobId = pcall(function() return game.JobId end)
    return ok and jobId == guard.JobId
end

function guard.Problem()
    if game.JobId ~= guard.JobId then return "JobId changed" end
    local current = {
        Workspace = workspace,
        Players = game:GetService("Players"),
        RunService = game:GetService("RunService"),
    }
    current.LocalPlayer = current.Players and current.Players.LocalPlayer
    for name, start in guard.Addresses do
        local object = current[name]
        local address = object and object.Address
        if type(address) ~= "number" or address <= 0x10000 or address >= 0x7FFFFFFFFFFF then return name .. " can't be read" end
        if address ~= start then return name .. " was rebuilt" end
    end
    if not workspace.CurrentCamera then return "workspace.CurrentCamera is missing" end
    return nil
end

function guard.Unload(reason)
    if _G.MatchaVDRunId == runId then _G.MatchaVDRunId = nil end
    if _G.MatchaVDUnload == guard.Unload then _G.MatchaVDUnload = nil end
    if _G.MatchaVDConnection then
        pcall(_G.MatchaVDConnection.Disconnect, _G.MatchaVDConnection)
        _G.MatchaVDConnection = nil
    end
    for _, object in allDrawings do
        if type(object) == "table" then (object.Square or object.Object):Remove() else object:Remove() end
    end
    _G.MatchaVDDrawings = nil
    keyrelease(0xA2)
    keyrelease(0x20)
    if _G.MatchaVDBlindRestore then _G.MatchaVDBlindRestore() end
    if uiWindow then uiWindow:destroy() end
    print("[MatchaVD] unloaded: " .. tostring(reason))
end
_G.MatchaVDUnload = guard.Unload

local function Valid(pointer)
    return pointer ~= nil and pointer > 0x10000 and pointer < 0x7FFFFFFFFFFF
end

local function NextSlot(now, phase)
    return (math.floor((now - phase) / .5) + 1) * .5 + phase
end

local scheduler = {Jobs = {}, Budget = .002, Tick = 1 / 60, Rotation = 0}

local function Sleep(seconds)
    local job = scheduler.Current
    if job and coroutine.running() == job.Thread then
        job.WakeAt = tick() + (seconds or 0)
        coroutine.yield()
    else
        task.wait(seconds)
    end
end

local function Yield()
    Sleep(0)
end

local function AddJob(name, critical, fn)
    local job = {Name = name, Critical = critical, Fn = fn, WakeAt = 0}
    job.Thread = coroutine.create(fn)
    table.insert(scheduler.Jobs, if critical then 1 else #scheduler.Jobs + 1, job)
end

local function ResumeJob(job, now)
    scheduler.Current = job
    job.WakeAt = math.huge
    local ok, err = coroutine.resume(job.Thread)
    scheduler.Current = nil
    if not ok then
        print("[MatchaVD] " .. job.Name .. " failed, restarting in 1 s: " .. tostring(err))
        job.Thread, job.WakeAt = coroutine.create(job.Fn), now + 1
    elseif coroutine.status(job.Thread) == "dead" then
        job.Done = true
    end
end

task.spawn(function()
    local nextServiceCheck, failures = 0, 0
    while Running() do
        if not guard.SameServer() then
            guard.Unload("teleport detected (JobId changed)")
            return
        end
        if tick() >= nextServiceCheck then
            nextServiceCheck = tick() + .25
            local ok, problem = pcall(guard.Problem)
            if not ok then problem = "service check failed: " .. tostring(problem) end
            if problem then
                failures += 1
                if failures >= 2 then
                    guard.Unload(problem)
                    return
                end
            else
                failures = 0
            end
        end
        local started = os.clock()
        local now = tick() + scheduler.Tick / 2
        local jobs = scheduler.Jobs
        local count = #jobs
        scheduler.Rotation += 1
        for _, job in jobs do
            if job.Critical and not job.Done and now >= job.WakeAt then ResumeJob(job, now) end
        end
        for i = 1, count do
            local job = jobs[(i + scheduler.Rotation) % count + 1]
            if not job.Critical and not job.Done and now >= job.WakeAt then
                if os.clock() - started > scheduler.Budget then break end
                ResumeJob(job, now)
            end
        end
        task.wait(scheduler.Tick)
    end
end)

local blockReads = false
do
    local ok, result = pcall(memory_read, "buffer", workspace.Address, 16)
    if ok and type(result) == "string" then result = buffer.fromstring(result) end
    if ok and type(result) == "buffer" and buffer.len(result) >= 16 then
        local low, high = buffer.readu32(result, 0), buffer.readu32(result, 4)
        blockReads = low + high * 4294967296 == memory_read("uintptr_t", workspace.Address)
    end
end

local function ReadBlock(address, size)
    if not blockReads then return nil end
    local result = memory_read("buffer", address, size)
    if type(result) == "string" then result = buffer.fromstring(result) end
    return if type(result) == "buffer" and buffer.len(result) >= size then result else nil
end

local function BlockU64(block, offset)
    return buffer.readu32(block, offset) + buffer.readu32(block, offset + 4) * 4294967296
end

local parry = {History = {}, LastParry = 0, NextRefresh = 0, AnimationIds = {}, CrouchAnimations = {
    ["100014992013740"] = {Name = "Abysswalker lunge", Duration = 1.1, Range = 30},
}, SeenIds = {}}
local world ={NextRefresh = 0, NextKillerType = 0, KillerType = "", VeilAim = {Enabled = false, Fov = 30, Speed = 1, XSize = 7, XColor = Color3.fromRGB(255, 60, 60)}}

local function ReadStdString(address)
    local size = memory_read("uintptr_t", address + 0x10)
    local capacity = memory_read("uintptr_t", address + 0x18)
    if not size or not capacity or size <= 0 or size > 256 or capacity < size then return "" end
    local text = if capacity >= 16 then memory_read("uintptr_t", address) else address
    local raw = if Valid(text) then memory_read("string", text) else nil
    return if type(raw) == "string" then string.sub(raw, 1, size) else ""
end

local function MemoryChildren(address)
    local list = memory_read("uintptr_t", address + childrenStartOffset)
    if not Valid(list) then return nil end
    local first = memory_read("uintptr_t", list)
    local last = memory_read("uintptr_t", list + childrenEndOffset)
    if not Valid(first) or not last or last < first or last - first > 0x10 * 10000 then return nil end
    local result = {}
    local block = last > first and ReadBlock(first, last - first)
    if block then
        for offset = 0, last - first - 0x10, 0x10 do
            local child = BlockU64(block, offset)
            if Valid(child) then result[#result + 1] = child end
        end
        return result
    end
    for entry = first, last - 0x10, 0x10 do
        local child = memory_read("uintptr_t", entry)
        if Valid(child) then result[#result + 1] = child end
    end
    return result
end

local function MemoryName(address)
    local pointer = memory_read("uintptr_t", address + nameOffset)
    return if Valid(pointer) then ReadStdString(pointer) else ""
end

if memoryReady then
    local samples = workspace:GetChildren()
    local function NameOffsetWorks(offset)
        if #samples == 0 then return false end
        for i = 1, math.min(#samples, 5) do
            local pointer = memory_read("uintptr_t", samples[i].Address + offset)
            if not Valid(pointer) or ReadStdString(pointer) ~= samples[i].Name then return false end
        end
        return true
    end
    if not NameOffsetWorks(nameOffset) then
        print(string.format("[MatchaVD] Instance.Name offset 0x%X is wrong, memory scans off (update nameOffset)", nameOffset))
        memoryReady = false
    end
end

local function MemoryChildNames(address)
    local names = {}
    for _, child in MemoryChildren(address) or {} do
        names[MemoryName(child)] = child
    end
    return names
end

local function MemoryPosition(partAddress)
    local primitive = memory_read("uintptr_t", partAddress + primitiveOffset)
    if not Valid(primitive) then return nil end
    local base = primitive + primitivePositionOffset
    local x, y, z
    local block = ReadBlock(base, 12)
    if block then
        x, y, z = buffer.readf32(block, 0), buffer.readf32(block, 4), buffer.readf32(block, 8)
    else
        x, y, z = memory_read("float", base), memory_read("float", base + 4), memory_read("float", base + 8)
    end
    if not x or not y or not z or x ~= x or y ~= y or z ~= z or math.abs(x) > 1e6 or math.abs(y) > 1e6 or math.abs(z) > 1e6 then return nil end
    return Vector3.new(x, y, z)
end

local function ReadAttribute(instance, name)
    return instance and instance:GetAttribute(name)
end

local function Finish(pose)
    local half = pose.Size / 2
    local right, up, look = pose.Right * half.X, pose.Up * half.Y, pose.Look * half.Z
    local corners = table.create(24)
    for corner = 0, 7 do
        local point = pose.Position
            + right * (if corner % 2 == 0 then 1 else -1)
            + up * (if math.floor(corner / 2) % 2 == 0 then 1 else -1)
            + look * (if corner >= 4 then 1 else -1)
        corners[corner * 3 + 1], corners[corner * 3 + 2], corners[corner * 3 + 3] = point.X, point.Y, point.Z
    end
    pose.Corners = corners
    pose.CX, pose.CY, pose.CZ = pose.Position.X, pose.Position.Y, pose.Position.Z
    return pose
end

local function PartPose(part, fixedSize)
    if not part then return nil end
    local cframe = part.CFrame
    local size = fixedSize or part.Size
    if not cframe or not size or size.X <= 0 or size.Y <= 0 or size.Z <= 0 then return nil end
    return Finish({Position = cframe.Position, Size = size, Right = cframe.RightVector, Up = cframe.UpVector, Look = cframe.LookVector})
end

local function ReadGenerator(generator)
    local pose = PartPose(generator:FindFirstChild("GeneratorBody"), generatorSize)
    return pose and {Pose = pose, Model = generator, Text = "", NextPoll = tick() + math.random() * progressPollInterval, RisingUntil = 0, FallingUntil = 0}
end

local function ReadPallet(pallet)
    local intact = pallet:FindFirstChild("Intact")
    local broken = pallet:FindFirstChild("Broken")
    local part = intact and intact:FindFirstChild("Pallet")
    local brokenPart = broken and broken:FindFirstChild("Pallet_Broken")
    local pose = part and brokenPart and PartPose(part, palletSize)
    if not pose then return nil end
    return {Part = part, BrokenPart = brokenPart, IntactPose = pose, Pose = pose, Hitbox = PartPose(pallet:FindFirstChild("hitbox")), Dropped = false, Pending = 0, NextPoll = 0}
end

local trackers = {
    Generators = {Names = generatorFolders, Child = "Generator", Read = ReadGenerator, Entries = {}, Extra = "Tiles"},
    Pallets = {Names = palletFolders, Child = "Newpallet", Read = ReadPallet, Entries = {}},
}

local function ResetTracker(tracker)
    tracker.Folder, tracker.Parent, tracker.Name, tracker.Address = nil, nil, nil, nil
    tracker.Entries, tracker.Complete, tracker.NextSearch = {}, false, 0
end

local function FindFolder(map, tracker)
    local resources = map:FindFirstChild("resources")
    for _, parent in {map, resources} do
        for _, name in tracker.Names do
            Yield()
            if not Running() then return end
            local found = parent:FindFirstChild(name)
            if found and found:FindFirstChild(tracker.Child) then
                tracker.Folder, tracker.Parent, tracker.Name, tracker.Address, tracker.Map = found, parent, name, found.Address, map
                return
            end
        end
    end
end

local function ReadEntries(tracker)
    local complete = true
    local found = {}
    local children = tracker.Folder:GetChildren()
    local tiles = tracker.Extra and tracker.Map and tracker.Map:FindFirstChild(tracker.Extra)
    if tiles then
        for _, tile in tiles:GetChildren() do
            Yield()
            for _, child in tile:GetChildren() do
                if child.Name == tracker.Child then children[#children + 1] = child end
            end
        end
    end
    local main = tracker.Extra and tracker.Map and tracker.Map:FindFirstChild("main")
    if main and main ~= tracker.Folder then
        Yield()
        for _, child in main:GetChildren() do
            if child.Name == tracker.Child then children[#children + 1] = child end
        end
    end
    for index, child in children do
        if index % 16 == 0 then Yield() end
        local address = child.Address
        local entry = tracker.Entries[address] or tracker.Read(child)
        if entry then
            found[address] = entry
        else
            complete = false
        end
    end
    tracker.Entries, tracker.Complete = found, complete
end

local function UpdateTracker(tracker, map, now)
    if not tracker.Folder then
        if map and now >= tracker.NextSearch then
            FindFolder(map, tracker)
            if tracker.Folder then
                tracker.Entries = {}
                ReadEntries(tracker)
                tracker.NextCheck = tick() + 5
            else
                tracker.NextSearch = tick() + 2
            end
        end
    elseif now >= tracker.NextCheck then
        tracker.NextCheck = now + (if tracker.Complete then 10 else 5)
        local current = tracker.Parent:FindFirstChild(tracker.Name)
        if not current or current.Address ~= tracker.Address then
            ResetTracker(tracker)
        elseif not tracker.Complete then
            ReadEntries(tracker)
        end
    end
end

local function IsNear(pose)
    local dx, dy, dz = pose.CX - frame.PX, pose.CY - frame.PY, pose.CZ - frame.PZ
    return dx * dx + dy * dy + dz * dz < palletNearDistance * palletNearDistance
end

local function CountNearbySurvivors(pose)
    if not pose then return 1 end
    local count = 0
    for _, plr in Players:GetPlayers() do
        local tm = plr.Team
        if tm and tm.Name == "Survivors" then
            local ch = plr.Character
            local rt = ch and ch:FindFirstChild("HumanoidRootPart")
            local p = rt and rt.Position
            if p then
                local dx, dy, dz = p.X - pose.CX, p.Y - pose.CY, p.Z - pose.CZ
                if dx * dx + dy * dy + dz * dz <= 81 then
                    count += 1
                end
            end
        end
    end
    return math.clamp(count, 1, 3)
end

local function UpdateGenerators(now)
    for _, entry in trackers.Generators.Entries do
        if not entry.Completed and now >= entry.NextPoll then
            entry.NextPoll = now + progressPollInterval
            local progress = tonumber(ReadAttribute(entry.Model, "RepairProgress"))
            if progress then
                local regressing = ReadAttribute(entry.Model, "Regressing")
                if progress < 100 and (regressing == true or regressing == "true") then
                    entry.FallingUntil = now + progressStateTime
                end
                local dt = entry.LastPollAt and (now - entry.LastPollAt) or 0
                entry.LastPollAt = now
                local last = entry.Progress
                if last and progress > last + .01 then
                    entry.RisingUntil = now + progressStateTime
                    local samples = entry.Samples or {}
                    local delta = progress - last
                    if dt > .1 and delta > 2.2 then
                        -- Great skill check burst: shift prior samples up so burst doesn't inflate rate
                        for _, s in samples do s.Progress += delta end
                    end
                    samples[#samples + 1] = {Time = now, Progress = progress}
                    while #samples > 14 or (#samples > 2 and now - samples[1].Time > 7.5) do
                        table.remove(samples, 1)
                    end
                    entry.Samples = samples
                    if #samples >= 2 then
                        local span = samples[#samples].Time - samples[1].Time
                        local gained = samples[#samples].Progress - samples[1].Progress
                        if span >= 1 and gained > .2 then
                            entry.RepairRate = gained / span
                        end
                    end
                elseif last and progress < last - .01 then
                    entry.FallingUntil = now + progressStateTime
                    entry.RepairRate, entry.EtaEnd, entry.Samples = nil, nil, nil
                end
                entry.Progress = progress
                entry.Text = string.format("%d%%", math.floor(progress))
                if progress >= 100 then
                    entry.Completed, entry.Text, entry.State, entry.Repairers, entry.Eta, entry.EtaEnd, entry.Samples = true, "100%", "Done", 0, nil, nil, nil
                elseif now < entry.FallingUntil then
                    entry.State = "Falling"
                    entry.Repairers, entry.Eta, entry.EtaEnd = 0, nil, nil
                elseif now < entry.RisingUntil then
                    entry.State = "Rising"
                    entry.Repairers = CountNearbySurvivors(entry.Pose)
                    if entry.RepairRate and entry.RepairRate > .05 then
                        local targetEnd = now + (100 - progress) / entry.RepairRate
                        entry.EtaEnd = entry.EtaEnd and (entry.EtaEnd * .75 + targetEnd * .25) or targetEnd
                        entry.Eta = math.max(1, math.ceil(entry.EtaEnd - now))
                    else
                        entry.Eta, entry.EtaEnd = nil, nil
                    end
                else
                    entry.State = nil
                    entry.Repairers, entry.RepairRate, entry.Eta, entry.EtaEnd, entry.Samples = 0, nil, nil, nil, nil
                end
            end
        end
    end
end

local function GeneratorColor(entry)
    local state = entry.State
    if state == "Done" then return completedColor end
    if state == "Falling" and bKickedColor then return regressingColor end
    if state == "Rising" then return repairingColor end
    return generatorColor
end

local function UpdatePallets(now)
    if not frame.Ready then return end
    for _, entry in trackers.Pallets.Entries do
        if not entry.Hidden and now >= entry.NextPoll then
            entry.NextPoll = now + (if IsNear(entry.IntactPose) then palletPollInterval else 1)
            local transparency = entry.Part.Transparency
            local canCollide = entry.Part.CanCollide
            if transparency == nil or transparency > .99 then
                entry.Hidden = true
            elseif canCollide ~= nil then
                local dropped = not canCollide
                if dropped == entry.Dropped then
                    entry.Pending = 0
                else
                    entry.Pending += 1
                    if entry.Pending >= 2 then
                        entry.Dropped, entry.Pending = dropped, 0
                        if dropped then
                            entry.BrokenPose = entry.BrokenPose or PartPose(entry.BrokenPart, palletSize)
                            entry.Pose = entry.BrokenPose or entry.IntactPose
                        else
                            entry.Pose = entry.IntactPose
                        end
                    end
                end
            end
        end
    end
end

local function ScanWindows(map)
    local started = os.clock()
    local descendants = map:GetDescendants()
    local blocked = os.clock() - started
    stats.Scans += 1
    if blocked > stats.ScanMax then stats.ScanMax = blocked end
    local found = table.clone(windows)
    for index, object in descendants do
        if index % 500 == 0 then
            Yield()
            if not Running() then return end
        end
        if object.Name == "Window" then
            local address = object.Address
            local pose = windows[address]
            if not pose then
                local bottom = object:FindFirstChild("Bottom")
                pose = bottom and PartPose(bottom)
                if pose then
                    local names, node = {}, object.Parent
                    while node and node.Address ~= map.Address do
                        table.insert(names, 1, node.Name)
                        node = node.Parent
                    end
                    windowPaths.Parents[address] = if node then names else nil
                end
            end
            if pose then found[address] = pose end
        end
    end
    windows = found
    local count = 0
    for _ in found do count += 1 end
    return count
end

local function SaveWindowPaths()
    local unique, paths = {}, {}
    for address in windows do
        local names = windowPaths.Parents[address]
        if not names then return end
        local key = table.concat(names, "/")
        if not unique[key] then
            unique[key] = true
            paths[#paths + 1] = names
        end
    end
    local count = 0
    for _ in windows do count += 1 end
    windowPaths.Saved = {Paths = paths, Count = count}
end

local function RestoreWindows(map)
    local saved = windowPaths.Saved
    if not saved then return false end
    local children = {}
    local function Children(node)
        local address = node.Address
        local list = children[address]
        if not list then
            list = node:GetChildren()
            children[address] = list
        end
        return list
    end
    local found, parents = {}, {}
    for _, names in saved.Paths do
        local nodes = {map}
        for _, name in names do
            local nextNodes = {}
            for _, node in nodes do
                for _, child in Children(node) do
                    if child.Name == name then nextNodes[#nextNodes + 1] = child end
                end
            end
            nodes = nextNodes
        end
        for _, node in nodes do
            for _, child in Children(node) do
                if child.Name == "Window" then
                    local address = child.Address
                    if not found[address] then
                        local bottom = child:FindFirstChild("Bottom")
                        local pose = bottom and PartPose(bottom)
                        if pose then
                            found[address] = pose
                            parents[address] = names
                        end
                    end
                end
            end
        end
        Yield()
        if not Running() then return false end
    end
    local count = 0
    for _ in found do count += 1 end
    if count ~= saved.Count then return false end
    windows = found
    windowPaths.Parents = parents
    return true
end

local function UpdateCamera(now)
    local camera = workspace.CurrentCamera
    if not camera then
        frame.Ready = false
        return
    end
    local cframe = camera.CFrame
    local position, look, right, up = cframe.Position, cframe.LookVector, cframe.RightVector, cframe.UpVector
    local px, py, pz = position.X, position.Y, position.Z
    if px ~= px or py ~= py or pz ~= pz or math.abs(px) > 1e6 or math.abs(py) > 1e6 or math.abs(pz) > 1e6 or math.abs(look.Magnitude - 1) > .01 then
        frame.Ready = false
        return
    end
    frame.PX, frame.PY, frame.PZ = position.X, position.Y, position.Z
    frame.LX, frame.LY, frame.LZ = look.X, look.Y, look.Z
    frame.RX, frame.RY, frame.RZ = right.X, right.Y, right.Z
    frame.UX, frame.UY, frame.UZ = up.X, up.Y, up.Z
    if not frame.NextLens or now >= frame.NextLens then
        frame.NextLens = now + .25
        local viewport = camera.ViewportSize
        frame.HalfWidth, frame.HalfHeight = viewport.X / 2, viewport.Y / 2
    end
    if not frame.NextFov or now >= frame.NextFov then
        frame.NextFov = now + .05
        local fov = camera.FieldOfView
        frame.Focal = if fov and fov > 1 and fov < 179 then frame.HalfHeight / math.tan(math.rad(fov) / 2) else nil
    end
    local focal = frame.Focal
    frame.Ready = focal ~= nil and focal == focal and focal > 0 and focal < 1e5 and frame.HalfWidth >= 1 and frame.HalfHeight >= 1
end

local lines = {}
local usedLines, wantedLines = 0, 0

local function GrowLines()
    for _ = 1, 20 do
        if #lines >= wantedLines then return end
        local object = Drawing.new("Line")
        object.Thickness = outlineThickness
        object.Transparency = 1
        object.Visible = false
        allDrawings[#allDrawings + 1] = object
        lines[#lines + 1] = {Object = object, Visible = false}
    end
end

local function DrawLine(x1, y1, x2, y2, color)
    usedLines += 1
    local entry = lines[usedLines]
    if not entry then return end
    if entry.X1 ~= x1 or entry.Y1 ~= y1 then
        entry.X1, entry.Y1 = x1, y1
        entry.Object.From = Vector2.new(x1, y1)
        stats.Writes += 1
    end
    if entry.X2 ~= x2 or entry.Y2 ~= y2 then
        entry.X2, entry.Y2 = x2, y2
        entry.Object.To = Vector2.new(x2, y2)
        stats.Writes += 1
    end
    if entry.Color ~= color then
        entry.Color = color
        entry.Object.Color = color
    end
    if not entry.Visible then
        entry.Visible = true
        entry.Object.Visible = true
    end
end

local texts = {}
local usedTexts, wantedTexts = 0, 0

local function GrowTexts()
    for _ = 1, 2 do
        if #texts >= wantedTexts then return end
        local object = Drawing.new("Text")
        if textFont then object.Font = textFont end
        object.Size = textSize
        object.Center = true
        object.Outline = true
        object.Visible = false
        allDrawings[#allDrawings + 1] = object
        texts[#texts + 1] = {Object = object, Visible = false}
    end
end

local function DrawText(x, y, text, color)
    usedTexts += 1
    local entry = texts[usedTexts]
    if not entry then return end
    if entry.X ~= x or entry.Y ~= y then
        entry.X, entry.Y = x, y
        entry.Object.Position = Vector2.new(x, y)
        stats.Writes += 1
    end
    if entry.Text ~= text then
        entry.Text = text
        entry.Object.Text = text
    end
    if entry.Color ~= color then
        entry.Color = color
        entry.Object.Color = color
    end
    if not entry.Visible then
        entry.Visible = true
        entry.Object.Visible = true
    end
end

local triangles = {}
local usedTriangles, wantedTriangles = 0, 0

local function GrowTriangles()
    for _ = 1, 8 do
        if #triangles >= wantedTriangles then return end
        local object = Drawing.new("Triangle")
        object.Filled = true
        object.Transparency = fillOpacity
        object.Visible = false
        allDrawings[#allDrawings + 1] = object
        triangles[#triangles + 1] = {Object = object, Visible = false}
    end
end

local function DrawTriangle(x1, y1, x2, y2, x3, y3, color)
    usedTriangles += 1
    local entry = triangles[usedTriangles]
    if not entry then return end
    if entry.X1 ~= x1 or entry.Y1 ~= y1 then
        entry.X1, entry.Y1 = x1, y1
        entry.Object.PointA = Vector2.new(x1, y1)
    end
    if entry.X2 ~= x2 or entry.Y2 ~= y2 then
        entry.X2, entry.Y2 = x2, y2
        entry.Object.PointB = Vector2.new(x2, y2)
    end
    if entry.X3 ~= x3 or entry.Y3 ~= y3 then
        entry.X3, entry.Y3 = x3, y3
        entry.Object.PointC = Vector2.new(x3, y3)
    end
    if entry.Color ~= color then
        entry.Color = color
        entry.Object.Color = color
    end
    if not entry.Visible then
        entry.Visible = true
        entry.Object.Visible = true
    end
end

local function DrawLabel(pose, text, color)
    local screen, visible = WorldToScreen(Vector3.new(pose.CX, pose.CY, pose.CZ))
    if visible then DrawText(screen.X, screen.Y, text, color) end
end

local screenX, screenY = table.create(12), table.create(12)
local order, hull = table.create(12), table.create(24)
local corner = {
    Side = table.create(8), Rise = table.create(8), Depth = table.create(8), Near = .2,
    Edges = {1, 2, 3, 4, 5, 6, 7, 8, 1, 3, 2, 4, 5, 7, 6, 8, 1, 5, 2, 6, 3, 7, 4, 8},
}

local function Cross(o, a, b)
    return (screenX[a] - screenX[o]) * (screenY[b] - screenY[o]) - (screenY[a] - screenY[o]) * (screenX[b] - screenX[o])
end

local function Before(a, b)
    return screenX[a] < screenX[b] or (screenX[a] == screenX[b] and screenY[a] < screenY[b])
end

local function Highlight(pose, color, anyDistance)
    if not bHighlightFill and not bHighlightOutline then return end
    local px, py, pz = frame.PX, frame.PY, frame.PZ
    local lx, ly, lz = frame.LX, frame.LY, frame.LZ
    local rx, ry, rz = frame.RX, frame.RY, frame.RZ
    local ux, uy, uz = frame.UX, frame.UY, frame.UZ
    local ox, oy, oz = pose.CX - px, pose.CY - py, pose.CZ - pz
    if not anyDistance and ox * ox + oy * oy + oz * oz > highlightDistance * highlightDistance then return end

    local corners = pose.Corners
    local halfWidth, halfHeight, focal = frame.HalfWidth, frame.HalfHeight, frame.Focal
    local sides, rises, depths, near = corner.Side, corner.Rise, corner.Depth, corner.Near
    local points, behind = 0, false
    for i = 1, 8 do
        local base = i * 3 - 2
        local wx, wy, wz = corners[base], corners[base + 1], corners[base + 2]
        local x, y, z = wx - px, wy - py, wz - pz
        local depth = x * lx + y * ly + z * lz
        local side, rise = x * rx + y * ry + z * rz, x * ux + y * uy + z * uz
        sides[i], rises[i], depths[i] = side, rise, depth
        if depth >= near then
            points += 1
            -- manual projection: same math as Project/ProjectFast fallback, avoids
            -- an expensive WorldToScreen call per corner per object per frame
            local scale = focal / depth
            screenX[points], screenY[points] = halfWidth + side * scale, halfHeight - rise * scale
        else
            behind = true
        end
    end
    if points == 0 then return end
    if behind then
        local size = pose.Size
        local offset = Vector3.new(-ox, -oy, -oz)
        if math.abs(offset:Dot(pose.Right)) < size.X / 2 and math.abs(offset:Dot(pose.Up)) < size.Y / 2 and math.abs(offset:Dot(pose.Look)) < size.Z / 2 then return end
        local scale = focal / near
        local edges = corner.Edges
        for edge = 1, 24, 2 do
            local a, b = edges[edge], edges[edge + 1]
            local depthA, depthB = depths[a], depths[b]
            if (depthA >= near) ~= (depthB >= near) then
                local t = (near - depthA) / (depthB - depthA)
                points += 1
                screenX[points] = halfWidth + (sides[a] + (sides[b] - sides[a]) * t) * scale
                screenY[points] = halfHeight - (rises[a] + (rises[b] - rises[a]) * t) * scale
            end
        end
    end
    if points < 3 then return end
    local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
    for i = 1, points do
        local sx, sy = screenX[i], screenY[i]
        if sx < minX then minX = sx end
        if sx > maxX then maxX = sx end
        if sy < minY then minY = sy end
        if sy > maxY then maxY = sy end
        order[i] = i
    end
    if maxX < 0 or maxY < 0 or minX > halfWidth * 2 or minY > halfHeight * 2 then return end

    for i = 2, points do
        local value = order[i]
        local j = i - 1
        while j >= 1 and Before(value, order[j]) do
            order[j + 1] = order[j]
            j -= 1
        end
        order[j + 1] = value
    end
    local count = 0
    for i = 1, points do
        local point = order[i]
        while count >= 2 and Cross(hull[count - 1], hull[count], point) <= 0 do count -= 1 end
        count += 1
        hull[count] = point
    end
    local lower = count + 1
    for i = points - 1, 1, -1 do
        local point = order[i]
        while count >= lower and Cross(hull[count - 1], hull[count], point) <= 0 do count -= 1 end
        count += 1
        hull[count] = point
    end
    count -= 1
    if count < 3 then return end
    if bHighlightFill then
        local first = hull[1]
        for i = 2, count - 1 do
            local b, c = hull[i], hull[i + 1]
            DrawTriangle(screenX[first], screenY[first], screenX[b], screenY[b], screenX[c], screenY[c], color)
        end
    end
    if bHighlightOutline then
        for i = 1, count do
            local a, b = hull[i], hull[i % count + 1]
            DrawLine(screenX[a], screenY[a], screenX[b], screenY[b], color)
        end
    end
end

local function Project(wx, wy, wz, minDepth)
    local x, y, z = wx - frame.PX, wy - frame.PY, wz - frame.PZ
    local depth = x * frame.LX + y * frame.LY + z * frame.LZ
    if depth < (minDepth or .1) then return nil end
    local screen, visible = WorldToScreen(Vector3.new(wx, wy, wz))
    if visible then return screen.X, screen.Y end
    local scale = frame.Focal / depth
    return frame.HalfWidth + (x * frame.RX + y * frame.RY + z * frame.RZ) * scale, frame.HalfHeight - (x * frame.UX + y * frame.UY + z * frame.UZ) * scale
end

-- same math as Project's fallback path, without the WorldToScreen call.
-- Use for dense geometry (circles, zombie bones) where per-point W2S is too expensive.
local function ProjectFast(wx, wy, wz, minDepth)
    local x, y, z = wx - frame.PX, wy - frame.PY, wz - frame.PZ
    local depth = x * frame.LX + y * frame.LY + z * frame.LZ
    if depth < (minDepth or .1) then return nil end
    local scale = frame.Focal / depth
    return frame.HalfWidth + (x * frame.RX + y * frame.RY + z * frame.RZ) * scale, frame.HalfHeight - (x * frame.UX + y * frame.UY + z * frame.UZ) * scale
end

local function TeamName(player)
    local team = player.Team
    return team and team.Name
end

-- ActiveAnimations shifts between Roblox builds: verify it on the killer's Animator and re-discover it if needed
VD.animVerified = false
function VD.ValidAnimationChain(animator, offset)
    local head = memory_read("uintptr_t", animator + offset)
    local count = memory_read("uintptr_t", animator + offset + 8)
    if not Valid(head) or type(count) ~= "number" or count < 1 or count > 64 then return false end
    local node = memory_read("uintptr_t", head)
    if not Valid(node) or node == head then return false end
    local track = memory_read("uintptr_t", node + 0x10)
    if not Valid(track) then return false end
    local animation = memory_read("uintptr_t", track + trackAnimationOffset)
    if not Valid(animation) then return false end
    return string.find(ReadStdString(animation + animationIdOffset) or "", "rbxassetid", 1, true) ~= nil
end

function VD.VerifyAnimationOffset(animator)
    if VD.animVerified or not trackAnimationOffset or not animationIdOffset then return end
    if activeAnimationsOffset and VD.ValidAnimationChain(animator, activeAnimationsOffset) then
        VD.animVerified = true
        return
    end
    for offset = 0, 0x1000, 8 do
        if VD.ValidAnimationChain(animator, offset) then
            print(string.format("[MatchaVD] Animator.ActiveAnimations auto-detected: 0x%X (was %s)", offset, activeAnimationsOffset and string.format("0x%X", activeAnimationsOffset) or "nil"))
            activeAnimationsOffset, VD.animVerified = offset, true
            if _G.__vdSaveOffset then _G.__vdSaveOffset("ActiveAnimations", offset) end
            return
        end
    end
end

local function RefreshParry()
    local player = Players.LocalPlayer
    parry.Team = TeamName(player)
    local character = player.Character
    parry.LocalRoot = character and character:FindFirstChild("HumanoidRootPart")
    parry.HasDagger = parry.LocalRoot ~= nil and (character:FindFirstChild("Parrying Dagger") ~= nil or ReadAttribute(player, "EquippedItem") == "Parrying Dagger")
    local killer
    local survivors = {}
    for _, other in Players:GetPlayers() do
        local isKiller = other ~= player and (TeamName(other) == "Killer" or (other.Character and other.Character:GetAttribute("MorphedKiller") ~= nil))
        if isKiller then
            local killerCharacter = other.Character
            local humanoid = killerCharacter and killerCharacter:FindFirstChild("Humanoid")
            local animator = humanoid and humanoid:FindFirstChild("Animator")
            local root = killerCharacter and killerCharacter:FindFirstChild("HumanoidRootPart")
            if animator and root then
                killer = {
                    Animator = animator.Address,
                    Root = root,
                    Type = tostring(ReadAttribute(killerCharacter, "MorphedKiller") or "Killer"),
                }
            end
        elseif TeamName(other) == "Survivors" then
            local ch = other.Character
            local hum = ch and ch:FindFirstChild("Humanoid")
            local rt = ch and ch:FindFirstChild("HumanoidRootPart")
            if hum and rt then survivors[#survivors + 1] = {Id = other.UserId, Hum = hum, Root = rt} end
        end
    end
    parry.Survivors = survivors
    if killer and not VD.animVerified then VD.VerifyAnimationOffset(killer.Animator) end
    local old = parry.Killer
    if killer and old and killer.Animator == old.Animator then
        killer.Tracks = old.Tracks
    else
        parry.Attack = nil
    end
    parry.Killer = killer
end

local function ReadAnimationId(animation)
    local id = parry.AnimationIds[animation]
    if id and id ~= "" then return id end
    id = string.match(ReadStdString(animation + animationIdOffset), "%d+") or ""
    if id ~= "" then parry.AnimationIds[animation] = id end
    return id
end

function VD.StartAttack(config, now)
    local attack = parry.Attack
    if attack and now - attack.Started < .2 and attack.Config == config then return end
    local ping = VD.PingSeconds()
    local windup = config.Windup or VD.attackDefaults.Windup
    local linger = config.Linger or VD.attackDefaults.Linger
    parry.Attack = {
        Config = config,
        Started = now,
        Starts = now + windup - ping - VD.parrySafety,
        Ends = now + windup + linger - ping - VD.parrySafety - .05,
    }
    if VD.bSkillLog then
        local kp, lp = parry.KillerPosition, parry.LocalPosition
        if not kp or not lp or (kp - lp).Magnitude <= 25 then
            print(string.format("[MatchaVD][parry] attack detected: %s (autoParry=%s, ping %.0f ms)", tostring(config.Name), tostring(VD.bAutoParry), ping * 1000))
        end
    end
end

local function ScanKillerTracks(now)
    local killer = parry.Killer
    local head = memory_read("uintptr_t", killer.Animator + activeAnimationsOffset)
    local count = memory_read("uintptr_t", killer.Animator + activeAnimationsOffset + 8)
    if not Valid(head) or not count or count > 256 then return end
    local previous, current = killer.Tracks, {}
    local node = memory_read("uintptr_t", head)
    for _ = 1, count do
        if not Valid(node) or node == head then break end
        local track = memory_read("uintptr_t", node + 0x10)
        if Valid(track) then
            local timePos = memory_read("float", track + trackTimePosOffset)
            local prevTime = previous and previous[track]
            current[track] = timePos or 0
            local restarted = type(prevTime) == "number" and type(timePos) == "number" and timePos == timePos and timePos < prevTime - 0.05
            if not previous or not prevTime or restarted then
                local animation = memory_read("uintptr_t", track + trackAnimationOffset)
                local id = Valid(animation) and ReadAnimationId(animation)
                local attackConfig = (VD.bAutoParry or VD.bShowParryRange) and id and VD.attackAnimations[id]
                if not attackConfig and Valid(animation) and (VD.bAutoParry or VD.bShowParryRange) then
                    local aName = string.lower(ReadStdString(memory_read("uintptr_t", animation + nameOffset)) or "")
                    if aName ~= "" and aName ~= "animation" and (string.find(aName, "attack") or string.find(aName, "slash") or string.find(aName, "swing") or string.find(aName, "strike") or string.find(aName, "lunge")) then
                        attackConfig = {Name = aName}
                    end
                end
                if attackConfig then
                    VD.StartAttack(attackConfig, now)
                elseif id and id ~= "" and not VD.ignoreAnimations[id] and not parry.CrouchAnimations[id] then
                    parry.RecentAnims = parry.RecentAnims or {}
                    parry.RecentAnims[#parry.RecentAnims + 1] = {Id = id, Time = now}
                    if #parry.RecentAnims > 8 then table.remove(parry.RecentAnims, 1) end
                end
                if (bAutoCrouch or (VD.bSkillLog and (VD.bAutoParry or VD.bShowParryRange))) and id and id ~= "" and not parry.CrouchAnimations[id] and not VD.attackAnimations[id] and not parry.SeenIds[id] then
                    parry.SeenIds[id] = true
                    print("[MatchaVD] killer animation " .. tostring(id))
                end
                local crouch = id and parry.CrouchAnimations[id]
                if crouch then parry.Crouch = {Config = crouch, Ends = now + crouch.Duration} end
            end
        end
        node = memory_read("uintptr_t", node)
    end
    killer.Tracks = current
end

function VD.PastLocalPosition(now)
    local history = parry.History
    local chosen = history[1]
    for i = #history, 1, -1 do
        if now - history[i].Time >= VD.parryTuning.PastTime then
            chosen = history[i]
            break
        end
    end
    return chosen and chosen.Position
end

function VD.PressParry()
    local delay = math.random(0, math.max(0, math.floor(VD.parryTuning.HumanizeMs))) / 1000
    if delay > 0 then wait(delay) end
    pcall(setrobloxinput, true)
    if mouse2click then
        mouse2click()
    else
        mouse2press()
        wait(.04)
        mouse2release()
    end
end

function VD.CheckAttack(now)
    local attack = parry.Attack
    if not attack or now < attack.Starts or now - parry.LastParry < VD.parryCooldown then return end
    local function Skip(reason)
        if VD.bSkillLog and now - (attack.LoggedAt or 0) > .25 and attack.LastReason ~= reason then
            attack.LoggedAt, attack.LastReason = now, reason
            print("[MatchaVD][parry] not firing: " .. reason)
        end
    end
    local killerPosition = parry.KillerPosition
    local velocity = parry.KillerVelocity
    if killerPosition and velocity and VD.parryTuning.Prediction > 0 then killerPosition += velocity * VD.parryTuning.Prediction end
    local localPosition = VD.PastLocalPosition(now) or parry.LocalPosition
    if not killerPosition or not localPosition then return Skip("no positions") end
    local offset = localPosition - killerPosition
    local config = attack.Config
    local radius = if config.Length then config.Length + VD.localRadius else VD.parryTuning.Range
    local height = config.Height or VD.attackDefaults.Height
    if math.abs(offset.Y) > height / 2 + VD.localHalfHeight then return Skip(string.format("height diff %.1f", offset.Y)) end
    local flat = Vector3.new(offset.X, 0, offset.Z)
    if flat.Magnitude > radius then
        if flat.Magnitude <= 25 then Skip(string.format("out of range %.1f > %.1f", flat.Magnitude, radius)) end
        return
    end
    if VD.parryTuning.ViewAngle < 360 and flat.Magnitude > 0.5 then
        local ok, look = pcall(function() return parry.Killer.Root.CFrame.LookVector end)
        if ok and look then
            local facing = Vector3.new(look.X, 0, look.Z)
            if facing.Magnitude > 0.01 and facing.Unit:Dot(flat.Unit) < math.cos(math.rad(VD.parryTuning.ViewAngle / 2)) then return Skip("killer not facing you") end
        end
    end
    if VD.bSkillLog then print(string.format("[MatchaVD][parry] PARRY! %s dist %.1f", tostring(config.Name), flat.Magnitude)) end
    parry.Attack, parry.LastParry = nil, now
    task.spawn(VD.PressParry)
end

local function UpdateParry(now)
    if now >= parry.NextRefresh then
        parry.NextRefresh = now + .25
        RefreshParry()
        VD.parryTuning.PastTime = math.clamp(VD.PingSeconds(), 0, .6)
    end
    if not parry.Killer or parry.Team ~= "Survivors" then
        parry.Attack, parry.Crouch, parry.KillerPosition = nil, nil, nil
        return false
    end
    local kPos = parry.Killer.Root.Position
    if not kPos then
        return false
    end
    parry.KillerPosition = kPos
    local elapsed = now - (parry.LastKillerTime or 0)
    if parry.LastKillerPosition and elapsed > 0 and elapsed < .5 then
        local delta = (parry.KillerPosition - parry.LastKillerPosition) / elapsed
        local flat = Vector3.new(delta.X, 0, delta.Z)
        parry.KillerVelocity = if parry.KillerVelocity then parry.KillerVelocity:Lerp(flat, .3) else flat
    else
        parry.KillerVelocity = nil
    end
    parry.LastKillerPosition, parry.LastKillerTime = parry.KillerPosition, now
    parry.LocalPosition = parry.LocalRoot and parry.LocalRoot.Position
    local history = parry.History
    if parry.LocalPosition then
        local last = history[#history]
        if last and now - last.Time > .5 then table.clear(history) end
        history[#history + 1] = {Time = now, Position = parry.LocalPosition}
        while #history > 2 and now - history[2].Time >= VD.parryTuning.PastTime do
            table.remove(history, 1)
        end
    end
    if VD.bAutoParry or bAutoCrouch or VD.bShowParryRange then ScanKillerTracks(now) else parry.Killer.Tracks = nil end
    -- Auto-learn: if a survivor within 16 studs of the killer takes damage, any recent killer animation is an attack
    if (VD.bAutoParry or VD.bShowParryRange) and parry.Survivors then
        parry.Healths = parry.Healths or {}
        local kType = parry.Killer and parry.Killer.Type
        for _, surv in parry.Survivors do
            local hp = surv.Hum.Health
            local prev = parry.Healths[surv.Id]
            parry.Healths[surv.Id] = hp
            if prev and hp and hp < prev - 1 and parry.RecentAnims then
                local sp = surv.Root.Position
                if sp and (sp - kPos).Magnitude <= 16 then
                    for _, rec in parry.RecentAnims do
                        if now - rec.Time <= 0.9 then VD.LearnAttack(rec.Id, kType) end
                    end
                end
            end
        end
    end
    if parry.Attack and now > parry.Attack.Ends then parry.Attack = nil end
    if parry.Crouch and now > parry.Crouch.Ends then parry.Crouch = nil end
    if VD.bAutoParry and parry.HasDagger and VD.parryTuning.Active() then VD.CheckAttack(now) end
    return true
end

local UpdateDaggerAim, RenderDaggerTrajectory, RebuildDaggerGradient

do
    local aimAnimations = {
        ["77303734522729"] = "Hold",
        ["87436543050891"] = "Hold",
        ["79809716042968"] = "Hold",
        ["122765810542358"] = "Hold",
        ["101443662521580"] = "Throw",
        ["127622545856523"] = "Throw",
    }
    local charge = {Max = 163.5, Min = 68, PerSecond = 156, Offset = 6.3}
    charge.At = function(now)
        local held = if charge.HeldSince then now - charge.HeldSince else 0
        return math.clamp(held * charge.PerSecond + charge.Offset, charge.Min, charge.Max)
    end
    local daggerGravity = 96.5
    local daggerLag = .0375
    local aimTimeout = 1
    local daggerHeight = 1.6
    local daggerStep = .04
    local daggerMaxTime = 6
    local daggerMaxDrop = 80
    local groundOffset = 3
    local localRightOffset = 1.5
    local localForwardOffset = .1
    local gradientSteps = 32
    local hitRadius = 1.8
    local legHalfHeight = 1
    local headTop = 1
    local hitSamples = 4
    local throwers, targets, motions = {}, {}, {}
    local ownRoot, ownIsSurvivor
    local nextRefresh = 0
    local arcPoints = {}

    local function LerpColor(a, b, t)
        return Color3.new(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t)
    end

    local gradient, hitGradient, missGradient = {}, {}, {}
    RebuildDaggerGradient = function()
        for i = 0, gradientSteps do
            local fraction = i / gradientSteps
            gradient[i] = LerpColor(daggerColor, daggerEndColor, fraction)
            hitGradient[i] = LerpColor(Color3.fromRGB(255, 120, 50), Color3.fromRGB(255, 30, 30), fraction)
            missGradient[i] = LerpColor(Color3.fromRGB(255, 250, 170), Color3.fromRGB(255, 215, 30), fraction)
        end
    end
    RebuildDaggerGradient()

    local function AnimatorOf(character)
        local humanoid = character and character:FindFirstChild("Humanoid")
        local animator = humanoid and humanoid:FindFirstChild("Animator")
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if animator and root then return animator.Address, root end
        return nil
    end

    local function Refresh()
        local states = {}
        for _, thrower in throwers do states[thrower.Animator] = thrower.State end
        local list, roots, newMotions = {}, {}, {}
        local localPlayer = Players.LocalPlayer
        local localTeam = TeamName(localPlayer)
        local animator, root = AnimatorOf(localPlayer.Character)
        ownRoot, ownIsSurvivor = root, localTeam == "Survivors"
        if animator and localTeam == "Killer" then
            list[#list + 1] = {Animator = animator, Root = root, IsLocal = true, State = states[animator] or {}}
        end
        for _, player in Players:GetPlayers() do
            Yield()
            if player ~= localPlayer then
                local team = TeamName(player)
                if team and team ~= "Spectator" then
                    local character = player.Character
                    local otherAnimator, otherRoot = AnimatorOf(character)
                    if otherAnimator then
                        local id = otherRoot.Address
                        local motion = motions[id] or {}
                        newMotions[id] = motion
                        roots[#roots + 1] = {
                            Team = team,
                            Motion = motion,
                            Root = otherRoot,
                            Head = character:FindFirstChild("Head") or otherRoot,
                            LeftLeg = character:FindFirstChild("Left Leg") or otherRoot,
                            RightLeg = character:FindFirstChild("Right Leg") or otherRoot,
                        }
                        if team == "Killer" then
                            list[#list + 1] = {Animator = otherAnimator, Root = otherRoot, State = states[otherAnimator] or {}}
                        end
                    end
                end
            end
        end
        throwers, targets, motions = list, roots, newMotions
    end

    local function UpdateAimState(state, animator, now)
        local head = memory_read("uintptr_t", animator + activeAnimationsOffset)
        local count = memory_read("uintptr_t", animator + activeAnimationsOffset + 8)
        if not Valid(head) or not count or count > 256 then return end
        local previous, current = state.Tracks, {}
        local holding = false
        local node = memory_read("uintptr_t", head)
        for _ = 1, count do
            if not Valid(node) or node == head then break end
            local track = memory_read("uintptr_t", node + 0x10)
            if Valid(track) then
                current[track] = true
                local animation = memory_read("uintptr_t", track + trackAnimationOffset)
                local kind = Valid(animation) and aimAnimations[ReadAnimationId(animation)]
                local isNew = not previous or not previous[track]
                if kind == "Hold" then
                    holding = true
                    if isNew then state.Aiming = true end
                elseif kind == "Throw" and isNew then
                    state.Aiming = false
                    state.ThrownAt = now
                end
            end
            node = memory_read("uintptr_t", node)
        end
        if state.ThrownAt == now then state.Aiming = false end
        if holding then
            state.LastHold = now
        elseif state.Aiming and (not state.LastHold or now - state.LastHold > aimTimeout) then
            state.Aiming = false
        end
        state.Tracks = current
    end

    local function UpdateMotion(motion, position, now)
        local dt = motion.LastTime and now - motion.LastTime
        if not dt or dt > .5 then
            motion.LastPosition, motion.LastTime, motion.Velocity = position, now, Vector3.new(0, 0, 0)
            return
        end
        if dt < .05 then return end
        local delta = position - motion.LastPosition
        if delta.Magnitude > .03 then
            motion.Velocity = motion.Velocity * .8 + (delta / dt) * .2
        else
            motion.Velocity = motion.Velocity * .85
        end
        motion.LastPosition, motion.LastTime = position, now
    end

    local function DrawStraight(origin, finish, colors)
        local previousX, previousY
        for i = 0, 40 do
            local fraction = i / 40
            local point = origin + (finish - origin) * fraction
            local x, y = ProjectFast(point.X, point.Y, point.Z)
            if x and previousX then DrawLine(previousX, previousY, x, y, colors[math.floor(fraction * gradientSteps)]) end
            previousX, previousY = x, y
        end
    end

    local function BodyShape(target, t)
        local head = target.HeadPosition
        if not head then return nil end
        local feet = target.FeetPosition
        local velocity = target.Motion.Velocity
        if t and velocity then
            local shift = Vector3.new(velocity.X, 0, velocity.Z) * t
            head += shift
            feet += shift
        end
        return head, feet, target.Bottom, head.Y + headTop
    end

    local function PointInBody(point, head, feet, bottom, top)
        if point.Y < bottom or point.Y > top then return false end
        local ax, az = feet.X, feet.Z
        local dx, dz = head.X - ax, head.Z - az
        local lengthSquared = dx * dx + dz * dz
        local s = 0
        if lengthSquared > 0 then
            s = math.clamp(((point.X - ax) * dx + (point.Z - az) * dz) / lengthSquared, 0, 1)
        end
        local offX, offZ = point.X - (ax + dx * s), point.Z - (az + dz * s)
        return offX * offX + offZ * offZ <= hitRadius * hitRadius
    end

    local function SegmentHits(a, b, target, t)
        local head, feet, bottom, top = BodyShape(target, t)
        if not head then return false end
        for i = 0, hitSamples do
            if PointInBody(a + (b - a) * (i / hitSamples), head, feet, bottom, top) then return true end
        end
        return false
    end

    local function BuildArc(origin, velocity, endY)
        local rise = velocity.Y + daggerGravity * daggerLag / 2
        local drop = if endY then origin.Y - endY else daggerMaxDrop
        local discriminant = rise * rise + 2 * daggerGravity * drop
        if discriminant < 0 then return nil end
        local endTime = math.min(daggerMaxTime, (rise + math.sqrt(discriminant)) / daggerGravity)
        local steps = math.max(1, math.ceil(endTime / daggerStep))
        for i = 0, steps do
            local t = endTime * i / steps
            arcPoints[i] = origin + velocity * t - Vector3.new(0, daggerGravity * t * (t - daggerLag) / 2, 0)
        end
        return steps, endTime
    end

    local function ArcHits(origin, velocity, endY)
        local steps, endTime = BuildArc(origin, velocity, endY)
        if not steps then return false end
        for i = 1, steps do
            local t = endTime * i / steps
            for _, target in targets do
                if SegmentHits(arcPoints[i - 1], arcPoints[i], target, t) then return true end
            end
        end
        return false
    end

    world.VeilAim.ArcHeight = function(speed, distance, angle)
        local horizontal = speed * math.cos(angle)
        if horizontal <= 1e-3 then return -math.huge, 0 end
        local t = distance / horizontal
        return speed * math.sin(angle) * t - daggerGravity * t * (t - daggerLag) / 2, t
    end

    world.VeilAim.SolvePitch = function(speed, distance, rise)
        local low, high = -1.4, 1.4
        for _ = 1, 40 do
            local a, b = low + (high - low) / 3, high - (high - low) / 3
            if world.VeilAim.ArcHeight(speed, distance, a) < world.VeilAim.ArcHeight(speed, distance, b) then low = a else high = b end
        end
        local peak = (low + high) / 2
        if world.VeilAim.ArcHeight(speed, distance, peak) < rise then return nil end
        low, high = -1.4, peak
        for _ = 1, 40 do
            local middle = (low + high) / 2
            if world.VeilAim.ArcHeight(speed, distance, middle) < rise then low = middle else high = middle end
        end
        local angle = (low + high) / 2
        local _, t = world.VeilAim.ArcHeight(speed, distance, angle)
        return angle, t
    end

    world.VeilAim.Solve = function(cframe, target, speed, locked)
        local head = target.HeadPosition
        if not head or not target.Position then return nil end
        local origin, look = cframe.Position, cframe.LookVector
        local centre = Vector3.new(target.Position.X, (target.Bottom + head.Y + headTop) / 2, target.Position.Z)
        local toCentre = centre - origin
        if toCentre.Magnitude < 1 then return nil end
        if not locked and math.deg(math.acos(math.clamp(look:Dot(toCentre.Unit), -1, 1))) > world.VeilAim.Fov then return nil end
        local velocity = target.Motion.Velocity or Vector3.new(0, 0, 0)
        local flatVelocity = Vector3.new(velocity.X, 0, velocity.Z)
        local t, angle, point = 0, nil, centre
        for _ = 1, 3 do
            point = centre + flatVelocity * t
            local flat = Vector3.new(point.X - origin.X, 0, point.Z - origin.Z)
            angle, t = world.VeilAim.SolvePitch(speed, flat.Magnitude, point.Y - origin.Y)
            if not angle then return nil end
        end
        world.VeilAim.MarkPoint = point
        local flat = Vector3.new(point.X - origin.X, 0, point.Z - origin.Z)
        if flat.Magnitude < .01 then return nil end
        local unit = flat.Unit
        return Vector3.new(unit.X * math.cos(angle), math.sin(angle), unit.Z * math.cos(angle))
    end

    world.VeilAim.Steer = function(camera, position, look, want)
        if look:Dot(want) > .999999 or not guard.SameServer() then return end
        local blended = look + (want - look) * world.VeilAim.Speed
        if blended.Magnitude < 1e-4 then return end
        camera.lookAt(position, position + blended.Unit)
    end

    local function DrawArc(origin, velocity, startOffset, endY, colors)
        local steps = BuildArc(origin, velocity, endY)
        if not steps then return end
        local previousX, previousY
        for i = 0, steps do
            local fraction = i / steps
            local point = arcPoints[i]
            if startOffset then point += startOffset * (1 - fraction) end
            local x, y = ProjectFast(point.X, point.Y, point.Z, if startOffset then .05 else nil)
            if x and previousX then DrawLine(previousX, previousY, x, y, colors[math.floor(fraction * gradientSteps)]) end
            previousX, previousY = x, y
        end
    end

    local function TargetBody()
        if not frame.Ready then return nil end
        local best, bestDistance
        for _, target in targets do
            local position = target.Position
            local x = position and Project(position.X, position.Y, position.Z)
            if x and x >= 0 and x <= frame.HalfWidth * 2 then
                local distance = math.abs(x - frame.HalfWidth)
                if not bestDistance or distance < bestDistance then
                    best, bestDistance = target, distance
                end
            end
        end
        return best
    end

    local function EnemyArc(thrower)
        local rootPosition, rootFrame = thrower.Root.Position, thrower.Root.CFrame
        if not rootPosition or not rootFrame then
            thrower.Origin = nil
            return
        end
        local origin = rootPosition + Vector3.new(0, daggerHeight, 0)
        local look = rootFrame.LookVector
        if look.Magnitude < .01 then
            thrower.Origin = nil
            return
        end
        local farthest
        for _, target in targets do
            if target.Team == "Survivors" and target.Position then
                local distance = (target.Position - origin).Magnitude
                if not farthest or distance > farthest then farthest = distance end
            end
        end
        local ownPosition = ownIsSurvivor and ownRoot and ownRoot.Position
        if ownPosition then
            local distance = (ownPosition - origin).Magnitude
            if not farthest or distance > farthest then farthest = distance end
        end
        thrower.Origin = origin
        thrower.Finish = origin + look.Unit * (if farthest then farthest + 10 else 100)
    end

    UpdateDaggerAim = function(now, reset)
        if reset then throwers, targets, motions, nextRefresh = {}, {}, {}, 0 end
        if now >= nextRefresh then
            nextRefresh = NextSlot(now, .25)
            Refresh()
            now = tick()
        end
        if #throwers == 0 then return false end
        for _, target in targets do
            local position = target.Root.Position
            local head, left, right = target.Head.Position, target.LeftLeg.Position, target.RightLeg.Position
            if position and head and left and right then
                target.Position, target.HeadPosition = position, head
                target.FeetPosition = (left + right) / 2
                target.Bottom = math.min(left.Y, right.Y) - legHalfHeight
                UpdateMotion(target.Motion, position, now)
            else
                target.Position, target.HeadPosition = nil, nil
            end
        end
        local leftHeld = ismouse1pressed()
        if leftHeld == true then charge.HeldSince = charge.HeldSince or now else charge.HeldSince = nil end
        local spearMode = world.KillerType == "Veil" and world.KillerCharacter and ReadAttribute(world.KillerCharacter, "spearmode") == true
        for _, thrower in throwers do
            if not VD.animVerified then VD.VerifyAnimationOffset(thrower.Animator) end
            UpdateAimState(thrower.State, thrower.Animator, now)
            thrower.Aiming = if thrower.IsLocal
                then (thrower.State.Aiming == true and leftHeld == true) or spearMode
                else thrower.State.Aiming == true
            if thrower.IsLocal then
                local aim = world.VeilAim
                aim.Target = nil
                aim.TargetLocked = false
                local keyHeld = aim.KeyHeld and aim.KeyHeld()
                if not keyHeld or not thrower.Aiming then aim.Locked = nil end
                local target
                if aim.Enabled and thrower.Aiming and world.KillerType == "Veil" then
                    if aim.Locked then
                        for _, candidate in targets do
                            if candidate.Root == aim.Locked then target = candidate end
                        end
                    end
                    local locked = target ~= nil
                    target = target or TargetBody()
                    if target then
                        aim.Target = target
                        aim.TargetLocked = locked
                        if keyHeld then aim.Locked = target.Root end
                    end
                end
                if VD.bSkillLog and aim.Enabled and now >= (aim.NextDiag or 0) then
                    aim.NextDiag = now + 3
                    local playing = {}
                    for track in thrower.State.Tracks or {} do
                        local anim = memory_read("uintptr_t", track + trackAnimationOffset)
                        if Valid(anim) then playing[#playing + 1] = ReadAnimationId(anim) end
                    end
                    print(string.format("[MatchaVD][veil aim] killerType=%q spearMode=%s stateAim=%s left=%s aiming=%s targets=%d body=%s mark=%s key=%s anims=%s",
                        tostring(world.KillerType), tostring(spearMode), tostring(thrower.State.Aiming), tostring(leftHeld), tostring(thrower.Aiming),
                        #targets, tostring(target ~= nil), tostring(aim.MarkPoint ~= nil), tostring(keyHeld), table.concat(playing, ",")))
                end
            end
            if thrower.Aiming then
                if thrower.IsLocal then
                    local camera = workspace.CurrentCamera
                    local target = TargetBody()
                    local ownPosition = ownRoot and ownRoot.Position
                    local endY = if target then target.Bottom elseif ownPosition then ownPosition.Y - groundOffset else nil
                    thrower.EndY = endY
                    if camera then
                        local cframe = camera.CFrame
                        thrower.Hit = ArcHits(cframe.Position, cframe.LookVector * charge.At(now), endY)
                    end
                else
                    EnemyArc(thrower)
                end
            end
        end
        return true
    end

    RenderDaggerTrajectory = function()
        local now = tick()
        if ismouse1pressed() == true then charge.HeldSince = charge.HeldSince or now else charge.HeldSince = nil end
        for _, thrower in throwers do
            if thrower.IsLocal then
                local aim = world.VeilAim
                aim.MarkPoint = nil
                local target = thrower.Aiming and aim.Enabled and aim.Target
                if target then
                    local pos = target.Root.Position
                    local head = target.Head.Position
                    if pos and head then
                        target.Position, target.HeadPosition = pos, head
                    end
                    local camera = workspace.CurrentCamera
                    if camera then
                        local cframe = camera.CFrame
                        local want = aim.Solve(cframe, target, charge.At(now), aim.TargetLocked)
                        if want and aim.KeyHeld and aim.KeyHeld() then
                            aim.Steer(camera, cframe.Position, cframe.LookVector, want)
                        end
                    end
                end
            end
            local point = thrower.IsLocal and thrower.Aiming and world.VeilAim.Enabled and world.VeilAim.MarkPoint
            if point then
                local x, y = Project(point.X, point.Y, point.Z)
                if x then
                    local size = world.VeilAim.XSize
                    DrawLine(x - size, y - size, x + size, y + size, world.VeilAim.XColor)
                    DrawLine(x - size, y + size, x + size, y - size, world.VeilAim.XColor)
                end
            end
            if thrower.Aiming then
                if thrower.IsLocal then
                    local origin = Vector3.new(frame.PX, frame.PY, frame.PZ)
                    local look = Vector3.new(frame.LX, frame.LY, frame.LZ)
                    local right = Vector3.new(frame.RX, frame.RY, frame.RZ)
                    if bDaggerTrajectory then
                        DrawArc(origin, look * charge.At(now), right * localRightOffset + look * localForwardOffset, thrower.EndY, if thrower.Hit then hitGradient else missGradient)
                    end
                elseif bDaggerTrajectory and thrower.Origin and thrower.Finish then
                    DrawStraight(thrower.Origin, thrower.Finish, gradient)
                end
            end
        end
    end
end

local function RefreshWorld(now)
    local player = Players.LocalPlayer
    world.LocalTeam = TeamName(player)
    local character = player.Character
    world.LocalRoot = character and character:FindFirstChild("HumanoidRootPart")
    local killerCharacter
    for _, other in Players:GetPlayers() do
        if TeamName(other) == "Killer" then
            killerCharacter = other.Character
            break
        end
    end
    if killerCharacter ~= world.KillerCharacter then world.NextKillerType = 0 end
    world.KillerCharacter = killerCharacter
    world.KillerRoot = killerCharacter and killerCharacter:FindFirstChild("HumanoidRootPart")
    if not killerCharacter then
        world.KillerType = ""
    elseif now >= world.NextKillerType then
        world.NextKillerType = now + 2
        world.KillerType = tostring(ReadAttribute(killerCharacter, "MorphedKiller") or "")
    end
end

local RenderMapEntities, UpdateZombiePositions

-- Bear traps and Cure zombies. Uses the normal instance API (no memory offsets), so it
-- keeps working when the offsets server is down, and does not depend on the killer type.
do
    local traps, zombies = {}, {}
    local limbs = {"Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg"}
    local classifyWindow = 3

    local function PartCFrame(part)
        if not part then return nil end
        local ok, cf = pcall(function() return part.CFrame end)
        if ok and cf then return cf.Position, cf.UpVector end
    end

    UpdateZombiePositions = function()
        for _, zombie in zombies do
            local parts = zombie.Parts
            local head = PartCFrame(parts.Head)
            local torso, torsoUp = PartCFrame(parts.Torso)
            local bones
            if head and torso then
                local neck, pelvis = torso + torsoUp, torso - torsoUp
                bones = {{head, neck}, {neck, pelvis}}
                for _, side in {"Left", "Right"} do
                    local arm, armUp = PartCFrame(parts[side .. " Arm"])
                    if arm then
                        local shoulder = arm + armUp
                        bones[#bones + 1] = {neck, shoulder}
                        bones[#bones + 1] = {shoulder, arm - armUp}
                    end
                    local leg, legUp = PartCFrame(parts[side .. " Leg"])
                    if leg then
                        local hip = leg + legUp
                        bones[#bones + 1] = {pelvis, hip}
                        bones[#bones + 1] = {hip, leg - legUp}
                    end
                end
            end
            zombie.Bones, zombie.Head = bones, head
        end
    end

    AddJob("Map entities", false, function()
        local known, firstSeen = {}, {}
        local mapAddress
        while Running() do
            local wantTraps, wantZombies = bTrapESP, bZombieESP
            if not wantTraps then traps = {} end
            if not wantZombies then zombies = {} end
            local map = workspace:FindFirstChild("Map")
            if not (wantTraps or wantZombies) or not isrbxactive() or not map then
                mapAddress = nil
                Sleep(.5)
            else
                if map.Address ~= mapAddress then
                    mapAddress, known, firstSeen, traps, zombies = map.Address, {}, {}, {}, {}
                end
                local now = tick()
                local seen = {}
                local queue = map:GetChildren()
                local index, checked = 1, 0
                while index <= #queue and index <= 20000 do
                    local child = queue[index]
                    index += 1
                    local address = child.Address
                    if not seen[address] then
                        seen[address] = true
                        local name = child.Name
                        if known[address] == nil then
                            if string.match(name, "^%d+$") then
                                known[address] = "Folder"
                            elseif name == "BearTrap" then
                                local cube = child:FindFirstChild("Cube")
                                local position = cube and cube.Position
                                if position then
                                    traps[address] = {Position = position}
                                    known[address] = "Trap"
                                end
                            elseif wantZombies and child.ClassName == "Model" then
                                firstSeen[address] = firstSeen[address] or now
                                local humanoid = child:FindFirstChild("Humanoid")
                                if humanoid and child:FindFirstChild("HumanoidRootPart") and child:FindFirstChild("RagdollConstraints") then
                                    if Players:FindFirstChild(name) then
                                        known[address] = false
                                    else
                                        local parts = {}
                                        for _, limb in limbs do parts[limb] = child:FindFirstChild(limb) end
                                        zombies[address] = {Parts = parts}
                                        known[address] = "Zombie"
                                    end
                                elseif now - firstSeen[address] > classifyWindow then
                                    known[address] = false
                                end
                            else
                                known[address] = false
                            end
                            checked += 1
                            if checked % 200 == 0 then Yield() end
                        end
                        if known[address] == "Folder" then
                            for _, grandchild in child:GetChildren() do queue[#queue + 1] = grandchild end
                        end
                    end
                end
                for address in known do
                    if not seen[address] then
                        known[address], firstSeen[address], traps[address], zombies[address] = nil, nil, nil, nil
                    end
                end
                Sleep(1)
            end
        end
    end)

    RenderMapEntities = function()
        for _, trap in traps do
            local p = trap.Position
            local tx, ty = ProjectFast(p.X, p.Y + .55, p.Z)
            local bx, by = ProjectFast(p.X, p.Y - .55, p.Z)
            if tx and bx then
                local cx = (tx + bx) * .5
                local height = math.max(12, by - ty)
                local width = math.max(18, height * 1.15)
                local left = math.floor(cx - width * .5 + .5)
                local topY = math.floor(ty + .5)
                local wInt = math.floor(width + .5)
                local hInt = math.floor(height + .5)
                local right = left + wInt
                local bottomY = topY + hInt
                local arm = math.floor(math.clamp(math.min(wInt, hInt) * .28, 4, 14) + .5)
                DrawLine(left, topY, right, topY, trapColor)
                DrawLine(right, topY, right, bottomY, trapColor)
                DrawLine(right, bottomY, left, bottomY, trapColor)
                DrawLine(left, bottomY, left, topY, trapColor)
                DrawLine(left, topY + arm, left, topY, trapColor)
                DrawLine(left, topY, left + arm, topY, trapColor)
                DrawLine(right - arm, topY, right, topY, trapColor)
                DrawLine(right, topY, right, topY + arm, trapColor)
                DrawLine(left, bottomY - arm, left, bottomY, trapColor)
                DrawLine(left, bottomY, left + arm, bottomY, trapColor)
                DrawLine(right - arm, bottomY, right, bottomY, trapColor)
                DrawLine(right, bottomY, right, bottomY - arm, trapColor)
                local dx, dy, dz = p.X - frame.PX, p.Y - frame.PY, p.Z - frame.PZ
                local dist = math.floor(math.sqrt(dx * dx + dy * dy + dz * dz) + .5)
                DrawText(math.floor(cx + .5), topY - 15, string.format("Trap %dm", dist), trapColor)
            end
        end
        for _, zombie in zombies do
            for _, bone in zombie.Bones or {} do
                local a, b = bone[1], bone[2]
                local ax, ay = ProjectFast(a.X, a.Y, a.Z)
                local bx, by = ProjectFast(b.X, b.Y, b.Z)
                if ax and bx then DrawLine(ax, ay, bx, by, zombieColor) end
            end
            local head = zombie.Head
            if head then
                local x, y = ProjectFast(head.X, head.Y + 1.5, head.Z)
                if x then DrawText(x, y, "Zombie", zombieColor) end
            end
        end
    end
end
local UpdateAutoCrouch, ReleaseCrouch

do
    local crouching = false
    local heldKey
    local cachedKey, cachedToggle, nextKeyRead = 0xA2, false, 0
    local keyNames = {
        LeftControl = 0xA2, RightControl = 0xA3, LeftShift = 0xA0, RightShift = 0xA1,
        LeftAlt = 0xA4, RightAlt = 0xA5, Space = 0x20, Tab = 0x09, CapsLock = 0x14,
    }
    for c = 0x41, 0x5A do keyNames[string.char(c)] = c end
    for c = 0, 9 do keyNames[tostring(c)] = 0x30 + c end

    -- the game's crouch bind is user-configurable (kb_crouch) and may be toggle (crouchtoggle)
    local function CrouchSettings(now)
        if now >= nextKeyRead then
            nextKeyRead = now + 1
            local player = Players.LocalPlayer
            local name = player and player:GetAttribute("kb_crouch")
            if type(name) ~= "string" or name == "" then name = "LeftControl" end
            if name == "LeftControl" and player and player:GetAttribute("RetroShoulder") ~= nil then name = "C" end
            cachedKey = keyNames[name] or 0xA2
            cachedToggle = player and player:GetAttribute("crouchtoggle") == true or false
        end
        return cachedKey, cachedToggle
    end

    local function Tap(key)
        keypress(key)
        task.spawn(function()
            wait(.05)
            keyrelease(key)
        end)
    end

    ReleaseCrouch = function()
        if crouching then
            local key, toggle = heldKey or 0xA2, cachedToggle
            if toggle then Tap(key) else keyrelease(key) end
        end
        crouching, heldKey = false, nil
    end

    UpdateAutoCrouch = function()
        local crouch = parry.Crouch
        local killerPosition, localPosition = parry.KillerPosition, parry.LocalPosition
        local shouldCrouch = crouch ~= nil and killerPosition ~= nil and localPosition ~= nil
            and (localPosition - killerPosition).Magnitude <= crouch.Config.Range
        if shouldCrouch and not crouching then
            local key, toggle = CrouchSettings(tick())
            heldKey = key
            if toggle then Tap(key) else keypress(key) end
            crouching = true
        elseif not shouldCrouch and crouching then
            ReleaseCrouch()
        end
    end
end

local UpdateInfoHud, RenderInfoHud

do
    local style = {
        File = "vd_hud.txt",
        TitleHeight = 28,
        LineHeight = 18,
        TextSize = 13,
        CharWidth = 6.8,
        Padding = 8,
        GripSize = 12,
        MinWidth = 210,
        MaxLines = 40,
        Background = Color3.fromRGB(18, 19, 22),
        Border = Color3.fromRGB(48, 50, 56),
        Bar = Color3.fromRGB(22, 23, 27),
        Accent = Color3.fromRGB(82, 209, 100),
        Divider = Color3.fromRGB(42, 44, 50),
        BarBg = Color3.fromRGB(46, 48, 54),
        TextColor = Color3.fromRGB(235, 236, 240),
        Muted = Color3.fromRGB(135, 138, 148),
        Heading = Color3.fromRGB(235, 236, 240),
        Idle = Color3.fromRGB(185, 188, 198),
        Working = Color3.fromRGB(255, 210, 75),
        Failing = Color3.fromRGB(255, 85, 85),
        Done = Color3.fromRGB(82, 209, 100),
    }
    style.KillerAttributes = {
        Veil = {
            {Attribute = "spearmode", Name = "Spear equipped", Kind = "Bool", TrueColor = style.Failing},
            {Attribute = "Spears", Name = "Spears", Kind = "Number"},
            {Attribute = "special", Name = "Special spear", Kind = "Bool", TrueColor = style.Working},
        },
        Slasher = {
            {Attribute = "LakeMist", Name = "Invisible", Kind = "Bool", TrueColor = style.Failing},
            {Attribute = "Pursuit", Name = "Pursuiting", Kind = "Bool", TrueColor = style.Failing},
        },
        Butcher = {
            {Attribute = "Beartraps", Name = "Bear traps", Kind = "Number"},
        },
        Killer = {
            {Attribute = "Frenzy", Name = "Killer frenzy", Kind = "Bool", TrueColor = style.Failing},
        },
        Masked = {
            {Attribute = "Mask", Name = "Mask type", Kind = "Text", OtherColor = style.Working, Values = {
                Tony = {Text = "Lethal punches", Color = style.Working},
                Richard = {Text = "Basic"},
                Cobra = {Text = "Extended lunge", Color = style.Working},
                Rabbit = {Text = "Faster vaults", Color = style.Working},
                Brandon = {Text = "Walk faster", Color = style.Working},
                Richter = {Text = "Complete stealth", Color = style.Working},
                Alex = {Text = "Chainsaw time", Color = style.Working},
            }},
        },
    }
    style.CommonAttributes = {
        {Attribute = "Immobile", Name = "Stunned", Kind = "Bool", TrueColor = style.Working},
        {Attribute = "IsCarrying", Name = "Carrying", Kind = "Bool", TrueColor = style.Working},
        {Attribute = "IsChasing", Name = "Chasing", Kind = "Bool", TrueColor = style.Working},
        {Attribute = "speedboost", Name = "Speed", Kind = "Number", Prefix = "x", Decimals = 2, NormalValue = 1, Missing = 1, ChangedColor = style.Working},
    }

    local hud = {X = 40, Y = 200, Width = 256, Lines = {}, NextGenerators = 0, NextKiller = 0, NextRead = 0, NextPerks = 0, Perks = {}, Values = {}, Shown = {}, ReadIndex = 0, WasDown = false}
    if isfile(style.File) then
        local x, y, w = string.match(readfile(style.File), "(%-?%d+) (%-?%d+) (%d+)")
        if x then hud.X, hud.Y, hud.Width = tonumber(x), tonumber(y), math.max(tonumber(w), style.MinWidth) end
    end

    local function Create(kind, properties)
        local object = Drawing.new(kind)
        if kind == "Text" and textFont then object.Font = textFont end
        for key, value in properties do object[key] = value end
        object.Visible = false
        allDrawings[#allDrawings + 1] = object
        return {Object = object, Visible = false}
    end

    local background = Create("Square", {Filled = true, Color = style.Background, Transparency = .92, Rounding = 8, ZIndex = 10})
    local border = Create("Square", {Filled = false, Thickness = 1, Color = style.Border, Transparency = .95, Rounding = 8, ZIndex = 11})
    local bar = Create("Square", {Filled = true, Color = style.Bar, Transparency = .95, Rounding = 8, ZIndex = 11})
    local headerLine = Create("Square", {Filled = true, Color = style.Divider, Transparency = .95, ZIndex = 12})
    local grip1 = Create("Circle", {Filled = true, NumSides = 8, Radius = 1.2, Color = style.Muted, Transparency = .85, ZIndex = 13})
    local grip2 = Create("Circle", {Filled = true, NumSides = 8, Radius = 1.2, Color = style.Muted, Transparency = .85, ZIndex = 13})
    local grip3 = Create("Circle", {Filled = true, NumSides = 8, Radius = 1.2, Color = style.Muted, Transparency = .85, ZIndex = 13})
    local title = Create("Text", {Size = style.TextSize, Outline = true, Center = false, Color = style.TextColor, Text = "Info HUD", ZIndex = 13})
    local rows, vals, barsBg, barsFill, dividers = {}, {}, {}, {}, {}
    for i = 1, style.MaxLines do
        rows[i] = Create("Text", {Size = style.TextSize, Outline = true, Center = false, ZIndex = 13})
        vals[i] = Create("Text", {Size = style.TextSize, Outline = true, Center = false, ZIndex = 13})
        barsBg[i] = Create("Square", {Filled = true, Color = style.BarBg, Transparency = .95, Rounding = 3, ZIndex = 12})
        barsFill[i] = Create("Square", {Filled = true, Color = style.Done, Transparency = 1, Rounding = 3, ZIndex = 13})
        dividers[i] = Create("Square", {Filled = true, Color = style.Divider, Transparency = .9, ZIndex = 12})
    end
    local arrowLines = {}
    for i = 1, 24 do
        arrowLines[i] = {
            Left = Create("Line", {Thickness = 1.5, Transparency = 1, ZIndex = 13}),
            Right = Create("Line", {Thickness = 1.5, Transparency = 1, ZIndex = 13}),
        }
    end
    local parts = {background, border, bar, headerLine, grip1, grip2, grip3, title}

    local function Show(entry, visible)
        if entry.Visible ~= visible then
            entry.Visible = visible
            entry.Object.Visible = visible
        end
    end

    local function Place(entry, key, x, y)
        x, y = math.floor(x + .5), math.floor(y + .5)
        if entry[key .. "X"] ~= x or entry[key .. "Y"] ~= y then
            entry[key .. "X"], entry[key .. "Y"] = x, y
            entry.Object[key] = Vector2.new(x, y)
        end
    end

    local function Set(entry, key, value)
        if entry[key] ~= value then
            entry[key] = value
            entry.Object[key] = value
        end
    end

    local function FormatValue(shown, value)
        if shown.Kind == "Bool" then
            local state = value == true or value == "true"
            return if state then "ON" else "OFF", if state and shown.TrueColor then shown.TrueColor else style.Muted
        end
        if value == nil then value = shown.Missing end
        if value == nil then return "?", style.Muted end
        if shown.Kind == "Text" then
            local text = tostring(value)
            local mapped = shown.Values and shown.Values[text]
            if mapped then return mapped.Text, mapped.Color or style.TextColor end
            return text, shown.OtherColor or style.TextColor
        end
        if shown.Kind == "Active" then
            local ts = tonumber(value)
            local ref = (ts and ts > 1e9) and os.time() or tick()
            if ts and ts > ref then return "Active", style.Failing end
            return "Idle", style.Muted
        end
        if shown.Kind == "Cooldown" then
            local ts = tonumber(value)
            if not ts or ts <= 0 then return "Ready", style.Done end
            local ref = if ts > 1e9 then os.time() else tick()
            local rem = ts - ref
            if rem <= 0 then return "Ready", style.Done end
            return string.format("%.1fs", rem), style.Working
        end
        local number = tonumber(value)
        if not number then return tostring(value), style.TextColor end
        local color = if shown.NormalValue and number > shown.NormalValue + 1e-6 then shown.ChangedColor else style.TextColor
        local text
        if shown.Decimals then
            local scale = 10 ^ shown.Decimals
            text = string.format("%." .. shown.Decimals .. "f", math.floor(number * scale + 1e-9) / scale)
        elseif number == math.floor(number) then
            text = string.format("%d", number)
        else
            text = string.format("%.4g", number)
        end
        return (shown.Prefix or "") .. text, color
    end

    local function RefreshLines()
        local addresses = {}
        for address in trackers.Generators.Entries do addresses[#addresses + 1] = address end
        table.sort(addresses)
        local doneCount = 0
        local genLines = {}
        for idx, address in addresses do
            local entry = trackers.Generators.Entries[address]
            local state = entry.State
            if state == "Done" then doneCount += 1 end
            local color = if state == "Done" then style.Done elseif state == "Falling" then style.Failing elseif state == "Rising" then style.Working else style.Idle
            local pct = tonumber(string.match(entry.Text or "", "(%d+)"))
            local frac = pct and math.clamp(pct / 100, 0, 1) or (state == "Done" and 1 or 0)
            local pctText = if entry.Text ~= "" then entry.Text else "?"
            local etaText
            if state == "Rising" and entry.EtaEnd then
                local s = math.max(1, math.ceil(entry.EtaEnd - tick()))
                etaText = if s >= 60 then string.format("%dm%02ds", math.floor(s / 60), s % 60) else (tostring(s) .. "s")
            end
            genLines[#genLines + 1] = {
                Text = "G" .. tostring(idx),
                Value = if etaText then (etaText .. " " .. pctText) else pctText,
                Color = style.Muted,
                ValueColor = color,
                Progress = frac,
                BarColor = color,
                GenRow = true,
                State = state,
                Repairers = entry.Repairers or 0,
            }
        end
        local lines = {{Text = "Generators", Value = string.format("%d / %d", doneCount, #addresses), Color = style.Heading, ValueColor = style.Muted, Heading = true}}
        for _, gl in genLines do lines[#lines + 1] = gl end
        if #addresses == 0 then lines[#lines + 1] = {Text = "No generators found", Color = style.Muted} end
        lines[#lines + 1] = {Gap = true}
        local giftCount = world.GiftCount or 0
        lines[#lines + 1] = {
            Text = "Gifts left",
            Value = tostring(giftCount),
            Color = style.TextColor,
            ValueColor = if giftCount > 0 then giftColor else style.Done,
        }
        local vaultText, vaultColor
        if not vault.Ready then
            vaultText, vaultColor = "Not scanned", style.Muted
        elseif vault.Enabled then
            vaultText, vaultColor = "ON", style.Done
        else
            vaultText, vaultColor = "OFF", style.Muted
        end
        lines[#lines + 1] = {
            Text = "Always vault",
            Value = vaultText,
            Color = style.TextColor,
            ValueColor = vaultColor,
        }
        lines[#lines + 1] = {Gap = true}
        lines[#lines + 1] = {Text = "Killer", Value = if world.KillerType ~= "" then world.KillerType else nil, Color = style.Heading, ValueColor = style.Muted, Heading = true}
        if not world.KillerCharacter then
            lines[#lines + 1] = {Text = "No killer found", Color = style.Muted}
        else
            for _, shown in hud.Shown do
                local valText, valColor = FormatValue(shown, hud.Values[shown.Attribute])
                lines[#lines + 1] = {Text = shown.Name, Value = valText, Color = style.TextColor, ValueColor = valColor}
            end
            lines[#lines + 1] = {Gap = true}
            lines[#lines + 1] = {Text = "Perks", Color = style.Heading, Heading = true}
            for _, perk in hud.Perks do lines[#lines + 1] = {Text = "- " .. perk, Color = style.Muted} end
            if #hud.Perks == 0 then lines[#lines + 1] = {Text = "No perks detected", Color = style.Muted} end
        end
        hud.Lines = lines
    end

    local showCommonAttributes = false
    local function ReadNextAttribute()
        local killer = world.KillerCharacter
        if killer ~= hud.Killer or world.KillerType ~= hud.KillerType then
            hud.Killer, hud.KillerType, hud.Values, hud.ReadIndex = killer, world.KillerType, {}, 0
            local shownList = {}
            for _, shown in style.KillerAttributes[world.KillerType] or {} do shownList[#shownList + 1] = shown end
            if showCommonAttributes then
                for _, shown in style.CommonAttributes do shownList[#shownList + 1] = shown end
            end
            hud.Shown = shownList
        end
        if not killer or #hud.Shown == 0 then return end
        hud.ReadIndex = hud.ReadIndex % #hud.Shown + 1
        local shown = hud.Shown[hud.ReadIndex]
        hud.Values[shown.Attribute] = ReadAttribute(killer, shown.Attribute)
    end

    local function HandleMouse()
        local mouse = hud.Mouse
        if not mouse then
            mouse = Players.LocalPlayer:GetMouse()
            hud.Mouse = mouse
        end
        local down = ismouse1pressed() == true
        local x, y = mouse.X, mouse.Y
        if down and not hud.WasDown then
            local height = hud.Height or 0
            if x >= hud.X + hud.Width - style.GripSize - 2 and x <= hud.X + hud.Width and y >= hud.Y + height - style.GripSize - 2 and y <= hud.Y + height then
                hud.Drag, hud.OffsetX = "Resize", hud.X + hud.Width - x
            elseif x >= hud.X and x <= hud.X + hud.Width and y >= hud.Y and y <= hud.Y + style.TitleHeight then
                hud.Drag, hud.OffsetX, hud.OffsetY = "Move", hud.X - x, hud.Y - y
            end
        elseif not down and hud.Drag then
            hud.Drag = nil
            writefile(style.File, string.format("%d %d %d", math.floor(hud.X), math.floor(hud.Y), math.floor(hud.Width)))
        end
        hud.WasDown = down
        if hud.Drag == "Move" then
            hud.X, hud.Y = x + hud.OffsetX, y + hud.OffsetY
        elseif hud.Drag == "Resize" then
            hud.Width = math.max(x + hud.OffsetX - hud.X, style.MinWidth)
        end
    end

    local function ReadPerks(now)
        local killer = world.KillerCharacter
        if killer ~= hud.PerkKiller then
            hud.PerkKiller, hud.Perks, hud.NextPerks = killer, {}, 0
        end
        if killer and now >= hud.NextPerks then
            hud.NextPerks = now + 5
            local perks = {}
            for _, child in killer:GetChildren() do
                if child.ClassName == "Script" then
                    local name = string.match(child.Name, "^(.-)%s+%d+$")
                    if name and name ~= "" then perks[#perks + 1] = child.Name end
                end
            end
            table.sort(perks)
            hud.Perks = perks
        end
    end

    UpdateInfoHud = function(now)
        HandleMouse()
        ReadPerks(now)
        if now >= hud.NextRead then
            hud.NextRead = now + .06
            ReadNextAttribute()
        end
        if now >= hud.NextKiller then
            hud.NextKiller = NextSlot(now, .37)
            RefreshLines()
        end
    end

    local function TextWidth(entry, str)
        local w = 0
        for i = 1, #str do
            local ch = string.sub(str, i, i)
            if ch == "i" or ch == "l" or ch == "I" or ch == "1" or ch == "." or ch == ":" or ch == " " or ch == "|" then
                w += 3.5
            elseif ch == "f" or ch == "j" or ch == "r" or ch == "t" or ch == "/" or ch == "-" then
                w += 4.5
            elseif ch == "M" or ch == "W" or ch == "%" or ch == "m" or ch == "w" then
                w += 8
            elseif ch >= "A" and ch <= "Z" then
                w += 7
            else
                w += 5.8
            end
        end
        return math.ceil(w)
    end

    RenderInfoHud = function(visible)
        if not visible then
            for _, entry in parts do Show(entry, false) end
            for i = 1, style.MaxLines do
                Show(rows[i], false)
                Show(vals[i], false)
                Show(barsBg[i], false)
                Show(barsFill[i], false)
                Show(dividers[i], false)
            end
            for i = 1, #arrowLines do
                Show(arrowLines[i].Left, false)
                Show(arrowLines[i].Right, false)
            end
            return
        end
        local lineCount, gaps = 0, 0
        for _, line in hud.Lines do
            if line.Gap then gaps += 1 else lineCount += 1 end
        end
        lineCount = math.min(lineCount, style.MaxLines)
        local height = style.TitleHeight + 8 + lineCount * style.LineHeight + gaps * 10 + style.Padding
        hud.Height = height
        Place(background, "Position", hud.X, hud.Y)
        Place(background, "Size", hud.Width, height)
        Place(border, "Position", hud.X, hud.Y)
        Place(border, "Size", hud.Width, height)
        Place(bar, "Position", hud.X, hud.Y)
        Place(bar, "Size", hud.Width, style.TitleHeight)
        Place(headerLine, "Position", hud.X + 1, hud.Y + style.TitleHeight)
        Place(headerLine, "Size", hud.Width - 2, 1)
        Place(title, "Position", hud.X + style.Padding, hud.Y + 7)
        Place(grip1, "Position", hud.X + hud.Width - 6, hud.Y + height - 6)
        Place(grip2, "Position", hud.X + hud.Width - 10, hud.Y + height - 6)
        Place(grip3, "Position", hud.X + hud.Width - 6, hud.Y + height - 10)
        for _, entry in parts do Show(entry, true) end

        local innerW = hud.Width - style.Padding * 2
        local maxChars = math.max(math.floor(innerW / style.CharWidth), 6)
        local y = hud.Y + style.TitleHeight + 8
        local used, divUsed, arrowUsed = 0, 0, 0
        for _, line in hud.Lines do
            if line.Gap then
                if divUsed < style.MaxLines then
                    divUsed += 1
                    local d = dividers[divUsed]
                    Place(d, "Position", hud.X + style.Padding, y + 4)
                    Place(d, "Size", innerW, 1)
                    Show(d, true)
                end
                y += 10
            elseif used < style.MaxLines then
                used += 1
                local row = rows[used]
                local val = vals[used]
                local bg = barsBg[used]
                local fill = barsFill[used]
                local text = line.Text
                local valText = line.Value
                if line.GenRow then
                    local vw = 0
                    if valText then
                        Set(val, "Text", valText)
                        Set(val, "Color", line.ValueColor or style.TextColor)
                        vw = TextWidth(val, valText)
                        Place(val, "Position", hud.X + hud.Width - style.Padding - vw, y)
                        Show(val, true)
                    else
                        Show(val, false)
                    end
                    local arrowsW = 0
                    if line.State == "Rising" then
                        local count = math.clamp(line.Repairers or 1, 1, 3)
                        arrowsW = count * 8 + 4
                        local startX = hud.X + hud.Width - style.Padding - vw - arrowsW + 2
                        for k = 1, count do
                            if arrowUsed < #arrowLines then
                                arrowUsed += 1
                                local al = arrowLines[arrowUsed]
                                local ax = startX + (k - 1) * 8
                                local ay = y + 6
                                Place(al.Left, "From", ax, ay + 4)
                                Place(al.Left, "To", ax + 3, ay)
                                Set(al.Left, "Color", style.Working)
                                Show(al.Left, true)
                                Place(al.Right, "From", ax + 3, ay)
                                Place(al.Right, "To", ax + 6, ay + 4)
                                Set(al.Right, "Color", style.Working)
                                Show(al.Right, true)
                            end
                        end
                    elseif line.State == "Falling" then
                        arrowsW = 12
                        local ax = hud.X + hud.Width - style.Padding - vw - arrowsW + 2
                        local ay = y + 6
                        if arrowUsed < #arrowLines then
                            arrowUsed += 1
                            local al = arrowLines[arrowUsed]
                            Place(al.Left, "From", ax, ay)
                            Place(al.Left, "To", ax + 3, ay + 4)
                            Set(al.Left, "Color", style.Failing)
                            Show(al.Left, true)
                            Place(al.Right, "From", ax + 3, ay + 4)
                            Place(al.Right, "To", ax + 6, ay)
                            Set(al.Right, "Color", style.Failing)
                            Show(al.Right, true)
                        end
                    end
                    local barX = hud.X + style.Padding + 24
                    local barW = math.max(36, innerW - 24 - vw - arrowsW - 6)
                    local barY = y + 6
                    Place(bg, "Position", barX, barY)
                    Place(bg, "Size", barW, 5)
                    Show(bg, true)
                    local fillW = math.floor(barW * line.Progress + .5)
                    if fillW > 0 then
                        Place(fill, "Position", barX, barY)
                        Place(fill, "Size", fillW, 5)
                        Set(fill, "Color", line.BarColor or style.Done)
                        Show(fill, true)
                    else
                        Show(fill, false)
                    end
                elseif valText then
                    Set(val, "Text", valText)
                    Set(val, "Color", line.ValueColor or style.TextColor)
                    local vw = TextWidth(val, valText)
                    Place(val, "Position", hud.X + hud.Width - style.Padding - vw, y)
                    Show(val, true)
                    Show(bg, false)
                    Show(fill, false)
                    local labelMax = math.max(math.floor((innerW - vw - 10) / style.CharWidth), 4)
                    if #text > labelMax then text = string.sub(text, 1, labelMax - 2) .. ".." end
                else
                    Show(val, false)
                    Show(bg, false)
                    Show(fill, false)
                    if #text > maxChars then text = string.sub(text, 1, maxChars - 2) .. ".." end
                end
                Place(row, "Position", hud.X + style.Padding, y)
                Set(row, "Text", text)
                Set(row, "Color", line.Color)
                Show(row, true)
                y += style.LineHeight
            end
        end
        for i = used + 1, style.MaxLines do
            Show(rows[i], false)
            Show(vals[i], false)
            Show(barsBg[i], false)
            Show(barsFill[i], false)
        end
        for i = divUsed + 1, style.MaxLines do Show(dividers[i], false) end
        for i = arrowUsed + 1, #arrowLines do
            Show(arrowLines[i].Left, false)
            Show(arrowLines[i].Right, false)
        end
    end
end

local function PrintStats(now)
    if now < stats.Next then return end
    local elapsed = now - stats.Next + 5
    if stats.Next > 0 then
        print(string.format("[MatchaVD] loop %d/s (%.1f ms/s) | render %d/s (%.2f ms avg, %d lines, %d writes/s) | skill %d/s | %d window scans (%.0f ms max, first call blocks)",
            stats.Loops / elapsed, stats.LoopTime * 1000 / elapsed, stats.Renders / elapsed,
            if stats.Renders > 0 then stats.RenderTime * 1000 / stats.Renders else 0, stats.Lines, stats.Writes / elapsed,
            stats.Skill / elapsed, stats.Scans, stats.ScanMax * 1000))
    end
    stats.Loops, stats.LoopTime, stats.Renders, stats.RenderTime, stats.Writes = 0, 0, 0, 0, 0
    stats.Skill, stats.Scans, stats.ScanMax = 0, 0, 0
    stats.Next = now + 5
end

local UpdateGifts, RenderGifts
local giftRenderTick = 0

do
    local gifts, marks = {}, {}
    local nextScan = 0
    local scanInterval = .5
    local giftMaxDistance = 1000
    local giftMaxDistanceSq = giftMaxDistance * giftMaxDistance
    local bgColor = Color3.fromRGB(15, 15, 18)
    local giftMovingColor = Color3.fromRGB(255, 70, 70)
    local giftFolder -- cached Folder instance under Christmas
    local giftFolderCheckedAt = 0

    local function IsGift(name)
        name = string.lower(name)
        return string.find(name, "gift", 1, true) and not string.find(name, "fake", 1, true) and not string.find(name, "emote", 1, true)
    end

    -- position and half-height of a gift model: GiftHandle + MeshPart bounds
    local function GiftInfo(model)
        local handle = model:FindFirstChild("GiftHandle")
        local fallback
        local halfH = .78
        for _, child in model:GetChildren() do
            local class = child.ClassName
            if class == "MeshPart" then
                if not fallback then fallback = child end
                local size = child.Size
                if size then halfH = math.max(halfH, size.Y * .5 + .14) end
            elseif not fallback and (class == "Part" or class == "UnionOperation") then
                fallback = child
            end
        end
        local part = handle or fallback
        return part, part and part.Position, halfH
    end

    -- Gifts live under map.Christmas.<folder containing "gift">. Cache the folder
    -- and scan only its direct children instead of walking the whole workspace.
    local function FindGiftFolder(map)
        local christmas = map and map:FindFirstChild("Christmas")
        if not christmas then return nil end
        for _, child in christmas:GetChildren() do
            if child.ClassName == "Folder" and IsGift(child.Name) then
                return child
            end
        end
        return nil
    end

    local function AddGift(found, address, part, position, origin, halfH, carried)
        if not position then return end
        if origin then
            local dx, dy, dz = position.X - origin.X, position.Y - origin.Y, position.Z - origin.Z
            if dx * dx + dy * dy + dz * dz > giftMaxDistanceSq then return end
        end
        local prev = gifts[address]
        local movingUntil = prev and prev.MovingUntil or 0
        if prev then
            local mx, my, mz = position.X - prev.X, position.Y - prev.Y, position.Z - prev.Z
            if mx * mx + my * my + mz * mz > .0144 then movingUntil = tick() + .6 end
        end
        found[address] = {
            Part = part,
            X = position.X, Y = position.Y, Z = position.Z,
            HalfH = halfH or .78,
            Carried = carried == true,
            MovingUntil = movingUntil,
        }
    end

    UpdateGifts = function(map, now)
        if now < nextScan then return end
        nextScan = now + scanInterval
        local origin = world.LocalRoot and world.LocalRoot.Position
        if not origin then
            local camera = workspace.CurrentCamera
            origin = camera and camera.CFrame.Position
        end
        -- refresh folder cache every ~2s (folder can be recreated between rounds)
        if now - giftFolderCheckedAt > 2 then
            giftFolderCheckedAt = now
            local candidate = FindGiftFolder(map)
            if candidate ~= giftFolder then
                giftFolder = candidate
            end
        end
        local found = {}
        if giftFolder then
            for _, child in giftFolder:GetChildren() do
                if child.ClassName == "Model" then
                    if IsGift(child.Name) then
                        local part, position, halfH = GiftInfo(child)
                        AddGift(found, child.Address, part, position, origin, halfH, false)
                    end
                end
            end
        end
        -- also pick up gifts that were picked up / carried by players (they leave the folder)
        for _, player in Players:GetPlayers() do
            local character = player.Character
            if character then
                for _, child in character:GetChildren() do
                    if child.ClassName == "Model" and IsGift(child.Name) then
                        local part, position, halfH = GiftInfo(child)
                        AddGift(found, child.Address, part, position, origin, halfH, true)
                    elseif child.ClassName == "Tool" and IsGift(child.Name) then
                        local handle = child:FindFirstChild("Handle")
                        AddGift(found, child.Address, handle, handle and handle.Position, origin, .78, true)
                    end
                end
            end
        end
        gifts = found
        local count = 0
        for _ in found do count += 1 end
        world.GiftCount = count
        while #marks < count do
            local outline = Drawing.new("Square")
            outline.Thickness = 1
            outline.Filled = false
            outline.Transparency = .35
            outline.ZIndex = 10
            outline.Visible = false
            local corners = {}
            for c = 1, 8 do
                local line = Drawing.new("Line")
                line.Thickness = 1.6
                line.Transparency = .95
                line.ZIndex = 11
                line.Visible = false
                corners[c] = line
                allDrawings[#allDrawings + 1] = line
            end
            local arrowBg = Drawing.new("Triangle")
            arrowBg.Filled = true
            arrowBg.Color = bgColor
            arrowBg.Transparency = .85
            arrowBg.ZIndex = 12
            arrowBg.Visible = false
            local arrow = Drawing.new("Triangle")
            arrow.Filled = true
            arrow.Transparency = 1
            arrow.ZIndex = 13
            arrow.Visible = false
            local label = Drawing.new("Text")
            label.Text = ""
            label.Size = 12
            label.Center = true
            label.Outline = true
            if textFont then label.Font = textFont end
            label.ZIndex = 14
            label.Visible = false
            allDrawings[#allDrawings + 1] = outline
            allDrawings[#allDrawings + 1] = arrowBg
            allDrawings[#allDrawings + 1] = arrow
            allDrawings[#allDrawings + 1] = label
            marks[#marks + 1] = {Outline = outline, Corners = corners, ArrowBg = arrowBg, Arrow = arrow, Label = label, BoxVisible = false, DotVisible = false}
        end
    end

    local function SetCorner(corners, index, x1, y1, x2, y2)
        local line = corners[index]
        line.From = Vector2.new(x1, y1)
        line.To = Vector2.new(x2, y2)
    end

    local function SetBoxVisible(entry, show)
        if entry.BoxVisible == show then return end
        entry.BoxVisible = show
        entry.Outline.Visible = show
        for _, line in entry.Corners do line.Visible = show end
    end

    local function SetDotVisible(entry, show)
        if entry.DotVisible == show then return end
        entry.DotVisible = show
        entry.ArrowBg.Visible = show
        entry.Arrow.Visible = show
    end

    local function SetLabelVisible(entry, show)
        if entry.LabelVisible == show then return end
        entry.LabelVisible = show
        entry.Label.Visible = show
    end

    local giftKeyWasDown = false
    local function PollGiftBind()
        local window = uiWindow
        if not window or window.Listening then giftKeyWasDown = false; return end
        local key = window:get("vd_gift_kb")
        local down = key ~= nil and key ~= 0 and isrbxactive() and iskeypressed(key) == true
        if down and not giftKeyWasDown then
            window:set("vd_gift", not window:get("vd_gift"))
        end
        giftKeyWasDown = down
    end

    RenderGifts = function(visible, skipDraw)
        PollGiftBind()
        if skipDraw then return end -- leave previous frame's drawings in place
        local used = 0
        if visible then
            local now = tick()
            local centerX, centerY = frame.HalfWidth, frame.HalfHeight
            local radiusX = math.max(40, centerX - 32)
            local radiusY = math.max(40, centerY - 32)
            for _, gift in gifts do
                -- only carried gifts need a live position read every frame;
                -- static ones are updated by the scanner every scanInterval
                if gift.Carried and gift.Part then
                    local ok, pos = pcall(function() return gift.Part.Position end)
                    if ok and pos and math.abs(pos.X) < 1e6 and math.abs(pos.Y) < 1e6 and math.abs(pos.Z) < 1e6 then
                        local mx, my, mz = pos.X - gift.X, pos.Y - gift.Y, pos.Z - gift.Z
                        if mx * mx + my * my + mz * mz > .005 then
                            gift.MovingUntil = now + .6
                        end
                        gift.X, gift.Y, gift.Z = pos.X, pos.Y, pos.Z
                    end
                end
                local dx, dy, dz = gift.X - frame.PX, gift.Y - frame.PY, gift.Z - frame.PZ
                local distSq = dx * dx + dy * dy + dz * dz
                if distSq <= giftMaxDistanceSq then
                    local entry = marks[used + 1]
                    if not entry then break end
                    used += 1
                    local dist = math.floor(math.sqrt(distSq) + .5)
                    local isMoving = gift.Carried or now <= (gift.MovingUntil or 0)
                    local color = if isMoving then giftMovingColor else giftColor
                    if entry.Color ~= color then
                        entry.Color = color
                        entry.Outline.Color = color
                        for _, line in entry.Corners do line.Color = color end
                        entry.Arrow.Color = color
                        entry.Label.Color = color
                    end
                    local tx, ty = ProjectFast(gift.X, gift.Y + gift.HalfH, gift.Z)
                    local bx2, by2 = ProjectFast(gift.X, gift.Y - gift.HalfH, gift.Z)
                    if tx and bx2 then
                        local cx = (tx + bx2) * .5
                        local height = math.max(14, by2 - ty)
                        local width = math.max(18, height * .64)
                        local left = math.floor(cx - width * .5 + .5)
                        local topY = math.floor(ty + .5)
                        local wInt = math.floor(width + .5)
                        local hInt = math.floor(height + .5)
                        local right = left + wInt
                        local bottomY = topY + hInt
                        local arm = math.floor(math.clamp(math.min(wInt, hInt) * .26, 5, 18) + .5)

                        entry.Outline.Position = Vector2.new(left, topY)
                        entry.Outline.Size = Vector2.new(wInt, hInt)
                        local c = entry.Corners
                        SetCorner(c, 1, left, topY + arm, left, topY)
                        SetCorner(c, 2, left, topY, left + arm, topY)
                        SetCorner(c, 3, right - arm, topY, right, topY)
                        SetCorner(c, 4, right, topY, right, topY + arm)
                        SetCorner(c, 5, left, bottomY - arm, left, bottomY)
                        SetCorner(c, 6, left, bottomY, left + arm, bottomY)
                        SetCorner(c, 7, right - arm, bottomY, right, bottomY)
                        SetCorner(c, 8, right, bottomY, right, bottomY - arm)
                        entry.Label.Position = Vector2.new(math.floor(cx + .5), topY - 16)
                        entry.Label.Text = string.format("Gift %dm", dist)
                        SetBoxVisible(entry, true)
                        SetDotVisible(entry, false)
                        SetLabelVisible(entry, true)
                    else
                        -- off-screen gift: directional triangle arrow + "Gift Xm" label on the edge of the screen
                        SetBoxVisible(entry, false)
                        local sx = dx * frame.RX + dy * frame.RY + dz * frame.RZ
                        local sy = -(dx * frame.UX + dy * frame.UY + dz * frame.UZ)
                        if math.abs(sx) < .001 and math.abs(sy) < .001 then sy = 1 end
                        local scale = math.min(radiusX / math.max(math.abs(sx), .001), radiusY / math.max(math.abs(sy), .001))
                        local edgeX = centerX + sx * scale
                        local edgeY = centerY + sy * scale
                        local len = math.sqrt(sx * sx + sy * sy)
                        local ux, uy = sx / len, sy / len
                        local px, py = -uy, ux
                        local tipX, tipY = edgeX + ux * 11, edgeY + uy * 11
                        local baseX, baseY = edgeX - ux * 6, edgeY - uy * 6
                        entry.ArrowBg.PointA = Vector2.new(math.floor(tipX + ux * 2 + .5), math.floor(tipY + uy * 2 + .5))
                        entry.ArrowBg.PointB = Vector2.new(math.floor(baseX - ux * 1.5 + px * 9 + .5), math.floor(baseY - uy * 1.5 + py * 9 + .5))
                        entry.ArrowBg.PointC = Vector2.new(math.floor(baseX - ux * 1.5 - px * 9 + .5), math.floor(baseY - uy * 1.5 - py * 9 + .5))
                        entry.Arrow.PointA = Vector2.new(math.floor(tipX + .5), math.floor(tipY + .5))
                        entry.Arrow.PointB = Vector2.new(math.floor(baseX + px * 7 + .5), math.floor(baseY + py * 7 + .5))
                        entry.Arrow.PointC = Vector2.new(math.floor(baseX - px * 7 + .5), math.floor(baseY - py * 7 + .5))
                        entry.Label.Position = Vector2.new(math.floor(edgeX - ux * 26 + .5), math.floor(edgeY - uy * 26 - 6 + .5))
                        entry.Label.Text = string.format("Gift %dm", dist)
                        SetDotVisible(entry, true)
                        SetLabelVisible(entry, true)
                    end
                end
            end
        end
        for index = used + 1, #marks do
            local entry = marks[index]
            SetBoxVisible(entry, false)
            SetDotVisible(entry, false)
            SetLabelVisible(entry, false)
        end
    end
end
world.Blind = {NextLookup = 0, Hidden = false, Enabled = false, Effects = {}}
do
    local blind = world.Blind
    local postEffectEnabledOffset = 0xF0

    function blind.Restore()
        if blind.Hidden and blind.Address and guard.SameServer() then memory_write("byte", blind.Address + visibleOffset, 1) end
        if blind.OverlayHidden and blind.OverlayAddress and guard.SameServer() then memory_write("byte", blind.OverlayAddress + visibleOffset, 1) end
        blind.Hidden = false
        blind.OverlayHidden = false
        table.clear(blind.Effects)
    end
    _G.MatchaVDBlindRestore = blind.Restore

    local function Lookup(now)
        blind.NextLookup = now + .5
        local player = Players.LocalPlayer
        local gui = player and player:FindFirstChild("PlayerGui")
        local hud = gui and gui:FindFirstChild("Slasher")
        local container = hud and hud:FindFirstChild("Blind")
        local overlay = container and container:FindFirstChild("Overlay")
        local address = container and container.Address
        if address ~= blind.Address then
            blind.Address, blind.Hidden = address, false
        end
        local overlayAddr = overlay and overlay.Address
        if overlayAddr ~= blind.OverlayAddress then
            blind.OverlayAddress, blind.OverlayHidden = overlayAddr, false
        end
        local cam = workspace.CurrentCamera
        if cam then
            for _, name in {"FlashBlindBlur", "FlashBlindColor"} do
                local eff = cam:FindFirstChild(name)
                blind.Effects[name] = eff and eff.Address or nil
            end
        end
    end

    function blind.Step(now)
        local enabled = world.Blind.Enabled and guard.SameServer()
        if (blind.Hidden or blind.OverlayHidden or next(blind.Effects) ~= nil) and not enabled then blind.Restore() end
        if not enabled then return end
        if now >= blind.NextLookup then Lookup(now) end
        if blind.Address and memory_read("byte", blind.Address + visibleOffset) == 1 then
            memory_write("byte", blind.Address + visibleOffset, 0)
            blind.Hidden = true
        end
        if blind.OverlayAddress and memory_read("byte", blind.OverlayAddress + visibleOffset) == 1 then
            memory_write("byte", blind.OverlayAddress + visibleOffset, 0)
            blind.OverlayHidden = true
        end
        for _, addr in pairs(blind.Effects) do
            if Valid(addr) and memory_read("byte", addr + postEffectEnabledOffset) == 1 then
                memory_write("byte", addr + postEffectEnabledOffset, 0)
            end
        end
    end
end

VD.circleCos, VD.circleSin = {}, {}
for i = 0, 35 do
    local angle = i / 36 * math.pi * 2
    VD.circleCos[i], VD.circleSin[i] = math.cos(angle), math.sin(angle)
end

function VD.DrawGroundCircle(cx, cy, cz, radius, color)
    local firstX, firstY = ProjectFast(cx + radius, cy, cz)
    local previousX, previousY = firstX, firstY
    for i = 1, 36 do
        local x, y
        if i == 36 then
            x, y = firstX, firstY
        else
            x, y = ProjectFast(cx + VD.circleCos[i] * radius, cy, cz + VD.circleSin[i] * radius)
        end
        if x and previousX then DrawLine(previousX, previousY, x, y, color) end
        previousX, previousY = x, y
    end
end

function VD.RenderParry()
    local root = parry.LocalRoot
    local mine = root and root.Position
    if not mine or parry.Team ~= "Survivors" then return end
    local attack = parry.Attack
    local config = attack and attack.Config
    local radius = if config and config.Length then config.Length + VD.localRadius else VD.parryTuning.Range
    -- killer inside the circle (with prediction) or an attack animation running => red
    local danger = attack ~= nil
    local killerPosition = parry.KillerPosition
    if killerPosition then
        local velocity = parry.KillerVelocity
        if velocity and VD.parryTuning.Prediction > 0 then killerPosition += velocity * VD.parryTuning.Prediction end
        local dx, dz = killerPosition.X - mine.X, killerPosition.Z - mine.Z
        if dx * dx + dz * dz <= radius * radius then danger = true end
    end
    local color = if danger then VD.parryAttackColor else VD.parryRangeColor
    -- circle on the ground under YOU: the killer has to be inside it for the parry to fire
    VD.DrawGroundCircle(mine.X, mine.Y - 3, mine.Z, radius, color)
    if attack then
        local x, y = Project(mine.X, mine.Y + 4, mine.Z)
        if x then DrawText(x, y, "PARRY: " .. tostring(attack.Config.Name), VD.parryAttackColor) end
    end
end
local function Render()
    local started = os.clock()
    world.Blind.Step(tick())
    usedLines, usedTexts, usedTriangles = 0, 0, 0
    UpdateCamera(tick())
    if frame.Ready and not vault.Scanning then
        if bPalletESP then
            for _, entry in trackers.Pallets.Entries do
                if not entry.Hidden then Highlight(entry.Pose, palletColor) end
            end
        end
        if bWindowESP then
            for _, pose in windows do Highlight(pose, windowColor) end
        end
        if bGeneratorESP then
            for _, entry in trackers.Generators.Entries do
                local color = GeneratorColor(entry)
                Highlight(entry.Pose, color, true)
                if entry.Text ~= "" then DrawLabel(entry.Pose, entry.Text, color) end
            end
        end
        if bGenRepairEta and world.LocalRoot then
            local lp = world.LocalRoot.Position
            if lp then
                local best, bestDistSq = nil, 81
                for _, entry in trackers.Generators.Entries do
                    if not entry.Completed and entry.State == "Rising" and entry.Pose then
                        local dx, dy, dz = entry.Pose.CX - lp.X, entry.Pose.CY - lp.Y, entry.Pose.CZ - lp.Z
                        local d2 = dx * dx + dy * dy + dz * dz
                        if d2 <= bestDistSq then
                            best, bestDistSq = entry, d2
                        end
                    end
                end
                if best then
                    local label
                    if best.EtaEnd then
                        local s = math.max(1, math.ceil(best.EtaEnd - tick()))
                        local etaStr = if s >= 60 then string.format("%dm%02ds", math.floor(s / 60), s % 60) else (tostring(s) .. "s")
                        label = string.format("Repair: %s (%s)", etaStr, best.Text ~= "" and best.Text or "?")
                    else
                        label = string.format("Repairing (%s)", best.Text ~= "" and best.Text or "?")
                    end
                    DrawText(math.floor(frame.HalfWidth + .5), math.floor(frame.HalfHeight + 55), label, repairingColor)
                end
            end
        end
        RenderMapEntities()
        if VD.bAutoParry or VD.bShowParryRange then VD.parryTuning.Poll() end
        if VD.bShowParryRange then
            local now = tick()
            local active = VD.parryTuning.Active()
            if VD.bSkillLog and now >= (parry.NextDiag or 0) then
                parry.NextDiag = now + 3
                print(string.format("[MatchaVD][parry circle] dagger=%s active=%s team=%s killer=%s killerPos=%s attack=%s bind=%s down=%s autoParry=%s",
                    tostring(parry.HasDagger), tostring(active), tostring(parry.Team), tostring(parry.Killer ~= nil), tostring(parry.KillerPosition ~= nil), tostring(parry.Attack ~= nil), tostring(VD.parryTuning.Key()), tostring(VD.parryTuning.Down), tostring(VD.bAutoParry)))
            end
            if parry.HasDagger and active then VD.RenderParry() end
            if parry.HasDagger and VD.parryTuning.Key() ~= nil then
                DrawText(120, 320, "Auto parry: " .. (active and "ON" or "OFF"), active and VD.parryRangeColor or VD.parryAttackColor)
            end
        end
        if bDaggerTrajectory or world.VeilAim.Enabled then RenderDaggerTrajectory() end
    end
    giftRenderTick += 1
    local giftVisible = bGiftESP and frame.Ready and not vault.Scanning
    RenderGifts(giftVisible, false)
    RenderInfoHud(bInfoHud and not vault.Scanning)
    if usedLines > wantedLines then wantedLines = usedLines end
    if usedTexts > wantedTexts then wantedTexts = usedTexts end
    if usedTriangles > wantedTriangles then wantedTriangles = usedTriangles end
    for index = usedTriangles + 1, #triangles do
        local entry = triangles[index]
        if entry.Visible then
            entry.Visible = false
            entry.Object.Visible = false
        end
    end
    for index = usedLines + 1, #lines do
        local entry = lines[index]
        if entry.Visible then
            entry.Visible = false
            entry.Object.Visible = false
        end
    end
    for index = usedTexts + 1, #texts do
        local entry = texts[index]
        if entry.Visible then
            entry.Visible = false
            entry.Object.Visible = false
        end
    end
    if bDebugStats then
        stats.Renders += 1
        stats.Lines = usedLines
        stats.RenderTime += os.clock() - started
    end
end

AddJob("Main", false, function()
    local map, mapAddress, generatorFolder
    local nextMapCheck, nextWindowScan = 0, 0
    local windowCount, stableScans = -1, 0
    local restorePending = false
    local function RestartWindows(now)
        windows, nextWindowScan, windowCount, stableScans = {}, now + 2, -1, 0
        windowPaths.Parents = {}
        restorePending = windowPaths.Saved ~= nil
    end
    for _, tracker in trackers do ResetTracker(tracker) end
    local paused = false
    while Running() do
        if not isrbxactive() then
            paused = true
            Sleep(.5)
        else
            local now = tick()
            local started = os.clock()
            if paused then
                paused = false
                nextMapCheck, world.NextRefresh = 0, 0
            end
            GrowLines()
            GrowTexts()
            GrowTriangles()
            if now >= world.NextRefresh then
                world.NextRefresh = NextSlot(now, 0)
                RefreshWorld(now)
                now = tick()
            end
            if now >= nextMapCheck then
                nextMapCheck = now + 2
                map = workspace:FindFirstChild("Map")
                local address = map and map.Address
                world.MapAddress = address
                if address ~= mapAddress then
                    mapAddress = address
                    RestartWindows(now)
                    for _, tracker in trackers do ResetTracker(tracker) end
                end
            end
            UpdateTracker(trackers.Generators, map, now)
            if bGeneratorESP or bInfoHud or bGenRepairEta then UpdateGenerators(tick()) end
            if trackers.Generators.Address ~= generatorFolder then
                generatorFolder = trackers.Generators.Address
                RestartWindows(tick())
            end
            if bPalletESP then
                UpdateTracker(trackers.Pallets, map, now)
                UpdatePallets(tick())
            end
            if bAutoCrouch then UpdateAutoCrouch(tick()) else ReleaseCrouch() end
            if bZombieESP then UpdateZombiePositions() end
            if bGiftESP or bInfoHud then UpdateGifts(map, tick()) end
            if bInfoHud then UpdateInfoHud(tick()) end
            if bWindowESP and map and restorePending then
                restorePending = false
                if RestoreWindows(map) then
                    stableScans = windowStableScans
                else
                    windows, windowPaths.Parents = {}, {}
                end
            end
            if bWindowESP and map and stableScans < windowStableScans and tick() >= nextWindowScan then
                local count = ScanWindows(map)
                if count and count >= minimumWindows and count == windowCount then
                    stableScans += 1
                    if stableScans >= windowStableScans then SaveWindowPaths() end
                else
                    stableScans = 0
                end
                windowCount = count or windowCount
                nextWindowScan = tick() + windowScanInterval
            end
            if bDebugStats then
                stats.Loops += 1
                stats.LoopTime += os.clock() - started
                PrintStats(tick())
            end
            Sleep(loopInterval)
        end
    end
end)

AddJob("Skill check", true, function()
    local player = game:GetService("Players").LocalPlayer
    local version = tostring(getrbxversion())
    local saved = _G.MatchaVDSkillLayout
    local expectedVisible = tonumber(O.GuiObject and O.GuiObject.Visible) or visibleOffset
    local layout = saved and saved.Version == version and saved.Visible == expectedVisible and saved or nil
    if saved and not layout then _G.MatchaVDSkillLayout = nil end
    -- (hardcoded layouts removed: they were wrong for newer builds; detection below finds the right one)
    local visibleOffsetUsed = layout and layout.Visible
    local guiRotationOffset = layout and layout.Rotation
    local candidates = {}
    do
        local added = {}
        for _, visible in {expectedVisible, visibleOffset} do
            if not added[visible] then
                added[visible] = true
                candidates[#candidates + 1] = {Visible = visible, Rotation = visible - 0x19, Rises = 0}
                candidates[#candidates + 1] = {Visible = visible, Rotation = 0xD0, Rises = 0}
            end
        end
    end
    local check, line, goal, trapPerfect, trapGoal
    local movedDt, skillPressed
    local nextFind = 0
    local pressed, lastNeedle, lastGoal, step, movedAt, seenNeedle = false, nil, 0, 0, 0, nil

    local function Angle(value)
        return value % 360
    end

    local function DetectLayout()
        local anyVisible = false
        for _, candidate in candidates do
            if memory_read("byte", check.Address + candidate.Visible) == 1 then
                anyVisible = true
                local needle = memory_read("float", line.Address + candidate.Rotation)
                local rise = candidate.Last and needle and Angle(needle - candidate.Last)
                if rise == 0 then
                    -- same Roblox frame read twice (e.g. <60 FPS): keep current Rises count
                elseif rise and ((rise >= .2 and rise <= 100) or (rise >= 260 and rise <= 359.8)) then
                    candidate.Rises += 1
                else
                    candidate.Rises = 0
                end
                candidate.Last = needle
                if candidate.Rises >= 3 then
                    visibleOffsetUsed, guiRotationOffset = candidate.Visible, candidate.Rotation
                    _G.MatchaVDSkillLayout = {Version = version, Visible = visibleOffsetUsed, Rotation = guiRotationOffset}
                    lastNeedle = needle
                    print(string.format("[MatchaVD] skill check offsets: visible 0x%X, rotation 0x%X", visibleOffsetUsed, guiRotationOffset))
                    return true
                end
            else
                candidate.Rises, candidate.Last = 0, nil
            end
        end
        return anyVisible
    end

    local function Find()
        local oldCheck, oldLine, oldGoal = check, line, goal
        local gui = player:FindFirstChild("PlayerGui")
        gui = gui and gui:FindFirstChild("SkillCheckPromptGui")
        check = gui and gui:FindFirstChild("Check")
        line = check and check:FindFirstChild("Line")
        goal = check and check:FindFirstChild("Goal")
        trapPerfect = check and check:FindFirstChild("TrapPerfect")
        trapGoal = check and check:FindFirstChild("TrapGoal")
        -- The game recreates the skill check GUI after some checks: drop stale state
        if (oldCheck and (not check or check.Address ~= oldCheck.Address))
            or (oldLine and (not line or line.Address ~= oldLine.Address))
            or (oldGoal and (not goal or goal.Address ~= oldGoal.Address)) then
            pressed, lastNeedle, lastGoal, step, movedAt, seenNeedle, pendingDelay = false, nil, 0, 0, 0, nil, nil
        end
    end

    local function ZoneStart()
        local function Shown(object)
            if visibleOffsetUsed then return memory_read("byte", object.Address + visibleOffsetUsed) == 1 end
            return math.abs(memory_read("float", object.Address + guiRotationOffset) or 0) >= 1
        end
        local goalRotation = memory_read("float", goal.Address + guiRotationOffset)
        if Shown(goal) or math.abs(goalRotation) >= 1 then return goalRotation end
        if trapPerfect and Shown(trapPerfect) then
            return memory_read("float", trapPerfect.Address + guiRotationOffset)
        end
        if trapGoal and Shown(trapGoal) then
            return memory_read("float", trapGoal.Address + guiRotationOffset)
        end
        return nil
    end

    -- Fallback for clients whose offsets differ: find the Rotation float by watching Line/Goal memory
    local scan, nextScan, scanStartedFor = nil, 0, nil
    local function ScanRotation()
        if scanStartedFor ~= line.Address then
            scan, scanStartedFor = {}, line.Address
            for offset = 0, 0x800, 4 do
                local l, g = memory_read("float", line.Address + offset), memory_read("float", goal.Address + offset)
                if l and g and l == l and g == g and math.abs(l) <= 380 and math.abs(g) <= 380 then
                    scan[offset] = {Line = l, Goal = g, Hits = 0, Bad = 0, Min = l, Max = l}
                end
            end
            return false
        end
        for offset, data in scan do
            local l, g = memory_read("float", line.Address + offset), memory_read("float", goal.Address + offset)
            if not (l and g and l == l and g == g and math.abs(l) <= 380 and math.abs(g) <= 380) then
                scan[offset] = nil
            else
                local delta = Angle(l - data.Line + 180) - 180
                if math.abs(delta) > .001 and math.abs(delta) <= 100 then
                    if math.abs(g - data.Goal) < .05 then
                        data.Hits += 1
                        data.Min, data.Max = math.min(data.Min, l), math.max(data.Max, l)
                    else
                        data.Bad += 1
                        if data.Bad >= 3 and data.Bad > data.Hits then scan[offset] = nil end
                    end
                end
                data.Line, data.Goal = l, g
                if scan[offset] and data.Hits >= 8 and data.Max - data.Min > 1.05 then
                    visibleOffsetUsed, guiRotationOffset = nil, offset
                    _G.MatchaVDSkillLayout = {Version = version, Rotation = offset}
                    lastNeedle = nil
                    scan, scanStartedFor = nil, nil
                    print(string.format("[MatchaVD] skill check rotation found by memory scan: 0x%X (no visible flag)", offset))
                    return true
                end
            end
        end
        return false
    end

    local speedSamples, lastDir, pressToken, lastStepAt, stepInterval, pendingDelay = {}, 0, 0, 0, 0.05, nil
    local function PressSpace(needle, zone, diff, speed, finalDelay)
        VD.SkillLog("PRESS needle=%.1f goal=%.1f diff=%.1f speed=%.0f deg/s delay=%.3fs", needle, zone, diff, speed, finalDelay)
        VD.SkillHistoryCount = (VD.SkillHistoryCount or 0) + 1
        table.insert(VD.SkillHistory, 1, string.format("#%d  %.0f deg  delay %dms", VD.SkillHistoryCount, diff, math.floor(finalDelay * 1000 + .5)))
        if #VD.SkillHistory > 4 then table.remove(VD.SkillHistory, 5) end
        skillPressed = {Time = tick(), Diff = diff, Goal = zone}
        pressToken += 1
        local token = pressToken
        task.spawn(function()
            if finalDelay > 0 then task.wait(finalDelay) end
            if not Running() or not bAutoSkillCheck then return end
            pcall(setrobloxinput, true)
            keyrelease(0x20)
            keypress(0x20)
            task.wait(0.012)
            if pressToken == token then keyrelease(0x20) end
        end)
    end

    local function StepSkillCheck()
        if not Running() then return end
        local now = tick()
        if now - lastStepAt < stepInterval then return end
        local dt = now - lastStepAt
        lastStepAt = now
        if not bAutoSkillCheck or not isrbxactive() then
            check, line, goal, trapPerfect, trapGoal, nextFind = nil, nil, nil, nil, nil, 0
            pressed, lastNeedle, lastGoal, step, lastDir = false, nil, 0, 0, 0
            stepInterval = 0.25
            table.clear(speedSamples)
            return
        end
        stepInterval = (lastNeedle ~= nil) and 0.008 or 0.05
        if now >= nextFind then
            nextFind = now + (lastNeedle == nil and .1 or .2)
            Find()
        end
        if check and line and goal and not guiRotationOffset then
            if DetectLayout() then
                stats.Skill += 1
                return
            end
            if now >= nextScan then
                nextScan = now + .05
                ScanRotation()
            end
        elseif check and line and goal then
            local needle = memory_read("float", line.Address + guiRotationOffset)
            if needle ~= seenNeedle then
                movedDt = now - movedAt
                seenNeedle, movedAt = needle, now
            end
            local visibleNow
            if visibleOffsetUsed then
                visibleNow = memory_read("byte", check.Address + visibleOffsetUsed) == 1
            else
                -- no visible flag known: the check counts as shown while the needle is moving
                visibleNow = needle ~= 0 and now - movedAt <= .35
            end
            if visibleNow then stepInterval = 0.008 end
            if visibleOffsetUsed and visibleNow and needle ~= 0 and now - movedAt > 2.5 then
                -- visible with non-zero needle frozen for >2.5s: saved layout is stale, re-detect
                _G.MatchaVDSkillLayout = nil
                visibleOffsetUsed, guiRotationOffset = nil, nil
                for _, candidate in candidates do candidate.Rises, candidate.Last = 0, nil end
                pressed, lastNeedle, step, lastDir, movedAt, seenNeedle, pendingDelay = false, nil, 0, 0, now, nil, nil
                table.clear(speedSamples)
            elseif visibleNow and now - movedAt <= 1.5 then
                local zone = ZoneStart()
                -- signed delta: King's Scourge checks may spin the needle backwards
                local delta = lastNeedle ~= nil and (Angle(needle - lastNeedle + 180) - 180) or 0
                if lastNeedle == nil or math.abs(delta) > 100 or (zone and math.abs(Angle(zone - lastGoal + 180) - 180) > 1) then
                    pressed, step, lastDir, pendingDelay = false, 0, 0, nil
                    table.clear(speedSamples)
                elseif delta ~= 0 then
                    step = delta
                    lastDir = if delta > 0 then 1 else -1
                    local frameDt = (dt and dt > 0 and dt < .25) and dt or (movedDt and movedDt > 0 and movedDt < .25 and movedDt) or (1 / 60)
                    speedSamples[#speedSamples + 1] = delta / frameDt
                    if #speedSamples > 5 then table.remove(speedSamples, 1) end
                end
                lastNeedle, lastGoal = needle, zone or lastGoal
                local avgSpeed = 0
                if #speedSamples >= 2 then
                    local sum = 0
                    for i = 1, #speedSamples do sum += speedSamples[i] end
                    avgSpeed = sum / #speedSamples
                end
                local diff = zone and Angle(needle - zone)
                if zone and not pressed then
                    if pendingDelay == nil then
                        pendingDelay = VD.bSkillRandomDelay and (math.random(15, 50) / 1000) or (VD.bSkillFixedDelay or 0)
                    end
                    local effectiveSpeed = (avgSpeed ~= 0) and math.clamp(math.abs(avgSpeed), 200, 320) or 280
                    local delayLead = math.clamp(effectiveSpeed * pendingDelay, 0, 15)
                    if lastDir > 0 then
                        -- Press with delay compensation targeting 111° (inside Great 102–116°)
                        -- so slight early wakeups don't land 1ms before 102°
                        local lookahead = math.clamp(step * 0.35, 0, 6)
                        if (diff + lookahead + delayLead >= 111 and diff <= 116) or (diff >= 103 and diff <= 159) then
                            pressed = true
                            PressSpace(needle, zone, diff, avgSpeed, pendingDelay)
                        end
                    elseif lastDir < 0 then
                        -- Reverse check (King's Scourge): trigger early enough to compensate pendingDelay before <102° miss
                        local lookahead = math.clamp(step * 0.5, -8, 0)
                        if (diff + lookahead - delayLead <= 109 and diff >= 102) or (diff >= 100 and diff <= 111) then
                            pressed = true
                            PressSpace(needle, zone, diff, avgSpeed, pendingDelay)
                        end
                    end
                end
            else
                if skillPressed then
                    VD.SkillLog("check ended, last needle=%.1f (pressed at diff %.1f, goal %.1f)", needle or 0, skillPressed.Diff, skillPressed.Goal)
                    skillPressed = nil
                elseif lastNeedle ~= nil and visibleNow == false then
                    VD.SkillLog("MISSED: check ended without press, last needle=%.1f goal=%.1f", lastNeedle, lastGoal)
                end
                pressed, lastNeedle, step, lastDir = false, nil, 0, 0
                table.clear(speedSamples)
                if not visibleNow and visibleOffsetUsed then DetectLayout() end
            end
        end
        stats.Skill += 1
    end

    local conn = RunService.Heartbeat:Connect(StepSkillCheck)
    while Running() do Sleep(.25) end
    if conn then conn:Disconnect() end
end)

AddJob("Crouch", true, function()
    if not activeAnimationsOffset or not trackAnimationOffset or not animationIdOffset then
        print("[MatchaVD] missing animation offsets, auto crouch off")
        return
    end
    local lastParryAt = 0
    local conn = RunService.Heartbeat:Connect(function()
        if not Running() then return end
        local now = tick()
        if not (VD.bAutoParry or bAutoCrouch or VD.bShowParryRange) or not isrbxactive() then
            if parry.Killer or parry.Attack or parry.Crouch or #parry.History > 0 then
                parry.Attack, parry.Crouch, parry.KillerPosition, parry.Killer, parry.LocalRoot, parry.NextRefresh = nil, nil, nil, nil, nil, 0
                table.clear(parry.History)
            end
            return
        end
        if now - lastParryAt < 1 / 60 then return end
        lastParryAt = now
        UpdateParry(now)
    end)
    while Running() do Sleep(.25) end
    if conn then conn:Disconnect() end
end)

AddJob("Dagger aim", true, function()
    if not activeAnimationsOffset or not trackAnimationOffset or not animationIdOffset then return end
    local paused = false
    while Running() do
        if not (bDaggerTrajectory or world.VeilAim.Enabled) or not isrbxactive() then
            paused = true
            Sleep(.5)
        else
            local active = UpdateDaggerAim(tick(), paused)
            paused = false
            if active then Sleep(1 / 60) else Sleep(.25) end
        end
    end
end)

do
    local keys = {"DISTANCE", "REPEAT_DISTANCE", "DOT", "MIN_SPEED", "ARRIVE_GRACE", "SIDESTEP_TIME"}
    local gameDefaults = {DISTANCE = 3.5, REPEAT_DISTANCE = 4, DOT = .7071067811865476, MIN_SPEED = 12.5, ARRIVE_GRACE = .12, SIDESTEP_TIME = .25}
    local fastPreset = {ARRIVE_GRACE = 1, SIDESTEP_TIME = 5}

    local function FastValues()
        fastPreset.DISTANCE = vault.Distance
        fastPreset.REPEAT_DISTANCE = vault.Distance
        fastPreset.DOT = math.cos(math.rad(vault.Angle))
        fastPreset.MIN_SPEED = if vault.Speed > 0 then vault.Speed else -1
        return fastPreset
    end
    local checkInterval = .5
    local tolerance = .006
    local clusterSpan = 0x400


    local function Matches(value, target)
        value = tonumber(value)
        return value ~= nil and target ~= nil and math.abs(value - target) < tolerance
    end

    local function Cluster(numeric)
        table.sort(numeric, function(a, b) return a.Addr < b.Addr end)
        for first = 1, #numeric do
            local picked, count = {}, 0
            for index = first, #numeric do
                local entry = numeric[index]
                if entry.Addr - numeric[first].Addr > clusterSpan then break end
                if not picked[entry.Entry.key] then
                    picked[entry.Entry.key] = entry.Entry
                    count += 1
                end
            end
            if count == #keys then
                local entries = {}
                for _, key in keys do entries[#entries + 1] = picked[key] end
                return entries, "grouped"
            end
        end
        return nil
    end

    local function Scan(desired)
        local ok, result = pcall(getgc, keys)
        if not ok or type(result) ~= "table" then
            print("[MatchaVD] fast vault: getgc failed: " .. tostring(result))
            return nil
        end
        local numeric = {}
        for _, entry in result do
            local addr = tonumber(entry.addr)
            if entry.type == "number" and addr then numeric[#numeric + 1] = {Entry = entry, Addr = addr} end
        end
        local entries, how = Cluster(numeric)
        if not entries then
            local applied = _G.MatchaVDVaultApplied or {}
            entries, how = {}, "by value"
            for _, item in numeric do
                local entry = item.Entry
                local key = entry.key
                if Matches(entry.value, gameDefaults[key]) or Matches(entry.value, desired[key]) or Matches(entry.value, applied[key]) then
                    entries[#entries + 1] = entry
                end
            end
        end
        local found = {}
        for _, entry in entries do found[entry.key] = (found[entry.key] or 0) + 1 end
        local summary = {}
        for _, key in keys do summary[#summary + 1] = key .. " x" .. (found[key] or 0) end
        local distinct = 0
        for _, key in keys do
            if found[key] then distinct += 1 end
        end
        local success = distinct == #keys and #entries >= #keys
        if not success then print(string.format("[MatchaVD] fast vault scan failed (%s, %d of %d entries): %s", how, #entries, #result, table.concat(summary, ", "))) end
        return if success then entries else nil
    end

    local function Apply(entries, values)
        if not guard.SameServer() then return false end
        local ok, err = pcall(applygc, entries, values)
        if not ok then
            print("[MatchaVD] fast vault: applygc failed: " .. tostring(err))
            return false
        end
        _G.MatchaVDVaultApplied = values
        return true
    end

    local function SameValues(a, b)
        if not a or not b then return false end
        for _, key in keys do
            if not Matches(a[key], b[key]) then return false end
        end
        return true
    end

    local saveFolder = "AndrisMatchaVD"
    local saveFile = saveFolder .. "/vault_scan.json"

    local function SaveEntries(list)
        local saved = {}
        for _, entry in list do
            saved[#saved + 1] = {Key = entry.key, Addr = string.format("%.0f", tonumber(entry.addr) or 0)}
        end
        if not isfolder(saveFolder) then makefolder(saveFolder) end
        if HttpService then pcall(function() writefile(saveFile, HttpService:JSONEncode({JobId = game.JobId, Entries = saved})) end) end
    end

    local function LoadEntries()
        if not isfile(saveFile) then return nil end
        local data = JsonDecode(readfile(saveFile))
        if type(data) ~= "table" or data.JobId ~= game.JobId or type(data.Entries) ~= "table" then return nil end
        local list, found = {}, {}
        for _, item in data.Entries do
            local addr = tonumber(item.Addr)
            if not addr or not Valid(addr) then return nil end
            local readOk, slots = pcall(readtbl, addr, 1)
            local slot = readOk and type(slots) == "table" and slots[1]
            if type(slot) ~= "table" or slot.key ~= item.Key or slot.type ~= "number" then return nil end
            list[#list + 1] = {key = item.Key, type = "number", addr = addr, value = slot.value}
            found[item.Key] = true
        end
        for _, key in keys do
            if not found[key] then return nil end
        end
        return list
    end

    local session = _G.MatchaVDVaultScan
    if not session or session.JobId ~= game.JobId then
        session = {JobId = game.JobId}
        _G.MatchaVDVaultScan = session
    end
    if not session.Entries then session.Entries = LoadEntries() end
    local entries = session.Entries
    vault.Ready = entries ~= nil
    local requested = false

    local popup = Drawing.new("Text")
    if textFont then popup.Font = textFont end
    popup.Size = 20
    popup.Center = true
    popup.Outline = true
    popup.Color = Color3.fromRGB(255, 255, 255)
    popup.Text = "Scanning memory for always fast vault\nESP is turned off for a few seconds."
    popup.Visible = false
    allDrawings[#allDrawings + 1] = popup

    local function ScanWithPopup()
        vault.Scanning = true
        local window = uiWindow
        local wasVisible = window and window.Visible
        if window then
            window.Visible, window.Open, window.Drag = false, nil, nil
            window.InputBlocked = false
        end
        setrobloxinput(true)
        local camera = workspace.CurrentCamera
        local size = camera and camera.ViewportSize
        if size then popup.Position = Vector2.new(math.floor(size.X / 2), math.floor(size.Y / 2 - 40)) end
        popup.Visible = true
        Sleep(.3)
        entries = Scan(FastValues())
        session.Entries = entries
        if entries then SaveEntries(entries) end
        popup.Visible = false
        vault.Scanning = false
        vault.Ready = entries ~= nil
        if window and wasVisible and window.Alive then window.Visible = true end
    end

    vault.ScanNow = function()
        if entries or vault.Scanning or requested then return end
        if world.LocalTeam ~= "Survivors" then
            notify("You need to be a survivor to scan for always fast vault.", "Fast vault", 4)
            return
        end
        requested = "Manual"
    end

    AddJob("Fast vault", false, function()
        while Running() do
            if requested then
                requested = false
                if not entries then
                    ScanWithPopup()
                    if not entries then notify("Scan failed, try again.", "Fast vault", 4) end
                end
            end
            if entries then
                local wanted = if vault.Enabled then FastValues() else gameDefaults
                if not SameValues(session.Written, wanted) and Apply(entries, wanted) then session.Written = table.clone(wanted) end
            end
            Sleep(if entries then checkInterval else .1)
        end
    end)
end

local uiSource = httpget("https://raw.githubusercontent.com/tester945/KdmFTiAR/refs/heads/main/UIlib.lua")
if uiSource == "" and isfile("MatchaUI.lua") then uiSource = readfile("MatchaUI.lua") end
if uiSource ~= "" then
    -- UIlib uses task.wait(1 / 60) which jitters at ~30 Hz in Matcha; drive Window:Step() on Heartbeat (58 Hz)
    uiSource = string.gsub(uiSource,
        "task%.spawn%(function%(%)%s*while self%.Alive do%s*self:Step%(%)%s*task%.wait%(1 / 60%)%s*end%s*end%)",
        "self.__hb = game:GetService(\"RunService\").Heartbeat:Connect(function() if self.Alive then self:Step() end end)",
        1)
    uiSource = string.gsub(uiSource,
        "self%.Alive = false",
        "self.Alive = false; if self.__hb then self.__hb:Disconnect(); self.__hb = nil end",
        1)
    -- UIlib.lua shadows `open` in DrawPopup for color pickers, dropping `open.Anim` (causes nil <= 0 at line 563)
    uiSource = string.gsub(uiSource, "H = open%.H}", "H = open.H, Anim = open.Anim}", 1)
    -- rename Menu section to Config and use pure-Luau JSON fallback when HttpService is nil
    uiSource = string.gsub(uiSource, 'self:tab%("Settings"%):section%("Menu"%)', 'self:tab("Settings"):section("Config")', 1)
    uiSource = string.gsub(uiSource, "pcall%(HttpService%.JSONDecode, HttpService, readfile%(path%)%)", "pcall(_G.__vdJsonDecode, readfile(path))", 1)
    uiSource = string.gsub(uiSource, "pcall%(HttpService%.JSONEncode, HttpService, data%)", "pcall(_G.__vdJsonEncode, data)", 1)
    uiSource = string.gsub(uiSource, 'local version = "V" .. tostring%(self%.Version%)', 'local version = tostring(self.Version)', 1)
    -- add scrollbar (drag/click/arrow keys) when a section's controls exceed the panel height
    uiSource = string.gsub(uiSource,
        'elseif drag%.Kind == "slider" then',
        'elseif drag.Kind == "scroll" then\n        drag.Section.Scroll = math.clamp((m.Y - drag.Y) / math.max(drag.H, 1), 0, 1) * drag.Max\n    elseif drag.Kind == "slider" then',
        1)
    local oldTwoColStart = [[    local chipX = cx]]
    local oldTwoColEnd = [[        self.Blocked = blocked
        self.DrawAlpha = self.Alpha
    end]]
    local newTwoColBlock = [[    local py, ph = y + 46, h - 46 - footerHeight
    local count = 0
    local switch = EaseOut((os.clock() - self.SwitchAt) / .2)
    local cards = {}
    local colH = {0, 0}
    for _, section in tab.Sections do
        local secH = 38
        local hasVisible = false
        for _, c in section.Controls do
            local shown = not c.Show or c.Show(self)
            if shown then count += 1 end
            if c.SeenFrame ~= self.Frame - 1 then c.Appear = nil end
            c.SeenFrame = self.Frame
            c.Appear = Approach(c.Appear, if shown then 1 else 0, self.Dt, 16)
            if c.Appear > 0 then
                hasVisible = true
                local e = EaseOut(c.Appear)
                local height = controlHeights[c.Type] or 28
                if c.Type == "label" and c.Options.Height then height = c.Options.Height end
                secH += (height + 4) * e
            end
        end
        if hasVisible or #section.Controls == 0 then
            local col = if colH[1] <= colH[2] then 1 else 2
            cards[#cards + 1] = {Section = section, Col = col, Top = colH[col], Height = secH}
            colH[col] += secH + 10
        end
    end
    local totalH = math.max(colH[1], colH[2])
    local viewH = math.max(ph - 4, 1)
    local maxScroll = math.max(0, totalH - viewH)
    tab.Scroll = math.clamp(tab.Scroll or 0, 0, maxScroll)
    if maxScroll > 0 and not self.Blocked and self:Hover(cx, py, cw, ph) then
        if iskeypressed(0x28) then tab.Scroll = math.min(maxScroll, tab.Scroll + 260 * self.Dt) end
        if iskeypressed(0x26) then tab.Scroll = math.max(0, tab.Scroll - 260 * self.Dt) end
    end
    local contentW = cw - (if maxScroll > 0 then 10 else 0)
    local colW = math.floor((contentW - 10) / 2)
    local colX = {cx, cx + colW + 10}
    local baseY = py + (1 - switch) * 10 - tab.Scroll
    local bottom = py + ph - 2
    local blocked = self.Blocked
    for _, card in cards do
        local section = card.Section
        local cxCard = colX[card.Col]
        local cyCard = baseY + card.Top
        local chCard = card.Height
        if cyCard + chCard > py and cyCard < bottom then
            local drawTop = math.max(cyCard, py)
            local drawBot = math.min(cyCard + chCard, bottom)
            local drawH = drawBot - drawTop
            if drawH >= 12 then
                self.DrawAlpha = self.Alpha * switch
                self:Rect(cxCard, drawTop, colW, drawH, theme.Panel, 8, 101)
                self:Rect(cxCard, drawTop, colW, drawH, theme.Off, 8, 102, false, .55)
            end
            if cyCard >= py - 2 and cyCard + 28 <= bottom then
                self:Text(section.Name, cxCard + 12, cyCard + 10, 13, theme.Text, 103)
                self:Rect(cxCard + 10, cyCard + 30, colW - 20, 1, theme.Off, 0, 102, true, .45)
            end
            local rx, rw = cxCard + 10, colW - 20
            local ry = cyCard + 36
            for _, c in section.Controls do
                if c.Appear and c.Appear > 0 then
                    local shown = not c.Show or c.Show(self)
                    local e = EaseOut(c.Appear)
                    local height = controlHeights[c.Type] or 28
                    if c.Type == "label" and c.Options.Height then height = c.Options.Height end
                    if ry >= py + 2 and ry + height <= bottom then
                        local centreY = ry + height / 2
                        self.DrawAlpha = self.Alpha * switch * e
                        if e < 1 then self.RowScale, self.RowX, self.RowY = .7 + .3 * e, rx + rw / 2, centreY end
                        self.Blocked = blocked or not shown or e < 1
                        drawers[c.Type](self, c, rx, ry, rw)
                        self.RowScale = nil
                    end
                    ry += (height + 4) * e
                end
            end
        end
    end
    self.Blocked = blocked
    self.DrawAlpha = self.Alpha
    if maxScroll > 0 then
        local trackX, trackY, trackH = cx + cw - 5, py + 4, math.max(ph - 8, 10)
        local thumbH = math.max(20, trackH * (viewH / totalH))
        local frac = tab.Scroll / maxScroll
        local thumbY = trackY + (trackH - thumbH) * frac
        local dragging = self.Drag and self.Drag.Kind == "scroll" and self.Drag.Section == tab
        local hovering = not blocked and self:Hover(trackX - 6, trackY, 14, trackH)
        self:Rect(trackX, trackY, 4, trackH, theme.Main, 2, 102, true, .6)
        self:Rect(trackX, thumbY, 4, thumbH, if dragging or hovering then theme.Accent else theme.Off, 2, 103)
        if not blocked and self.Mouse.Clicked and hovering then
            local clickFrac = math.clamp((self.Mouse.Y - trackY - thumbH * .5) / math.max(trackH - thumbH, 1), 0, 1)
            tab.Scroll = clickFrac * maxScroll
            self.Drag = {Kind = "scroll", Section = tab, Y = trackY + thumbH * .5, H = math.max(trackH - thumbH, 1), Max = maxScroll}
        end
    end]]
    do
        local s1 = string.find(uiSource, oldTwoColStart, 1, true)
        local s2 = s1 and string.find(uiSource, oldTwoColEnd, s1, true)
        if s1 and s2 then
            local e2 = s2 + #oldTwoColEnd - 1
            uiSource = string.sub(uiSource, 1, s1 - 1) .. newTwoColBlock .. string.sub(uiSource, e2 + 1)
        end
    end
    loadstring(uiSource)()
end
local UILib = _G.MatchaUILib
-- monochrome black / white / grey theme
if UILib and UILib.Theme then
    local theme = UILib.Theme
    theme.Main = Color3.fromRGB(13, 13, 13)         -- #0d0d0d
    theme.Panel = Color3.fromRGB(27, 27, 27)        -- #1b1b1b
    theme.Hover = Color3.fromRGB(41, 41, 41)        -- #292929
    theme.Off = Color3.fromRGB(64, 64, 64)          -- #404040
    theme.Disabled = Color3.fromRGB(87, 87, 87)     -- #575757
    theme.Sub = Color3.fromRGB(114, 114, 114)       -- #727272
    theme.Accent = Color3.fromRGB(135, 135, 135)    -- #878787
    theme.Text = Color3.fromRGB(155, 155, 155)      -- #9b9b9b
    theme.AccentBright = Color3.fromRGB(180, 180, 180) -- #b4b4b4
end
if UILib then
    local window = UILib.new({Title = "Andris", Subtitle = "Violence District", Version = "Fork", Folder = "AndrisMatchaVD", Footer = "", BlockInput = true, Width = 680, Height = 460})
    if window.Width < 620 then window.Width = 680 end
    if window.Height < 420 then window.Height = 460 end
    uiWindow = window
    -- a saved window position can end up off-screen (menu looks hidden): pull it back in
    do
        local camera = workspace.CurrentCamera
        local viewport = camera and camera.ViewportSize
        if viewport and viewport.X > 0 and viewport.Y > 0 then
            window.X = math.clamp(window.X, 0, math.max(0, viewport.X - window.Width))
            window.Y = math.clamp(window.Y, 0, math.max(0, viewport.Y - window.Height - 40))
        end
    end
    window.OnUnload = function()
        if Running() then guard.Unload("menu unloaded") end
    end

    local function Bool(setter)
        return function(v) setter(v == true) end
    end

    local mainTab = window:tab("Main")
    local main = mainTab:section("Main")
    main:toggle({Name = "Auto crouch (Abysswalker)", Flag = "vd_crouch2", Default = bAutoCrouch, Callback = Bool(function(v) bAutoCrouch = v end)})
    main:toggle({Name = "Hide flashlight blind", Flag = "vd_blind", Default = world.Blind.Enabled, Callback = Bool(function(v) world.Blind.Enabled = v end)})

    local skillSec = mainTab:section("Skill check")
    skillSec:toggle({Name = "Auto skill check", Flag = "vd_skill", Default = bAutoSkillCheck, Callback = Bool(function(v) bAutoSkillCheck = v end)})
    skillSec:toggle({Name = "Random delay (15-50ms)", Flag = "vd_skill_rand", Default = VD.bSkillRandomDelay, Callback = Bool(function(v) VD.bSkillRandomDelay = v end)})
    skillSec:slider({Name = "Skill check delay", Flag = "vd_skill_delay", Min = 0, Max = 100, Step = 5, Format = "%d ms", Default = 0, Show = function() return not VD.bSkillRandomDelay end, Callback = function(v)
        VD.bSkillFixedDelay = math.clamp(tonumber(v) or 0, 0, 100) / 1000
    end})
    skillSec:label({Height = 16, Size = 11, Accent = true, Label = function() return "Recent skill checks:" end})
    skillSec:label({Height = 16, Size = 11, Label = function() return VD.SkillHistory[1] or "No skill checks yet" end})
    for idx = 2, 4 do
        local i = idx
        skillSec:label({Height = 16, Size = 11, Show = function() return VD.SkillHistory[i] ~= nil end, Label = function() return VD.SkillHistory[i] end})
    end

    local aiming = mainTab:section("Veil aimbot")
    aiming:toggle({Name = "Aimbot", Flag = "vd_veil_aim", Default = world.VeilAim.Enabled, Callback = Bool(function(v) world.VeilAim.Enabled = v end)})
    aiming:keybind({Name = "Aimbot key (hold)", Flag = "vd_veil_kb", Default = 0x06})
    world.VeilAim.KeyHeld = function() return window:keyHeld("vd_veil_kb") end
    aiming:slider({Name = "Aimbot FOV (degrees)", Flag = "vd_veil_fov", Min = 5, Max = 180, Default = world.VeilAim.Fov, Callback = function(v)
        world.VeilAim.Fov = math.clamp(tonumber(v) or 30, 5, 180)
    end})
    aiming:slider({Name = "Aimbot speed", Flag = "vd_veil_aimspeed", Min = .05, Max = 1, Float = true, Default = world.VeilAim.Speed, Callback = function(v)
        world.VeilAim.Speed = math.clamp(tonumber(v) or 1, .05, 1)
    end})

    local vaulting = mainTab:section("Fast vault")
    vaulting:toggle({Name = "Always fast vault", Flag = "vd_vault", Default = vault.Enabled, Show = function() return vault.Ready == true end, Callback = Bool(function(v) vault.Enabled = v end)})
    local function VaultReady() return vault.Ready == true end
    vaulting:slider({Name = "Approach angle", Flag = "vd_vault_angle", Min = 0, Max = 180, Step = 5, Format = "%d deg", Default = vault.Angle, Show = VaultReady, Callback = function(v)
        vault.Angle = math.clamp(tonumber(v) or 180, 0, 180)
    end})
    vaulting:button({Name = "Scan for always fast vault", Callback = function()
        if vault.ScanNow then vault.ScanNow() end
    end})

    local visualTab = window:tab("Visual")
    local esp = visualTab:section("ESP")
    esp:toggle({Name = "Generator ESP", Flag = "vd_gen", Default = bGeneratorESP, Callback = Bool(function(v) bGeneratorESP = v end)})
    esp:toggle({Name = "Kicked generator color", Flag = "vd_kicked", Default = bKickedColor, Callback = Bool(function(v) bKickedColor = v end)})
    esp:toggle({Name = "Pallet ESP", Flag = "vd_pal", Default = bPalletESP, Callback = Bool(function(v) bPalletESP = v end)})
    esp:toggle({Name = "Window ESP", Flag = "vd_win", Default = bWindowESP, Callback = Bool(function(v) bWindowESP = v end)})
    esp:toggle({Name = "Bear trap ESP", Flag = "vd_trap", Default = bTrapESP, Callback = Bool(function(v) bTrapESP = v end)})
    esp:toggle({Name = "Cure zombie skeleton ESP", Flag = "vd_zombie", Default = bZombieESP, Callback = Bool(function(v) bZombieESP = v end)})
    esp:toggle({Name = "Gift ESP", Flag = "vd_gift", Default = bGiftESP, Callback = Bool(function(v) bGiftESP = v end)})
    esp:keybind({Name = "Gift ESP bind", Flag = "vd_gift_kb", Default = 0})

    local hudSec = visualTab:section("HUD")
    hudSec:toggle({Name = "Info HUD", Flag = "vd_hud", Default = bInfoHud, Callback = Bool(function(v) bInfoHud = v end)})
    hudSec:toggle({Name = "Generator repair timer", Flag = "vd_gen_eta", Default = bGenRepairEta, Callback = Bool(function(v) bGenRepairEta = v end)})
    hudSec:toggle({Name = "Veil dagger trajectory", Flag = "vd_dagger2", Default = bDaggerTrajectory, Callback = Bool(function(v) bDaggerTrajectory = v end)})

    local highlighting = visualTab:section("Highlighting")
    highlighting:slider({Name = "Highlight render distance", Flag = "vd_hl_dist", Min = 25, Max = 1000, Step = 25, Default = highlightDistance, Callback = function(v)
        highlightDistance = math.clamp(tonumber(v) or 1000, 25, 1000)
    end})
    highlighting:toggle({Name = "Highlight fill", Flag = "vd_hl_fill", Default = bHighlightFill, Callback = Bool(function(v) bHighlightFill = v end)})
    highlighting:toggle({Name = "Highlight outline", Flag = "vd_hl_outline", Default = bHighlightOutline, Callback = Bool(function(v) bHighlightOutline = v end)})

    local colors = visualTab:section("Colors")
    colors:color({Name = "Generator", Flag = "vd_gen_col", Default = generatorColor, Callback = function(c) generatorColor = c end})
    colors:color({Name = "Completed generator", Flag = "vd_gen_done", Default = completedColor, Callback = function(c) completedColor = c end})
    colors:color({Name = "Kicked generator", Flag = "vd_kicked_col", Default = regressingColor, Callback = function(c) regressingColor = c end})
    colors:color({Name = "Pallet", Flag = "vd_pal_col", Default = palletColor, Callback = function(c) palletColor = c end})
    colors:color({Name = "Window", Flag = "vd_win_col", Default = windowColor, Callback = function(c) windowColor = c end})
    colors:color({Name = "Bear trap", Flag = "vd_trap_col", Default = trapColor, Callback = function(c) trapColor = c end})
    colors:color({Name = "Cure zombie", Flag = "vd_zombie_col", Default = zombieColor, Callback = function(c) zombieColor = c end})
    colors:color({Name = "Gift", Flag = "vd_gift_col", Default = giftColor, Callback = function(c) giftColor = c end})
    colors:color({Name = "Enemy dagger start", Flag = "vd_dagger_start", Default = daggerColor, Callback = function(c)
        daggerColor = c
        RebuildDaggerGradient()
    end})
    colors:color({Name = "Enemy dagger end", Flag = "vd_dagger_end", Default = daggerEndColor, Callback = function(c)
        daggerEndColor = c
        RebuildDaggerGradient()
    end})

    window:start()

    local settingsTab = window.Tabs[#window.Tabs]
    local cfg = settingsTab and settingsTab.Sections[1]
    if cfg then
        cfg:label("Your config saves and loads automatically.")
    end
    if settingsTab and UILib.Theme then
        local theme = UILib.Theme
        local presets = {
            Monochrome = {
                Main = Color3.fromRGB(13, 13, 13), Panel = Color3.fromRGB(27, 27, 27), Hover = Color3.fromRGB(41, 41, 41),
                Off = Color3.fromRGB(64, 64, 64), Disabled = Color3.fromRGB(87, 87, 87), Sub = Color3.fromRGB(114, 114, 114),
                Accent = Color3.fromRGB(135, 135, 135), Text = Color3.fromRGB(155, 155, 155), AccentBright = Color3.fromRGB(180, 180, 180),
            },
            Gruvbox = {
                Main = Color3.fromRGB(29, 32, 33), Panel = Color3.fromRGB(50, 48, 47), Hover = Color3.fromRGB(62, 59, 57),
                Off = Color3.fromRGB(80, 73, 69), Disabled = Color3.fromRGB(102, 92, 84), Sub = Color3.fromRGB(168, 153, 132),
                Accent = Color3.fromRGB(181, 148, 255), Text = Color3.fromRGB(235, 219, 178), AccentBright = Color3.fromRGB(206, 184, 255),
            },
            ["Zero Dark"] = {
                Main = Color3.fromRGB(14, 14, 18), Panel = Color3.fromRGB(22, 22, 28), Hover = Color3.fromRGB(32, 32, 40),
                Off = Color3.fromRGB(48, 48, 60), Disabled = Color3.fromRGB(90, 90, 108), Sub = Color3.fromRGB(145, 145, 165),
                Accent = Color3.fromRGB(230, 145, 185), Text = Color3.fromRGB(235, 235, 245), AccentBright = Color3.fromRGB(255, 175, 210),
            },
            Midnight = {
                Main = Color3.fromRGB(10, 14, 22), Panel = Color3.fromRGB(18, 24, 36), Hover = Color3.fromRGB(28, 36, 52),
                Off = Color3.fromRGB(45, 58, 82), Disabled = Color3.fromRGB(78, 92, 118), Sub = Color3.fromRGB(130, 148, 175),
                Accent = Color3.fromRGB(100, 165, 255), Text = Color3.fromRGB(225, 235, 250), AccentBright = Color3.fromRGB(145, 195, 255),
            },
        }
        local themeSec = settingsTab:section("Theme")
        local applyingPreset = false
        themeSec:dropdown({Name = "Theme preset", Flag = "vd_theme_preset", Values = {"Monochrome", "Gruvbox", "Zero Dark", "Midnight"}, Default = "Monochrome", Callback = function(name)
            local p = presets[name]
            if not p then return end
            applyingPreset = true
            for k, col in pairs(p) do
                theme[k] = col
                window:set("vd_th_" .. k, col)
            end
            applyingPreset = false
        end})
        for _, key in {"Main", "Panel", "Hover", "Off", "Accent", "AccentBright", "Text", "Sub", "Disabled"} do
            themeSec:color({Name = key, Flag = "vd_th_" .. key, Default = theme[key], Callback = function(c)
                theme[key] = c
            end})
            local savedCol = window:get("vd_th_" .. key)
            if savedCol then theme[key] = savedCol end
        end
    end
else
    print("[MatchaVD] UI library failed to load, running without a menu")
end

local lastRenderAt = 0
_G.MatchaVDConnection = RunService.RenderStepped:Connect(function()
    if not Running() then return end
    local now = os.clock()
    if now - lastRenderAt < 1 / 120 then return end
    lastRenderAt = now
    Render()
end)

print("[MatchaVD] loaded")

else
    print("Not in Violence District")
end
