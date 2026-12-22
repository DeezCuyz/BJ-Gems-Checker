-- ==================================================
-- BJ GEMS CHECKER AUTO
-- BOTHAX CREATIVE PS
-- AUTO GEMS SCANNER + BLACKJACK
-- SEPARATE BET & PAYOUT LOCATIONS
-- NO BLACK BGL
-- ==================================================

local BJ = {
    visible = true,
    autoScan = true,
    initialized = false,

    target = 21,
    gemsID = 112,

    dlID = 1796,
    bglID = 7188,
    wlID = 242,

    totalBet = 0,

    left = {score = 0, centerX = nil},
    right = {score = 0, centerX = nil},

    betLeft = nil,
    betRight = nil,

    payoutLeft = nil,
    payoutRight = nil,

    payoutDone = false,
    payoutBusy = false,
    payoutStatus = "WAITING",

    takeBusy = false,
    takeDone = false,
    takeStatus = "WAITING",

    takeLeftBefore = 0,
    takeRightBefore = 0,

    seen = {}
}

-- ==================================================
-- UTILITIES
-- ==================================================

local function msg(text)
    LogToConsole("`6[BJ] `w" .. tostring(text))
end

local function getPosition()
    local p = GetLocal()

    if not p or not p.pos then return nil end

    return {
        x = math.floor(p.pos.x / 32),
        y = math.floor(p.pos.y / 32)
    }
end

local function inArea(x, center)
    if center == nil then return false end
    return x >= center - 1 and x <= center + 1
end

local function getOwner(x)
    local l = inArea(x, BJ.left.centerX)
    local r = inArea(x, BJ.right.centerX)

    if l and r then return nil end
    if l then return "left" end
    if r then return "right" end

    return nil
end

-- ==================================================
-- INVENTORY
-- ==================================================

local function inventoryAmount(id)
    local inventory = GetInventory()

    if type(inventory) ~= "table" then return 0 end

    for _, item in pairs(inventory) do
        if tonumber(item.id) == id then
            return tonumber(item.amount) or 0
        end
    end

    return 0
end

local function totalLockValue()
    return inventoryAmount(BJ.wlID)
        + inventoryAmount(BJ.dlID) * 100
        + inventoryAmount(BJ.bglID) * 10000
end

local function formatLocks(amount)
    amount = math.max(0, math.floor(amount or 0))

    local bgl = math.floor(amount / 10000)
    amount = amount % 10000

    local dl = math.floor(amount / 100)
    local wl = amount % 100

    return bgl .. " BGL + "
        .. dl .. " DL + "
        .. wl .. " WL"
end

-- ==================================================
-- AREA SETTINGS
-- ==================================================

local function setArea(side)
    local p = getPosition()

    if not p then
        msg("POSITION UNKNOWN.")
        return
    end

    BJ[side].centerX = p.x
    msg(string.upper(side) .. " AREA SET.")
end

-- ==================================================
-- LOCATION SETTINGS
-- ==================================================

local function setLocation(field, label)
    local p = getPosition()

    if not p then
        msg("POSITION UNKNOWN.")
        return
    end

    BJ[field] = {
        x = p.x,
        y = p.y
    }

    msg(label .. " LOCATION SAVED: " .. p.x .. "," .. p.y)
end

local function resetBetLocations()
    BJ.betLeft = nil
    BJ.betRight = nil
    BJ.takeDone = false
    BJ.takeStatus = "WAITING"
    msg("BET LOCATIONS RESET.")
end

local function resetPayoutLocations()
    BJ.payoutLeft = nil
    BJ.payoutRight = nil
    BJ.payoutDone = false
    BJ.payoutStatus = "WAITING"
    msg("PAYOUT LOCATIONS RESET.")
end

-- ==================================================
-- GEMS SCANNER
-- ==================================================

local function scanGems()
    if not BJ.autoScan then return end

    local objects = GetObjectList()
    if type(objects) ~= "table" then return end

    if not BJ.initialized then
        for _, obj in pairs(objects) do
            if tonumber(obj.id) == BJ.gemsID and obj.oid then
                BJ.seen[tostring(obj.oid)] = true
            end
        end

        BJ.initialized = true
        msg("GEMS SCANNER READY.")
        return
    end

    for _, obj in pairs(objects) do
        if tonumber(obj.id) == BJ.gemsID
        and obj.oid and obj.pos then

            local oid = tostring(obj.oid)

            if not BJ.seen[oid] then
                BJ.seen[oid] = true

                local amount = tonumber(obj.amount) or 0
                local x = math.floor(obj.pos.x / 32)
                local owner = getOwner(x)

                if amount > 0 and owner then
                    BJ[owner].score =
                        BJ[owner].score + amount

                    msg(string.upper(owner)
                        .. " +" .. amount
                        .. " SCORE: " .. BJ[owner].score)
                end
            end
        end
    end
