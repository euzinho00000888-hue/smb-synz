-- Opções do Remaster (física, vidas, tela)
OptionsScene = Object:extend()

local GRAVITY_STEPS = { 0.4, 0.6, 0.8, 1.0, 1.2, 1.5 }
local SPEED_STEPS   = { 0.7, 0.85, 1.0, 1.2, 1.4, 1.7 }

local function stepIndex(steps, value)
    local best, bd = 1, math.huge
    for i, v in ipairs(steps) do
        local d = math.abs(v - value)
        if d < bd then best, bd = i, d end
    end
    return best
end

OptionsScene.items = {
    {
        label = 'GRAVIDADE',
        text = function() return string.format('%.1fX', Settings.get('gravity')) end,
        change = function(dir)
            local i = stepIndex(GRAVITY_STEPS, Settings.get('gravity'))
            i = math.max(1, math.min(#GRAVITY_STEPS, i + dir))
            Settings.set('gravity', GRAVITY_STEPS[i])
        end,
    },
    {
        label = 'VELOCIDADE',
        text = function() return string.format('%.2fX', Settings.get('speed')) end,
        change = function(dir)
            local i = stepIndex(SPEED_STEPS, Settings.get('speed'))
            i = math.max(1, math.min(#SPEED_STEPS, i + dir))
            Settings.set('speed', SPEED_STEPS[i])
        end,
    },
    {
        label = 'VIDAS INFINITAS',
        text = function() return Settings.get('infiniteLives') and 'SIM' or 'NAO' end,
        change = function() Settings.set('infiniteLives', not Settings.get('infiniteLives')) end,
    },
    {
        label = 'MOSTRAR FPS',
        text = function() return Settings.get('showFps') and 'SIM' or 'NAO' end,
        change = function() Settings.set('showFps', not Settings.get('showFps')) end,
    },
    {
        label = 'TELA CHEIA',
        text = function() return love.window.getFullscreen() and 'SIM' or 'NAO' end,
        change = function() Screen.toggleFullscreen() end,
    },
    {
        label = 'CONTROLES DE TOQUE',
        text = function()
            local v = Settings.get('touchControls') or 'auto'
            return v == 'on' and 'SEMPRE' or (v == 'off' and 'NUNCA' or 'AUTO')
        end,
        change = function(dir)
            local order = { 'auto', 'on', 'off' }
            local cur = Settings.get('touchControls') or 'auto'
            local i = 1
            for k, v in ipairs(order) do if v == cur then i = k end end
            i = (i - 1 + (dir or 1)) % 3 + 1
            Settings.set('touchControls', order[i])
            Touch.init()
        end,
    },
    {
        label = 'RESTAURAR PADRAO',
        text = function() return '' end,
        change = function()
            for _, k in ipairs({ 'gravity', 'speed', 'infiniteLives', 'showFps' }) do
                Settings.data[k] = Settings.defaults[k]
            end
            Settings.save()
            UI.toast('Opcoes restauradas')
        end,
    },
}

local ROW_Y, ROW_H = 62, 44

function OptionsScene:new()
    self.sel = 1
end

function OptionsScene:update(dt)
    UI.updateBackground(dt)
    if Touch.enabled then return end
    local mx, my = Screen.mouse()
    for i = 1, #OptionsScene.items do
        if UI.inside(mx, my, 150, ROW_Y + (i - 1) * ROW_H, 500, ROW_H - 4) then self.sel = i end
    end
end

function OptionsScene:draw()
    UI.drawBackground()
    UI.center('OPCOES', 18, 16, UI.colors.white)
    UI.drawButtons(self:getButtons())
    UI.panel(140, ROW_Y - 10, 520, #OptionsScene.items * ROW_H + 14)
    for i, item in ipairs(OptionsScene.items) do
        local y = ROW_Y + (i - 1) * ROW_H
        UI.button(150, y, 500, ROW_H - 4, '', false, i == self.sel)
        local color = (i == self.sel) and UI.colors.dark or UI.colors.white
        love.graphics.setFont(UI.font(10))
        love.graphics.setColor(color[1], color[2], color[3], 1)
        love.graphics.print(item.label, 166, y + 15)
        local value = item.text()
        if value ~= '' then value = '< ' .. value .. ' >' end
        love.graphics.print(value, 634 - love.graphics.getFont():getWidth(value), y + 15)
        love.graphics.setColor(1, 1, 1, 1)
    end
    UI.center('MUDANCAS DE FISICA VALEM NA PROXIMA FASE', ROW_Y + #OptionsScene.items * ROW_H + 18, 10, UI.colors.gray)
end

function OptionsScene:getButtons()
    return { UI.backButton(function() self:leave() end) }
end

function OptionsScene:leave()
    Settings.applyGameplay()
    gotoScene('SynzMenuScene')
end

function OptionsScene:keypressed(key)
    local n = #OptionsScene.items
    if key == 'escape' then
        self:leave()
    elseif key == 'up' or key == 'w' then
        self.sel = (self.sel - 2) % n + 1
    elseif key == 'down' or key == 's' then
        self.sel = self.sel % n + 1
    elseif key == 'left' or key == 'a' then
        OptionsScene.items[self.sel].change(-1)
    elseif key == 'right' or key == 'd' or key == 'return' or key == 'space' then
        OptionsScene.items[self.sel].change(1)
    end
end

function OptionsScene:mousepressed(x, y, button)
    if button ~= 1 then return end
    if UI.pressButtons(self:getButtons(), x, y) then return end
    for i, item in ipairs(OptionsScene.items) do
        if UI.inside(x, y, 150, ROW_Y + (i - 1) * ROW_H, 500, ROW_H - 4) then
            self.sel = i
            -- metade esquerda diminui, metade direita aumenta
            item.change((x < 400) and -1 or 1)
            return
        end
    end
end
