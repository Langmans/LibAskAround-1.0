-- LibAskAround-1.0: lets an addon ask other addons a question. Each of them is behind an adapter, a plain
-- table with a key, a name and a function per question it can answer. A list of adapters knows who is there,
-- takes the first answer, and calls them so that one that breaks costs only its own answer. The player can
-- choose one from the list, for which it makes the options.

local MAJOR, MINOR = "LibAskAround-1.0", 3
---@type LibAskAround
local lib = LibStub:NewLibrary(MAJOR, MINOR)
if not lib then return end

---The choice for whoever is there first, and for nobody.
lib.AUTO, lib.NONE = "auto", "none"

-- The functions of every list, in one table that stays when a newer copy of the library loads: the lists
-- that are there then get its functions too.
---@type LibAskAroundList
lib.functions = lib.functions or {}
lib.functions.__index = lib.functions
local List = lib.functions

---@param adapter LibAskAroundAdapter
---@param question string
---@param message string
local function ToErrorHandler(adapter, question, message)
    geterrorhandler()(("%s: %s, %s: %s"):format(MAJOR, adapter.name, question, message))
end

---A list of adapters.
---@param options LibAskAroundOptions?
---@return LibAskAroundList
function lib:New(options)
    options = options or {}
    return setmetatable({
        list = {},
        broken = {},
        onError = options.onError or ToErrorHandler,
        getChoice = options.getChoice,
        setChoice = options.setChoice,
        fallback = options.fallback,
    }, List) --[[@as LibAskAroundList]]
end

---Adds an adapter after those that were there, or in the place of the one with its key.
---@param adapter LibAskAroundAdapter
function List:Add(adapter)
    if not adapter.key or not adapter.name then error(MAJOR .. ": an adapter needs a key and a name", 0) end
    local place = #self.list + 1
    for i, other in ipairs(self.list) do
        if other.key == adapter.key then place = i end
    end
    self.list[place] = adapter
end

---What a pcall gave. An error is told once per question: some questions are asked on every update.
---@param self LibAskAroundList
---@param adapter LibAskAroundAdapter
---@param question string
---@param ok boolean
---@param ... LibAskAroundValue what the function gave, or the error
---@return boolean ok
---@return LibAskAroundValue ...
local function Checked(self, adapter, question, ok, ...)
    if ok then
        return true, ... --[[@as LibAskAroundValue]]
    end
    local what = adapter.key .. " " .. question
    if not self.broken[what] then
        self.broken[what] = true
        self.onError(adapter, question, tostring((...)))
    end
    return false
end

---Asks one adapter a question. Its function gets what `Get` gives first, when it has that.
---@param adapter LibAskAroundAdapter
---@param question string
---@param ... LibAskAroundValue
---@return boolean ok false when its addon is not there, it does not know the question, or it broke
---@return LibAskAroundValue ... its answer
function List:Call(adapter, question, ...)
    local Answer = (adapter --[[@as table<string, function>]])[question]
    if not Answer then return false end
    if not adapter.Get then return Checked(self, adapter, question, pcall(Answer, ...)) end
    local ok, source = Checked(self, adapter, "Get", pcall(adapter.Get))
    if not ok or not source then return false end
    return Checked(self, adapter, question, pcall(Answer, source, ...))
end

---Whether the adapter's addon is there and can be asked now: what its IsUsable says, else whether its Get
---gives something. One with neither always can.
---@param adapter LibAskAroundAdapter
---@return boolean
function List:IsUsable(adapter)
    if adapter.IsUsable then
        local _, isUsable = self:Call(adapter, "IsUsable")
        return isUsable and true or false
    end
    if not adapter.Get then return true end
    local _, source = Checked(self, adapter, "Get", pcall(adapter.Get))
    return source and true or false
end

---The first answer that is not nil, up to three values. The player's choice does not count here.
---@param question string
---@param ... LibAskAroundValue
---@return LibAskAroundValue
---@return LibAskAroundValue
---@return LibAskAroundValue
function List:First(question, ...)
    for _, adapter in ipairs(self.list) do
        if not adapter.IsUsable or self:IsUsable(adapter) then
            local _, answer, second, third = self:Call(adapter, question, ...)
            if answer ~= nil then return answer, second, third end
        end
    end
    return nil, nil, nil
