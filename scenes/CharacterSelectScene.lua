-- Seleção e importação de personagens (formato Mari0: pasta/zip com config.json + animations*.png)
CharacterSelectScene = Object:extend()

local LIST_X, LIST_Y, LIST_W = 24, 96, 270
local ROWS, ROW_H = 8, 30

function CharacterSelectScene:new(selectId)
    self.t = 0
    self.scroll = 0
    self.sel = 1
    self.colorSet = Settings.get('colorSet') or 1
    for i, c in ipairs(Characters.list) do
        if c.id == (selectId or Settings.get('character')) then self.sel = i end
    end
    self:clampScroll()
    self.message = nil
end

function CharacterSelectScene:current()
    return Characters.list[self.sel]
end

function CharacterSelectScene:clampScroll()
    if self.sel <= self.scroll then self.scroll = self.sel - 1 end
    if self.sel > self.scroll + ROWS then self.scroll = self.sel - ROWS end
    if self.scroll < 0 then self.scroll = 0 end
end

function CharacterSelectScene:getButtons()
    local list = { UI.backButton(function() gotoScene('SynzMenuScene') end) }
    list[#list + 1] = { x = LIST_X, y = 352, w = LIST_W, h = 44, label = 'IMPORTAR PERSONAGEM',
        fn = function() gotoScene('ImportScene') end }
    local row = UI.row(312, 408, 464, 44, 10, {
        { label = '< COR', fn = function() self:keypressed('left') end },
        { label = 'COR >', fn = function() self:keypressed('right') end },
        { label = 'USAR',  fn = function() self:apply() end },
    })
    for _, b in ipairs(row) do list[#list + 1] = b end
    return list
end

function CharacterSelectScene:update(dt)
    self.t = self.t + dt
    UI.updateBackground(dt)
end

local function classicQuad(id, h)
    local c = MapInstance:getPlayerCoord(id)
    return love.graphics.newQuad(1 + c.x * 16, 9 + c.y * 16, 16, h, PLAYER_TILESHEET_IMG:getDimensions())
end

function CharacterSelectScene:drawPreview(ch)
    local px, py, pw, ph = 312, 96, 464, 300
    UI.panel(px, py, pw, ph)
    local ground = py + ph - 50
    love.graphics.setColor(0.2, 0.35, 0.8, 0.5)
    love.graphics.rectangle('fill', px + 8, ground, pw - 16, 3)
    love.graphics.setColor(1, 1, 1, 1)

    if ch.classic then
        self.classicSmall = self.classicSmall or classicQuad(0, 16)
        self.classicBig = self.classicBig or classicQuad(25, 32)
        love.graphics.draw(PLAYER_TILESHEET_IMG, self.classicSmall, px + 110, ground - 64, 0, 4, 4)
        love.graphics.draw(PLAYER_TILESHEET_IMG, self.classicBig, px + 260, ground - 128, 0, 4, 4)
        UI.text('SPRITES ORIGINAIS DO JOGO', px, py + 16, 10, UI.colors.white, 'center', pw)
        return
    end

    UI.text(string.upper(ch.name), px, py + 14, 12, UI.colors.accent, 'center', pw)

    local cs = self.colorSet
    local flip = (math.floor(self.t / 1.6) % 2 == 1)
    local walk = 2 + (math.floor(self.t * 9) % 3)
    local xs = { px + 70, px + 150, px + 235, px + 320, px + 400 }
    -- pequeno parado, pequeno andando, grande parado, grande andando, grande fogo pulando
    Characters.drawPreview(ch, 'small', 1, xs[1], ground, 4, flip, cs)
    Characters.drawPreview(ch, 'small', walk, xs[2], ground, 4, flip, cs)
    Characters.drawPreview(ch, 'big', 1, xs[3], ground, 4, flip, cs)
    Characters.drawPreview(ch, 'big', walk, xs[4], ground, 4, flip, cs)
    Characters.drawPreview(ch, 'big', 6, xs[5], ground - 20 - math.abs(math.sin(self.t * 3)) * 40, 4, flip, 'fire')

    local labels = { 'PEQUENO', 'ANDANDO', 'GRANDE', 'ANDANDO', 'FOGO' }
    for i, l in ipairs(labels) do
        UI.text(l, xs[i] - 40, ground + 12, 10, UI.colors.gray, 'center', 80)
    end

    local count = Characters.colorCount(ch)
    UI.text('CORES (A/D): ' .. cs .. '/' .. count, px, py + ph - 24, 10, UI.colors.white, 'center', pw)
end

function CharacterSelectScene:draw()
    UI.drawBackground()
    UI.center('PERSONAGENS', 22, 16, UI.colors.white)
    UI.center('TOQUE PARA VER  TOQUE DE NOVO PARA USAR', 54, 10, UI.colors.white)

    UI.panel(LIST_X - 8, LIST_Y - 8, LIST_W + 16, ROWS * ROW_H + 12)
    for i = 1, ROWS do
        local idx = self.scroll + i
        local ch = Characters.list[idx]
        if ch then
            local y = LIST_Y + (i - 1) * ROW_H
            local inUse = (ch.id == Settings.get('character'))
            UI.button(LIST_X, y, LIST_W, ROW_H - 2, '', false, idx == self.sel)
            local color = (idx == self.sel) and UI.colors.dark or UI.colors.white
            love.graphics.setFont(UI.font(10))
            love.graphics.setColor(color[1], color[2], color[3], 1)
            local label = (inUse and '* ' or '  ') .. string.upper(ch.name)
            if #label > 24 then label = label:sub(1, 23) .. '.' end
            love.graphics.print(label, LIST_X + 8, y + 8)
            love.graphics.setColor(1, 1, 1, 1)
        end
    end

    local ch = self:current()
    if ch then self:drawPreview(ch) end

    UI.drawButtons(self:getButtons())
    UI.center('OU ARRASTE UM ZIP/PASTA PARA A JANELA (PC)', 458, 10, UI.colors.white)

    if self.message then
        UI.center(self.message.text, 462, 10, self.message.color)
    end
end

function CharacterSelectScene:apply()
    local ch = self:current()
    if not ch then return end
    Settings.data.character = ch.id
    Settings.data.colorSet = math.min(self.colorSet, Characters.colorCount(ch))
    Settings.save()
    UI.toast('Personagem: ' .. ch.name)
end

function CharacterSelectScene:keypressed(key)
    local n = #Characters.list
    if key == 'escape' then
        gotoScene('SynzMenuScene')
    elseif key == 'up' or key == 'w' then
        self.sel = (self.sel - 2) % n + 1
        self.colorSet = 1
        self:clampScroll()
    elseif key == 'down' or key == 's' then
        self.sel = self.sel % n + 1
        self.colorSet = 1
        self:clampScroll()
    elseif key == 'left' or key == 'a' then
        local ch = self:current()
        local c = Characters.colorCount(ch)
        self.colorSet = (self.colorSet - 2) % c + 1
    elseif key == 'right' or key == 'd' then
        local ch = self:current()
        local c = Characters.colorCount(ch)
        self.colorSet = self.colorSet % c + 1
    elseif key == 'return' or key == 'space' or key == 'kpenter' then
        self:apply()
    elseif key == 'f' then
        love.filesystem.createDirectory('characters')
        local ok = love.system.openURL('file://' .. love.filesystem.getSaveDirectory() .. '/characters')
        if not ok then
            UI.toast('Pasta: ' .. love.filesystem.getSaveDirectory() .. '/characters', 5)
        end
    end
end

function CharacterSelectScene:importPath(path)
    local ok, msg = Characters.importFrom(path)
    if ok then
        UI.toast('Importado: ' .. msg, 3, UI.colors.green)
        for i, c in ipairs(Characters.list) do
            if c.id == msg then self.sel = i end
        end
        self.colorSet = 1
        self:clampScroll()
    else
        UI.toast('Falha ao importar: ' .. tostring(msg), 4, UI.colors.red)
    end
end

function CharacterSelectScene:filedropped(file)
    self:importPath(file:getFilename())
end

function CharacterSelectScene:directorydropped(path)
    self:importPath(path)
end

function CharacterSelectScene:wheelmoved(dx, dy)
    self.scroll = math.max(0, math.min(math.max(0, #Characters.list - ROWS), self.scroll - dy))
end

function CharacterSelectScene:rowAt(x, y)
    for i = 1, ROWS do
        local idx = self.scroll + i
        if Characters.list[idx] and UI.inside(x, y, LIST_X, LIST_Y + (i - 1) * ROW_H, LIST_W, ROW_H - 2) then
            return idx
        end
    end
end

function CharacterSelectScene:mousepressed(x, y, button)
    if button ~= 1 then return end
    if UI.pressButtons(self:getButtons(), x, y) then return end
    if UI.inside(x, y, LIST_X, LIST_Y, LIST_W, ROWS * ROW_H) then
        self.drag = { y = y, s0 = self.scroll, moved = false, idx = self:rowAt(x, y) }
    end
end

function CharacterSelectScene:mousemoved(x, y)
    local d = self.drag
    if not d then return end
    if math.abs(y - d.y) > 10 then d.moved = true end
    if d.moved then
        local maxS = math.max(0, #Characters.list - ROWS)
        self.scroll = math.max(0, math.min(maxS, d.s0 - math.floor((y - d.y) / ROW_H + 0.5)))
    end
end

function CharacterSelectScene:mousereleased(x, y, button)
    local d = self.drag
    self.drag = nil
    if not d or d.moved or not d.idx then return end
    if self.sel == d.idx then
        self:apply()
    else
        self.sel = d.idx
        self.colorSet = 1
    end
end