end

-- ==================================================
-- BLACKJACK RESULT
-- ==================================================

local function result()
    local l = BJ.left.score
    local r = BJ.right.score

    local lb = l > BJ.target
    local rb = r > BJ.target

    if not lb and rb then return "LEFT WIN" end
    if lb and not rb then return "RIGHT WIN" end

    local ld = math.abs(BJ.target - l)
    local rd = math.abs(BJ.target - r)

    if ld < rd then return "LEFT WIN" end
    if rd < ld then return "RIGHT WIN" end

    return "DRAW"
end

-- ==================================================
-- TAX & PAYOUT
-- ==================================================

local function getTax()
    return math.floor((BJ.totalBet * 0.05 / 100) + 0.5) * 100
end

local function getPayout()
    return math.max(0, BJ.totalBet - getTax())
end

-- ==================================================
-- MOVEMENT
-- ==================================================

local function moveToLocation(location, label, statusField)
    if not location then
        BJ[statusField] = label .. " LOCATION NOT SET"
        msg(BJ[statusField])
        return false
    end

    msg("GOING TO " .. label .. ".")

    FindPath(location.x, location.y, 100)

    for i = 1, 100 do
        Sleep(200)

        local p = getPosition()

        if p and p.x == location.x and p.y == location.y then
            msg("REACHED " .. label .. ".")
            return true
        end
    end

    BJ[statusField] = label .. " PATH FAILED"
    msg(BJ[statusField])
    return false
end

-- ==================================================
-- TAKE BET
-- ==================================================

local function takeBetWorker()
    BJ.takeStatus = "GOING LEFT"

    local beforeLeft = totalLockValue()

    if not moveToLocation(BJ.betLeft, "BET LEFT", "takeStatus") then
        BJ.takeBusy = false
        return
    end

    BJ.takeStatus = "WAITING LEFT INVENTORY"
    Sleep(2000)

    local afterLeft = totalLockValue()
    BJ.takeLeftBefore = math.max(0, afterLeft - beforeLeft)

    BJ.takeStatus = "GOING RIGHT"

    local beforeRight = totalLockValue()

    if not moveToLocation(BJ.betRight, "BET RIGHT", "takeStatus") then
        BJ.takeBusy = false
        return
    end

    BJ.takeStatus = "WAITING RIGHT INVENTORY"
    Sleep(2000)

    local afterRight = totalLockValue()
    BJ.takeRightBefore = math.max(0, afterRight - beforeRight)

    BJ.totalBet = BJ.takeLeftBefore + BJ.takeRightBefore

    BJ.takeDone = false
    BJ.takeBusy = false
    BJ.takeStatus = "PICKUP NOT IMPLEMENTED"

    msg("LEFT BET VALUE: " .. formatLocks(BJ.takeLeftBefore))
    msg("RIGHT BET VALUE: " .. formatLocks(BJ.takeRightBefore))
    msg("TOTAL DETECTED: " .. formatLocks(BJ.totalBet))
    msg("DISPLAY BOX INTERACTION REQUIRED.")
end

local function startTakeBet()
    if BJ.takeBusy or BJ.payoutBusy then
        msg("ANOTHER PROCESS IS RUNNING.")
        return
    end

    if not BJ.betLeft or not BJ.betRight then
        msg("SET BOTH BET LOCATIONS FIRST.")
        return
    end

    if type(RunThread) ~= "function" then
        msg("RUNTHREAD NOT AVAILABLE.")
        return
    end

    BJ.takeBusy = true
    BJ.takeDone = false
    BJ.takeStatus = "STARTING"

    BJ.takeLeftBefore = 0
    BJ.takeRightBefore = 0
    BJ.totalBet = 0

    RunThread(function()
        takeBetWorker()
    end)
end

-- ==================================================
-- DROP LOCK
-- ==================================================

local function dropItem(itemID, count)
    count = math.floor(tonumber(count) or 0)

    if count <= 0 then return false end
    if inventoryAmount(itemID) < count then return false end

    SendPacket(2,
        "action|dialog_return\n" ..
        "dialog_name|drop\n" ..
        "item_drop|" .. itemID .. "|\n" ..
        "item_count|" .. count
    )

    msg("DROP REQUEST: " .. itemID .. " X " .. count)
    return true