end

---@param key string?
---@return LibAskAroundAdapter?
function List:Find(key)
    for _, adapter in ipairs(self.list) do
        if adapter.key == key then return adapter end
    end
    return nil
end

---The player's choice: a key, automatic or none. Without one, or when the chosen addon is gone, the list's
---fallback, which is automatic unless the addon gave another.
---@return string
function List:Choice()
    local saved = self.getChoice and self.getChoice()
    local chosen = self:Find(saved)
    if saved and (saved == lib.AUTO or saved == lib.NONE or chosen and self:IsUsable(chosen)) then return saved end
    return self.fallback or lib.AUTO
end

---The adapter that counts now: the one of the choice, or with automatic the first that can be used.
---@return LibAskAroundAdapter?
function List:Current()
    local choice = self:Choice()
    for _, adapter in ipairs(self.list) do
        if (choice == lib.AUTO or adapter.key == choice) and self:IsUsable(adapter) then return adapter end
    end
    return nil
end

---What a dropdown says of an adapter that cannot be used now; nil for one that can, and for one to leave out.
---@param self LibAskAroundList
---@param adapter LibAskAroundAdapter
---@param missing string?
---@return string?
local function MissingReason(self, adapter, missing)
    if self:IsUsable(adapter) then return nil end
    if adapter.WhyMissing then return adapter.WhyMissing() end
    return missing
end

---A dropdown for AceConfig to choose one: automatic and none first when they have a text, then who can be
---used now, and in grey at the end who the player could get. A dropdown cannot disable one entry, so a click
---on a grey one is ignored.
---@param option LibAskAroundDropdown
---@return table
function List:Dropdown(option)
    return {
        type = "select",
        name = option.name,
        desc = option.desc,
        order = option.order,
        width = option.width,
        values = function()
            ---@type table<string, string>
            local values = { [lib.AUTO] = option.auto, [lib.NONE] = option.none }
            for _, adapter in ipairs(self.list) do
                local reason = MissingReason(self, adapter, option.missing)
                if reason then
                    values[adapter.key] = "|cff808080" .. adapter.name .. " " .. reason .. "|r"
                elseif self:IsUsable(adapter) then
                    values[adapter.key] = adapter.name
                end
            end
            return values
        end,
        sorting = function()
            ---@type string[]
            local keys = {}
            if option.auto then keys[1] = lib.AUTO end
            if option.none then keys[#keys + 1] = lib.NONE end
            for _, adapter in ipairs(self.list) do
                if self:IsUsable(adapter) then keys[#keys + 1] = adapter.key end
            end
            for _, adapter in ipairs(self.list) do
                if MissingReason(self, adapter, option.missing) then keys[#keys + 1] = adapter.key end
            end
            return keys
        end,
        get = function()
            if option.auto or option.none and self:Choice() == lib.NONE then return self:Choice() end
            local current = self:Current()
            return current and current.key
        end,
        ---@param _ table AceConfig's info
        ---@param key string
        set = function(_, key)
            local chosen = self:Find(key)
            if chosen and not self:IsUsable(chosen) then return end
            self.setChoice(key)
            if option.onChange then option.onChange() end
        end,
    }
end

---A checkbox for AceConfig for one adapter: grey, with what to install, while its addon is not there.
---@param adapter LibAskAroundAdapter
---@param option LibAskAroundToggle
---@return table
function List:Toggle(adapter, option)
    local isUsable = self:IsUsable(adapter)
    return {
        type = "toggle",
        name = (isUsable or not option.missing) and adapter.name or adapter.name .. " " .. option.missing,
        desc = not isUsable and option.desc or nil,
        order = option.order,
        width = option.width,
        disabled = not isUsable,
        get = function()
            return isUsable and option.isOn()
        end,
        ---@param _ table AceConfig's info
        ---@param value boolean
        set = function(_, value)
            option.setOn(value)
        end,
    }
end
