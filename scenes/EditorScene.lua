-- Criador de mapas do Super Mario Bros SYNZ'Z Remaster
-- Camadas: 1 FUNDO | 2 BLOCOS | 3 FRENTE | 4 INIMIGOS | 5 ITENS (conteúdo de blocos ? / tijolos)
EditorScene = Object:extend()

local VIEW_Y, VIEW_H = 44, 392
local COLS = Tiles.SHEET_COLS

local LAYERS = {
    { key = 'bg', name = 'FUNDO' },
    { key = 'fg', name = 'BLOCOS' },
    { key = 'ab', name = 'FRENTE' },
    { key = 'en', name = 'INIMIGOS' },
    { key = 'co', name = 'ITENS' },
}

local TOOLS = {
    pencil = 'LAPIS', rect = 'RETANGULO', fill = 'BALDE', pick = 'PIPETA',
    stamp = 'CARIMBO', start = 'INICIO',
}

local TILE_NAMES = {
    [192] = 'BLOCO ?', [289] = 'TIJOLO', [290] = 'TIJOLO', [144] = 'MOEDA', [197] = 'BLOCO DURO',
    [384] = 'CHAO', [150] = 'CANO TOPO E', [151] = 'CANO TOPO D', [198] = 'CANO CORPO E',
    [199] = 'CANO CORPO D', [101] = 'BANDEIRA TOPO', [149] = 'MASTRO', [152] = 'BANDEIRA',
    [63] = 'CANHAO', [240] = 'MACHADO', [346] = 'MOLA', [392] = 'PONTE', [339] = 'CORRENTE',
    [53] = 'BLOCO VAZIO',
}

local function convertId(id, old, new)
    if id < 0 then return id end
    local col = id % COLS
    local row = math.floor(id / COLS)
    if col >= old.dx and col < old.dx + 16 and row >= old.dy and row < old.dy + 11 then
        return id - old.dx - old.dy * COLS + new.dx + new.dy * COLS
    end
    return id
end

---------------------------------------------------------------------------
-- Construção
---------------------------------------------------------------------------
function EditorScene:new(name)
    love.audio.stop()
    love.graphics.setBackgroundColor(BACKGROUND_COLOR_BLACK)
    self.quads = {}
    self.enemyQuads = {}
    self.undoStack, self.redoStack = {}, {}
    self.current = nil
    self.layerIdx = 2
    self.tool = 'pencil'
    self.zoom = 1
    self.TS = 32
    self.camX, self.camY = 0, 0
    self.showGrid = true
    self.dimOthers = false
    self.mode = 'edit'          -- edit | palette | menu | prompt
    self.paletteTab = 1
    self.stampIdx = 1
    self.stroke = nil
    self.panning = false
    self.panMode = false     -- toque: arrastar move o mapa
    self.eraser = false      -- toque: borracha (no PC e o botao direito)
    self.menuSel = 1
    self.dirty = false
    self.hover = nil
    self.promptText = ''
    self.confirmClear = false

    if name then
        local m, err = MapIO.load(name)
        if m then
            self.map = m
        else
            UI.toast('Erro ao abrir: ' .. tostring(err), 3, UI.colors.red)
        end
    end
    if not self.map then
        self.map = MapIO.new(self:uniqueName(), 120, 1)
        self.dirty = true
    end
    self:resetBrushes()
end

function EditorScene:uniqueName()
    local n = 1
    while MapIO.exists('meumapa' .. n) do n = n + 1 end
    return 'meumapa' .. n
end

function EditorScene:resetBrushes()
    local t = self.map.theme
    self.brush = {
        bg = { id = Tiles.themedId(205, t) },
        fg = { id = Tiles.themedId(289, t) },
        ab = { id = Tiles.themedId(150, t) },
        en = { id = Tiles.enemies[1].id },
        co = { id = 608 },
    }
end

function EditorScene:layerKey()
    return LAYERS[self.layerIdx].key
end

function EditorScene:leave()
    TypingText = false
    pcall(love.keyboard.setTextInput, false)
end

---------------------------------------------------------------------------
-- Edição com histórico
---------------------------------------------------------------------------
function EditorScene:beginAction()
    self.current = {}
end

