local ADDON, ns = ...
local K = ns.K
ns.title = "Alt Tracker"

local DEFAULTS = {
  v = 1,
  chars = {},
  names = {},
  warband = {},
  ui = { pos = {} },
  opt = { tooltip = true, played = true, realmOnly = false, tooltipMax = 12, minimap = { angle = 205, hide = false } },
}

local db, cur
local bankOpen = false
local BAGS, BANK, WARBAND = {}, {}, {}

-- containers, on every client ---------------------------------------------------------------
local function NumSlots(bag)
  local fn = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
  if not fn then return 0 end
  local ok, n = pcall(fn, bag)
  return (ok and tonumber(n)) or 0
end

local function SlotItem(bag, slot)
  if C_Container and C_Container.GetContainerItemInfo then
    local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
    if ok and K.Readable(info) then
      local id = info.itemID or K.IDFromLink(info.hyperlink)
      return id, info.stackCount or 1, info.hyperlink
    end
    if ok and info == nil then return nil end
  end
  if GetContainerItemInfo then
    local ok, _, count, _, _, _, _, link, _, _, id = pcall(GetContainerItemInfo, bag, slot)
    if ok then
      if not link and GetContainerItemLink then link = GetContainerItemLink(bag, slot) end
      return id or K.IDFromLink(link), count, link
    end
  end
end

