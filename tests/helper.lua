-- Loaded once by busted before the spec files (see .busted), from the repository root: the test client.

---Runs the library's file, as an addon that embeds it does.
function LoadLibrary()
    assert(loadfile("LibAskAround-1.0.lua"))("LibAskAround-1.0", {})
end

---A fresh client with the library loaded; `client.errors` is what reached the game's error handler.
---@return table
function NewClient()
    local client = { errors = {} }
    LibStub = nil
    dofile("Libs/LibStub/LibStub.lua")
    geterrorhandler = function()
        return function(message)
            client.errors[#client.errors + 1] = message
        end
    end
    LoadLibrary()
    client.lib = LibStub("LibAskAround-1.0")
    return client
end
