-- The "Logistic Group Combinator" is a reskinned constant-combinator: we reuse
-- the base prototype (so we inherit its circuit connection points and the GUI
-- that lets the player name a logistic group on a section) but repoint the body
-- sprite and icon to a green, hue-shifted copy. control.lua drives the section.

local MOD       = "__logistic-group-circuit__"
local BASE_BODY = "__base__/graphics/entity/combinator/constant-combinator.png"
local GREEN_BODY = MOD .. "/graphics/entity/constant-combinator.png"
local GREEN_ICON = MOD .. "/graphics/icons/lgc-combinator.png"

-- Repoint every body-sprite filename (4 directions) to the green copy. The green
-- PNG keeps the exact base dimensions, so all sprite offsets stay valid. Shadow
-- and activity-LED sprites use different files and are intentionally untouched.
local function repaint(node)
  if type(node) ~= "table" then return end
  for k, v in pairs(node) do
    if k == "filename" and v == BASE_BODY then
      node[k] = GREEN_BODY
    elseif type(v) == "table" then
      repaint(v)
    end
  end
end

-- Entity -------------------------------------------------------------------
local combinator = table.deepcopy(data.raw["constant-combinator"]["constant-combinator"])
combinator.name = "lgc-combinator"
combinator.minable = { mining_time = 0.1, result = "lgc-combinator" }
combinator.fast_replaceable_group = nil -- don't fast-replace with vanilla combinators
repaint(combinator)
combinator.icon = nil
combinator.icon_size = nil
combinator.icon_mipmaps = nil
combinator.icons = { { icon = GREEN_ICON, icon_size = 64 } }

-- Item ---------------------------------------------------------------------
local item = table.deepcopy(data.raw.item["constant-combinator"])
item.name = "lgc-combinator"
item.place_result = "lgc-combinator"
item.order = "c[combinators]-z[lgc-combinator]"
item.icon = nil
item.icon_size = nil
item.icon_mipmaps = nil
item.icons = { { icon = GREEN_ICON, icon_size = 64 } }

-- Recipe -------------------------------------------------------------------
local recipe = {
  type = "recipe",
  name = "lgc-combinator",
  enabled = false,
  energy_required = 0.5,
  ingredients = {
    { type = "item", name = "constant-combinator", amount = 1 },
    { type = "item", name = "electronic-circuit", amount = 2 },
  },
  results = { { type = "item", name = "lgc-combinator", amount = 1 } },
}

data:extend({ combinator, item, recipe })

-- Unlock alongside the Circuit Network technology --------------------------
local tech = data.raw.technology["circuit-network"]
if tech then
  tech.effects = tech.effects or {}
  table.insert(tech.effects, { type = "unlock-recipe", recipe = "lgc-combinator" })
end
