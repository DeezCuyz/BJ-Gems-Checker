
-- ==============================================
-- BJ GEMS CHECKER AUTO
-- Bothax Creative PS
-- AUTO GEMS SCANNER
-- TOTAL BET: DL + BGL
-- TAX: 5%
-- DUAL PAYOUT LOCATION
-- PAYOUT: FINDPATH + DROP DL
-- DROP PACKET FORMAT FIX
-- INVENTORY PAYOUT CONFIRMATION
-- ==============================================

local BJ = {
    visible = true,
    autoScan = true,
    initialized = false,

    target = 21,
    gemsID = 112,
    dlID = 1796,

    totalBet = 0,

    left = {
        score = 0,
        centerX = nil
    },

    right = {
        score = 0,
        centerX = nil
    },

    payoutLeft = nil,
    payoutRight = nil,
    nextPayout = "left",

    payoutDone = false,
    payoutPending = nil,
    payoutFrames = 0,

    payoutAwaiting = nil,
    payoutWaitFrames = 0,

    seen = {}
}

-- ==============================================
-- UTILITIES
-- ==============================================

local function msg(text)
    LogToConsole("`6[BJ] `w" .. tostring(text))
end

local function getPlayerPosition()
    if type(GetLocal) ~= "function" then
        return nil
    end

    local ok, player = pcall(GetLocal)

    if not ok or not player or not player.pos then
        return nil
    end

    return {
        x = math.floor(player.pos.x / 32),
        y = math.floor(player.pos.y / 32)
    }
end

local function getPlayerTile()
    local pos = getPlayerPosition()
    if not pos then return nil end
    return pos.x
end

local function inArea(x, center)
    if center == nil then return false end
    return x >= center - 1 and x <= center + 1
end

local function getOwner(x)
    local left = inArea(x, BJ.left.centerX)
    local right = inArea(x, BJ.right.centerX)

    if left and right then return nil end
    if left then return "left" end
    if right then return "right" end

    return nil
end

-- ==============================================
-- FORMAT LOCKS
-- 1 BGL = 100 DL
-- ==============================================

local function formatLocks(amount)
    amount = math.floor(amount or 0)

    local bgl = math.floor(amount / 100)
    local dl = amount % 100

    return bgl .. " BGL + " .. dl .. " DL"
end

-- ==============================================
-- SET GAME AREA
-- ==============================================

local function setArea(side)
    local x = getPlayerTile()

    if not x then
        msg("Gagal membaca posisi player.")
        return
    end

    if side == "left" then
        BJ.left.centerX = x
        msg("LEFT AREA SET: X " .. (x - 1) .. " - " .. (x + 1))
    else
        BJ.right.centerX = x
        msg("RIGHT AREA SET: X " .. (x - 1) .. " - " .. (x + 1))
    end
end

-- ==============================================
-- PAYOUT LOCATION
-- ==============================================

local function setPayoutLocation()
    local pos = getPlayerPosition()

    if not pos then
        msg("Gagal membaca posisi player.")
        return
    end

    if BJ.nextPayout == "left" then
        BJ.payoutLeft = {
            x = pos.x,
            y = pos.y
        }

        BJ.nextPayout = "right"

        msg(
            "LEFT PAYOUT LOCATION SAVED: X=" ..
            pos.x .. " Y=" .. pos.y
        )
    else
        BJ.payoutRight = {
            x = pos.x,
            y = pos.y
        }

        BJ.nextPayout = "left"

        msg(
            "RIGHT PAYOUT LOCATION SAVED: X=" ..
            pos.x .. " Y=" .. pos.y
        )
    end
end

local function resetPayoutLocation()
    BJ.payoutLeft = nil
    BJ.payoutRight = nil
    BJ.nextPayout = "left"

    BJ.payoutPending = nil
    BJ.payoutFrames = 0
    BJ.payoutAwaiting = nil
    BJ.payoutWaitFrames = 0

    msg("PAYOUT LOCATIONS RESET.")
end

-- ==============================================
-- SCAN GEMS
-- ==============================================

