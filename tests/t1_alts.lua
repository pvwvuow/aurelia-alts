-- Alt Tracker: scanning, counts, tooltip, search and forgetting characters.
local ns = W.ns
local key = "Testchar-Testrealm"
W.ok(type(AureliaAltsDB) == "table", "saved variables exist")
local c = AureliaAltsDB.chars[key]
W.ok(c, "the current character is saved")
W.eq(c.class, "MAGE", "class")
W.eq(c.money, 1234567, "money")
W.eq(c.bags[2589], 20, "linen in the bags")
W.eq(c.equip[19019], 1, "equipped weapon")
W.eq(c.bank[2589], nil, "the bank is unknown until it is opened")

W.bankOpen = true
W.fire("BANKFRAME_OPENED")
W.flush()
W.eq(c.bank[2589], 100, "linen in the bank")
if W.retail then W.eq(AureliaAltsDB.warband[2770], 40, "copper ore in the warband bank") end
W.bankOpen = false
W.fire("BANKFRAME_CLOSED")
W.fire("BAG_UPDATE_DELAYED")
W.flush()
W.eq(c.bank[2589], 100, "closing the bank keeps what was seen")

W.fire("MAIL_INBOX_UPDATE")
W.eq(c.mail[2589], 10, "linen in the mail")
W.ok(c.mailExpire and c.mailExpire > W.now, "mail expiry saved")

AureliaAltsDB.chars["Otheralt-Testrealm"] = { name = "Otheralt", realm = "Testrealm", class = "WARRIOR", level = 42,
  money = 500, bags = { [2589] = 5 }, bank = {}, mail = {}, equip = {} }
local rows, total = ns.CountsFor(2589)
W.eq(#rows, 2, "two characters have linen")
W.eq(total, 135, "linen on all characters")

local lines = W.showItem(GameTooltip, 2589)
local found = false
for _, l in ipairs(lines) do
  if l:find("All characters", 1, true) and l:find("135", 1, true) then found = true end
end
W.ok(found, "the tooltip shows the total")

W.fire("TIME_PLAYED_MSG", 720000, 3600)
W.eq(c.played, 720000, "played time saved")
W.ok(W.playedRequests >= 1, "played time was requested")

W.slash("/alts find linen")
W.ok(W.findText("Linen Cloth"), "the search lists Linen Cloth")

W.ok(ns.Delete("Otheralt-Testrealm"), "the alt can be forgotten")
W.eq(AureliaAltsDB.chars["Otheralt-Testrealm"], nil, "the alt is gone")
W.ok(not ns.Delete(key), "the current character cannot be forgotten")
W.ok(AureliaAltsDB.chars[key], "the current character is still there")