end

-- ==================================================
-- PAYOUT WORKER
-- ==================================================

local function payoutWorker(side, location, amount)
    BJ.payoutStatus = "FINDPATH"

    if not moveToLocation(location, side .. " PAYOUT", "payoutStatus") then
        BJ.payoutBusy = false
        return
    end

    local bglCount = math.min(
        math.floor(amount / 10000),
        inventoryAmount(BJ.bglID)
    )
    amount = amount - bglCount * 10000

    local dlCount = math.min(
        math.floor(amount / 100),
        inventoryAmount(BJ.dlID)
    )
    amount = amount - dlCount * 100

    local wlCount = math.min(
        amount,
        inventoryAmount(BJ.wlID)
    )
    amount = amount - wlCount

    if amount > 0 then
        BJ.payoutStatus = "NOT ENOUGH LOCKS"
        BJ.payoutBusy = false
        msg("NOT ENOUGH LOCKS FOR PAYOUT.")
        return
    end

    if bglCount > 0 then
        BJ.payoutStatus = "DROPPING BGL"
        if not dropItem(BJ.bglID, bglCount) then
            BJ.payoutStatus = "BGL DROP FAILED"
            BJ.payoutBusy = false
            return
        end
        Sleep(1500)
    end

    if dlCount > 0 then
        BJ.payoutStatus = "DROPPING DL"
        if not dropItem(BJ.dlID, dlCount) then
            BJ.payoutStatus = "DL DROP FAILED"
            BJ.payoutBusy = false
            return
        end
        Sleep(1500)
    end

    if wlCount > 0 then
        BJ.payoutStatus = "DROPPING WL"
        if not dropItem(BJ.wlID, wlCount) then
            BJ.payoutStatus = "WL DROP FAILED"
            BJ.payoutBusy = false
            return
        end
        Sleep(1500)
    end

    BJ.payoutStatus = "DROP SENT - VERIFY"
    BJ.payoutBusy = false
    BJ.payoutDone = true

    msg("PAYOUT DROP REQUESTS SENT. VERIFY WORLD.")
end

-- ==================================================
-- START PAYOUT
-- ==================================================

local function startPayout(side)
    if BJ.payoutBusy or BJ.takeBusy then
        msg("PROCESS BUSY.")
        return
    end

    if BJ.totalBet <= 0 then
        msg("BET EMPTY. TAKE BET FIRST.")
        return
    end

    if BJ.payoutDone then
        msg("PAYOUT ALREADY SENT.")
        return
    end

    if result() ~= side .. " WIN" then
        msg("NOT WINNER: " .. result())
        return
    end

    local location =
        side == "LEFT" and BJ.payoutLeft or BJ.payoutRight

    if not location then
        msg("WINNER PAYOUT LOCATION NOT SET.")
        return
    end

    local amount = getPayout()

    if type(RunThread) ~= "function" then
        msg("RUNTHREAD NOT AVAILABLE.")
        return
    end

    BJ.payoutBusy = true
    BJ.payoutStatus = "STARTING"

    RunThread(function()
        payoutWorker(side, location, amount)
    end)
end

-- ==================================================
-- RESET
-- ==================================================

local function resetScore()
    BJ.left.score = 0
    BJ.right.score = 0
    BJ.seen = {}
    BJ.initialized = false
    BJ.payoutDone = false
    msg("SCORE RESET.")
end

local function resetBet()
    BJ.totalBet = 0
    BJ.takeLeftBefore = 0
    BJ.takeRightBefore = 0
    BJ.takeDone = false
    BJ.takeStatus = "WAITING"
    BJ.payoutDone = false
    msg("BET RESET.")
end

local function resetArea()
    BJ.left.centerX = nil
    BJ.right.centerX = nil
    msg("AREA RESET.")
end

local function resetAll()
    BJ.left.score = 0
    BJ.right.score = 0

    BJ.left.centerX = nil
    BJ.right.centerX = nil

    BJ.betLeft = nil
    BJ.betRight = nil

    BJ.payoutLeft = nil
    BJ.payoutRight = nil

    BJ.totalBet = 0
    BJ.takeLeftBefore = 0
    BJ.takeRightBefore = 0

    BJ.payoutDone = false
    BJ.payoutBusy = false
    BJ.payoutStatus = "WAITING"

    BJ.takeBusy = false
    BJ.takeDone = false
    BJ.takeStatus = "WAITING"

    BJ.seen = {}
    BJ.initialized = false

    msg("ALL RESET.")
