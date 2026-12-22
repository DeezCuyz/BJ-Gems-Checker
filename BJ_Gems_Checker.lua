
-- BJ GEMS CHECKER
-- Bothax Creative PS

local BJ = {
    left = {score = 0, bet = 0},
    right = {score = 0, bet = 0},
    target = 21
}

local function msg(text)
    LogToConsole("`6[BJ] `w" .. text)
end

local function trim(s)
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function command(input)
    local args = {}
    for word in input:gmatch("%S+") do
        table.insert(args, word)
    end

    local cmd = args[1]
    local side = args[2]

    if cmd == "/menu" then
        msg("Commands:")
        msg("/add left/right yellow blue red green purple")
        msg("/bet left/right amount")
        msg("/score | /result | /payout left/right | /reset")

    elseif cmd == "/add" then
        if not BJ[side] then
            msg("Gunakan left atau right.")
            return
        end

        local values = {1, 5, 10, 50, 100}
        local total = 0

        for i = 1, 5 do
            local n = tonumber(args[i + 2]) or 0
            if n < 0 then n = 0 end
            total = total + n * values[i]
        end

        BJ[side].score = BJ[side].score + total
        msg(side .. " mendapat " .. total .. " poin. Total: " .. BJ[side].score)

    elseif cmd == "/bet" then
        local amount = tonumber(args[3])
        if not BJ[side] or not amount or amount < 0 then
            msg("Format: /bet left/right jumlah_DL")
            return
        end

        BJ[side].bet = amount
        msg("Bet " .. side .. ": " .. amount .. " DL")

    elseif cmd == "/score" then
        msg("LEFT: " .. BJ.left.score .. " | RIGHT: " .. BJ.right.score)

    elseif cmd == "/result" then
        local l = BJ.left.score
        local r = BJ.right.score

        if l == 21 and r == 21 then
            msg("Hasil: TIE!")
        elseif l == 21 then
            msg("Pemenang: LEFT!")
        elseif r == 21 then
            msg("Pemenang: RIGHT!")
        elseif l > 21 and r > 21 then
            msg("Keduanya BUST!")
        elseif l > 21 then
            msg("Pemenang: RIGHT!")
        elseif r > 21 then
            msg("Pemenang: LEFT!")
        elseif l > r then
            msg("Pemenang sementara: LEFT")
        elseif r > l then
            msg("Pemenang sementara: RIGHT")
        else
            msg("Skor seri!")
        end

    elseif cmd == "/payout" then
        if side ~= "left" and side ~= "right" then
            msg("Format: /payout left atau /payout right")
            return
        end

        local pot = BJ.left.bet + BJ.right.bet
        local tax = pot * 0.05
        msg("Total pot: " .. pot .. " DL")
        msg("Pajak 5%: " .. tax .. " DL")
        msg("Payout bersih: " .. (pot - tax) .. " DL")
        msg("Pemenang: " .. side)
        msg("Perhitungan saja. Tidak ada transfer DL otomatis.")

    elseif cmd == "/reset" then
        BJ.left.score = 0
        BJ.right.score = 0
        BJ.left.bet = 0
        BJ.right.bet = 0
        msg("Data berhasil di-reset!")
    end
end

AddHook("OnSendPacket", "BJ_GEMS_CHECKER", function(packetType, packet)
    if type(packet) ~= "string" then
        return false
    end

    local text = packet:match("text|([^|\r\n]*)")
    if not text then
        return false
    end

    text = trim(text)

    if text:match("^/") then
        command(text)
        return true
    end

    return false
end)

msg("BJ Gems Checker aktif! Ketik /menu")
