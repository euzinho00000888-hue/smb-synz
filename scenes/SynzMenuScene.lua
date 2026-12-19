-- Menu principal do Super Mario Bros SYNZ'Z Remaster
SynzMenuScene = Object:extend()

SynzMenuScene.items = {
    { label = 'JOGAR',          go = function() gotoScene('WorldSelectScene') end },
    { label = 'MAPAS CUSTOM',   go = function() gotoScene('MapListScene') end },
    { label = 'CRIAR MAPA',     go = function() gotoScene('EditorScene', nil) end },
    { label = 'PERSONAGENS',    go = function() gotoScene('CharacterSelectScene') end },
    { label = 'OPCOES',         go = function() gotoScene('OptionsScene') end },
    { label = 'SAIR',           go = function() love.event.quit() end },
}

local ITEM_W, ITEM_H, ITEM_Y, ITEM_GAP = 300, 36, 144, 42

function SynzMenuScene:new()
    love.audio.stop()
    love.graphics.setBackgroundColor(BACKGROUND_COLOR_BLUE)
    self.sel = 1
    self.t = 0
end

function SynzMenuScene:itemRect(i)
    return (SCREEN_WIDTH - ITEM_W) / 2, ITEM_Y + (i - 1) * ITEM_GAP, ITEM_W, ITEM_H
end

function SynzMenuScene:update(dt)
    self.t = self.t + dt
    UI.updateBackground(dt)
    local mx, my = Screen.mouse()
    for i = 1, #SynzMenuScene.items do
        local x, y, w, h = self:itemRect(i)
        if UI.inside(mx, my, x, y, w, h) then self.sel = i end
    end
end

function SynzMenuScene:draw()
    UI.drawBackground()

    -- título
    local bob = math.sin(self.t * 2) * 3
    UI.center('SUPER MARIO BROS', 28 + bob, 25, UI.colors.white)
    UI.center("SYNZ'Z REMASTER", 66 + bob, 25, UI.colors.accent)
    UI.center('LOVE2D EDITION', 108, 10, UI.colors.white)

    for i, item in ipairs(SynzMenuScene.items) do
        local x, y, w, h = self:itemRect(i)
        UI.button(x, y, w, h, item.label, false, i == self.sel)
    end

    -- personagem selecionado passeando no chão
    local ch = Characters.current()
    if ch then
        local px = ((self.t * 70) % (SCREEN_WIDTH + 120)) - 60
        local frame = 2 + (math.floor(self.t * 10) % 3)
        Characters.drawPreview(ch, 'big', frame, px, SCREEN_HEIGHT - 64, 2, false, Settings.get('colorSet') or 1)
    end

    if not Touch.enabled then
        UI.text('F11 TELA CHEIA   F12 PRINT   M MUDO', 0, SCREEN_HEIGHT - 20, 10, UI.colors.white, 'center', SCREEN_WIDTH)
    end
end

function SynzMenuScene:activate(i)
    local item = SynzMenuScene.items[i]
    if item then item.go() end
end

function SynzMenuScene:keypressed(key)
    local n = #SynzMenuScene.items
    if key == 'up' or key == 'w' then
        self.sel = (self.sel - 2) % n + 1
    elseif key == 'down' or key == 's' then
        self.sel = self.sel % n + 1
    elseif key == 'return' or key == 'space' or key == 'kpenter' then
        self:activate(self.sel)
    end
end

function SynzMenuScene:mousepressed(x, y, button)
    if button ~= 1 then return end
    for i = 1, #SynzMenuScene.items do
        local bx, by, bw, bh = self:itemRect(i)
        if UI.inside(x, y, bx, by, bw, bh) then
            self.sel = i
            self:activate(i)
            return
        end
    end
end