end

-- ==================================================
-- GUI
-- ==================================================

AddHook("draw", "BJ_GEMS_CHECKER_AUTO", function()
    scanGems()

    if not BJ.visible then return end

    if ImGui.Begin("BJ GEMS CHECKER AUTO") then

        ImGui.Text("BLACKJACK RESULT")
        ImGui.Text(result())

        ImGui.Text(
            "LEFT: " .. BJ.left.score ..
            " | RIGHT: " .. BJ.right.score
        )

        ImGui.Separator()

        ImGui.Text("PLAYER 1 - LEFT")
        ImGui.Text("SCORE: " .. BJ.left.score)

        if ImGui.Button("SET LEFT AREA") then
            setArea("left")
        end

        ImGui.Separator()

        ImGui.Text("PLAYER 2 - RIGHT")
        ImGui.Text("SCORE: " .. BJ.right.score)

        if ImGui.Button("SET RIGHT AREA") then
            setArea("right")
        end

        ImGui.Separator()

        ImGui.Text("BET BOX LOCATIONS")

        ImGui.Text(
            "BET LEFT: " ..
            (BJ.betLeft and
            (BJ.betLeft.x .. "," .. BJ.betLeft.y)
            or "NOT SET")
        )

        if ImGui.Button("SET BET LEFT") then
            setLocation("betLeft", "BET LEFT")
        end

        ImGui.Text(
            "BET RIGHT: " ..
            (BJ.betRight and
            (BJ.betRight.x .. "," .. BJ.betRight.y)
            or "NOT SET")
        )

        if ImGui.Button("SET BET RIGHT") then
            setLocation("betRight", "BET RIGHT")
        end

        if ImGui.Button("RESET BET LOCATIONS") then
            resetBetLocations()
        end

        ImGui.Separator()

        ImGui.Text("PAYOUT LOCATIONS")

        ImGui.Text(
            "PAYOUT LEFT: " ..
            (BJ.payoutLeft and
            (BJ.payoutLeft.x .. "," .. BJ.payoutLeft.y)
            or "NOT SET")
        )

        if ImGui.Button("SET PAYOUT LEFT") then
            setLocation("payoutLeft", "PAYOUT LEFT")
        end

        ImGui.Text(
            "PAYOUT RIGHT: " ..
            (BJ.payoutRight and
            (BJ.payoutRight.x .. "," .. BJ.payoutRight.y)
            or "NOT SET")
        )

        if ImGui.Button("SET PAYOUT RIGHT") then
            setLocation("payoutRight", "PAYOUT RIGHT")
        end

        if ImGui.Button("RESET PAYOUT LOCATIONS") then
            resetPayoutLocations()
        end

        ImGui.Separator()

        ImGui.Text("TOTAL BET: " .. formatLocks(BJ.totalBet))
        ImGui.Text("TAX: " .. formatLocks(getTax()))
        ImGui.Text("PAYOUT: " .. formatLocks(getPayout()))

        ImGui.Separator()

        ImGui.Text("TAKE BET STATUS: " .. BJ.takeStatus)

        if ImGui.Button("TAKE BET") then
            startTakeBet()
        end

        ImGui.Text(
            "LEFT DETECTED: " ..
            formatLocks(BJ.takeLeftBefore)
        )

        ImGui.Text(
            "RIGHT DETECTED: " ..
            formatLocks(BJ.takeRightBefore)
        )

        ImGui.Separator()

        ImGui.Text("PAYOUT STATUS: " .. BJ.payoutStatus)

        if ImGui.Button("PAYOUT LEFT") then
            startPayout("LEFT")
        end

        if ImGui.Button("PAYOUT RIGHT") then
            startPayout("RIGHT")
        end

        ImGui.Separator()

        if ImGui.Button("RESET SCORE") then resetScore() end
        if ImGui.Button("RESET BET") then resetBet() end
        if ImGui.Button("RESET AREA") then resetArea() end
        if ImGui.Button("RESET ALL") then resetAll() end

        ImGui.Separator()

        if ImGui.Button("HIDE GUI - F1") then
            BJ.visible = false
        end
    end

    ImGui.End()
end)

-- ==================================================
-- F1
-- ==================================================

AddHook("input", "BJ_GEMS_F1", function(key)
    if key == 112 then
        BJ.visible = not BJ.visible
        return true
    end

    return false
end)

-- ==================================================
-- START
-- ==================================================