local function scanGems()
    if not BJ.autoScan then return end
    if type(GetObjectList) ~= "function" then return end

    local ok, objects = pcall(GetObjectList)

    if not ok or type(objects) ~= "table" then
        return
    end

    if not BJ.initialized then
        for _, obj in pairs(objects) do
            if tonumber(obj.id) == BJ.gemsID and obj.oid ~= nil then
                BJ.seen[tostring(obj.oid)] = true
            end
        end

        BJ.initialized = true
        msg("Scanner siap. Menunggu Gems baru.")
        return
    end

    for _, obj in pairs(objects) do
        if tonumber(obj.id) == BJ.gemsID
        and obj.oid ~= nil
        and obj.pos ~= nil then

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
                        " | SCORE: " .. BJ[owner].score
                    )

                elseif amount > 0 then
                    msg("Gems di luar area: X=" .. x)
                end
            end
        end
    end
end

-- ==============================================
-- WINNER LOGIC
-- ==============================================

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

    local leftDistance = math.abs(BJ.target - l)
    local rightDistance = math.abs(BJ.target - r)

    if leftDistance < rightDistance then
        return "LEFT WIN"
    elseif rightDistance < leftDistance then
        return "RIGHT WIN"
    end

    return "DRAW"
end

-- ==============================================
-- BET SYSTEM
-- 1 BGL = 100 DL
-- ==============================================

local function addDL()
    BJ.totalBet = BJ.totalBet + 1
    msg("BET +1 DL | TOTAL: " .. formatLocks(BJ.totalBet))
end

local function addBGL()
    BJ.totalBet = BJ.totalBet + 100
    msg("BET +1 BGL | TOTAL: " .. formatLocks(BJ.totalBet))
end

local function getTax()
    return math.floor(BJ.totalBet * 0.05)
end

local function getWinnerReceives()
    return BJ.totalBet - getTax()
end

-- ==============================================
-- INVENTORY CHECK
-- ==============================================

local function getDL()
    if type(GetInventory) ~= "function" then
        return nil
    end

    local ok, inventory = pcall(GetInventory)

    if not ok or type(inventory) ~= "table" then
        return nil
    end

    for _, item in pairs(inventory) do
        if tonumber(item.id) == BJ.dlID then
            return tonumber(item.amount) or 0
        end
    end

    return 0
end

-- ==============================================
-- START PAYOUT
-- ==============================================

local function startPayout(side)
    if BJ.payoutDone then
        msg("PAYOUT SUDAH DIKONFIRMASI.")
        return
    end

    if BJ.payoutPending or BJ.payoutAwaiting then
        msg("PAYOUT SEDANG DIPROSES.")
        return
    end

    if BJ.totalBet <= 0 then
        msg("TOTAL BET MASIH KOSONG.")
        return
    end

    local winner = result()

    if winner ~= side .. " WIN" then
        msg("PEMBAYARAN DIBATALKAN. " .. winner)
        return
    end

    local location

    if side == "LEFT" then
        location = BJ.payoutLeft
    else
        location = BJ.payoutRight
    end

    if not location then
        msg("PAYOUT LOCATION " .. side .. " BELUM DISET.")
        return
    end

    local amount = getWinnerReceives()

    if amount <= 0 then
        msg("JUMLAH PAYOUT TIDAK VALID.")
        return
    end

    local available = getDL()

    if available == nil then
        msg("GAGAL MEMBACA INVENTORY.")
        return
    end

    if available < amount then
        msg(
            "DL TIDAK CUKUP! BUTUH " ..
            amount .. " DL, TERSEDIA " .. available
        )
        return
    end

    if type(FindPath) ~= "function" then
        msg("FUNGSI FindPath TIDAK TERSEDIA.")
        return
    end

    BJ.payoutPending = {
        side = side,
        location = location,
        amount = amount
    }

    BJ.payoutFrames = 0

    msg("==========================")
    msg("START PAYOUT " .. side)
    msg("TOTAL BET: " .. formatLocks(BJ.totalBet))
    msg("TAX 5%: " .. formatLocks(getTax()))
    msg("DROP: " .. amount .. " DL")
    msg(
        "DESTINATION: X=" ..
        location.x .. " Y=" .. location.y
    )
    msg("MENJALANKAN FINDPATH...")
    msg("==========================")

    local ok, pathResult = pcall(
        FindPath,
        location.x,
        location.y,
        100
    )

    if not ok then
        BJ.payoutPending = nil
        msg("ERROR FINDPATH: " .. tostring(pathResult))
        return
    end

    if pathResult == false then
        BJ.payoutPending = nil
        msg("FINDPATH FALSE: JALUR TIDAK DITEMUKAN.")
        return
    end

    msg("FINDPATH DIPANGGIL.")
    msg("MENUNGGU PLAYER SAMPAI KE TUJUAN...")
