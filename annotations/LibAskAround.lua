---@meta
-- Editor-only types for the library. Not listed in the .toc, not in releases.

---What a question gets or an answer holds; who asks knows which.
---@alias LibAskAroundValue boolean|number|string|table|function|nil

---Another addon or library, with a function per question it can answer, under a name of your own.
---@class LibAskAroundAdapter
---@field key string kept in saved settings
---@field name string for the player
---@field Get? false|fun(): table? its API, handed to every other function but WhyMissing first; nil when it is not there. False: not one, for a table with a Get of its own
---@field IsUsable? fun(source: table?): boolean? whether it can be asked now
---@field WhyMissing? fun(): string? what a dropdown says while it cannot be used, nil to leave it out

---@class LibAskAroundOptions
---@field onError? fun(adapter: LibAskAroundAdapter, question: string, message: string) one broke, told once per question; the game's error handler without it
---@field getChoice? fun(): string? the key the player chose
---@field setChoice? fun(key: string) needed for Dropdown
---@field fallback? string what counts without a choice or when the chosen one is gone: NONE or a key; automatic without it

---@class LibAskAroundDropdown
---@field name string
---@field desc? string
---@field order number
---@field width? number|string
---@field auto? string the text for automatic; without it the dropdown shows who counts now
---@field none? string the text for nobody
---@field missing? string what to say of one that is not there; without it those are left out
---@field onChange? fun()

---@class LibAskAroundToggle
---@field order number
---@field width? number|string
---@field missing? string what to put after its name while it is not there
---@field desc? string the tooltip while it is not there
---@field isOn fun(): boolean
---@field setOn fun(on: boolean)

---@class LibAskAroundList
---@field __index table
---@field list LibAskAroundAdapter[] in the order they were added
---@field broken table<string, true> the questions that broke, by key and question
---@field onError fun(adapter: LibAskAroundAdapter, question: string, message: string)
---@field getChoice? fun(): string?
---@field setChoice fun(key: string)
---@field fallback? string
---@field Add fun(self: LibAskAroundList, adapter: LibAskAroundAdapter)
---@field Call fun(self: LibAskAroundList, adapter: LibAskAroundAdapter, question: string, ...: LibAskAroundValue): boolean, ...LibAskAroundValue
---@field IsUsable fun(self: LibAskAroundList, adapter: LibAskAroundAdapter): boolean
---@field First fun(self: LibAskAroundList, question: string, ...: LibAskAroundValue): LibAskAroundValue, LibAskAroundValue, LibAskAroundValue
---@field Find fun(self: LibAskAroundList, key: string?): LibAskAroundAdapter?
---@field Choice fun(self: LibAskAroundList): string
---@field Current fun(self: LibAskAroundList): LibAskAroundAdapter?
---@field Dropdown fun(self: LibAskAroundList, option: LibAskAroundDropdown): table
---@field Toggle fun(self: LibAskAroundList, adapter: LibAskAroundAdapter, option: LibAskAroundToggle): table

---@class LibAskAround
---@field AUTO string
---@field NONE string
---@field functions LibAskAroundList
---@field New fun(self: LibAskAround, options: LibAskAroundOptions?): LibAskAroundList
