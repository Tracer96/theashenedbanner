-- The Ashen Banner (WoW: Forever): lists the achievements and statistics this
-- client tracks, so guild achievements can be built on the game's own records.
-- Run with /ashen scan. The list is saved to SavedVariables\AshenBanner.lua.

local function Safe(fn, ...)
  if type(fn) ~= "function" then return nil end
  local r = { pcall(fn, ...) }
  if not r[1] then return nil end
  for i = 2, 16 do
    if LeafVE.Secret(r[i]) then r[i] = nil end
  end
  return unpack(r, 2, 16)
end

local function Category(cat, stats, out)
  local title, parent = Safe(GetCategoryInfo, cat)
  local n = Safe(GetCategoryNumAchievements, cat, true) or 0
  for i = 1, n do
    local id, name, points, done, _, _, _, desc = Safe(GetAchievementInfo, cat, i)
    if id then
      local e = { id = id, name = name, cat = title, parent = parent }
      if stats then
        e.value = Safe(GetStatistic, id)
      else
        e.points, e.done, e.desc, e.criteria = points, done and true or false, desc, {}
        for c = 1, Safe(GetAchievementNumCriteria, id) or 0 do
          local text, kind, met, have, need, _, _, asset = Safe(GetAchievementCriteriaInfo, id, c)
          e.criteria[c] = { text = text, kind = kind, met = met and true or false, have = have, need = need, asset = asset }
        end
      end
      table.insert(out, e)
    end
  end
end

function LeafVE.Scan()
  local scan = { at = LeafVE_Clock.Now(), build = table.concat({ tostringall(GetBuildInfo()) }, " "), stats = {}, achievements = {} }
  for _, cat in ipairs(Safe(GetStatisticsCategoryList) or {}) do Category(cat, true, scan.stats) end
  for _, cat in ipairs(Safe(GetCategoryList) or {}) do Category(cat, false, scan.achievements) end
  LeafVE.EnsureDB()
  LeafVE_GlobalDB.scan = scan
  LeafVE.Print("Found " .. #scan.achievements .. " achievements and " .. #scan.stats .. " statistics. Type /reload to save the list.")
end