end

-- ==============================================
-- PAYOUT PROCESS
-- DROP PACKET FORMAT FIX
-- ==============================================

local function processPayout()

    -- CEK KONFIRMASI INVENTORY SETELAH DROP
    if BJ.payoutAwaiting then
        BJ.payoutWaitFrames = BJ.payoutWaitFrames + 1

        local currentDL = getDL()

        if currentDL ~= nil
        and currentDL < BJ.payoutAwaiting.beforeDL then

            BJ.payoutDone = true
            BJ.payoutAwaiting = nil
            BJ.payoutWaitFrames = 0

            msg("PAYOUT TERKONFIRMASI!")
            msg("JUMLAH DL DI INVENTORY BERKURANG.")
            return
        end

        if BJ.payoutWaitFrames > 90 then
            BJ.payoutAwaiting = nil
            BJ.payoutWaitFrames = 0

            msg("DROP BELUM TERKONFIRMASI.")
            msg("INVENTORY DL TIDAK BERKURANG.")
            msg("PERIKSA POSISI DAN COBA LAGI.")
        end

        return
    end

    if not BJ.payoutPending then return end

    BJ.payoutFrames = BJ.payoutFrames + 1

    if BJ.payoutFrames > 600 then
        BJ.payoutPending = nil
        msg("PAYOUT TIMEOUT. PERIKSA POSISI PLAYER.")
        return
    end

    local pending = BJ.payoutPending
    local pos = getPlayerPosition()

    if not pos then return end

    if pos.x ~= pending.location.x
    or pos.y ~= pending.location.y then
        return
    end

    local available = getDL()

    if available == nil then
        BJ.payoutPending = nil
        msg("GAGAL MEMBACA INVENTORY.")
        return
    end

    if available < pending.amount then
        BJ.payoutPending = nil
        msg("DL TIDAK CUKUP SAAT AKAN DROP.")
        return
    end

    if type(SendPacket) ~= "function" then
        BJ.payoutPending = nil
        msg("SendPacket TIDAK TERSEDIA.")
        return
    end

    msg("POSISI TUJUAN TERCAPAI.")
    msg("MENGIRIM DROP DIALOG DL...")

    -- FORMAT PACKET DIPERBAIKI:
    -- ADA SPASI SEBELUM SETIAP FIELD DIALOG
    local packet =
        "action|dialog_return\n" ..
        " dialog_name|drop\n" ..
        " item_drop|" .. BJ.dlID .. "|\n" ..
        " item_count|" .. pending.amount

    local ok, packetError = pcall(
        SendPacket,
        2,
        packet
    )

    if not ok then
        BJ.payoutPending = nil
        msg("ERROR SENDPACKET: " .. tostring(packetError))
        return
    end

    -- Tunggu inventory berubah sebelum status berhasil.
    BJ.payoutAwaiting = {
        beforeDL = available,
        amount = pending.amount,
        side = pending.side
    }

    BJ.payoutWaitFrames = 0
    BJ.payoutPending = nil
    BJ.payoutFrames = 0

    msg("DROP PACKET TERKIRIM.")
    msg("MENUNGGU KONFIRMASI INVENTORY...")
end

-- ==============================================
-- RESET FUNCTIONS
-- ==============================================

local function resetScore()
    BJ.left.score = 0
    BJ.right.score = 0

    BJ.seen = {}
    BJ.initialized = false

    BJ.payoutDone = false
    BJ.payoutPending = nil
    BJ.payoutAwaiting = nil
    BJ.payoutFrames = 0
    BJ.payoutWaitFrames = 0

    msg("SCORE RESET.")
end

local function resetBets()
    BJ.totalBet = 0

    BJ.payoutDone = false
    BJ.payoutPending = nil
    BJ.payoutAwaiting = nil
    BJ.payoutFrames = 0
    BJ.payoutWaitFrames = 0

    msg("TOTAL BET RESET.")
end

local function resetAreas()
    BJ.left.centerX = nil
    BJ.right.centerX = nil

    msg("GAME AREAS RESET.")
end

