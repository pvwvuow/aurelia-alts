local ADDON, ns = ...
local K = ns.K
local C = K.C

local win, tabs, charList, itemList, search, totalText, empty, hdrChars, hdrItems
local page = 1

local function Header(parent, cols)
  local h = CreateFrame("Frame", nil, parent)
  h:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, -74)
  h:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -24, -74)
  h:SetHeight(16)
  for _, c in ipairs(cols) do
    local t = K.Text(h, 11, C.dim, c[4] or "LEFT")
    t:SetPoint("LEFT", h, "LEFT", c[2], 0)
    t:SetWidth(c[3])
    t:SetText(c[1])
  end
  return h
end

local function CharRows()
  local t = {}
  for key, c in pairs(ns.db.chars) do
    if ns.Visible(c) then t[#t + 1] = { key = key, c = c } end
  end
  table.sort(t, function(a, b)
    local ma, mb = a.c.money or 0, b.c.money or 0
    if ma ~= mb then return ma > mb end
    return a.key < b.key
  end)
  return t
end

local function ItemResults(q)
  q = strtrim(q or ""):lower()
  local res = {}
  if q == "" then return res end
  local qid = tonumber(q)
  for id, name in pairs(ns.db.names) do
    if id == qid or tostring(name):lower():find(q, 1, true) then
      local rows, total, wb = ns.CountsFor(id)
      if total > 0 then res[#res + 1] = { id = id, name = name, total = total, rows = rows, wb = wb } end
    end
  end
  table.sort(res, function(a, b) return a.name < b.name end)
  return res
end

local function Where(item)
  local parts = {}
  for i, r in ipairs(item.rows) do
    if i > 4 then
      parts[#parts + 1] = "+" .. (#item.rows - 4)
      break
    end
    parts[#parts + 1] = ns.CharLabel(r.c, r.key) .. " " .. r.sum
  end
  if item.wb and item.wb > 0 then parts[#parts + 1] = "|cffe6c77aWarband|r " .. item.wb end
  return table.concat(parts, ", ")
end

local function MakeCharRow(parent)
  local r = K.Row(parent)
  r.name = K.Text(r, 12)
  r.name:SetPoint("LEFT", r, "LEFT", 6, 0)
  r.name:SetWidth(170)
  r.gold = K.Text(r, 12, nil, "RIGHT")
  r.gold:SetPoint("LEFT", r, "LEFT", 180, 0)
  r.gold:SetWidth(120)
  r.played = K.Text(r, 12, C.dim, "RIGHT")
  r.played:SetPoint("LEFT", r, "LEFT", 304, 0)
  r.played:SetWidth(72)
  r.note = K.Text(r, 11, C.dim)
  r.note:SetPoint("LEFT", r, "LEFT", 388, 0)
  r.note:SetWidth(108)
  r.del = K.Button(r, "x", 18, 16)
  r.del:SetPoint("RIGHT", r, "RIGHT", -2, 0)
  r:SetScript("OnEnter", function(self)
    local d = self.data
    if not d then return end
    local c = d.c
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(ns.CharLabel(c, d.key))
    GameTooltip:AddLine(format("Level %s %s", tostring(c.level or "?"), tostring(c.race or "")), 0.9, 0.9, 0.9)
    local p = ns.Played(c)
    if p then GameTooltip:AddLine("Played " .. K.Duration(p), 0.8, 0.8, 0.8) end
    if c.bankSeen then
      GameTooltip:AddLine("Bank seen " .. K.Duration(time() - c.bankSeen) .. " ago", 0.8, 0.8, 0.8)
    else
      GameTooltip:AddLine("Bank not seen yet: open it once on this character", 0.8, 0.6, 0.4)
    end
    if c.mailCount then GameTooltip:AddLine(format("%d letters in the mailbox", c.mailCount), 0.8, 0.8, 0.8) end
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return r
end

local function UpdateCharRow(r, row)
  local c = row.c
  r.data = row
  r.name:SetText(ns.CharLabel(c, row.key) .. "  |cff999999" .. tostring(c.level or "?") .. "|r")
  r.gold:SetText(K.Money(c.money))
  local p = ns.Played(c)
  r.played:SetText(p and K.Duration(p) or "-")
  local note
  if c.mailExpire then
    local left = c.mailExpire - time()
    if left < 0 then
      note = K.Colored("mail expired?", "fff26659")
    elseif left < 3 * 86400 then
      note = K.Colored("mail " .. K.Duration(left), "fff2a659")
    end
  end
  if not note then
    if row.key == ns.me then
      note = K.Colored("online", "ff80d080")
    elseif c.seen then
      note = K.Duration(time() - c.seen) .. " ago"
    else
      note = ""
    end
  end
  r.note:SetText(note)
  r.del:SetShown(row.key ~= ns.me)
  r.del:SetScript("OnClick", function()
    K.Confirm("Forget " .. tostring(c.name or row.key) .. "? Its gold and items are removed until you log in on it again.", function()
      ns.Delete(row.key)
      ns.Refresh()
    end)
  end)
end

local function MakeItemRow(parent)
  local r = K.Row(parent)
  r.name = K.Text(r, 12)
  r.name:SetPoint("LEFT", r, "LEFT", 6, 0)
  r.name:SetWidth(220)
  r.total = K.Text(r, 12, C.gold, "RIGHT")
  r.total:SetPoint("LEFT", r, "LEFT", 230, 0)
  r.total:SetWidth(50)
  r.where = K.Text(r, 11, C.dim)
  r.where:SetPoint("LEFT", r, "LEFT", 292, 0)
  r.where:SetPoint("RIGHT", r, "RIGHT", -4, 0)
  r:SetScript("OnEnter", function(self)
    if not self.id then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetItemByID(self.id)
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return r
end

local function UpdateItemRow(r, item)
  r.id = item.id
  r.name:SetText(item.name)
  r.total:SetText(tostring(item.total))
  r.where:SetText(Where(item))
end

function ns.Refresh()
  if not win or not win:IsShown() then return end
  local rows = CharRows()
  local gold = 0
  for _, r in ipairs(rows) do gold = gold + (r.c.money or 0) end
  totalText:SetText(format("%d characters   %s", #rows, K.Money(gold)))
  if page == 1 then
    search:Hide()
    itemList:Hide()
    hdrItems:Hide()
    hdrChars:Show()
    charList:Show()
    charList.SetData(rows)
    empty:SetShown(false)
  else
    charList:Hide()
    hdrChars:Hide()
    search:Show()
    hdrItems:Show()
    itemList:Show()
    local res = ItemResults(search:GetText())
    itemList.SetData(res)
    if search:GetText() == "" then
      empty:SetText("Type an item name (or ID) to see who has it.")
    else
      empty:SetText("None of your characters has that item.")
    end
    empty:SetShown(#res == 0)
  end
end

local function Build()
  local o = ns.db.opt
  win = K.Window("AureliaAltsWindow", "Aurelia  |cff999999Alt Tracker|r", 560, 450, ns.db.ui.pos)
  totalText = K.Text(win, 12, C.text, "RIGHT")
  totalText:SetPoint("TOPRIGHT", win, "TOPRIGHT", -40, -14)
  search = K.Input(win, 220, "Item name or ID", function() ns.Refresh() end)
  search:SetPoint("TOPRIGHT", win, "TOPRIGHT", -16, -44)
  hdrChars = Header(win, { { "Character", 6, 170 }, { "Gold", 180, 120, "RIGHT" }, { "Played", 304, 72, "RIGHT" }, { "Status", 388, 108 } })
  hdrItems = Header(win, { { "Item", 6, 220 }, { "Total", 230, 50, "RIGHT" }, { "Where", 292, 220 } })
  charList = K.List(win, 22, MakeCharRow, UpdateCharRow)
  charList:SetPoint("TOPLEFT", win, "TOPLEFT", 12, -92)
  charList:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -12, 44)
  itemList = K.List(win, 22, MakeItemRow, UpdateItemRow)
  itemList:SetPoint("TOPLEFT", win, "TOPLEFT", 12, -92)
  itemList:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -12, 44)
  empty = K.Text(win, 12, C.dim, "CENTER")
  empty:SetPoint("CENTER", win, "CENTER", 0, 0)
  local c1 = K.Check(win, "Tooltip counts", function() return o.tooltip end, function(v) o.tooltip = v end,
    "Shows how many of an item each character has, in every item tooltip.")
  c1:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 16, 16)
  local c2 = K.Check(win, "Track /played", function() return o.played end, function(v) o.played = v end,
    "Asks the game for your played time at login, without the two chat lines it normally prints.")
  c2:SetPoint("LEFT", c1.label, "RIGHT", 16, 0)
  local c3 = K.Check(win, "This realm only", function() return o.realmOnly end, function(v)
    o.realmOnly = v
    ns.Refresh()
  end)
  c3:SetPoint("LEFT", c2.label, "RIGHT", 16, 0)
  local c4 = K.Check(win, "Minimap button", function() return not o.minimap.hide end, function(v)
    o.minimap.hide = not v
    ns.UpdateMinimap()
  end)
  c4:SetPoint("LEFT", c3.label, "RIGHT", 16, 0)
  tabs = K.Tabs(win, { "Characters", "Find items" }, function(i)
    page = i
    ns.Refresh()
  end)
  win:SetScript("OnShow", function() ns.Refresh() end)
  charList.Layout()
  itemList.Layout()
  tabs.Select(1)
end

function ns.Show(p, text)
  if not ns.db then return end
  if not win then Build() end
  win:Show()
  tabs.Select(p or tabs.current or 1)
  if text and text ~= "" then
    search:SetText(text)
    ns.Refresh()
  end
end

function ns.Toggle()
  if win and win:IsShown() then win:Hide() else ns.Show() end
end

function ns.CreateMinimap()
  ns.mm = K.MinimapButton("Interface\\Icons\\INV_Misc_Coin_01", ns.db.opt.minimap, function() ns.Toggle() end,
    "Aurelia: Alt Tracker", "Click to open. Drag to move.")
end

function ns.UpdateMinimap()
  if ns.mm then ns.mm:SetShown(not ns.db.opt.minimap.hide) end
end