-- Bag ids differ a lot between clients (Retail has bank tabs and a warband bank since 11.2),
-- so they come from Enum.BagIndex when the client has it, and from the classic layout if not.
local function BuildBagLists()
  BAGS, BANK, WARBAND = {}, {}, {}
  local seen = {}
  local E = Enum and Enum.BagIndex
  if type(E) == "table" then
    for k, v in pairs(E) do
      if type(k) == "string" and type(v) == "number" and not seen[v] then
        seen[v] = true
        local l = k:lower()
        if l:find("account") or l:find("warband") then
          WARBAND[#WARBAND + 1] = v
        elseif l:find("bank") then
          BANK[#BANK + 1] = v
        else
          BAGS[#BAGS + 1] = v
        end
      end
    end
  end
  if #BAGS == 0 then
    for b = 0, (NUM_BAG_SLOTS or 4) do BAGS[#BAGS + 1] = b end
  end
  if #BANK == 0 then
    BANK[1] = BANK_CONTAINER or -1
    local first = (NUM_BAG_SLOTS or 4) + 1
    for b = first, first + (NUM_BANKBAGSLOTS or 6) - 1 do BANK[#BANK + 1] = b end
  end
  table.sort(BAGS)
  table.sort(BANK)
  table.sort(WARBAND)
end

-- item names for the search; a link that is not cached yet still gets its name later
local function Remember(id, link)
  if not id or db.names[id] then return end
  local n = type(link) == "string" and K.NameFromLink(link) or nil
  if not n or n == "" then
    local ok, v = pcall(K.ItemInfo, id)
    if ok and type(v) == "string" then n = v end
  end
  if n and n ~= "" then db.names[id] = n end
end

local function ScanList(list, into)
  local slots = 0
  for _, bag in ipairs(list) do
    local n = NumSlots(bag)
    slots = slots + n
    for slot = 1, n do
      local id, count, link = SlotItem(bag, slot)
      if id then
        into[id] = (into[id] or 0) + (tonumber(count) or 1)
        Remember(id, link)
      end
    end
  end
  return slots
end

local function ScanBags()
  if not cur then return end
  local t = {}
  ScanList(BAGS, t)
  cur.bags = t
  local e = {}
  for slot = 1, 19 do
    local id = GetInventoryItemID("player", slot)
    if id then
      e[id] = (e[id] or 0) + 1
      Remember(id, GetInventoryItemLink("player", slot))
    end
  end
  cur.equip = e
  cur.bagsSeen = time()
end

local function ScanBank()
  if not cur or not bankOpen then return false end
  local t = {}
  local got = ScanList(BANK, t) > 0
  if got then
    cur.bank = t
    cur.bankSeen = time()
  end
  if #WARBAND > 0 then
    local w = {}
    if ScanList(WARBAND, w) > 0 then
      db.warband = w
      db.warbandSeen = time()
    end
  end
  return got
end

local function ScanMail()
  if not cur or not GetInboxNumItems then return end
  local n = GetInboxNumItems() or 0
  local t, soon, now = {}, nil, time()
  for i = 1, n do
    local _, _, _, _, _, _, days, hasItem = GetInboxHeaderInfo(i)
    if type(days) == "number" then
      local exp = now + days * 86400
      if not soon or exp < soon then soon = exp end
    end
    if hasItem then
      for a = 1, (ATTACHMENTS_MAX_RECEIVE or 16) do
        local link = GetInboxItemLink and GetInboxItemLink(i, a)
        local id = K.IDFromLink(link)
        if id then
          -- modern clients: name, itemID, texture, count; old ones: name, texture, count
          local r = { GetInboxItem(i, a) }
          local count = (r[2] == id) and r[4] or r[3]
          t[id] = (t[id] or 0) + (tonumber(count) or 1)
          Remember(id, link)
        end
      end
    end
  end
  cur.mail, cur.mailCount, cur.mailExpire, cur.mailSeen = t, n, soon, now
end

local function UpdateInfo()
  if not cur then return end
  cur.name = UnitName("player")
  cur.realm = GetRealmName()
  local _, class = UnitClass("player")
  cur.class = class
  cur.race = UnitRace("player")
  cur.level = UnitLevel("player")
  cur.faction = UnitFactionGroup("player")
  cur.money = GetMoney()
  cur.seen = time()
end

-- queries ------------------------------------------------------------------------------------
function ns.Visible(c)
  if db.opt.realmOnly and c.realm ~= GetRealmName() then return false end
  return true
end

function ns.Played(c)
  if not c or not c.played then return nil end
  if c == cur and c.playedAt then return c.played + (time() - c.playedAt) end
  return c.played
end

function ns.CountsFor(id)
  local rows, total = {}, 0
  for key, c in pairs(db.chars) do
    if ns.Visible(c) then
      local b = (c.bags and c.bags[id]) or 0
      local k = (c.bank and c.bank[id]) or 0
      local m = (c.mail and c.mail[id]) or 0
      local e = (c.equip and c.equip[id]) or 0
      local s = b + k + m + e
      if s > 0 then
        local parts = {}
        if b > 0 then parts[#parts + 1] = "Bags " .. b end
        if k > 0 then parts[#parts + 1] = "Bank " .. k end
        if m > 0 then parts[#parts + 1] = "Mail " .. m end
        if e > 0 then parts[#parts + 1] = "Equipped " .. e end
        rows[#rows + 1] = { key = key, c = c, sum = s, text = table.concat(parts, ", ") }
        total = total + s
      end
    end
  end
  local wb = (db.warband and db.warband[id]) or 0
  table.sort(rows, function(a, b)
    if a.sum ~= b.sum then return a.sum > b.sum end
    return a.key < b.key
  end)
  return rows, total + wb, wb
end

-- Names of items any character has but that have no name yet (item cache was empty).
function ns.FillNames()
  for _, c in pairs(db.chars) do
    for _, where in ipairs({ c.bags, c.bank, c.mail, c.equip }) do
      for id in pairs(where or {}) do Remember(id) end
    end
  end
  for id in pairs(db.warband or {}) do Remember(id) end
end

function ns.Delete(key)
  if key == ns.me or not db.chars[key] then return false end
  db.chars[key] = nil
  return true
end

local function CharLabel(c, key)
  local name = c.name or key
  if c.realm and c.realm ~= GetRealmName() then name = name .. "-" .. c.realm end
  return K.Colored(name, K.ClassHex(c.class))
end
ns.CharLabel = CharLabel

local function OnItemTooltip(tt, id)
  if not db or not db.opt.tooltip then return end
  local rows, total, wb = ns.CountsFor(id)
  if total == 0 then return end
  tt:AddLine(" ")
  for i, r in ipairs(rows) do
    if i > db.opt.tooltipMax then
      tt:AddLine(format("   ... and %d more", #rows - db.opt.tooltipMax), 0.6, 0.6, 0.6)
      break
    end
    tt:AddDoubleLine(CharLabel(r.c, r.key) .. "  " .. r.sum, r.text, 1, 1, 1, 0.7, 0.7, 0.7)
  end
  if wb > 0 then tt:AddDoubleLine("|cffe6c77aWarband bank|r  " .. wb, " ", 1, 1, 1, 0.7, 0.7, 0.7) end
  tt:AddDoubleLine("|cffe6c77aAll characters|r", tostring(total), 1, 1, 1, 0.92, 0.78, 0.48)
  tt:Show()
end

-- events -------------------------------------------------------------------------------------
local f = CreateFrame("Frame")
local scanQueued, bankTries = false, 0
local function QueueScan()
  if scanQueued then return end
  scanQueued = true
  C_Timer.After(0.4, function()
    scanQueued = false
    ScanBags()
    -- an open bank that reads as empty is still loading: look again a few times
    if bankOpen and not ScanBank() and bankTries < 5 then
      bankTries = bankTries + 1
      C_Timer.After(1, QueueScan)
    end
    if ns.Refresh then ns.Refresh() end
  end)
end

-- the inbox can still be filling when the first event comes: read it now and once more later
local mailQueued = false
local function QueueMail()
  if mailQueued then return end
  mailQueued = true
  C_Timer.After(0.6, function()
    mailQueued = false
    ScanMail()
    if ns.Refresh then ns.Refresh() end
  end)
end

local function IsBankInteraction(kind)
  local E = Enum and Enum.PlayerInteractionType
  if type(E) ~= "table" or kind == nil then return false end
  if kind == E.Banker or kind == E.CharacterBanker or kind == E.AccountBanker then return true end
  for k, v in pairs(E) do
    if v == kind and type(k) == "string" and k:lower():find("bank") and not k:lower():find("guild") then return true end
  end
  return false
end

local function OpenBank()
  bankOpen = true
  bankTries = 0
  QueueScan()
end

f:SetScript("OnEvent", function(self, ev, a1, a2)
  if ev == "ADDON_LOADED" then
    if a1 ~= ADDON then return end
    AureliaAltsDB = K.Defaults(AureliaAltsDB, DEFAULTS)
    db = AureliaAltsDB
    ns.db = db
    self:UnregisterEvent("ADDON_LOADED")
  elseif ev == "PLAYER_LOGIN" then
    ns.me = K.CharKey()
    db.chars[ns.me] = K.Defaults(db.chars[ns.me], { bags = {}, bank = {}, mail = {}, equip = {} })
    cur = db.chars[ns.me]
    ns.cur = cur
    BuildBagLists()
    UpdateInfo()
    ScanBags()
    K.HookItemTooltip(OnItemTooltip)
    if ns.CreateMinimap then ns.CreateMinimap() end
    local ok = K.On(self, "PLAYER_MONEY", "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "BANKFRAME_OPENED",
      "BANKFRAME_CLOSED", "PLAYERBANKSLOTS_CHANGED", "PLAYERBANKBAGSLOTS_CHANGED", "PLAYER_INTERACTION_MANAGER_FRAME_SHOW",
      "PLAYER_INTERACTION_MANAGER_FRAME_HIDE", "MAIL_INBOX_UPDATE", "MAIL_SHOW", "TIME_PLAYED_MSG", "PLAYER_LEVEL_UP",
      "PLAYER_LOGOUT")
    if not ok.BAG_UPDATE_DELAYED then K.On(self, "BAG_UPDATE") end
    if db.opt.played then C_Timer.After(4, K.RequestPlayed) end
    -- item names that were not in the cache at the first scan
    C_Timer.After(8, function() ns.FillNames() end)
  elseif ev == "PLAYER_MONEY" then
    cur.money = GetMoney()
    if ns.Refresh then ns.Refresh() end
  elseif ev == "BAG_UPDATE_DELAYED" or ev == "BAG_UPDATE" or ev == "PLAYER_EQUIPMENT_CHANGED"
    or ev == "PLAYERBANKSLOTS_CHANGED" or ev == "PLAYERBANKBAGSLOTS_CHANGED" then
    QueueScan()
  elseif ev == "BANKFRAME_OPENED" then
    OpenBank()
  elseif ev == "BANKFRAME_CLOSED" then
    bankOpen = false
  elseif ev == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" then
    if IsBankInteraction(a1) then OpenBank() end
  elseif ev == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" then
    if IsBankInteraction(a1) then bankOpen = false end
  elseif ev == "MAIL_INBOX_UPDATE" then
    ScanMail()
    if ns.Refresh then ns.Refresh() end
    QueueMail()
  elseif ev == "MAIL_SHOW" then
    QueueMail()
  elseif ev == "TIME_PLAYED_MSG" then
    if type(a1) == "number" then
      cur.played, cur.playedLevel, cur.playedAt = a1, a2, time()
      if ns.Refresh then ns.Refresh() end
    end
  elseif ev == "PLAYER_LEVEL_UP" then
    if type(a1) == "number" then
      cur.level = a1
      if ns.Refresh then ns.Refresh() end
    end
  elseif ev == "PLAYER_LOGOUT" then
    UpdateInfo()
    if cur.played and cur.playedAt then
      cur.played = cur.played + (time() - cur.playedAt)
      cur.playedAt = nil
    end
  end
end)
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")

-- for tests and other code in this addon
ns.ScanBags, ns.ScanBank, ns.ScanMail = ScanBags, ScanBank, ScanMail

SLASH_AURELIAALTS1 = "/alts"
SLASH_AURELIAALTS2 = "/aalts"
SlashCmdList.AURELIAALTS = function(msg)
  msg = strtrim(msg or "")
  local cmd, rest = msg:match("^(%S*)%s*(.-)$")
  cmd = (cmd or ""):lower()
  if not db then return end
  if cmd == "" then
    ns.Toggle()
  elseif cmd == "find" or cmd == "search" then
    ns.Show(2, rest)
  elseif cmd == "tooltip" then
    db.opt.tooltip = not db.opt.tooltip
    K.Print("item counts in tooltips: " .. (db.opt.tooltip and "on" or "off"))
  elseif cmd == "minimap" then
    db.opt.minimap.hide = not db.opt.minimap.hide
    if ns.UpdateMinimap then ns.UpdateMinimap() end
  else
    K.Print("/alts  open the window")
    K.Print("/alts find <item>  who has it, on every character")
    K.Print("/alts tooltip  item counts in tooltips on/off")
    K.Print("/alts minimap  minimap button on/off")
  end
end

function AureliaAlts_OnAddonCompartmentClick()
  if ns.Toggle then ns.Toggle() end
end