function EditorScene:setCell(key, x, y, v)
    if not MapIO.inBounds(self.map, x, y) then return end
    local layer = self.map.layers[key]
    local old = layer[y][x]
    if old == v then return end
    layer[y][x] = v
    self.dirty = true
    if self.current then
        self.current[#self.current + 1] = { key = key, x = x, y = y, old = old, new = v }
    end
end

function EditorScene:commit()
    if self.current and #self.current > 0 then
        self.undoStack[#self.undoStack + 1] = self.current
        if #self.undoStack > 200 then table.remove(self.undoStack, 1) end
        self.redoStack = {}
    end
    self.current = nil
end

function EditorScene:undo()
    local action = table.remove(self.undoStack)
    if not action then return end
    for i = #action, 1, -1 do
        local c = action[i]
        self.map.layers[c.key][c.y][c.x] = c.old
    end
    self.redoStack[#self.redoStack + 1] = action
    self.dirty = true
end

function EditorScene:redo()
    local action = table.remove(self.redoStack)
    if not action then return end
    for i = 1, #action do
        local c = action[i]
        self.map.layers[c.key][c.y][c.x] = c.new
    end
    self.undoStack[#self.undoStack + 1] = action
    self.dirty = true
end

function EditorScene:brushValue(erase)
    if erase then return -1 end
    return self.brush[self:layerKey()].id
end

function EditorScene:applyBrush(x, y, erase)
    self:setCell(self:layerKey(), x, y, self:brushValue(erase))
end

local function lineCells(x0, y0, x1, y1, fn)
    local dx, dy = math.abs(x1 - x0), math.abs(y1 - y0)
    local sx = x0 < x1 and 1 or -1
    local sy = y0 < y1 and 1 or -1
    local err = dx - dy
    while true do
        fn(x0, y0)
        if x0 == x1 and y0 == y1 then break end
        local e2 = 2 * err
        if e2 > -dy then err = err - dy; x0 = x0 + sx end
        if e2 < dx then err = err + dx; y0 = y0 + sy end
    end
end

function EditorScene:floodFill(x, y, erase)
    local key = self:layerKey()
    local layer = self.map.layers[key]
    local target = layer[y][x]
    local value = self:brushValue(erase)
    if target == value then return end
    local stack = { { x, y } }
    local count = 0
    while #stack > 0 and count < 30000 do
        local p = table.remove(stack)
        local px, py = p[1], p[2]
        if MapIO.inBounds(self.map, px, py) and layer[py][px] == target then
            self:setCell(key, px, py, value)
            count = count + 1
            stack[#stack + 1] = { px + 1, py }
            stack[#stack + 1] = { px - 1, py }
            stack[#stack + 1] = { px, py + 1 }
            stack[#stack + 1] = { px, py - 1 }
        end
    end
end

function EditorScene:pasteStamp(stamp, x, y)
    if stamp.h >= self.map.h then y = 1 end
    for _, key in ipairs({ 'bg', 'fg', 'ab' }) do
        local rows = stamp[key]
        if rows then
            for r = 1, #rows do
                for c = 1, #rows[r] do
                    local v = rows[r][c]
                    if v ~= -1 then
                        self:setCell(key, x + c - 1, y + r - 1, Tiles.themedId(v, self.map.theme))
                    end
                end
            end
        end
    end
end

function EditorScene:pickAt(x, y)
    local key = self:layerKey()
    local v = self.map.layers[key][y][x]
    if v >= 0 then
        self.brush[key] = { id = v }
        UI.toast('Pipeta: ' .. v, 1.5)
    end
    self.tool = 'pencil'
end

---------------------------------------------------------------------------
-- Tema / propriedades
---------------------------------------------------------------------------
function EditorScene:setTheme(newIndex)
    local old = Tiles.themes[self.map.theme]
    local new = Tiles.themes[newIndex]
    if not new or newIndex == self.map.theme then return end
    for _, key in ipairs({ 'bg', 'fg', 'ab', 'co' }) do
        local layer = self.map.layers[key]
        for y = 1, self.map.h do
            for x = 1, self.map.w do
                layer[y][x] = convertId(layer[y][x], old, new)
            end
        end
    end
    for _, b in pairs(self.brush) do
        b.id = convertId(b.id, old, new)
    end
    self.map.theme = newIndex
    self.map.levelType = new.levelType
    self.map.bgColor = new.bg
    self.undoStack, self.redoStack = {}, {}
    self.dirty = true
    UI.toast('Tema: ' .. new.name)
end

function EditorScene:save()
    local ok, err = MapIO.save(self.map)
    if ok then
        self.dirty = false
        Settings.set('lastMap', self.map.name)
        UI.toast('Salvo: ' .. self.map.name, 2, UI.colors.green)
        return true
    end
    UI.toast('Erro ao salvar: ' .. tostring(err), 4, UI.colors.red)
    return false
end

function EditorScene:hasFlag()
    local theme = Tiles.themes[self.map.theme]
    for y = 1, self.map.h do
        for x = 1, self.map.w do
            local id = self.map.layers.fg[y][x]
            if id >= 0 then
                local col = id % COLS - theme.dx
                local row = math.floor(id / COLS) - theme.dy
                if col == 5 and (row == 2 or row == 3) then return true end
            end
        end
    end
    return false
end

function EditorScene:test()
    if not self:save() then return end
    if not self:hasFlag() then
        UI.toast('Dica: sem bandeira a fase nao termina (carimbo FIM DE FASE)', 3)
    end
    PendingReturn = { name = 'EditorScene', args = { self.map.name } }
    self:leave()
    gotoScene('GameScene', 1, 1, self.map.name)
end

function EditorScene:regenerate()
    self.map = MapIO.generate(self.map.name, self.map.w, self.map.theme, os.time())
    self.undoStack, self.redoStack = {}, {}
    self.dirty = true
    UI.toast('Mapa aleatorio gerado!')
end

function EditorScene:clearMap()
    self.map = MapIO.new(self.map.name, self.map.w, self.map.theme)
    self.undoStack, self.redoStack = {}, {}
    self.dirty = true
    UI.toast('Mapa limpo')
end

function EditorScene:setZoom(z)
    if z == self.zoom then return end
    local oldTS = self.TS
    self.zoom = z
    self.TS = (z == 1) and 32 or 16
    self.camX = self.camX * self.TS / oldTS
    self.camY = self.camY * self.TS / oldTS
    self:clampCamera()
end

function EditorScene:clampCamera()
    local maxX = math.max(0, self.map.w * self.TS - SCREEN_WIDTH)
    local maxY = math.max(0, self.map.h * self.TS - VIEW_H)
    self.camX = math.max(0, math.min(maxX, self.camX))
    self.camY = math.max(0, math.min(maxY, self.camY))
end

---------------------------------------------------------------------------
-- Menu (Esc)
---------------------------------------------------------------------------
EditorScene.menuItems = {
    { label = 'CONTINUAR EDITANDO', act = function(s) s.mode = 'edit'; s.confirmClear = false end },
    { label = 'SALVAR',            act = function(s) s:save() end },
    { label = 'TESTAR',            act = function(s) s:test() end },
    { label = 'SALVAR COMO...',    act = function(s) s:openPrompt() end },
    { label = 'LARGURA',
      text = function(s) return tostring(s.map.w) end,
      change = function(s, d) MapIO.resize(s.map, s.map.w + d * 10); s.dirty = true; s:clampCamera() end },
    { label = 'TEMA',
      text = function(s) return Tiles.themes[s.map.theme].name end,
      change = function(s, d) s:setTheme((s.map.theme - 1 + d) % #Tiles.themes + 1) end },
    { label = 'FUNDO',
      text = function(s) return s.map.bgColor == 'BLACK' and 'PRETO' or 'AZUL' end,
      change = function(s) s.map.bgColor = (s.map.bgColor == 'BLACK') and 'BLUE' or 'BLACK'; s.dirty = true end },
    { label = 'GRADE',
      text = function(s) return s.showGrid and 'SIM' or 'NAO' end,
      change = function(s) s.showGrid = not s.showGrid end },
    { label = 'FOCAR CAMADA',
      text = function(s) return s.dimOthers and 'SIM' or 'NAO' end,
      change = function(s) s.dimOthers = not s.dimOthers end },
    { label = 'GERAR ALEATORIO',   act = function(s) s:regenerate(); s.mode = 'edit' end },
    { label = 'LIMPAR MAPA',
      act = function(s)
          if s.confirmClear then s:clearMap(); s.confirmClear = false; s.mode = 'edit'
          else s.confirmClear = true; UI.toast('Toque de novo para limpar', 2.5, UI.colors.red) end
      end },
    { label = 'SAIR',              act = function(s) s:leave(); gotoScene('SynzMenuScene') end },
}

function EditorScene:menuActivate(i, dir)
    local item = EditorScene.menuItems[i]
    if not item then return end
    if dir and item.change then
        item.change(self, dir)
    elseif item.act then
        item.act(self)
    elseif item.change then
        item.change(self, 1)
    end
end

function EditorScene:openPrompt()
    self.mode = 'prompt'
    self.promptText = self.map.name
    TypingText = true
    pcall(love.keyboard.setTextInput, true)
end

function EditorScene:closePrompt(confirm)
    TypingText = false
    pcall(love.keyboard.setTextInput, false)
    if confirm then
        local newName = MapIO.sanitizeName(self.promptText)
        if newName ~= self.map.name and MapIO.exists(newName) then
            UI.toast('Ja existe um mapa com esse nome', 3, UI.colors.red)
        else
            self.map.name = newName
            self:save()
        end
    end
    self.mode = 'menu'
end

---------------------------------------------------------------------------
-- Update
---------------------------------------------------------------------------
function EditorScene:update(dt)
    UI.updateBackground(dt)
    if self.mode == 'edit' then
        local speed = 700 * dt
        if love.keyboard.isDown('left') then self.camX = self.camX - speed end
        if love.keyboard.isDown('right') then self.camX = self.camX + speed end
        if love.keyboard.isDown('up') then self.camY = self.camY - speed end
        if love.keyboard.isDown('down') then self.camY = self.camY + speed end
        self:clampCamera()
    end
    local mx, my = Screen.mouse()
    self.mx, self.my = mx, my
    local cx, cy = self:cellAt(mx, my)
    if cx then self.hover = { x = cx, y = cy } else self.hover = nil end
end

function EditorScene:cellAt(mx, my)
    if my < VIEW_Y or my >= VIEW_Y + VIEW_H then return nil end
    local cx = math.floor((mx + self.camX) / self.TS) + 1
    local cy = math.floor((my - VIEW_Y + self.camY) / self.TS) + 1
    if cx < 1 or cy < 1 or cx > self.map.w or cy > self.map.h then return nil end
    return cx, cy
end

---------------------------------------------------------------------------
-- Desenho
---------------------------------------------------------------------------
function EditorScene:blockQuad(id)
    local q = self.quads[id]
    if not q then
        q = Tiles.blockQuad(BLOCK_TILESHEET_IMG, id)
        self.quads[id] = q
    end
    return q
end

function EditorScene:enemyQuad(id)
    local q = self.enemyQuads[id]
    if not q then
        local info = Tiles.enemyInfo(id)
        local w, h = 16, 16
        if info and info.tall then h = 32 end
        if info and info.big then w, h = 32, 32 end
        q = { quad = Tiles.enemyQuad(ENEMY_TILESHEET_IMG, id, h, w), w = w, h = h }
        self.enemyQuads[id] = q
    end
    return q
end

function EditorScene:drawTile(id, sx, sy, scale, alpha)
    if id < 0 or id >= COLS * 22 then return end
    love.graphics.setColor(1, 1, 1, alpha or 1)
    love.graphics.draw(BLOCK_TILESHEET_IMG, self:blockQuad(id), sx, sy, 0, scale, scale)
end

function EditorScene:drawEnemy(id, sx, sy, scale, alpha)
    local e = self:enemyQuad(id)
    love.graphics.setColor(1, 1, 1, alpha or 1)
    love.graphics.draw(ENEMY_TILESHEET_IMG, e.quad, sx, sy, 0, scale, scale)
end

function EditorScene:drawLayerTiles(key, x1, x2, y1, y2, alpha)
    local TS = self.TS
    local scale = TS / 16
    local layer = self.map.layers[key]
    for y = y1, y2 do
        local row = layer[y]
        for x = x1, x2 do
            local id = row[x]
            if id >= 0 then
                local sx = (x - 1) * TS - self.camX
                local sy = VIEW_Y + (y - 1) * TS - self.camY
                if key == 'en' then
                    self:drawEnemy(id, sx, sy, scale, alpha)
                elseif key == 'co' then
                    -- ícone do item (menor, no canto do tile)
                    self:drawTile(id, sx + TS * 0.25, sy + TS * 0.25, scale * 0.5, alpha)
                else
                    self:drawTile(id, sx, sy, scale, alpha)
                end
            end
        end
    end
end

function EditorScene:draw()
    local TS = self.TS
    local scale = TS / 16
    local map = self.map

    -- fundo do nível
    if map.bgColor == 'BLACK' then
        love.graphics.setColor(0, 0, 0, 1)
    else
        love.graphics.setColor(BACKGROUND_COLOR_BLUE[1], BACKGROUND_COLOR_BLUE[2], BACKGROUND_COLOR_BLUE[3], 1)
    end
    love.graphics.rectangle('fill', 0, VIEW_Y, SCREEN_WIDTH, VIEW_H)

    love.graphics.setScissor(0, VIEW_Y, SCREEN_WIDTH, VIEW_H)

    local x1 = math.max(1, math.floor(self.camX / TS) + 1)
    local x2 = math.min(map.w, math.floor((self.camX + SCREEN_WIDTH) / TS) + 1)
    local y1 = math.max(1, math.floor(self.camY / TS) + 1)
    local y2 = math.min(map.h, math.floor((self.camY + VIEW_H) / TS) + 1)

    local cur = self:layerKey()
    for _, l in ipairs(LAYERS) do
        local alpha = 1
        if self.dimOthers and l.key ~= cur then alpha = 0.3 end
        if l.key == 'co' and l.key ~= cur then alpha = math.min(alpha, 0.8) end
        self:drawLayerTiles(l.key, x1, x2, y1, y2, alpha)
    end

    -- marcador de início do jogador
    do
        local sx = map.start.x * TS - self.camX
        local sy = VIEW_Y + map.start.y * TS - self.camY
        self.startQuad = self.startQuad or love.graphics.newQuad(1, 9, 16, 16, PLAYER_TILESHEET_IMG:getDimensions())
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(PLAYER_TILESHEET_IMG, self.startQuad, sx, sy, 0, scale, scale)
        love.graphics.setColor(0.3, 1, 0.3, 1)
        love.graphics.rectangle('line', sx + 0.5, sy + 0.5, TS - 1, TS - 1)
    end

    -- grade e guias de tela (a cada 25 colunas)
    if self.showGrid then
        love.graphics.setLineWidth(1)
        love.graphics.setColor(1, 1, 1, 0.12)
        for x = x1, x2 + 1 do
            local sx = (x - 1) * TS - self.camX
            love.graphics.line(sx, VIEW_Y, sx, VIEW_Y + VIEW_H)
        end
        for y = y1, y2 + 1 do
            local sy = VIEW_Y + (y - 1) * TS - self.camY
            love.graphics.line(0, sy, SCREEN_WIDTH, sy)
        end
    end
    love.graphics.setColor(1, 0.9, 0.2, 0.55)
    for x = 0, map.w, 25 do
        local sx = x * TS - self.camX
        love.graphics.line(sx, VIEW_Y, sx, VIEW_Y + VIEW_H)
    end
    -- fim do mapa
    love.graphics.setColor(1, 0.2, 0.2, 0.9)
    local ex = map.w * TS - self.camX
    love.graphics.line(ex, VIEW_Y, ex, VIEW_Y + VIEW_H)

    -- pré-visualização do pincel
    if self.mode == 'edit' and self.hover then
        self:drawGhost()
    end

    love.graphics.setScissor()
    self:drawBars()

    if self.mode == 'palette' then self:drawPalette() end
    if self.mode == 'menu' or self.mode == 'prompt' then self:drawMenu() end
    if self.mode == 'prompt' then self:drawPrompt() end
    love.graphics.setColor(1, 1, 1, 1)
end

function EditorScene:drawGhost()
    local TS = self.TS
    local scale = TS / 16
    local hx, hy = self.hover.x, self.hover.y
    local sx = (hx - 1) * TS - self.camX
    local sy = VIEW_Y + (hy - 1) * TS - self.camY
    local key = self:layerKey()

    if self.tool == 'stamp' then
        local stamp = Tiles.stamps[self.stampIdx]
        if stamp then
            local oy = hy
            if stamp.h >= self.map.h then oy = 1 end
            for _, lk in ipairs({ 'bg', 'fg', 'ab' }) do
                local rows = stamp[lk]
                if rows then
                    for r = 1, #rows do
                        for c = 1, #rows[r] do
                            local v = rows[r][c]
                            if v ~= -1 then
                                local gx = (hx + c - 2) * TS - self.camX
                                local gy = VIEW_Y + (oy + r - 2) * TS - self.camY
                                self:drawTile(Tiles.themedId(v, self.map.theme), gx, gy, scale, 0.6)
                            end
                        end
                    end
                end
            end
        end
    elseif self.tool == 'pencil' or self.tool == 'fill' or self.tool == 'rect' then
        local id = self.brush[key].id
        if key == 'en' then
            self:drawEnemy(id, sx, sy, scale, 0.6)
        elseif key == 'co' then
            self:drawTile(id, sx + TS * 0.25, sy + TS * 0.25, scale * 0.5, 0.8)
        else
            self:drawTile(id, sx, sy, scale, 0.6)
        end
    end
    love.graphics.setColor(1, 1, 1, 0.9)
    love.graphics.rectangle('line', sx + 0.5, sy + 0.5, TS - 1, TS - 1)

    if self.stroke and self.stroke.start and self.tool == 'rect' then
        local a, b = self.stroke.start, self.hover
        local rx1, rx2 = math.min(a.x, b.x), math.max(a.x, b.x)
        local ry1, ry2 = math.min(a.y, b.y), math.max(a.y, b.y)
        love.graphics.setColor(1, 1, 0.2, 0.9)
        love.graphics.rectangle('line', (rx1 - 1) * TS - self.camX, VIEW_Y + (ry1 - 1) * TS - self.camY,
            (rx2 - rx1 + 1) * TS, (ry2 - ry1 + 1) * TS)
    end
end

function EditorScene:barButtons()
    local list = {}
    local function tool(label, t, w)
        return { label = label, w = w, active = function() return self.tool == t end,
                 fn = function() self.tool = t end }
    end
    local top = {
        { label = 'MENU', w = 70, fn = function() self.mode = 'menu' end },
        { label = '<', w = 44, fn = function() self:undo() end },
        { label = '>', w = 44, fn = function() self:redo() end },
        tool('LAPIS', 'pencil', 70), tool('RETANG.', 'rect', 80), tool('BALDE', 'fill', 70),
        tool('PIPETA', 'pick', 80), tool('CARIMBO', 'stamp', 90), tool('INICIO', 'start', 80),
        { label = 'TESTAR', w = 78, fn = function() self:test() end },
    }
    local x = 4
    for _, d in ipairs(top) do
        d.x, d.y, d.h = x, 4, 36
        x = x + d.w + 4
        list[#list + 1] = d
    end
    local by = VIEW_Y + VIEW_H + 4
    local bottom = {}
    for i, l in ipairs(LAYERS) do
        local idx = i
        bottom[#bottom + 1] = { label = l.name, w = (#l.name <= 5) and 76 or ((#l.name <= 8) and 100 or 84),
            active = function() return self.layerIdx == idx end,
            fn = function() self.layerIdx = idx; if self.tool == 'stamp' then self.tool = 'pencil' end end }
    end
    bottom[#bottom + 1] = { label = 'PALETA', w = 84, fn = function() self.mode = 'palette'; self.paletteTab = 1 end }
    bottom[#bottom + 1] = { label = 'MOVER', w = 76, active = function() return self.panMode end,
        fn = function() self.panMode = not self.panMode; if self.panMode then self.eraser = false end end }
    bottom[#bottom + 1] = { label = 'BORRAR', w = 80, active = function() return self.eraser end,
        fn = function() self.eraser = not self.eraser; if self.eraser then self.panMode = false end end }
    bottom[#bottom + 1] = { label = 'ZOOM', w = 64, active = function() return self.zoom == 2 end,
        fn = function() self:setZoom(self.zoom == 1 and 2 or 1) end }
    x = 4
    for _, d in ipairs(bottom) do
        d.x, d.y, d.h = x, by, 36
        x = x + d.w + 4
        list[#list + 1] = d
    end
    return list
end

function EditorScene:drawBars()
    love.graphics.setColor(0.05, 0.05, 0.12, 1)
    love.graphics.rectangle('fill', 0, 0, SCREEN_WIDTH, VIEW_Y)
    local by = VIEW_Y + VIEW_H
    love.graphics.rectangle('fill', 0, by, SCREEN_WIDTH, SCREEN_HEIGHT - by)
    love.graphics.setColor(1, 1, 1, 0.8)
    love.graphics.line(0, VIEW_Y - 0.5, SCREEN_WIDTH, VIEW_Y - 0.5)
    love.graphics.line(0, by + 0.5, SCREEN_WIDTH, by + 0.5)
    UI.drawButtons(self:barButtons())

    -- pincel atual (miniatura no canto)
    if self.tool ~= 'stamp' then
        local key = self:layerKey()
        local id = self.brush[key].id
        love.graphics.setColor(0.2, 0.2, 0.3, 1)
        love.graphics.rectangle('fill', 758, by + 6, 34, 34)
        if key == 'en' then
            self:drawEnemy(id, 766, by + 14, 1, 1)
        else
            self:drawTile(id, 766, by + 14, 1, 1)
        end
    end
end

---------------------------------------------------------------------------
-- Paleta (Tab)
---------------------------------------------------------------------------
function EditorScene:paletteTabs()
    local key = self:layerKey()
    local first
    if key == 'en' then first = 'INIMIGOS'
    elseif key == 'co' then first = 'ITENS'
    else first = 'BLOCOS' end
    return { first, 'CARIMBOS' }
end

local PAL_X, PAL_Y = 128, 56
local CELL = 34

function EditorScene:drawPalette()
    love.graphics.setColor(0, 0, 0, 0.78)
    love.graphics.rectangle('fill', 0, 0, SCREEN_WIDTH, SCREEN_HEIGHT)
    UI.panel(PAL_X - 12, PAL_Y - 34, 568, 410)

    local tabs = self:paletteTabs()
    for i, t in ipairs(tabs) do
        UI.button(PAL_X + (i - 1) * 130, PAL_Y - 31, 120, 28, t, false, i == self.paletteTab)
    end
    UI.button(700, 16, 92, 36, 'FECHAR', false, false)

    local key = self:layerKey()
    local theme = Tiles.themes[self.map.theme]
    local mx, my = self.mx or 0, self.my or 0
    local hoverText = nil

    if self.paletteTab == 2 then
        -- carimbos
        for i, s in ipairs(Tiles.stamps) do
            local col = (i - 1) % 2
            local row = math.floor((i - 1) / 2)
            local x = PAL_X + col * 270
            local y = PAL_Y + row * 30
            local hover = UI.inside(mx, my, x, y, 260, 26)
            UI.button(x, y, 260, 26, s.name, hover, (self.tool == 'stamp' and self.stampIdx == i))
        end
        return
    end

    if key == 'en' then
        for i, e in ipairs(Tiles.enemies) do
            local col = (i - 1) % 8
            local row = math.floor((i - 1) / 8)
            local x = PAL_X + col * 68
            local y = PAL_Y + row * 80
            local hover = UI.inside(mx, my, x, y, 64, 72)
            love.graphics.setColor(hover and 0.3 or 0.12, hover and 0.3 or 0.12, 0.4, 1)
            love.graphics.rectangle('fill', x, y, 64, 72)
            if self.brush.en.id == e.id then
                love.graphics.setColor(0.99, 0.8, 0.2, 1)
                love.graphics.rectangle('line', x + 0.5, y + 0.5, 63, 71)
            end
            local q = self:enemyQuad(e.id)
            local s = 2
            if q.w > 16 then s = 1.5 end
            self:drawEnemy(e.id, x + (64 - q.w * s) / 2, y + 4, s, 1)
            UI.text(e.name:sub(1, 9), x, y + 56, 10, UI.colors.white, 'center', 64)
        end
    elseif key == 'co' then
        for i, it in ipairs(Tiles.items) do
            local x = PAL_X + 8
            local y = PAL_Y + (i - 1) * 44
            local id = it.fixed and it.id or Tiles.themedId(it.id, self.map.theme)
            local hover = UI.inside(mx, my, x, y, 300, 38)
            UI.button(x + 48, y, 252, 38, it.name, hover, self.brush.co.id == id)
            self:drawTile(id, x, y + 3, 2, 1)
        end
        UI.text('ITEM EM CELULA SEM BLOCO = BLOCO ESCONDIDO', PAL_X + 8, PAL_Y + 236, 10, UI.colors.gray)
        UI.text('COLOQUE NO MESMO LUGAR DE UM BLOCO ? OU TIJOLO', PAL_X + 8, PAL_Y + 256, 10, UI.colors.gray)
    else
        -- grade de tiles do tema atual (16 x 11)
        for r = 0, 10 do
            for c = 0, 15 do
                local id = (r + theme.dy) * COLS + (c + theme.dx)
                local x = PAL_X + c * CELL
                local y = PAL_Y + r * CELL
                love.graphics.setColor(0.36, 0.58, 0.99, 0.5)
                love.graphics.rectangle('fill', x, y, CELL - 1, CELL - 1)
                self:drawTile(id, x + 1, y + 1, 2, 1)
                if self.brush[key].id == id then
                    love.graphics.setColor(0.99, 0.8, 0.2, 1)
                    love.graphics.setLineWidth(2)
                    love.graphics.rectangle('line', x, y, CELL - 1, CELL - 1)
                    love.graphics.setLineWidth(1)
                end
                if UI.inside(mx, my, x, y, CELL - 1, CELL - 1) then
                    love.graphics.setColor(1, 1, 1, 0.9)
                    love.graphics.rectangle('line', x, y, CELL - 1, CELL - 1)
                    local base = r * COLS + c
                    hoverText = 'ID ' .. id .. (TILE_NAMES[base] and ('  ' .. TILE_NAMES[base]) or '')
                end
            end
        end
        UI.text(hoverText or 'TOQUE NUM TILE PARA USAR', PAL_X, PAL_Y + 11 * CELL + 6, 10, UI.colors.white)
    end
end

function EditorScene:paletteClick(x, y)
    local tabs = self:paletteTabs()
    for i = 1, #tabs do
        if UI.inside(x, y, PAL_X + (i - 1) * 130, PAL_Y - 31, 120, 28) then
            self.paletteTab = i
            return
        end
    end

    local key = self:layerKey()
    local theme = Tiles.themes[self.map.theme]

    if self.paletteTab == 2 then
        for i = 1, #Tiles.stamps do
            local col = (i - 1) % 2
            local row = math.floor((i - 1) / 2)
            if UI.inside(x, y, PAL_X + col * 270, PAL_Y + row * 30, 260, 26) then
                self.stampIdx = i
                self.tool = 'stamp'
                self.mode = 'edit'
                return
            end
        end
        return
    end

    if key == 'en' then
        for i, e in ipairs(Tiles.enemies) do
            local col = (i - 1) % 8
            local row = math.floor((i - 1) / 8)
            if UI.inside(x, y, PAL_X + col * 68, PAL_Y + row * 80, 64, 72) then
                self.brush.en = { id = e.id }
                self.tool = 'pencil'
                self.mode = 'edit'
                return
            end
        end
    elseif key == 'co' then
        for i, it in ipairs(Tiles.items) do
            if UI.inside(x, y, PAL_X + 8, PAL_Y + (i - 1) * 44, 300, 38) then
                self.brush.co = { id = it.fixed and it.id or Tiles.themedId(it.id, self.map.theme) }
                self.tool = 'pencil'
                self.mode = 'edit'
                return
            end
        end
    else
        for r = 0, 10 do
            for c = 0, 15 do
                if UI.inside(x, y, PAL_X + c * CELL, PAL_Y + r * CELL, CELL - 1, CELL - 1) then
                    self.brush[key] = { id = (r + theme.dy) * COLS + (c + theme.dx) }
                    if self.tool == 'stamp' or self.tool == 'pick' or self.tool == 'start' then self.tool = 'pencil' end
                    self.mode = 'edit'
                    return
                end
            end
        end
    end
end

---------------------------------------------------------------------------
-- Menu e prompt
---------------------------------------------------------------------------
local MENU_X, MENU_Y, MENU_W, MENU_H = 200, 58, 400, 32

function EditorScene:drawMenu()
    love.graphics.setColor(0, 0, 0, 0.7)
    love.graphics.rectangle('fill', 0, 0, SCREEN_WIDTH, SCREEN_HEIGHT)
    UI.panel(MENU_X - 16, MENU_Y - 40, MENU_W + 32, #EditorScene.menuItems * MENU_H + 54)
    UI.text('MENU DO EDITOR', MENU_X, MENU_Y - 28, 10, UI.colors.accent, 'center', MENU_W)
    for i, item in ipairs(EditorScene.menuItems) do
        local y = MENU_Y + (i - 1) * MENU_H
        UI.button(MENU_X, y, MENU_W, MENU_H - 4, '', false, i == self.menuSel)
        local color = (i == self.menuSel) and UI.colors.dark or UI.colors.white
        love.graphics.setFont(UI.font(10))
        love.graphics.setColor(color[1], color[2], color[3], 1)
        love.graphics.print(item.label, MENU_X + 12, y + 10)
        if item.text then
            local t = '< ' .. item.text(self) .. ' >'
            love.graphics.print(t, MENU_X + MENU_W - love.graphics.getFont():getWidth(t) - 12, y + 10)
        end
    end
    love.graphics.setColor(1, 1, 1, 1)
end

function EditorScene:promptButtons()
    return {
        { x = 170, y = 222, w = 200, h = 44, label = 'CANCELAR', fn = function() self:closePrompt(false) end },
        { x = 430, y = 222, w = 200, h = 44, label = 'OK', fn = function() self:closePrompt(true) end },
    }
end

function EditorScene:drawPrompt()
    love.graphics.setColor(0, 0, 0, 0.6)
    love.graphics.rectangle('fill', 0, 0, SCREEN_WIDTH, SCREEN_HEIGHT)
    UI.panel(150, 100, 500, 180)
    UI.text('NOME DO MAPA', 150, 114, 10, UI.colors.accent, 'center', 500)
    local shown = self.promptText .. ((math.floor(love.timer.getTime() * 2) % 2 == 0) and '_' or ' ')
    UI.text(shown, 150, 162, 12, UI.colors.white, 'center', 500)
    UI.drawButtons(self:promptButtons())
end

---------------------------------------------------------------------------
-- Entrada
---------------------------------------------------------------------------
function EditorScene:textinput(t)
    if self.mode ~= 'prompt' then return end
    if #self.promptText < 24 and t:match('^[%w%-_]$') then
        self.promptText = self.promptText .. t
    end
end

function EditorScene:keypressed(key)
    if self.mode == 'prompt' then
        if key == 'return' or key == 'kpenter' then
            self:closePrompt(true)
        elseif key == 'escape' then
            self:closePrompt(false)
        elseif key == 'backspace' then
            self.promptText = self.promptText:sub(1, -2)
        end
        return
    end

    if self.mode == 'menu' then
        local n = #EditorScene.menuItems
        if key == 'escape' then
            self.mode = 'edit'
            self.confirmClear = false
        elseif key == 'up' then
            self.menuSel = (self.menuSel - 2) % n + 1
            self.confirmClear = false
        elseif key == 'down' then
            self.menuSel = self.menuSel % n + 1
            self.confirmClear = false
        elseif key == 'left' then
            self:menuActivate(self.menuSel, -1)
        elseif key == 'right' then
            self:menuActivate(self.menuSel, 1)
        elseif key == 'return' or key == 'kpenter' or key == 'space' then
            self:menuActivate(self.menuSel, nil)
        end
        return
    end

    if self.mode == 'palette' then
        if key == 'escape' or key == 'tab' or key == 'b' then
            self.mode = 'edit'
        elseif key == 'left' or key == 'right' then
            self.paletteTab = self.paletteTab % 2 + 1
        end
        return
    end

    -- modo edição
    local ctrl = love.keyboard.isDown('lctrl', 'rctrl')
    if ctrl and key == 'z' then
        if love.keyboard.isDown('lshift', 'rshift') then self:redo() else self:undo() end
    elseif ctrl and key == 'y' then
        self:redo()
    elseif ctrl and key == 's' then
        self:save()
    elseif key == 'escape' then
        self.mode = 'menu'
    elseif key == 'f5' then
        self:test()
    elseif key == 'tab' or key == 'b' then
        self.mode = 'palette'
        self.paletteTab = 1
    elseif key >= '1' and key <= '5' and #key == 1 then
        self.layerIdx = tonumber(key)
        if self.tool == 'stamp' then self.tool = 'pencil' end
    elseif key == 'q' then self.tool = 'pencil'
    elseif key == 'r' then self.tool = 'rect'
    elseif key == 'f' then self.tool = 'fill'
    elseif key == 'i' then self.tool = 'pick'
    elseif key == 's' then self.tool = 'stamp'
    elseif key == 'p' then self.tool = 'start'
    elseif key == 'g' then self.showGrid = not self.showGrid
    elseif key == 'v' then self.dimOthers = not self.dimOthers
    elseif key == 'z' then self:setZoom(self.zoom == 1 and 2 or 1)
    elseif key == '[' then self.stampIdx = (self.stampIdx - 2) % #Tiles.stamps + 1
    elseif key == ']' then self.stampIdx = self.stampIdx % #Tiles.stamps + 1
    end
end

function EditorScene:wheelmoved(dx, dy)
    if self.mode ~= 'edit' then return end
    if love.keyboard.isDown('lshift', 'rshift') then
        self.camY = self.camY - dy * 32
    else
        self.camX = self.camX - dy * 96
    end
    self:clampCamera()
end

function EditorScene:mousepressed(x, y, button)
    if self.mode == 'prompt' then
        if button == 1 then UI.pressButtons(self:promptButtons(), x, y) end
        return
    elseif self.mode == 'palette' then
        if button == 1 then
            if UI.inside(x, y, 700, 16, 92, 36) then self.mode = 'edit' else self:paletteClick(x, y) end
        else
            self.mode = 'edit'
        end
        return
    elseif self.mode == 'menu' then
        for i = 1, #EditorScene.menuItems do
            if UI.inside(x, y, MENU_X, MENU_Y + (i - 1) * MENU_H, MENU_W, MENU_H - 4) then
                self.menuSel = i
                local item = EditorScene.menuItems[i]
                if item.change and not item.act then
                    -- clique na metade esquerda diminui, direita aumenta
                    local d = (x < MENU_X + MENU_W / 2) and -1 or 1
                    self:menuActivate(i, d)
                else
                    self:menuActivate(i, nil)
                end
                return
            end
        end
        return
    elseif self.mode ~= 'edit' then
        return
    end

    if button == 1 and (y < VIEW_Y or y >= VIEW_Y + VIEW_H) then
        UI.pressButtons(self:barButtons(), x, y)
        return
    end

    if button == 3 or (button == 1 and (self.panMode or love.keyboard.isDown('space'))) then
        self.panning = true
        return
    end

    local cx, cy = self:cellAt(x, y)
    if not cx then return end
    local erase = (button == 2) or self.eraser
    if button ~= 1 and button ~= 2 then return end

    if self.tool == 'pencil' then
        self:beginAction()
        self:applyBrush(cx, cy, erase)
        self.stroke = { erase = erase, lx = cx, ly = cy }
    elseif self.tool == 'rect' then
        self.stroke = { erase = erase, start = { x = cx, y = cy } }
    elseif self.tool == 'fill' then
        self:beginAction()
        self:floodFill(cx, cy, erase)
        self:commit()
    elseif self.tool == 'pick' then
        self:pickAt(cx, cy)
    elseif self.tool == 'stamp' then
        if erase then
            self.tool = 'pencil'
        else
            local stamp = Tiles.stamps[self.stampIdx]
            if stamp then
                self:beginAction()
                self:pasteStamp(stamp, cx, cy)
                self:commit()
            end
        end
    elseif self.tool == 'start' then
        self.map.start = { x = cx - 1, y = cy - 1 }
        self.dirty = true
        self.tool = 'pencil'
        UI.toast('Inicio do jogador definido')
    end
end

function EditorScene:mousemoved(x, y, dx, dy)
    if self.mode ~= 'edit' then return end
    if self.panning then
        self.camX = self.camX - dx
        self.camY = self.camY - dy
        self:clampCamera()
        return
    end
    if self.stroke and self.tool == 'pencil' then
        local cx, cy = self:cellAt(x, y)
        if cx then
            lineCells(self.stroke.lx, self.stroke.ly, cx, cy, function(px, py)
                self:applyBrush(px, py, self.stroke.erase)
            end)
            self.stroke.lx, self.stroke.ly = cx, cy
        end
    end
end

function EditorScene:mousereleased(x, y, button)
    if self.panning and (button == 3 or button == 1) then
        self.panning = false
        return
    end
    if self.mode ~= 'edit' then return end
    if self.stroke then
        if self.tool == 'rect' and self.stroke.start then
            local cx, cy = self:cellAt(x, y)
            if cx then
                local a = self.stroke.start
                self:beginAction()
                for py = math.min(a.y, cy), math.max(a.y, cy) do
                    for px = math.min(a.x, cx), math.max(a.x, cx) do
                        self:applyBrush(px, py, self.stroke.erase)
                    end
                end
                self:commit()
            end
        elseif self.tool == 'pencil' then
            self:commit()
        end
        self.stroke = nil
    end
end
