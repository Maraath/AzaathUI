-- Resolve a geometria dos objetos criados pelo stub e devolve uma lista de desenhos.
local LRANK = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4, HIGHLIGHT = 5 }

function DumpLayout(root)
    local memo = {}
    local function rectOf(o)
        if not o then return { x0 = 0, y0 = 0, w = 1920, h = 1080 } end
        if memo[o] then return memo[o] end
        memo[o] = { x0 = 0, y0 = 0, w = 0, h = 0 }
        local w, h = o.w or 0, o.h or 0
        if o.kind == "FontString" then
            if o.sizedW then w = o.w
            elseif o.text then w = o:GetStringWidth() end
            h = (o.size or 12) * 1.32
        end
        local r
        if o.allPoints and o.parent then
            local pr = rectOf(o.parent)
            r = { x0 = pr.x0, y0 = pr.y0, w = pr.w, h = pr.h }
        else
            local pts = o.points or {}
            local function anchor(pt)
                local rel = pt.rel or o.parent
                local rr = rectOf(rel)
                local p = pt.relPoint or pt.point or "TOPLEFT"
                local px, py
                if p == "TOPLEFT" then px, py = rr.x0, rr.y0
                elseif p == "TOPRIGHT" then px, py = rr.x0 + rr.w, rr.y0
                elseif p == "BOTTOMLEFT" then px, py = rr.x0, rr.y0 + rr.h
                elseif p == "BOTTOMRIGHT" then px, py = rr.x0 + rr.w, rr.y0 + rr.h
                elseif p == "CENTER" then px, py = rr.x0 + rr.w / 2, rr.y0 + rr.h / 2
                elseif p == "LEFT" then px, py = rr.x0, rr.y0 + rr.h / 2
                elseif p == "RIGHT" then px, py = rr.x0 + rr.w, rr.y0 + rr.h / 2
                elseif p == "TOP" then px, py = rr.x0 + rr.w / 2, rr.y0
                elseif p == "BOTTOM" then px, py = rr.x0 + rr.w / 2, rr.y0 + rr.h
                else px, py = rr.x0, rr.y0 end
                return { x = px + (pt.x or 0), y = py - (pt.y or 0) }
            end
            if #pts >= 2 then
                local a, b = anchor(pts[1]), anchor(pts[2])
                r = { x0 = math.min(a.x, b.x), y0 = math.min(a.y, b.y),
                      w = math.abs(b.x - a.x), h = math.abs(b.y - a.y) }
            elseif #pts == 1 then
                local a = anchor(pts[1])
                local p = pts[1].point
                if p == "TOPLEFT" then r = { x0 = a.x, y0 = a.y }
                elseif p == "TOPRIGHT" then r = { x0 = a.x - w, y0 = a.y }
                elseif p == "BOTTOMLEFT" then r = { x0 = a.x, y0 = a.y - h }
                elseif p == "BOTTOMRIGHT" then r = { x0 = a.x - w, y0 = a.y - h }
                elseif p == "CENTER" then r = { x0 = a.x - w / 2, y0 = a.y - h / 2 }
                elseif p == "LEFT" then r = { x0 = a.x, y0 = a.y - h / 2 }
                elseif p == "RIGHT" then r = { x0 = a.x - w, y0 = a.y - h / 2 }
                elseif p == "TOP" then r = { x0 = a.x - w / 2, y0 = a.y }
                elseif p == "BOTTOM" then r = { x0 = a.x - w / 2, y0 = a.y - h }
                else r = { x0 = a.x, y0 = a.y } end
                r.w, r.h = w, h
            else
                local pr = rectOf(o.parent)
                r = { x0 = pr.x0, y0 = pr.y0, w = w, h = h }
            end
        end
        memo[o] = r
        return r
    end

    local out = {}
    -- aplica a escala de um ancestral com SetScale (o card do ItemCard usa 1.34)
    local function scaleFactor(o)
        local s = 1
        local p = o
        while p do s = s * (p.scale or 1); p = p.parent end
        return s
    end
    local function scaled(o, r)
        local s, root = 1, nil
        local p = o
        while p do
            local k = p.scale or 1
            if k ~= 1 then s = s * k; root = p end
            p = p.parent
        end
        if not root or s == 1 then return r.x0, r.y0, r.w, r.h end
        local rr = rectOf(root)
        return rr.x0 + (r.x0 - rr.x0) * s, rr.y0 + (r.y0 - rr.y0) * s, r.w * s, r.h * s
    end
    local function visible(o)
        local x = o
        while x do
            if x.shown == false then return false end
            x = x.parent
        end
        return true
    end
    local function addTex(t)
        if not visible(t) then return end
        local r = rectOf(t)
        if r.w <= 0 or r.h <= 0 then return end
        local qx, qy, qw, qh = scaled(t, r)
        out[#out + 1] = {
            kind = "tex", x = qx, y = qy, w = qw, h = qh,
            layer = LRANK[t.layer] or 3, sub = t.sub or 0,
            texture = t.texture, solid = t.solid, uv = t.uv,
            color = t.vertex or { 1, 1, 1, 1 }, grad = t.grad,
        }
    end
    local function addFs(fs)
        if not visible(fs) then return end
        if not fs.text or fs.text == "" then return end
        local r = rectOf(fs)
        local qx, qy, qw, qh = scaled(fs, r)
        out[#out + 1] = {
            kind = "text", x = qx, y = qy, w = qw, h = qh,
            layer = LRANK[fs.layer] or 3, sub = fs.sub or 0,
            text = fs.text, font = fs.font, size = (fs.size or 12) * scaleFactor(fs),
            color = fs.textColor or { 1, 1, 1, 1 }, justify = fs.justify or "LEFT",
            sizedW = fs.sizedW or false,
        }
    end
    local function walk(f, depth)
        if depth > 8 then return end
        local ts = {}
        for _, t in ipairs(f.texList or {}) do ts[#ts + 1] = t end
        table.sort(ts, function(a, b)
            local la, lb = LRANK[a.layer] or 3, LRANK[b.layer] or 3
            if la ~= lb then return la < lb end
            return (a.sub or 0) < (b.sub or 0)
        end)
        for _, t in ipairs(ts) do addTex(t) end
        for _, fs in ipairs(f.fsList or {}) do addFs(fs) end
        for _, c in ipairs(f.children or {}) do walk(c, depth + 1) end
    end
    walk(root, 0)
    return out
end
