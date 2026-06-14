-- Logistic Group Circuit Combinator
--
-- For every "lgc-combinator" placed in the world we look at the circuit
-- network wired into it, take every item signal whose value is > 0, and write
-- those (item -> value) pairs as the filters of the combinator's logistic
-- section. Because that section belongs to a named logistic group, the values
-- propagate to every requester/buffer chest (etc.) that uses the same group.
--
-- The combinator's own signal output is kept OFF so it never echoes its own
-- signals back onto the network it reads (which would create a feedback loop).

local ENTITY_NAME = "lgc-combinator"
local DEFAULT_INTERVAL = 30

----------------------------------------------------------------------------
-- registry helpers
----------------------------------------------------------------------------

local function register(entity)
  if entity and entity.valid and entity.name == ENTITY_NAME then
    storage.combinators[entity.unit_number] = entity
  end
end

local function unregister(unit_number)
  if unit_number then
    storage.combinators[unit_number] = nil
  end
end

local function rescan()
  storage.combinators = {}
  for _, surface in pairs(game.surfaces) do
    for _, entity in pairs(surface.find_entities_filtered({ name = ENTITY_NAME })) do
      storage.combinators[entity.unit_number] = entity
    end
  end
end

----------------------------------------------------------------------------
-- core update
----------------------------------------------------------------------------

-- Merge the item signals from both wire colours into { key -> {name, quality, count} }.
local function read_item_signals(behavior)
  local merged = {}
  local wires = { defines.wire_connector_id.circuit_red, defines.wire_connector_id.circuit_green }
  for _, wire in pairs(wires) do
    local network = behavior.get_circuit_network(wire)
    if network and network.signals then
      for _, entry in pairs(network.signals) do
        local signal = entry.signal
        -- logistic requests only make sense for items
        if (signal.type or "item") == "item" then
          local quality = signal.quality or "normal"
          local key = signal.name .. "/" .. quality
          local existing = merged[key]
          if existing then
            existing.count = existing.count + entry.count
          else
            merged[key] = { name = signal.name, quality = quality, count = entry.count }
          end
        end
      end
    end
  end
  return merged
end

local function build_filters(merged)
  local filters = {}
  for _, item in pairs(merged) do
    if item.count > 0 then
      filters[#filters + 1] = {
        value = { type = "item", name = item.name, quality = item.quality, comparator = "=" },
        min = item.count,
      }
    end
  end
  return filters
end

-- Find the first logistic section that the player assigned to a group.
local function find_group_section(behavior)
  for i = 1, behavior.sections_count do
    local section = behavior.get_section(i)
    if section and section.is_manual and section.group ~= "" then
      return section
    end
  end
  return nil
end

local function update_combinator(entity)
  local behavior = entity.get_or_create_control_behavior()
  if not behavior then return end

  local section = find_group_section(behavior)
  if not section then return end -- no group assigned yet: nothing to drive

  section.filters = build_filters(read_item_signals(behavior))
  if section.multiplier ~= 1 then section.multiplier = 1 end

  -- Keep the combinator's signal output OFF. It still reads the wires and its
  -- (active) section still defines the shared logistic-group template, but it
  -- never emits its own signals back onto the network it is reading -- so there
  -- is no feedback loop, regardless of red/green wiring.
  if behavior.enabled then behavior.enabled = false end
end

local function on_interval()
  for unit_number, entity in pairs(storage.combinators) do
    if entity.valid then
      update_combinator(entity)
    else
      storage.combinators[unit_number] = nil
    end
  end
end

----------------------------------------------------------------------------
-- nth-tick (re)registration, honouring the runtime setting
----------------------------------------------------------------------------

local function current_interval()
  local setting = settings.global["lgc-update-interval"]
  return (setting and setting.value) or DEFAULT_INTERVAL
end

local function register_interval()
  script.on_nth_tick(nil) -- clear any previous registration
  script.on_nth_tick(current_interval(), on_interval)
end

----------------------------------------------------------------------------
-- events
----------------------------------------------------------------------------

local build_events = {
  defines.events.on_built_entity,
  defines.events.on_robot_built_entity,
  defines.events.on_space_platform_built_entity,
  defines.events.script_raised_built,
  defines.events.script_raised_revive,
}

local remove_events = {
  defines.events.on_player_mined_entity,
  defines.events.on_robot_mined_entity,
  defines.events.on_space_platform_mined_entity,
  defines.events.on_entity_died,
  defines.events.script_raised_destroy,
}

local filter = { { filter = "name", name = ENTITY_NAME } }

-- Some events (e.g. on_space_platform_*) only exist when Space Age is active,
-- so guard against nil defines before registering.
for _, event in pairs(build_events) do
  if event then
    script.on_event(event, function(e)
      register(e.entity)
    end, filter)
  end
end

for _, event in pairs(remove_events) do
  if event then
    script.on_event(event, function(e)
      if e.entity then unregister(e.entity.unit_number) end
    end, filter)
  end
end

-- cloning (e.g. blueprint/space platform) carries no name filter on destination
script.on_event(defines.events.on_entity_cloned, function(e)
  register(e.destination)
end)

script.on_event(defines.events.on_runtime_mod_setting_changed, function(e)
  if e.setting == "lgc-update-interval" then
    register_interval()
  end
end)

script.on_init(function()
  storage.combinators = {}
  rescan()
  register_interval()
end)

script.on_configuration_changed(function()
  storage.combinators = storage.combinators or {}
  rescan()
  register_interval()
end)

script.on_load(function()
  register_interval()
end)
