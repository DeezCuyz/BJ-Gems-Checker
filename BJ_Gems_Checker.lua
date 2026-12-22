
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

    -- INTERNAL VALUE: WL
    -- 1 DL = 100 WL
    -- 1 BGL ITEM = 100 DL
    totalBet = 0,

    left = {score = 0, centerX = nil},
    right = {score = 0, centerX = nil},

    betLeft = nil,
    betRight = nil,

    payoutLeft = nil,
    payoutRight = nil,

    payoutDone = false,
