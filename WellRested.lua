-- Well Rested
-- Copyright (C) 2026 citizen-17, GPL-3.0-or-later

local TREE, TALENTED = 1188, 110298 -- legacy Adventure tree, Well Rested leads to Talented
local RATE = 0.05 / 28800 -- share of a level per second in a rest area, a quarter elsewhere
local CAP = 1.5
local PER_RANK = 0.04 -- Well Rested raises rate and cap by this per rank
local LINE = "|TInterface\\Buttons\\WHITE8X8:2:300:0:0:8:8:0:8:0:8:102:187:255|t" -- blue line above and below the chat list

local T = GetLocale() == "deDE" and {
    full = "voll", eta = "|cff%02x%02x00%d %%|r |cffaaaaaa(voll in %s)|r", d = "%d T. %d Std.", h = "%d Std.", m = "%d Min.",
    level = "Stufe %d", rank = "Vermächtnistalent Gut ausgeruht: Rang %d", norank = "Vermächtnistalent Gut ausgeruht: nicht gefunden",
    hint = "Angehakte Charaktere stehen beim Einloggen und mit /wellrested im Chat. Ein Charakter erscheint hier, sobald er einmal eingeloggt war. Charaktere auf Höchststufe fehlen.",
    none = "Keine Charaktere angehakt, siehe Optionen > AddOns > Well Rested.",
} or {
    full = "full", eta = "|cff%02x%02x00%d%%|r |cffaaaaaa(full in %s)|r", d = "%dd %dh", h = "%dh", m = "%dm",
    level = "Level %d", rank = "Legacy talent Well Rested: rank %d", norank = "Legacy talent Well Rested: not found",
    hint = "Checked characters are listed in the chat at login and with /wellrested. A character shows up here once it has logged in. Characters at max level are left out.",
    none = "No characters checked, see Options > AddOns > Well Rested.",
}

local db, key

-- Rank of Well Rested, nil while the legacy tree is not readable
local function Rank()
    local ok, rank = pcall(function()
        local config = C_Traits.GetConfigIDByTreeID(TREE)
        for _, id in ipairs(C_Traits.GetTreeNodes(TREE)) do
            local node = C_Traits.GetNodeInfo(config, id)
            for _, edge in ipairs(node.visibleEdges) do
                if edge.targetNode == TALENTED then return node.activeRank end
            end
        end
    end)
    if ok then return rank end
end

-- event is nil for the command and the options page
local function Save(event, login)
    if GameRulesUtil.IsPlayerAtEffectiveMaxLevel() then
        db[key] = nil
        return
    end
    -- unit data may already be gone when leaving the world
    local c, xp = db[key], UnitXPMax("player")
    if xp > 0 then
        c = c or {}
        db[key] = c
        local first, last = UnitName("player") -- Forever returns the surname second
        c.name = last and last ~= "" and first .. " " .. last or first
        c.class, c.level, c.xp = select(2, UnitClass("player")), UnitLevel("player"), xp
        c.rested = GetXPExhaustion() or 0
        if event ~= "PLAYER_LEAVING_WORLD" then -- the game drops the rest state while logging out
            -- an inn's rest state comes a moment after login, the stored one holds until then
            c.resting = IsResting() or login and c.resting or false
            if event ~= "PLAYER_UPDATE_RESTING" then c.rank = Rank() or c.rank end
        end
    end
    if c then c.time = GetServerTime() end
end

-- Drop characters the game no longer lists for this account, such as deleted ones
local function Prune()
    local others = Enum.AutoCompleteEntryFlag.AccountCharacter -- all characters of the account but this one
    if #C_AutoComplete.GetAutoCompleteResults("", 1, 0, true, others, 0) == 0 then return end -- no list, keep all
    for k, c in pairs(db) do
        if k ~= key and not C_AutoComplete.IsRecognizedName(c.name, others, 0) then db[k] = nil end
    end
end

