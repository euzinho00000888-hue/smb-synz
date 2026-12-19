-- Seleção de fase da campanha original (mundos 1-8, fases 1-4)
WorldSelectScene = Object:extend()

local CELL_W, CELL_H = 100, 40
local GRID_X, GRID_Y = 170, 70

function WorldSelectScene:new()
    self.world = 1
    self.level = 1
end

function WorldSelectScene:cellRect(w, l)
    return GRID_X + (l - 1) * (CELL_W + 8), GRID_Y + (w - 1) * (CELL_H + 5), CELL_W, CELL_H
end

function WorldSelectScene:getButtons()
    return { UI.backButton(function() gotoScene('SynzMenuScene') end) }
end

function WorldSelectScene:update(dt)
    UI.updateBackground(dt)
    if Touch.enabled then return end
    local mx, my = Screen.mouse()
    for w = 1, 8 do
        for l = 1, 4 do
            local x, y, cw, ch = self:cellRect(w, l)
            if UI.inside(mx, my, x, y, cw, ch) then
                self.world, self.level = w, l
            end
        end
    end
end

function WorldSelectScene:draw()
    UI.drawBackground()
    UI.center('ESCOLHA A FASE', 18, 16, UI.colors.white)
    UI.center('TOQUE NA FASE PARA JOGAR', 46, 10, UI.colors.white)
    UI.drawButtons(self:getButtons())
    for w = 1, 8 do
        for l = 1, 4 do
            local x, y, cw, ch = self:cellRect(w, l)
            UI.button(x, y, cw, ch, w .. '-' .. l, false, (w == self.world and l == self.level))
        end
    end
end

function WorldSelectScene:keypressed(key)
    if key == 'escape' then
        gotoScene('SynzMenuScene')
    elseif key == 'left' or key == 'a' then
        self.level = (self.level - 2) % 4 + 1
    elseif key == 'right' or key == 'd' then
        self.level = self.level % 4 + 1
    elseif key == 'up' or key == 'w' then
        self.world = (self.world - 2) % 8 + 1
    elseif key == 'down' or key == 's' then
        self.world = self.world % 8 + 1
    elseif key == 'return' or key == 'space' or key == 'kpenter' then
        gotoScene('GameScene', self.world, self.level)
    end
end

function WorldSelectScene:mousepressed(x, y, button)
    if button ~= 1 then return end
    if UI.pressButtons(self:getButtons(), x, y) then return end
    for w = 1, 8 do
        for l = 1, 4 do
            local bx, by, bw, bh = self:cellRect(w, l)
            if UI.inside(x, y, bx, by, bw, bh) then
                gotoScene('GameScene', w, l)
                return
            end
        end
    end
end
