# LibAskAround-1.0

[![CI](https://github.com/Langmans/LibAskAround-1.0/actions/workflows/ci.yml/badge.svg)](https://github.com/Langmans/LibAskAround-1.0/actions/workflows/ci.yml)
![Coverage](https://img.shields.io/badge/coverage-100%25-brightgreen)
![WoW: Forever](https://img.shields.io/badge/WoW-Forever%20%2816001%29-c79c6e)
![WoW: Classic Era](https://img.shields.io/badge/WoW-Classic%20Era%20%2811509%29-c79c6e)
[![License: MIT](https://img.shields.io/badge/license-MIT-yellow)](https://github.com/Langmans/LibAskAround-1.0/blob/main/LICENSE)

What does this cost on the auction house? Auctionator may know, or ItemDB, or neither is installed. This library lets
your addon **ask the other addons around**: the first that knows the answer counts, and one that breaks after an update
costs only its own answer.

> [!NOTE]
> **Inspiration:** Spoilsight, Lightsworn, SlotSeeker and RecipeHound. Each had its own list of addons to ask, with its
> own checks.

## Using it

Each addon you ask is behind an *adapter*: a plain table with a key, a name, and a function per question. You choose the
questions.

```lua
local prices = LibStub("LibAskAround-1.0"):New()

prices:Add({
    key = "auctionator",
    name = "Auctionator",
    -- Its API, which your functions get first. Nil: not installed.
    Get = function()
        return Auctionator and Auctionator.API and Auctionator.API.v1
    end,
    AuctionPrice = function(api, itemID)
        return api.GetAuctionPriceByItemID("MyAddon", itemID)
    end,
})
prices:Add({
    key = "itemdb",
    name = "ItemDB",
    Get = function()
        return (LibStub("LibItemDB-1.0", true))
    end,
    AuctionPrice = function(itemDB, itemID)
        return itemDB:GetPrice(itemID)
    end,
})

local copper = prices:First("AuctionPrice", 2589)
```

### An adapter

| Field | Is |
|---|---|
| `key` | short, and kept in saved settings. A second adapter with the same key takes the place of the first |
| `name` | for the player |
| `Get()` | optional: the addon's API, or nil when it is not there. Every other function but `WhyMissing` gets it as its first argument |
| `IsUsable()` | optional: whether it can be asked now. Without it, whether `Get` gives something |
| `WhyMissing()` | optional: what the dropdown says while it cannot be used, such as "(level 60)"; nil leaves it out |
| anything else | your questions. `nil` is "I do not know"; `false` is an answer |

### Adapters from other addons

May other addons add their own to your list? Their table can have a `Get` or an `IsUsable` that means something else.
Set those yourself, over their table and not in it; `Get = false` says there is none:

```lua
list:Add(setmetatable({
    Get = false,
    IsUsable = function() return theirs.IsAvailable() end,
}, { __index = theirs }))
```

### The list

| Call | Does |
|---|---|
| `list:Add(adapter)` | adds one. The order you add them in is the order they are asked in |
| `list:First(question, ...)` | the first answer that is not nil, up to three values |
| `list:Call(adapter, question, ...)` | asks one: `true` and its answer, or `false` when it is not there, does not know the question, or broke |
| `list:IsUsable(adapter)` | whether it can be asked now |
| `list:Find(key)`, `list.list` | one, and all of them in order: to merge the answers of several |

Every call into another addon goes through `pcall`. An error goes to the game's error handler, or to your `onError`,
once per question, so a question asked on every update does not flood anything.

### Letting the player choose

```lua
local styles = LibStub("LibAskAround-1.0"):New({
    getChoice = function() return db.profile.style end,
    setChoice = function(key) db.profile.style = key end,
    onError = function(adapter, question, message) MyAddon:Log(adapter.name, question, message) end,
})

local style = styles:Current() -- the chosen one, else the first there is
```

`Current` is nil when the player chose nobody. When the chosen addon is gone, the first there is counts, until it is
back. `First` does not look at the choice.

Has your addon an answer of its own, for when no other addon is chosen? Give `New` a `fallback`: what counts while the
player chose nothing, or the chosen addon is gone. With `fallback = "none"` that is nobody, so `Current` is nil and your
own answer goes; no other addon is taken instead. It can be an adapter's key too.

For AceConfig:

- `list:Dropdown({ name, order, desc, width, auto, none, missing, onChange })` chooses one. `auto` and `none` are the
  texts for the first there is and for nobody; leave one out and it is not in the list. `missing` is what to say of an
  addon that is not there, such as "(not installed)": those are in grey at the end. Without it they are left out.
- `list:Toggle(adapter, { order, width, isOn, setOn, missing, desc })` is a checkbox for one, for when several may be
  asked. It is grey while its addon is not there; `desc` is then its tooltip.

The library has no texts of its own, so it needs no translations.

## Embedding

In `.pkgmeta`:

```yaml
externals:
  Libs/LibAskAround-1.0:
    url: https://github.com/Langmans/LibAskAround-1.0.git
    tag: 3
```

and include `Libs\LibAskAround-1.0\lib.xml` after LibStub. The `.toc` also lets it
load on its own, from the AddOns folder.

## Versions

The major version is in the name: a change that breaks the API becomes
`LibAskAround-2.0`. Within it, `MINOR` (in `LibAskAround-1.0.lua`) goes up by one
with every new feature, and a release's tag is the MINOR it ships; CI fails on
another.

## Development

busted and luacov on Lua 5.1, StyLua, WoW Lua LS, all through
`lua tests/check.lua` (`tests\setup-lua.ps1` builds the tools on Windows). Line
and type coverage are held at 100%.

## License

MIT, see [LICENSE](https://github.com/Langmans/LibAskAround-1.0/blob/main/LICENSE).
