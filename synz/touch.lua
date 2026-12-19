-- Controles de toque para celular (multi-touch).
-- Injeta teclas virtuais no boipushy (input) e em love.keyboard.isDown.
Touch = { enabled = false, active = {}, virtual = {}, buttons = {} }

local realIsDown = love.keyboard.isDown
love.keyboard.isDown = function(...)
    for i = 1, select('#', ...) do
        local k = select(i, ...)
        if type(k) == 'string' and Touch.virtual[k] then return true end
    end
    return realIsDown(...)
end

local function inGame()
    return GameScene and CurrentScene and CurrentScene.is and CurrentScene:is(GameScene)
end

function Touch.isMobileOS()
    local os = love.system.getOS()
    return os == 'Android' or os == 'iOS'
end

-- setting: 'auto' (celular liga sozinho / PC liga no primeiro toque), 'on', 'off'
function Touch.init()
    local setting = Settings.get('touchControls') or 'auto'
    Touch.setting = setting
    if setting == 'on' then Touch.enabled = true
    elseif setting == 'off' then Touch.enabled = false
    else Touch.enabled = Touch.isMobileOS() end
end

-- botoes em coordenadas da janela (pixels)
function Touch.layout()
    local sx, sy, w, h = Screen.safe()
    local r = math.max(28, math.min(h * 0.11, w * 0.07))
    local m = r * 0.6
    local right, bottom = sx + w, sy + h
    local paused = CurrentScene and CurrentScene.paused
    local b = {}
    if paused then
        local cx, cy = right - m - r * 1.6, sy + h * 0.5
        b[#b + 1] = {id = 'up',   x = cx, y = cy - r * 1.7, r = r * 1.1, keys = {'up'}, kind = 'up'}
        b[#b + 1] = {id = 'down', x = cx, y = cy + r * 1.7, r = r * 1.1, keys = {'down'}, kind = 'down'}
        b[#b + 1] = {id = 'ok',   x = cx - r * 3.2, y = cy, r = r * 1.1, keys = {'return'}, label = 'OK'}
    else
        local x0, y0 = sx + m + r * 1.2, bottom - m - r * 1.2
        b[#b + 1] = {id = 'left',  x = x0, y = y0, r = r, keys = {'left'}, kind = 'left'}
        b[#b + 1] = {id = 'right', x = x0 + r * 2.5, y = y0, r = r, keys = {'right'}, kind = 'right'}
        b[#b + 1] = {id = 'duck',  x = x0 + r * 1.25, y = y0 - r * 2.1, r = r * 0.9, keys = {'down'}, kind = 'down'}
        b[#b + 1] = {id = 'jump',  x = right - m - r * 1.4, y = bottom - m - r * 1.4, r = r * 1.3, keys = {'space'}, label = 'A'}
        b[#b + 1] = {id = 'run',   x = right - m - r * 4.3, y = bottom - m - r * 1.0, r = r, keys = {'lshift', 'q'}, label = 'B'}
    end
    b[#b + 1] = {id = 'pause', x = right - m - r * 0.6, y = sy + m + r * 0.6, r = r * 0.6, keys = {'escape'}, kind = 'pause'}
    Touch.buttons = b
    return b
end

local function hit(x, y)
    local best, bd
    for _, b in ipairs(Touch.buttons) do
        local dx, dy = x - b.x, y - b.y
        local d = math.sqrt(dx * dx + dy * dy)
        if d <= b.r * 1.3 and (not bd or d < bd) then best, bd = b, d end
    end
    return best
end

-- recalcula o conjunto de teclas virtuais segundo os toques ativos
function Touch.refresh()
    local want = {}
    if inGame() then
        Touch.layout()
        for _, t in pairs(Touch.active) do
            local b = hit(t.x, t.y)
            t.button = b
            if b then for _, k in ipairs(b.keys) do want[k] = true end end
        end
    end
    -- toque generico (cenas sem mouse, ex.: Game Over): vira ENTER
    if not inGame() and CurrentScene and not CurrentScene.mousepressed then
        if next(Touch.active) then want['return'] = true end
    end
    for k in pairs(want) do
        if not Touch.virtual[k] then
            Touch.virtual[k] = true
            if input then input:keypressed(k) end
        end
    end
    for k in pairs(Touch.virtual) do
        if not want[k] then
            Touch.virtual[k] = nil
            if input then input:keyreleased(k) end
        end
    end
end

function Touch.pressed(id, x, y)
    if not Touch.enabled and Touch.setting == 'auto' then Touch.enabled = true end -- primeiro toque ativa
    Touch.active[id] = {x = x, y = y}
    Touch.refresh()
end

function Touch.moved(id, x, y)
    if Touch.active[id] then
        Touch.active[id].x, Touch.active[id].y = x, y
        Touch.refresh()
    end
end

function Touch.released(id)
    Touch.active[id] = nil
    Touch.refresh()
end

-- se a cena mudar, solta tudo que estava preso
function Touch.update()
    if not Touch.enabled then return end
    local key = inGame() and (CurrentScene.paused and 'p' or 'g') or 'o'
    if key ~= Touch.mode then
        Touch.mode = key
        Touch.refresh()
    end
end

local function drawIcon(kind, x, y, s)
    if kind == 'left' or kind == 'right' then
        local d = kind == 'left' and -1 or 1
        love.graphics.polygon('fill', x + d * s, y, x - d * s * 0.6, y - s * 0.9, x - d * s * 0.6, y + s * 0.9)
    elseif kind == 'up' or kind == 'down' then
        local d = kind == 'up' and -1 or 1
        love.graphics.polygon('fill', x, y + d * s, x - s * 0.9, y - d * s * 0.6, x + s * 0.9, y - d * s * 0.6)
    elseif kind == 'pause' then
        love.graphics.rectangle('fill', x - s * 0.6, y - s * 0.7, s * 0.4, s * 1.4)
        love.graphics.rectangle('fill', x + s * 0.2, y - s * 0.7, s * 0.4, s * 1.4)
    end
end

function Touch.draw()
    if not Touch.enabled or not inGame() then return end
    local pressedKeys = Touch.virtual
    for _, b in ipairs(Touch.layout()) do
        local down = pressedKeys[b.keys[1]]
        love.graphics.setColor(1, 1, 1, down and 0.55 or 0.25)
        love.graphics.circle('fill', b.x, b.y, b.r)
        love.graphics.setColor(1, 1, 1, down and 0.9 or 0.6)
        love.graphics.setLineWidth(2)
        love.graphics.circle('line', b.x, b.y, b.r)
        love.graphics.setColor(1, 1, 1, 0.9)
        if b.kind then
            drawIcon(b.kind, b.x, b.y, b.r * 0.45)
        elseif b.label then
            local f = NORMAL_FONT_16 or love.graphics.getFont()
            love.graphics.setFont(f)
            love.graphics.printf(b.label, b.x - b.r, b.y - f:getHeight() / 2, b.r * 2, 'center')
        end
    end
    love.graphics.setColor(1, 1, 1, 1)
end
