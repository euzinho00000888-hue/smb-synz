-- Lista de mapas customizados: jogar, editar, criar, gerar aleatório e apagar
MapListScene = Object:extend()

local ROWS = 8
local ROW_H = 30
local LIST_X, LIST_Y, LIST_W = 120, 100, 560

function MapListScene:new()
    self.sel = 1
    self.scroll = 0
    self.theme = 1
    self.confirmDelete = nil
    self:refresh()
end

function MapListScene:refresh()
    self.maps = {}
    for _, name in ipairs(MapIO.list()) do
        local info = { name = name, w = '?', theme = 1 }
        local raw = love.filesystem.read(MapIO.dirOf(name) .. '/meta.json')
        if raw then
            local ok, meta = pcall(JSON.decode, raw)
            if ok and type(meta) == 'table' then
                info.w = meta.w or '?'
                info.theme = meta.theme or 1
            end
        end
        table.insert(self.maps, info)
    end
    if self.sel > #self.maps then self.sel = math.max(1, #self.maps) end
end

function MapListScene:selected()
    return self.maps[self.sel]
end

function MapListScene:uniqueName(prefix)
    local n = 1
    while MapIO.exists(prefix .. n) do n = n + 1 end
    return prefix .. n
end

function MapListScene:getButtons()
    local list = { UI.backButton(function() gotoScene('SynzMenuScene') end) }
    local row = UI.row(24, 362, 752, 42, 6, {
        { label = 'JOGAR',     fn = function() self:keypressed('return') end },
        { label = 'EDITAR',    fn = function() self:keypressed('e') end },
        { label = 'NOVO',      fn = function() self:keypressed('n') end },
        { label = 'ALEATORIO', fn = function() self:keypressed('g') end },
        { label = 'TEMA',      fn = function() self:keypressed('t') end },
        { label = self.confirmDelete and 'CONFIRMA?' or 'APAGAR',
          active = function() return self.confirmDelete ~= nil end,
          fn = function() self:keypressed('delete') end },
    })
    for _, b in ipairs(row) do list[#list + 1] = b end
    return list
end

function MapListScene:update(dt)
    UI.updateBackground(dt)
    if Touch.enabled then return end
    local mx, my = Screen.mouse()
    for i = 1, ROWS do
        local idx = self.scroll + i
        if self.maps[idx] and UI.inside(mx, my, LIST_X, LIST_Y + (i - 1) * ROW_H, LIST_W, ROW_H - 2) then
            if idx ~= self.sel then self.confirmDelete = nil end
            self.sel = idx
        end
    end
end

function MapListScene:draw()
    UI.drawBackground()
    UI.center('MAPAS CUSTOM', 18, 16, UI.colors.white)
    UI.center('TOQUE NUM MAPA E ESCOLHA A ACAO', 46, 10, UI.colors.white)
    UI.center('TEMA DO ALEATORIO: ' .. Tiles.themes[self.theme].name, 68, 10, UI.colors.accent)

    UI.panel(LIST_X - 10, LIST_Y - 10, LIST_W + 20, ROWS * ROW_H + 14)
    if #self.maps == 0 then
        UI.center('NENHUM MAPA AINDA', LIST_Y + 50, 12, UI.colors.gray)
        UI.center('USE NOVO OU ALEATORIO', LIST_Y + 80, 10, UI.colors.gray)
    end
    for i = 1, ROWS do
        local idx = self.scroll + i
        local m = self.maps[idx]
        if m then
            local y = LIST_Y + (i - 1) * ROW_H
            UI.button(LIST_X, y, LIST_W, ROW_H - 2, '', false, idx == self.sel)
            local color = (idx == self.sel) and UI.colors.dark or UI.colors.white
            love.graphics.setFont(UI.font(10))
            love.graphics.setColor(color[1], color[2], color[3], 1)
            love.graphics.print(m.name, LIST_X + 10, y + 8)
            local info = tostring(m.w) .. ' COL  ' .. (Tiles.themes[m.theme] and Tiles.themes[m.theme].name or '')
            love.graphics.print(info, LIST_X + LIST_W - love.graphics.getFont():getWidth(info) - 10, y + 8)
            love.graphics.setColor(1, 1, 1, 1)
        end
    end
    if self.confirmDelete then
        UI.center('TOQUE DE NOVO PARA APAGAR "' .. self.confirmDelete .. '"', 416, 10, UI.colors.red)
    end
    UI.drawButtons(self:getButtons())
end

function MapListScene:play()
    local m = self:selected()
    if m then
        PendingReturn = nil
        Settings.set('lastMap', m.name)
        gotoScene('GameScene', 1, 1, m.name)
    end
end

function MapListScene:keypressed(key)
    local n = #self.maps
    if key == 'escape' then
        gotoScene('SynzMenuScene')
    elseif key == 'up' and n > 0 then
        self.sel = (self.sel - 2) % n + 1
        self.confirmDelete = nil
    elseif key == 'down' and n > 0 then
        self.sel = self.sel % n + 1
        self.confirmDelete = nil
    elseif key == 'return' or key == 'kpenter' then
        self:play()
    elseif key == 'e' then
        local m = self:selected()
        if m then gotoScene('EditorScene', m.name) end
    elseif key == 'n' then
        gotoScene('EditorScene', nil)
    elseif key == 't' then
        self.theme = self.theme % #Tiles.themes + 1
    elseif key == 'g' then
        local name = self:uniqueName('aleatorio')
        local map = MapIO.generate(name, 150, self.theme, os.time())
        local ok, err = MapIO.save(map)
        if ok then
            UI.toast('Mapa ' .. name .. ' gerado!')
            self:refresh()
            for i, m in ipairs(self.maps) do
                if m.name == name then self.sel = i end
            end
        else
            UI.toast('Erro ao salvar: ' .. tostring(err), 3, UI.colors.red)
        end
    elseif key == 'delete' or key == 'backspace' then
        local m = self:selected()
        if m then
            if self.confirmDelete == m.name then
                MapIO.delete(m.name)
                self.confirmDelete = nil
                UI.toast('Mapa apagado')
                self:refresh()
            else
                self.confirmDelete = m.name
            end
        end
    end
    -- mantém a seleção visível
    if self.sel <= self.scroll then self.scroll = self.sel - 1 end
    if self.sel > self.scroll + ROWS then self.scroll = self.sel - ROWS end
    if self.scroll < 0 then self.scroll = 0 end
end

function MapListScene:wheelmoved(dx, dy)
    self.scroll = math.max(0, math.min(math.max(0, #self.maps - ROWS), self.scroll - dy))
end

function MapListScene:rowAt(x, y)
    for i = 1, ROWS do
        local idx = self.scroll + i
        if self.maps[idx] and UI.inside(x, y, LIST_X, LIST_Y + (i - 1) * ROW_H, LIST_W, ROW_H - 2) then
            return idx
        end
    end
end

function MapListScene:mousepressed(x, y, button)
    if button ~= 1 then return end
    if UI.pressButtons(self:getButtons(), x, y) then return end
    if UI.inside(x, y, LIST_X, LIST_Y, LIST_W, ROWS * ROW_H) then
        self.drag = { y = y, s0 = self.scroll, moved = false, idx = self:rowAt(x, y) }
    end
end

function MapListScene:mousemoved(x, y)
    local d = self.drag
    if not d then return end
    if math.abs(y - d.y) > 10 then d.moved = true end
    if d.moved then
        local maxS = math.max(0, #self.maps - ROWS)
        self.scroll = math.max(0, math.min(maxS, d.s0 - math.floor((y - d.y) / ROW_H + 0.5)))
    end
end

function MapListScene:mousereleased(x, y, button)
    local d = self.drag
    self.drag = nil
    if not d or d.moved or not d.idx then return end
    if self.sel == d.idx then
        self:play()
    else
        self.sel = d.idx
        self.confirmDelete = nil
    end
end