local function resetAll()
    BJ.left.score = 0
    BJ.right.score = 0

    BJ.totalBet = 0

    BJ.left.centerX = nil
    BJ.right.centerX = nil

    BJ.payoutLeft = nil
    BJ.payoutRight = nil
    BJ.nextPayout = "left"

    BJ.payoutDone = false
    BJ.payoutPending = nil
    BJ.payoutAwaiting = nil

    BJ.payoutFrames = 0
    BJ.payoutWaitFrames = 0

    BJ.seen = {}
    BJ.initialized = false

    msg("ALL SETTINGS RESET.")
end

-- ==============================================
-- GUI
-- ==============================================

AddHook("draw", "BJ_GEMS_CHECKER_AUTO", function()

    scanGems()
    processPayout()

    if not BJ.visible then
        return
    end

    if ImGui.Begin("BJ GEMS CHECKER AUTO") then

        ImGui.Text("AUTOMATIC GEMS TRACKER")
        ImGui.Separator()

        ImGui.Text("GEMS ITEM ID: 112")
        ImGui.Text("AMOUNT = GEMS VALUE")

        ImGui.Text(
            "AUTO SCAN: " ..
            (BJ.autoScan and "ON" or "OFF")
        )

        if ImGui.Button("TOGGLE AUTO SCAN") then
            BJ.autoScan = not BJ.autoScan
            msg("AUTO SCAN: " .. tostring(BJ.autoScan))
        end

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
        else
            ImGui.Text("AREA: NOT SET")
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
        else
            ImGui.Text("AREA: NOT SET")
        end

        if ImGui.Button("SET RIGHT AREA") then
            setArea("right")
        end

        ImGui.Separator()

        ImGui.Text("BLACKJACK TARGET: 21")
        ImGui.Text("RESULT: " .. result())

        if ImGui.Button("CHECK RESULT") then
            msg("RESULT: " .. result())
        end

        ImGui.Separator()

        ImGui.Text("PAYOUT LOCATION SETTINGS")

        if BJ.payoutLeft then
            ImGui.Text(
                "LEFT: X=" .. BJ.payoutLeft.x ..
                " Y=" .. BJ.payoutLeft.y
            )
        else
            ImGui.Text("LEFT LOCATION: NOT SET")
        end

        if BJ.payoutRight then
            ImGui.Text(
                "RIGHT: X=" .. BJ.payoutRight.x ..
                " Y=" .. BJ.payoutRight.y
            )
        else
            ImGui.Text("RIGHT LOCATION: NOT SET")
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

        if ImGui.Button("+1 BGL") then
            addBGL()
        end

        ImGui.Text("TOTAL BET: " .. formatLocks(BJ.totalBet))
        ImGui.Text("TAX 5%: " .. formatLocks(getTax()))

        ImGui.Text(
            "WINNER RECEIVES: " ..
            formatLocks(getWinnerReceives())
        )

        if BJ.payoutDone then
            ImGui.Text("PAYOUT STATUS: CONFIRMED")
        elseif BJ.payoutAwaiting then
            ImGui.Text("PAYOUT STATUS: WAITING INVENTORY")
        elseif BJ.payoutPending then
            ImGui.Text("PAYOUT STATUS: FINDPATH")
        else
            ImGui.Text("PAYOUT STATUS: WAITING")
        end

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
            resetBets()
        end

        if ImGui.Button("RESET AREA") then
            resetAreas()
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

-- ==============================================
-- KEYBOARD F1
-- ==============================================

AddHook("input", "BJ_GEMS_F1", function(key)
    if key == 112 then
        BJ.visible = not BJ.visible
        return true
    end

    return false
end)

-- ==============================================
-- START
-- ==============================================

msg("BJ GEMS CHECKER AUTO LOADED!")
msg("GEMS SCANNER ACTIVE.")
msg("1 BGL = 100 DL IN BET CALCULATION.")
msg("BET BUTTONS: +1 DL / +1 BGL.")
msg("BET TAX: 5%.")
msg("SET PAYOUT LOCATION: LEFT THEN RIGHT.")
msg("PAYOUT: FINDPATH + DROP DL.")
msg("DROP PACKET FORMAT UPDATED.")
msg("PAYOUT WAITS FOR INVENTORY CONFIRMATION.")
msg("TEST IN PRIVATE WORLD FIRST.")
msg("F1 = HIDE / SHOW GUI.")