local function Duration(s)
    local m = math.floor(s / 60 + 0.5)
    local d, h = math.floor(m / 1440), math.floor(m % 1440 / 60)
    if d > 0 then return T.d:format(d, h) end
    if h > 0 then return T.h:format(h) end
    return T.m:format(m)
end

-- Seconds until full and the status text, colored from orange to green
local function Status(c)
    local bonus = 1 + (c.rank or 0) * PER_RANK
    local cap = CAP * bonus
    local rate = RATE * bonus * (c.resting and 1 or 0.25)
    local share = math.min(cap, c.rested / c.xp + rate * (GetServerTime() - c.time))
    if share >= cap - 0.005 then return 0, "|cff19ff19" .. T.full .. "|r" end
    local left, t = (cap - share) / rate, share / cap
    local r, g = math.floor(math.min(1, 2 - 2 * t) * 255), math.floor(math.min(1, 0.5 + t) * 255)
    return left, T.eta:format(r, g, math.floor(share * 100 + 0.001), Duration(left))
end

-- Class colored name and the level in gray
local function Name(c)
    local color = C_ClassColor.GetClassColor(c.class)
    local name = color and color:WrapTextInColorCode(c.name) or c.name
    return name .. " |cffaaaaaa(" .. T.level:format(c.level) .. ")|r"
end

local function Print(asked)
    local list = {}
    for _, c in pairs(db) do
        if c.track then
            local left, text = Status(c)
            list[#list + 1] = { left, "    " .. Name(c) .. ": " .. text }
        end
    end
    if #list == 0 and not asked then return end
    table.sort(list, function(a, b) return a[1] < b[1] end)
    print(LINE)
    print("|cff66bbffWell Rested|r")
    for _, e in ipairs(list) do print(e[2]) end
    if #list == 0 then print("    " .. T.none) end
    print(LINE)
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("PLAYER_LEAVING_WORLD")
f:RegisterEvent("PLAYER_UPDATE_RESTING")
f:SetScript("OnEvent", function(_, event, login)
    WellRestedDB = WellRestedDB or {}
    db, key = WellRestedDB, key or UnitGUID("player")
    if not key then return end -- not known before login
    Save(event, login)
    if login then
        Prune()
        Print()
    end
end)

-- the game gives no values while logging out, so save when it is asked for
hooksecurefunc("Logout", function() Save() end)
hooksecurefunc("Quit", function() Save() end)

SLASH_WELLRESTED1 = "/wellrested"
SlashCmdList.WELLRESTED = function()
    Save() -- fresh values for the current character
    Print(true)
end

local page = CreateFrame("Frame")
page:Hide() -- otherwise OnShow does not fire the first time
local title = page:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", 16, -16)
title:SetText("Well Rested")
local info = page:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
info:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
info:SetPoint("RIGHT", -16, 0)
info:SetJustifyH("LEFT")
local rows = {}

local function Toggle(self)
    local c = db[self.key]
    if c then c.track = self:GetChecked() or nil end
end

page:SetScript("OnShow", function()
    Save()
    local me = db[key]
    local line = me and (me.rank and T.rank:format(me.rank) or T.norank)
    info:SetText(line and T.hint .. "\n\n" .. line or T.hint)
    local keys = {}
    for k in pairs(db) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return db[a].name < db[b].name end)
    for i, k in ipairs(keys) do
        local row = rows[i]
        if not row then
            row = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
            row:SetSize(26, 26)
            row:SetPoint("TOPLEFT", info, "BOTTOMLEFT", 0, -12 - (i - 1) * 26)
            row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            row.label:SetPoint("LEFT", row, "RIGHT", 2, 1)
            row:SetScript("OnClick", Toggle)
            rows[i] = row
        end
        local c = db[k]
        local _, text = Status(c)
        row.key = k
        row:SetChecked(c.track)
        row.label:SetText(Name(c) .. ": " .. text)
        row:SetHitRectInsets(0, -(row.label:GetStringWidth() + 4), 0, 0)
        row:Show()
    end
    for i = #keys + 1, #rows do rows[i]:Hide() end
end)
Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(page, "Well Rested"))
