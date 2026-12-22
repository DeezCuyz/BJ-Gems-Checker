
-- ==================================================
-- BJ GEMS CHECKER AUTO
-- BOTHAX CREATIVE PS
-- AUTO GEMS SCANNER + BLACKJACK
-- BET: +1 DL / +10 DL / +1 BGL
-- TAX: 5% (ROUNDING)
-- AUTO FINDPATH + DROP DL / BGL
-- ==================================================

local BJ = {
    visible = true,
    autoScan = true,
    initialized = false,

    target = 21,
    gemsID = 112,
    dlID = 1796,
    bglID = 7188,

    totalBet = 0,

    left = {score = 0, centerX = nil},
    right = {score = 0, centerX = nil},

    payoutLeft = nil,
    payoutRight = nil,
    nextPayout = "left",

    payoutDone = false,
    payoutBusy = false,
    payoutStatus = "WAITING",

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

    if not p or not p.pos then
        return nil
    end

    return {
        x = math.floor(p.pos.x / 32),
        y = math.floor(p.pos.y / 32)
    }
end

local function formatLocks(amount)
    amount = math.floor(amount or 0)

    local bgl = math.floor(amount / 100)
    local dl = amount % 100

    return bgl .. " BGL + " .. dl .. " DL"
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

    if type(inventory) ~= "table" then
        return 0
    end

    for _, item in pairs(inventory) do
        if tonumber(item.id) == id then
            return tonumber(item.amount) or 0
        end
    end

    return 0
end

-- ==================================================
-- AREA SETTINGS
-- ==================================================

local function setArea(side)
    local p = getPosition()

    if not p then
        msg("GAGAL MEMBACA POSISI.")
        return
    end

    BJ[side].centerX = p.x

    msg(
        string.upper(side) ..
        " AREA SET: X " ..
        (p.x - 1) .. " - " .. (p.x + 1)
    )
end

-- ==================================================
-- PAYOUT LOCATION
-- ==================================================

local function setPayoutLocation()
    local p = getPosition()

    if not p then
        msg("GAGAL MEMBACA POSISI.")
        return
    end

    if BJ.nextPayout == "left" then
        BJ.payoutLeft = {x = p.x, y = p.y}
        BJ.nextPayout = "right"

        msg("LEFT PAYOUT LOCATION SAVED.")
    else
        BJ.payoutRight = {x = p.x, y = p.y}
        BJ.nextPayout = "left"

        msg("RIGHT PAYOUT LOCATION SAVED.")
    end
end

local function resetPayoutLocation()
    BJ.payoutLeft = nil
    BJ.payoutRight = nil
    BJ.nextPayout = "left"

    msg("PAYOUT LOCATION RESET.")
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
        and obj.oid
        and obj.pos then

            local oid = tostring(obj.oid)

            if not BJ.seen[oid] then
                BJ.seen[oid] = true

                local amount = tonumber(obj.amount) or 0
                local x = math.floor(obj.pos.x / 32)
                local owner = getOwner(x)

                if amount > 0 and owner then
                    BJ[owner].score =
                        BJ[owner].score + amount

                    msg(
                        string.upper(owner) ..
                        " +" .. amount ..
                        " SCORE: " .. BJ[owner].score
                    )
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

    local leftBust = l > BJ.target
    local rightBust = r > BJ.target

    if not leftBust and rightBust then
        return "LEFT WIN"
    elseif leftBust and not rightBust then
        return "RIGHT WIN"
    end

    local ld = math.abs(BJ.target - l)
    local rd = math.abs(BJ.target - r)

    if ld < rd then
        return "LEFT WIN"
    elseif rd < ld then
        return "RIGHT WIN"
    end

    return "DRAW"
end

-- ==================================================
-- BET SYSTEM
-- ALL VALUES STORED AS DL
-- 1 BGL = 100 DL
-- ==================================================

local function addDL()
    BJ.totalBet = BJ.totalBet + 1
    msg("BET +1 DL | TOTAL: " .. formatLocks(BJ.totalBet))
end

local function add10DL()
    BJ.totalBet = BJ.totalBet + 10
    msg("BET +10 DL | TOTAL: " .. formatLocks(BJ.totalBet))
end

local function addBGL()
    BJ.totalBet = BJ.totalBet + 100
    msg("BET +1 BGL | TOTAL: " .. formatLocks(BJ.totalBet))
end

-- Tax dibulatkan ke DL terdekat.
-- Contoh: 10 DL x 5% = 0.5 DL -> 1 DL.

local function getTax()
    return math.floor(BJ.totalBet * 0.05 + 0.5)
end

local function getPayout()
    return BJ.totalBet - getTax()
end

-- ==================================================
-- DROP FUNCTION
-- ==================================================

local function dropItem(x, y, itemID, count)

    if count <= 0 then
        return false
    end

    local p = getPosition()

    if not p then
        msg("DROP ERROR: POSITION UNKNOWN.")
        return false
    end

    if math.abs(p.x - x) > 11
    or math.abs(p.y - y) > 11 then
        msg("DROP ERROR: TARGET TOO FAR.")
        return false
    end

    local direction = nil

    if type(GetTiles) == "function" then
        local right = GetTiles(x + 1, y)
        local left = GetTiles(x - 1, y)

        if right and not right.collidable then
            direction = 1
        elseif left and not left.collidable then
            direction = -1
        end
    else
        direction = 1
    end

    if not direction then
        msg("DROP ERROR: NO FREE ADJACENT TILE.")
        return false
    end

    local raw = {
        type = 0,
        x = (x + direction) * 32,
        y = y * 32,
        state = (direction == 1 and 48 or 32)
    }

    SendPacketRaw(false, raw)

    Sleep(300)

    local packet =
        "action|dialog_return\n" ..
        " dialog_name|drop\n" ..
        " item_drop|" .. itemID .. "|\n" ..
        " item_count|" .. count

    SendPacket(2, packet)

    Sleep(500)

    return true
end

-- ==================================================
-- PAYOUT WORKER
-- ==================================================

local function payoutWorker(side, location, payoutAmount)

    BJ.payoutStatus = "FINDPATH"

    msg("FINDPATH TO PAYOUT LOCATION...")

    local path = FindPath(
        location.x,
        location.y,
        100
    )

    if path == false then
        BJ.payoutStatus = "PATH FAILED"
        BJ.payoutBusy = false
        msg("FINDPATH FAILED.")
        return
    end

    local reached = false

    for i = 1, 100 do
        Sleep(200)

        local p = getPosition()

        if p
        and p.x == location.x
        and p.y == location.y then
            reached = true
            break
        end
    end

    if not reached then
        BJ.payoutStatus = "NOT REACHED"
        BJ.payoutBusy = false
        msg("PLAYER DID NOT REACH PAYOUT TILE.")
        return
    end

    msg("PLAYER REACHED PAYOUT LOCATION.")

    local availableBGL = inventoryAmount(BJ.bglID)
    local availableDL = inventoryAmount(BJ.dlID)

    local bglCount = math.min(
        math.floor(payoutAmount / 100),
        availableBGL
    )

    local dlCount = payoutAmount - (bglCount * 100)

    if availableDL < dlCount then
        BJ.payoutStatus = "NOT ENOUGH DL"
        BJ.payoutBusy = false

        msg("INSUFFICIENT DL FOR REMAINDER.")
        msg("NEED: " .. dlCount .. " DL")
        return
    end

    msg("PAYOUT BGL: " .. bglCount)
    msg("PAYOUT DL: " .. dlCount)

    if bglCount > 0 then
        msg("DROPPING BGL...")

        local ok = dropItem(
            location.x,
            location.y,
            BJ.bglID,
            bglCount
        )

        if not ok then
            BJ.payoutStatus = "BGL DROP FAILED"
            BJ.payoutBusy = false
            return
        end

        Sleep(1000)
    end

    if dlCount > 0 then
        msg("DROPPING DL...")

        local ok = dropItem(
            location.x,
            location.y,
            BJ.dlID,
            dlCount
        )

        if not ok then
            BJ.payoutStatus = "DL DROP FAILED"
            BJ.payoutBusy = false
            return
        end

        Sleep(1000)
    end

    local afterBGL = inventoryAmount(BJ.bglID)
    local afterDL = inventoryAmount(BJ.dlID)

    local bglReduced = availableBGL - afterBGL
    local dlReduced = availableDL - afterDL

    if bglReduced >= bglCount
    and dlReduced >= dlCount then

        BJ.payoutDone = true
        BJ.payoutStatus = "CONFIRMED"

        msg("PAYOUT INVENTORY CONFIRMED!")
    else
        BJ.payoutStatus = "UNCONFIRMED"

        msg("DROP NOT FULLY CONFIRMED.")
        msg("CHECK WORLD AND INVENTORY.")
    end

    BJ.payoutBusy = false
end

-- ==================================================
-- START PAYOUT
-- ==================================================

local function startPayout(side)

    if BJ.payoutBusy then
        msg("PAYOUT IS RUNNING.")
        return
    end

    if BJ.payoutDone then
        msg("PAYOUT ALREADY CONFIRMED.")
        return
    end

    if BJ.totalBet <= 0 then
        msg("BET IS EMPTY.")
        return
    end

    if result() ~= side .. " WIN" then
        msg("NOT WINNER: " .. result())
        return
    end

    local location

    if side == "LEFT" then
        location = BJ.payoutLeft
    else
        location = BJ.payoutRight
    end

    if not location then
        msg("PAYOUT LOCATION NOT SET.")
        return
    end

    local amount = getPayout()

    if amount <= 0 then
        msg("PAYOUT AMOUNT INVALID.")
        return
    end

    local totalAvailable =
        inventoryAmount(BJ.dlID) +
        inventoryAmount(BJ.bglID) * 100

    if totalAvailable < amount then
        msg("NOT ENOUGH DL/BGL IN INVENTORY.")
        return
    end

    if type(RunThread) ~= "function" then
        msg("RunThread NOT AVAILABLE.")
        return
    end

    BJ.payoutBusy = true
    BJ.payoutStatus = "STARTING"

    msg("START PAYOUT " .. side)
    msg("TOTAL BET: " .. formatLocks(BJ.totalBet))
    msg("TAX: " .. formatLocks(getTax()))
    msg("PAYOUT: " .. formatLocks(amount))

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

    BJ.totalBet = 0

    BJ.payoutLeft = nil
    BJ.payoutRight = nil
    BJ.nextPayout = "left"

    BJ.payoutDone = false
    BJ.payoutBusy = false
    BJ.payoutStatus = "WAITING"

    BJ.seen = {}
    BJ.initialized = false

    msg("ALL RESET.")
end

-- ==================================================
-- GUI
-- RESULT IS AT THE TOP
-- ==================================================

AddHook("draw", "BJ_GEMS_CHECKER_AUTO", function()

    scanGems()

    if not BJ.visible then return end

    if ImGui.Begin("BJ GEMS CHECKER AUTO") then

        -- RESULT PALING ATAS
        ImGui.Text("==============================")
        ImGui.Text("BLACKJACK RESULT")
        ImGui.Text(result())
        ImGui.Text(
            "LEFT: " .. BJ.left.score ..
            " | RIGHT: " .. BJ.right.score
        )
        ImGui.Text("==============================")

        ImGui.Separator()

        ImGui.Text("PLAYER 1 - LEFT")
        ImGui.Text("SCORE: " .. BJ.left.score)

        if BJ.left.centerX then
            ImGui.Text(
                "AREA X: " ..
                (BJ.left.centerX - 1) ..
                " - " ..
                (BJ.left.centerX + 1)
            )
        end

        if ImGui.Button("SET LEFT AREA") then
            setArea("left")
        end

        ImGui.Separator()

        ImGui.Text("PLAYER 2 - RIGHT")
        ImGui.Text("SCORE: " .. BJ.right.score)

        if BJ.right.centerX then
            ImGui.Text(
                "AREA X: " ..
                (BJ.right.centerX - 1) ..
                " - " ..
                (BJ.right.centerX + 1)
            )
        end

        if ImGui.Button("SET RIGHT AREA") then
            setArea("right")
        end

        ImGui.Separator()

        ImGui.Text("PAYOUT LOCATION")

        if BJ.payoutLeft then
            ImGui.Text(
                "LEFT: " ..
                BJ.payoutLeft.x .. "," ..
                BJ.payoutLeft.y
            )
        else
            ImGui.Text("LEFT: NOT SET")
        end

        if BJ.payoutRight then
            ImGui.Text(
                "RIGHT: " ..
                BJ.payoutRight.x .. "," ..
                BJ.payoutRight.y
            )
        else
            ImGui.Text("RIGHT: NOT SET")
        end

        ImGui.Text("NEXT SAVE: " .. string.upper(BJ.nextPayout))

        if ImGui.Button("SET PAYOUT LOCATION") then
            setPayoutLocation()
        end

        if ImGui.Button("RESET PAYOUT LOCATION") then
            resetPayoutLocation()
        end

        ImGui.Separator()

        ImGui.Text("BET SETTINGS")

        if ImGui.Button("+1 DL") then
            addDL()
        end

        if ImGui.Button("+10 DL") then
            add10DL()
        end

        if ImGui.Button("+1 BGL") then
            addBGL()
        end

        ImGui.Text("TOTAL BET: " .. formatLocks(BJ.totalBet))
        ImGui.Text("TAX 5%: " .. formatLocks(getTax()))
        ImGui.Text("WINNER GETS: " .. formatLocks(getPayout()))

        ImGui.Separator()

        ImGui.Text("PAYOUT STATUS: " .. BJ.payoutStatus)

        if ImGui.Button("PAYOUT LEFT") then
            startPayout("LEFT")
        end

        if ImGui.Button("PAYOUT RIGHT") then
            startPayout("RIGHT")
        end

        ImGui.Separator()

        if ImGui.Button("RESET SCORE") then
            resetScore()
        end

        if ImGui.Button("RESET BET") then
            resetBet()
        end

        if ImGui.Button("RESET AREA") then
            resetArea()
        end

        if ImGui.Button("RESET ALL") then
            resetAll()
        end

        ImGui.Separator()

        if ImGui.Button("HIDE GUI - F1") then
            BJ.visible = false
        end
    end

    ImGui.End()
end)

-- ==================================================
-- F1 HIDE / SHOW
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
msg("GEMS SCANNER ACTIVE.")
msg("BET BUTTONS: +1 DL / +10 DL / +1 BGL.")
msg("TAX 5% ROUNDING ACTIVE.")
msg("RESULT UI MOVED TO TOP.")
msg("PAYOUT DL/BGL ACTIVE.")
msg("F1 = HIDE / SHOW GUI.")
