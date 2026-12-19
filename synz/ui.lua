-- Utilidades de interface (texto, botões, avisos) usadas pelas telas do Remaster
UI = {}

UI.colors = {
    sky    = { 0.36, 0.58, 0.99 },
    dark   = { 0.07, 0.07, 0.12 },
    panel  = { 0.05, 0.05, 0.10, 0.88 },
    line   = { 1, 1, 1, 0.9 },
    accent = { 0.99, 0.80, 0.20 },
    red    = { 0.90, 0.20, 0.10 },
    green  = { 0.30, 0.85, 0.35 },
    gray   = { 0.65, 0.65, 0.70 },
    white  = { 1, 1, 1 },
}

UI.toasts = {}

function UI.font(size)
    if size >= 25 then return NORMAL_FONT end
    if size >= 16 then return NORMAL_FONT_16 end
    if size >= 12 then return NORMAL_FONT_12 end
    return NORMAL_FONT_10
end

local function setColor(c, a)
    love.graphics.setColor(c[1], c[2], c[3], a or c[4] or 1)
end
UI.setColor = setColor

function UI.inside(mx, my, x, y, w, h)
    return mx >= x and mx <= x + w and my >= y and my <= y + h
end

-- texto com sombra; align: 'left' | 'center' | 'right' (dentro de width)
function UI.text(str, x, y, size, color, align, width)
    local f = UI.font(size or 10)
    love.graphics.setFont(f)
    color = color or UI.colors.white
    local ax = x
    if align and width then
        local w = f:getWidth(str)
        if align == 'center' then ax = x + (width - w) / 2
        elseif align == 'right' then ax = x + width - w end
    end
    love.graphics.setColor(0, 0, 0, 0.8)
    love.graphics.print(str, math.floor(ax + 2), math.floor(y + 2))
    setColor(color)
    love.graphics.print(str, math.floor(ax), math.floor(y))
    love.graphics.setColor(1, 1, 1, 1)
end

function UI.center(str, y, size, color)
    UI.text(str, 0, y, size, color, 'center', SCREEN_WIDTH)
end

function UI.panel(x, y, w, h, border)
    setColor(UI.colors.panel)
    love.graphics.rectangle('fill', x, y, w, h)
    setColor(border or UI.colors.line)
    love.graphics.setLineWidth(2)
    love.graphics.rectangle('line', x + 1, y + 1, w - 2, h - 2)
    love.graphics.setLineWidth(1)
    love.graphics.setColor(1, 1, 1, 1)
end

function UI.button(x, y, w, h, label, hover, active)
    if active then
        love.graphics.setColor(0.99, 0.80, 0.20, 0.95)
    elseif hover then
        love.graphics.setColor(0.25, 0.35, 0.75, 0.95)
    else
        love.graphics.setColor(0.10, 0.12, 0.25, 0.92)
    end
    love.graphics.rectangle('fill', x, y, w, h)
    love.graphics.setColor(1, 1, 1, 0.9)
    love.graphics.rectangle('line', x + 0.5, y + 0.5, w - 1, h - 1)
    local col = active and UI.colors.dark or UI.colors.white
    local f = UI.font(10)
    love.graphics.setFont(f)
    local tw = f:getWidth(label)
    local ty = y + (h - f:getHeight()) / 2
    setColor(col)
    love.graphics.print(label, math.floor(x + (w - tw) / 2), math.floor(ty))
    love.graphics.setColor(1, 1, 1, 1)
end

-- Lista de botoes de toque: { x, y, w, h, label, fn, active (bool|function), disabled (bool|function) }
local function val(v) if type(v) == 'function' then return v() end return v end

function UI.drawButtons(list)
    for _, b in ipairs(list) do
        if not val(b.hidden) then
            UI.button(b.x, b.y, b.w, b.h, b.label, false, val(b.active))
        end
    end
end

function UI.pressButtons(list, x, y)
    for i = #list, 1, -1 do
        local b = list[i]
        if not val(b.hidden) and not val(b.disabled) and UI.inside(x, y, b.x, b.y, b.w, b.h) then
            b.fn()
            return true
        end
    end
    return false
end

function UI.backButton(fn)
    return { x = 8, y = 8, w = 104, h = 36, label = '< VOLTAR', fn = fn }
end

-- divide uma faixa horizontal em n botoes iguais
function UI.row(x, y, w, h, gap, defs)
    local n = #defs
    local bw = (w - gap * (n - 1)) / n
    local out = {}
    for i, d in ipairs(defs) do
        d.x, d.y, d.w, d.h = x + (i - 1) * (bw + gap), y, bw, h
        out[i] = d
    end
    return out
end

---------------------------------------------------------------------------
-- Avisos temporários
---------------------------------------------------------------------------
function UI.toast(msg, seconds, color)
    table.insert(UI.toasts, { msg = msg, t = seconds or 2.5, color = color or UI.colors.accent })
    if #UI.toasts > 4 then table.remove(UI.toasts, 1) end
end

function UI.updateToasts(dt)
    for i = #UI.toasts, 1, -1 do
        UI.toasts[i].t = UI.toasts[i].t - dt
        if UI.toasts[i].t <= 0 then table.remove(UI.toasts, i) end
    end
end

function UI.drawToasts()
    local y = SCREEN_HEIGHT - 28
    for i = #UI.toasts, 1, -1 do
        local t = UI.toasts[i]
        local f = UI.font(10)
        local w = f:getWidth(t.msg) + 24
        local x = (SCREEN_WIDTH - w) / 2
        love.graphics.setColor(0, 0, 0, math.min(0.85, t.t))
        love.graphics.rectangle('fill', x, y, w, 24)
        love.graphics.setFont(f)
        love.graphics.setColor(t.color[1], t.color[2], t.color[3], math.min(1, t.t))
        love.graphics.print(t.msg, math.floor(x + 12), math.floor(y + 7))
        y = y - 28
    end
    love.graphics.setColor(1, 1, 1, 1)
end

---------------------------------------------------------------------------
-- Fundo animado simples (usado no menu e telas de seleção)
---------------------------------------------------------------------------
UI.bgTime = 0
function UI.updateBackground(dt)
    UI.bgTime = UI.bgTime + dt
end

function UI.drawBackground()
    love.graphics.clear(0.36, 0.58, 0.99, 1)
    -- nuvens
    love.graphics.setColor(1, 1, 1, 0.95)
    for i = 0, 4 do
        local x = ((i * 190 - UI.bgTime * 18) % (SCREEN_WIDTH + 160)) - 80
        local y = 50 + (i * 53) % 150
        love.graphics.rectangle('fill', x, y, 90, 22, 11, 11)
        love.graphics.rectangle('fill', x + 18, y - 14, 50, 22, 11, 11)
    end
    -- chão com tiles do jogo
    local tileImg = BLOCK_TILESHEET_IMG
    if tileImg then
        UI._ground = UI._ground or love.graphics.newQuad(1, 1 + 8 * 17, 16, 16, tileImg:getDimensions())
        love.graphics.setColor(1, 1, 1, 1)
        for row = 0, 1 do
            for x = 0, 24 do
                love.graphics.draw(tileImg, UI._ground, x * 32, SCREEN_HEIGHT - 64 + row * 32, 0, 2, 2)
            end
        end
    end
    love.graphics.setColor(1, 1, 1, 1)
end
