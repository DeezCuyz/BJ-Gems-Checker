
-- ==============================================
-- BJ GEMS CHECKER AUTO
-- Bothax Creative PS
-- Automatic Gems Scanner
-- BET TAX: 5%
-- ==============================================

local BJ = {
    visible = true,
    autoScan = true,
    initialized = false,

    target = 21,
    gemsID = 112,

    left = {
        score = 0,
        bet = 0,
        centerX = nil
    },

    right = {
        score = 0,
        bet = 0,
        centerX = nil
    },

    seen = {}
}

-- ==============================================
-- UTILITIES
-- ==============================================

local function msg(text)
    LogToConsole("`6[BJ] `w" .. tostring(text))
end

local function getPlayerTile()
    if type(GetLocal) ~= "function" then
        return nil
    end

    local ok, player = pcall(GetLocal)

    if not ok or not player or not player.pos then
        return nil
    end

    return math.floor(player.pos.x / 32)
end

local function inArea(x, center)
    if center == nil then
        return false
    end

    return x >= center - 1 and x <= center + 1
end

local function getOwner(x)
    local left = inArea(x, BJ.left.centerX)
    local right = inArea(x, BJ.right.centerX)

    if left and right then
        return nil
    end

    if left then
        return "left"
    end

    if right then
        return "right"
    end

    return nil
end

-- ==============================================
-- SET AREA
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

    elseif side == "right" then
        BJ.right.centerX = x
        msg("RIGHT AREA SET: X " .. (x - 1) .. " - " .. (x + 1))
    end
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

    -- Abaikan object yang sudah ada saat startup.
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
                    BJ[owner].score = BJ[owner].score + amount

                    msg(
                        string.upper(owner) ..
                        " +" .. amount ..
                        " | SCORE: " .. BJ[owner].score ..
                        " | X: " .. x ..
                        " | OID: " .. oid
                    )

                elseif amount > 0 then
                    msg(
                        "Gems di luar area: X=" ..
                        x .. " AMOUNT=" .. amount
                    )
                end
            end
        end
    end
end

-- ==============================================
-- GAME FUNCTIONS
-- ==============================================

local function addManual(side, amount)
    amount = tonumber(amount)

    if (side ~= "left" and side ~= "right")
    or not amount or amount <= 0 then
        return
    end

    BJ[side].score = BJ[side].score + amount

    msg(
        string.upper(side) ..
        " MANUAL +" .. amount ..
        " | SCORE: " .. BJ[side].score
    )
end

local function resetScore()
    BJ.left.score = 0
    BJ.right.score = 0
    BJ.seen = {}
    BJ.initialized = false

    msg("Score berhasil di-reset.")
end

local function resetBets()
    BJ.left.bet = 0
    BJ.right.bet = 0

    msg("Bet berhasil di-reset.")
end

local function resetAreas()
    BJ.left.centerX = nil
    BJ.right.centerX = nil

    msg("Area Left dan Right dihapus.")
end

local function resetAll()
    BJ.left.score = 0
    BJ.right.score = 0

    BJ.left.bet = 0
    BJ.right.bet = 0

    BJ.left.centerX = nil
    BJ.right.centerX = nil

    BJ.seen = {}
    BJ.initialized = false

    msg("Game dan area berhasil di-reset.")
end

-- ==============================================
-- WINNER LOGIC
-- ==============================================

local function result()
    local l = BJ.left.score
    local r = BJ.right.score

    local leftBust = l > BJ.target
    local rightBust = r > BJ.target

    -- Pemain yang belum melewati 21 diprioritaskan.
    if not leftBust and rightBust then
        return "LEFT WIN"
    elseif leftBust and not rightBust then
        return "RIGHT WIN"
    end

    -- Jika status sama, bandingkan jarak ke 21.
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
-- BET PAYOUT SYSTEM
-- TAX 5% DARI TOTAL BET
-- ==============================================

local function payout(side)
    local totalBet = BJ.left.bet + BJ.right.bet
    local tax = math.floor(totalBet * 0.05)
    local winnerReceives = totalBet - tax

    msg("==========================")
    msg("WINNER: " .. tostring(side))
    msg("TOTAL BET: " .. totalBet)
    msg("BET TAX 5%: " .. tax)
    msg("WINNER RECEIVES: " .. winnerReceives)
    msg("==========================")
end

-- ==============================================
-- GUI - ORIGINAL UI PRESERVED
-- ==============================================

AddHook("draw", "BJ_GEMS_CHECKER_AUTO", function()

    scanGems()

    if not BJ.visible then
        return
    end

    if ImGui.Begin("BJ GEMS CHECKER AUTO") then

        ImGui.Text("AUTOMATIC GEMS TRACKER")
        ImGui.Separator()

        ImGui.Text("GEMS ITEM ID: 112")
        ImGui.Text("AMOUNT = GEMS VALUE")

        if BJ.autoScan then
            ImGui.Text("AUTO SCAN: ON")
        else
            ImGui.Text("AUTO SCAN: OFF")
        end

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

        if ImGui.Button("LEFT +1") then
            addManual("left", 1)
        end

        if ImGui.Button("LEFT +5") then
            addManual("left", 5)
        end

        if ImGui.Button("LEFT +10") then
            addManual("left", 10)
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

        if ImGui.Button("RIGHT +1") then
            addManual("right", 1)
        end

        if ImGui.Button("RIGHT +5") then
            addManual("right", 5)
        end

        if ImGui.Button("RIGHT +10") then
            addManual("right", 10)
        end

        ImGui.Separator()

        ImGui.Text("BLACKJACK TARGET: 21")
        ImGui.Text("RESULT: " .. result())

        if ImGui.Button("CHECK RESULT") then
            msg("RESULT: " .. result())
        end

        ImGui.Separator()

        ImGui.Text("BET SETTINGS")

        if ImGui.Button("LEFT BET +100") then
            BJ.left.bet = BJ.left.bet + 100
        end

        if ImGui.Button("RIGHT BET +100") then
            BJ.right.bet = BJ.right.bet + 100
        end

        ImGui.Text("LEFT BET: " .. BJ.left.bet)
        ImGui.Text("RIGHT BET: " .. BJ.right.bet)

        if ImGui.Button("PAYOUT LEFT") then
            payout("LEFT")
        end

        if ImGui.Button("PAYOUT RIGHT") then
            payout("RIGHT")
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
msg("Set LEFT dan RIGHT area sebelum bermain.")
msg("Set area dari tile tengah untuk cakupan 3 tile.")
msg("BET TAX: 5% dari total bet.")
msg("F1 = HIDE / SHOW GUI.")