msg("BJ GEMS CHECKER AUTO LOADED.")
msg("NO BLACK BGL FEATURES.")
msg("BET LEFT / RIGHT LOCATIONS READY.")
msg("PAYOUT LEFT / RIGHT LOCATIONS READY.")
msg("F1 = HIDE / SHOW GUI.")

-- ==================================================
-- AUTO DROP COMMAND - CPS / PROXY CSN V2.5
-- ==================================================

local AUTO_DROP_COMMANDS = {
    wl = {id = 242,  name = "World Lock"},
    d  = {id = 1796, name = "Diamond Lock"},
    b  = {id = 7188, name = "Blue Gem Lock"},
    bl = {id = 7188, name = "Blue Gem Lock"}
}

local function runAutoDrop(command, amount)
    local info = AUTO_DROP_COMMANDS[string.lower(command or "")]
    local count = tonumber(amount)

    if not info then return false end

    if not count or count < 1 or count ~= math.floor(count) then
        msg("AUTO DROP: JUMLAH TIDAK VALID.")
        return true
    end

    local available = inventoryAmount(info.id)

    if available < count then
        msg("AUTO DROP GAGAL: " .. info.name ..
            " TIDAK CUKUP. PUNYA " .. available .. ".")
        return true
    end

    local sent = dropItem(info.id, count)

    if sent then
        msg("AUTO DROP REQUEST: " .. count ..
            " " .. info.name .. ". CEK DROP DI WORLD.")
    else
        msg("AUTO DROP GAGAL: REQUEST TIDAK TERKIRIM.")
    end

    return true
end

-- ==================================================
-- ON SEND PACKET
-- ==================================================

function onsendpacket(type, str)
    if type(str) ~= "string" then
        return false
    end

    local chat = str:match("|text|([^\r\n]+)") or str
    chat = chat:match("^%s*(.-)%s*$") or chat

    local command, amount = chat:match("/(wl)%s+(%d+)%s*$")

    if not command then
        command, amount = chat:match("/(bl)%s+(%d+)%s*$")
    end

    if not command then
        command, amount = chat:match("/(d)%s+(%d+)%s*$")
    end

    if not command then
        command, amount = chat:match("/(b)%s+(%d+)%s*$")
    end

    if command then
        runAutoDrop(command, amount)
        return true
    end

    return false
end

msg("AUTO DROP COMMAND LOADED: /wl /d /b /bl.")
-- ==================================================
-- AUTO DROP COMMAND + DEBUG
-- ==================================================

local AUTO_DROP_COMMANDS = {
    wl = {id = 242, name = "World Lock"},
    d  = {id = 1796, name = "Diamond Lock"},
    b  = {id = 7188, name = "Blue Gem Lock"},
    bl = {id = 7188, name = "Blue Gem Lock"}
}

local function runAutoDrop(command, amount)
    local info = AUTO_DROP_COMMANDS[command]
    local count = tonumber(amount)

    if not info then return false end

    if not count or count < 1 then
        LogToConsole("`4[DROP] Jumlah tidak valid!")
        return true
    end

    local available = inventoryAmount(info.id)

    if available < count then
        LogToConsole("`4[DROP] Lock tidak cukup!")
        return true
    end

    SendPacket(2,
        "action|dialog_return\n" ..
        "dialog_name|drop\n" ..
        "item_drop|" .. info.id .. "|\n" ..
        "item_count|" .. count
    )

    LogToConsole(
        "`2[DROP] Request: `#" ..
        count .. " " .. info.name
    )

    return true
end

-- ==================================================
-- DEBUG PACKET HANDLER
-- ==================================================

function onsendpacket(type, str)

    -- DEBUG: cek apakah handler terpanggil
    LogToConsole(
        "`2[DEBUG] ONSENDPACKET AKTIF: `w" ..
        tostring(str)
    )

    if type(str) ~= "string" then
        return false
    end

    local chat = str:match("|text|([^\r\n]+)") or str

    chat = chat:match("^%s*(.-)%s*$") or chat

    local command, amount

    command, amount = chat:match("/(wl)%s+(%d+)%s*$")

    if not command then
        command, amount = chat:match("/(bl)%s+(%d+)%s*$")
    end

    if not command then
        command, amount = chat:match("/(d)%s+(%d+)%s*$")
    end

    if not command then
        command, amount = chat:match("/(b)%s+(%d+)%s*$")
    end

    if command then
        runAutoDrop(command, amount)
        return true
    end

    return false
end

LogToConsole("`2[BJ] AUTO DROP DEBUG LOADED.")
LogToConsole("`9Commands: /wl /d /b /bl")
