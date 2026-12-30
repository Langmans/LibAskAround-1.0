-- The list of adapters (LibAskAround-1.0.lua): who is there, who answers, what the player chose, and
-- the options for that.

describe("LibAskAround", function()
    local client, lib

    before_each(function()
        client = NewClient()
        lib = client.lib
    end)

    ---An adapter for an addon that knows the prices in `prices`; not installed without them.
    local function shop(key, prices)
        return {
            key = key,
            name = key:upper(),
            Get = function()
                return prices
            end,
            Price = function(source, item, count)
                return source[item] and source[item] * (count or 1)
            end,
        }
    end

    local function Break()
        error("changed in an update", 0)
    end

    describe("asking", function()
        it("gives the first answer, in the order they were added", function()
            local shops = lib:New()
            shops:Add(shop("gone", nil))
            shops:Add({ key = "mute", name = "Without the question" })
            shops:Add(shop("a", { fish = 10 }))
            shops:Add(shop("b", { fish = 20, meat = 30 }))
            assert.equal(10, (shops:First("Price", "fish")))
            assert.equal(60, (shops:First("Price", "meat", 2)))
            assert.is_nil((shops:First("Price", "bread")))
            assert.same({}, client.errors)
        end)

        it("takes false for an answer, and gives up to three values", function()
            local list = lib:New()
            list:Add({
                key = "a",
                name = "A",
                Ask = function(want)
                    if want == "false" then return false end
                    return 1, nil, 3
                end,
            })
            assert.is_false((list:First("Ask", "false")))
            assert.same({ 1, nil, 3 }, { list:First("Ask") })
        end)

        it("one adapter tells an answer of nothing from no answer", function()
            local list = lib:New()
            local a, gone = shop("a", {}), shop("gone", nil)
            assert.same({ true, nil }, { list:Call(a, "Price", "fish") })
            assert.same({ false }, { list:Call(gone, "Price", "fish") })
            assert.same({ false }, { list:Call(a, "Unknown") })
        end)

        it("works without an API to hand over", function()
            local list = lib:New()
            list:Add({
                key = "a",
                name = "A",
                Double = function(n)
                    return n * 2
                end,
            })
            assert.equal(8, (list:First("Double", 4)))
        end)

        it("asks a table with a Get of its own, once that is set to false", function()
            local list = lib:New()
            local theirs = {
                key = "a",
                name = "A",
                Get = Break,
                Price = function(item)
                    return item == "fish" and 10 or nil
                end,
            }
            local adapter = setmetatable({ Get = false }, { __index = theirs })
            list:Add(adapter)
            assert.is_true(list:IsUsable(adapter))
            assert.equal(10, (list:First("Price", "fish")))
            assert.same({}, client.errors)
        end)

        it("leaves out who is there but cannot be used now", function()
            local list, a = lib:New(), shop("a", { fish = 10 })
            local ready = false
            function a.IsUsable()
                return ready
            end
            list:Add(a)
            assert.is_nil((list:First("Price", "fish")))
            ready = true
            assert.equal(10, (list:First("Price", "fish")))
        end)
    end)

    describe("an adapter that breaks", function()
        it("costs its own answer, and is told of once per question", function()
            local told = {}
            local shops = lib:New({
                onError = function(adapter, question, message)
                    told[#told + 1] = adapter.key .. " " .. question .. " " .. message
                end,
            })
            local broken = shop("broken", {})
            broken.Price = Break
            shops:Add(broken)
            shops:Add(shop("b", { fish = 20 }))
            for _ = 1, 3 do
                assert.equal(20, (shops:First("Price", "fish")))
            end
            assert.same({ "broken Price changed in an update" }, told)
            assert.same({}, client.errors)
        end)

        it("goes to the game's error handler without an onError", function()
            local shops = lib:New()
            shops:Add({ key = "broken", name = "Broken", Price = Break })
            assert.is_nil((shops:First("Price", "fish")))
            assert.same({ "LibAskAround-1.0: Broken, Price: changed in an update" }, client.errors)
        end)

        it("is not usable when already its presence breaks", function()
            local list = lib:New()
            local noApi = { key = "a", name = "A", Get = Break, Price = Break }
            local noSay = { key = "b", name = "B", IsUsable = Break }
            assert.is_false(list:IsUsable(noApi))
            assert.is_false(list:IsUsable(noSay))
            assert.same({ false }, { list:Call(noApi, "Price") })
            assert.equal(2, #client.errors)
        end)
    end)

    describe("the list", function()
        it("finds one by its key, and a second with the key takes its place", function()
            local shops = lib:New()
            shops:Add(shop("a", { fish = 1 }))
            shops:Add(shop("b", { fish = 2 }))
            local other = shop("a", { fish = 3 })
            shops:Add(other)
            assert.equal(other, shops:Find("a"))
            assert.is_nil(shops:Find("c"))
            assert.is_nil(shops:Find(nil))
            assert.equal(2, #shops.list)
            assert.equal(3, (shops:First("Price", "fish")))
        end)

        it("says who can be used", function()
            local shops = lib:New()
            assert.is_true(shops:IsUsable(shop("a", {})))
            assert.is_false(shops:IsUsable(shop("gone", nil)))
            assert.is_true(shops:IsUsable({ key = "always", name = "Always" }))
        end)

        it("without a key or a name raises an error", function()
            local shops = lib:New()
            assert.has_error(function()
                shops:Add({ name = "A" })
            end, "LibAskAround-1.0: an adapter needs a key and a name")
            assert.has_error(function()
                shops:Add({ key = "a" })
            end, "LibAskAround-1.0: an adapter needs a key and a name")
        end)
    end)

    describe("the player's choice", function()
        local saved, shops

        before_each(function()
            saved = {}
            shops = lib:New({
                getChoice = function()
                    return saved.shop
                end,
                setChoice = function(key)
                    saved.shop = key
                end,
            })
            shops:Add(shop("gone", nil))
            shops:Add(shop("a", {}))
            shops:Add(shop("b", {}))
        end)

        it("is the first that can be used until there is one", function()
            assert.equal("auto", shops:Choice())
            assert.equal("a", shops:Current().key)
            assert.equal("auto", lib:New():Choice())
            assert.is_nil(lib:New():Current())
        end)

        it("counts, unless that addon is gone", function()
            saved.shop = "b"
            assert.equal("b", shops:Choice())
            assert.equal("b", shops:Current().key)
            saved.shop = "gone"
            assert.equal("auto", shops:Choice())
            assert.equal("a", shops:Current().key)
        end)

        it("can be none", function()
            saved.shop = lib.NONE
            assert.equal("none", shops:Choice())
            assert.is_nil(shops:Current())
        end)

        describe("with a fallback", function()
            ---A list with the shops of above, that falls back on `key`.
            local function falling(key)
                local list = lib:New({
                    fallback = key,
                    getChoice = function()
                        return saved.shop
                    end,
                    setChoice = function(chosen)
                        saved.shop = chosen
                    end,
                })
                for _, adapter in ipairs(shops.list) do
                    list:Add(adapter)
                end
                return list
            end

            it("of nobody, takes no other addon for one that is gone", function()
                local list = falling(lib.NONE)
                assert.equal("none", list:Choice())
                assert.is_nil(list:Current())
                saved.shop = "gone"
                assert.equal("none", list:Choice())
                assert.is_nil(list:Current())
                saved.shop = "b"
                assert.equal("b", list:Current().key)
            end)

            it("still knows automatic when the player chose that", function()
                local list = falling(lib.NONE)
                saved.shop = lib.AUTO
                assert.equal("auto", list:Choice())
                assert.equal("a", list:Current().key)
            end)

            it("of one addon, takes that, or nobody when it is gone too", function()
                saved.shop = "gone"
                assert.equal("b", falling("b"):Current().key)
                assert.is_nil(falling("gone"):Current())
            end)

            it("shows it in the dropdown, also without automatic", function()
                local option = falling(lib.NONE):Dropdown({ name = "Shop", order = 1, none = "Our own" })
                assert.same({ "none", "a", "b" }, option.sorting())
                assert.equal("none", option.get())
                option.set(nil, "b")
                assert.equal("b", option.get())
                option.set(nil, "none")
                assert.equal("none", option.get())
            end)
        end)

        it("is a dropdown, with who is missing in grey at the end", function()
            local changes = 0
            local silent, own = shop("silent", nil), shop("own", nil)
            function own.WhyMissing()
                return "(level 60)"
            end
            function silent.WhyMissing()
                return nil
            end
            shops:Add(silent)
            shops:Add(own)
            local option = shops:Dropdown({
                name = "Shop",
                desc = "Who to ask",
                order = 3,
                auto = "Automatic",
                none = "Nobody",
                missing = "(not installed)",
                onChange = function()
                    changes = changes + 1
                end,
            })
            assert.equal("select", option.type)
            assert.same({ "Shop", "Who to ask", 3 }, { option.name, option.desc, option.order })
            assert.same({
                auto = "Automatic",
                none = "Nobody",
                a = "A",
                b = "B",
                gone = "|cff808080GONE (not installed)|r",
                own = "|cff808080OWN (level 60)|r",
            }, option.values())
            assert.same({ "auto", "none", "a", "b", "gone", "own" }, option.sorting())
            assert.equal("auto", option.get())
            option.set(nil, "b")
            assert.equal("b", option.get())
            option.set(nil, "gone")
            assert.equal("b", saved.shop)
            assert.equal(1, changes)
            option.set(nil, "none")
            assert.equal("none", option.get())
        end)

        it("without automatic shows who counts now, and leaves the missing out", function()
            local option = shops:Dropdown({ name = "Shop", order = 1 })
            assert.same({ a = "A", b = "B" }, option.values())
            assert.same({ "a", "b" }, option.sorting())
            assert.equal("a", option.get())
            option.set(nil, "b")
            assert.equal("b", option.get())
            saved.shop = "none"
            assert.is_nil(option.get())
        end)
    end)

    it("makes a checkbox for one, grey while its addon is missing", function()
        local shops, on = lib:New(), true
        local function toggle(adapter)
            return shops:Toggle(adapter, {
                order = 2,
                missing = "(not installed)",
                desc = "Install it",
                isOn = function()
                    return on
                end,
                setOn = function(value)
                    on = value
                end,
            })
        end
        local there, gone = toggle(shop("a", {})), toggle(shop("gone", nil))
        assert.same({ "toggle", "A", 2, false }, { there.type, there.name, there.order, there.disabled })
        assert.is_nil(there.desc)
        assert.is_true(there.get())
        there.set(nil, false)
        assert.is_false(there.get())
        on = true
        assert.same({ "GONE (not installed)", "Install it", true }, { gone.name, gone.desc, gone.disabled })
        assert.is_false(gone.get())
    end)

    it("gives the lists of an older copy the newer functions", function()
        local shops = lib:New()
        shops:Add(shop("a", { fish = 1 }))
        LibStub.minors["LibAskAround-1.0"] = 0
        local before = shops.First
        LoadLibrary()
        assert.equal(lib, LibStub("LibAskAround-1.0"))
        assert.are_not.equal(before, shops.First)
        assert.equal(1, (shops:First("Price", "fish")))
        LoadLibrary()
        assert.equal(lib, LibStub("LibAskAround-1.0"))
    end)
end)
