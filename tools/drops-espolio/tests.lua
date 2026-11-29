-- Exercita eventos extras da tela depois do build (fora do jogo).
local function walk(f, out, depth)
    if depth > 8 then return end
    for _, c in ipairs(f.children or {}) do
        out[#out + 1] = c
        walk(c, out, depth + 1)
    end
end

function runExtra(page)
    local list = {}
    walk(page, list, 0)
    local errs = 0
    for _, f in ipairs(list) do
        local s = f.scripts or {}
        local function try(fn, ...)
            if not fn then return end
            local ok, e = pcall(fn, ...)
            if not ok then errs = errs + 1; print("EVENT ERR: " .. tostring(e)) end
        end
        if f.kind == "EditBox" and s.OnTextChanged then
            f.text = "adaga"
            try(s.OnTextChanged, f)
            f.text = ""
            try(s.OnTextChanged, f)
        end
        if s.OnMouseWheel then try(s.OnMouseWheel, f, 1); try(s.OnMouseWheel, f, -1) end
        if s.OnEnter then try(s.OnEnter, f) end
        if s.OnLeave then try(s.OnLeave, f) end
        if s.OnShow_hook then try(s.OnShow_hook, f) end
    end
    return errs
end
