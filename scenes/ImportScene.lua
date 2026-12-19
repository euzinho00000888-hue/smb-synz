-- Importar personagem (formato Mari0): navegue por qualquer pasta do aparelho e escolha um .zip ou pasta
ImportScene = Object:extend()

local ROWS, ROW_H = 6, 34
local LIST_X, LIST_Y, LIST_W = 40, 112, 720

function ImportScene:new()
    self.scroll = 0
    self.sel = 1
    self.entries = {}
    self.error = nil
    local start = Settings.get('lastImportDir')
    if type(start) ~= 'string' or start == '' then start = FSBrowse.home() end
    self:go(start)
end

function ImportScene:go(dir)
    local list, err = FSBrowse.list(dir)
    if not list and dir ~= FSBrowse.home() then
        -- caminho antigo sumiu: volta para o inicio
        dir = FSBrowse.home()
        list, err = FSBrowse.list(dir)
    end
    self.dir = dir
    self.entries = list or {}
    self.error = (not list) and err or nil
    self.sel = 1
    self.scroll = 0
    if list then
        Settings.set('lastImportDir', dir)
    end
end

function ImportScene:selected()
    return self.entries[self.sel]
end

function ImportScene:doImport()
    local e = self:selected()
    local ok, msg
    if e and e.kind == 'zip' then
        local path = FSBrowse.join(self.dir, e.name)
        local bytes = FSBrowse.readFile(path)
        if not bytes then
            UI.toast('Nao consegui ler o arquivo (permissao?)', 4, UI.colors.red)
            return
        end
        ok, msg = Characters.importFrom(love.filesystem.newFileData(bytes, e.name))
    elseif e and (e.kind == 'char' or e.kind == 'dir') then
        ok, msg = Characters.importFromRealFolder(FSBrowse.join(self.dir, e.name))
    elseif FSBrowse.hasConfig(self.dir) then
        ok, msg = Characters.importFromRealFolder(self.dir)
    else
        UI.toast('Escolha um .zip ou uma pasta de personagem', 3, UI.colors.red)
        return
    end
    if ok then
        UI.toast('Importado: ' .. msg, 3, UI.colors.green)
        gotoScene('CharacterSelectScene', msg)
    else
        UI.toast('Falha ao importar: ' .. tostring(msg), 4, UI.colors.red)
    end
end

function ImportScene:openSelected()
    local e = self:selected()
    if not e then return end
    if e.kind == 'dir' then
        self:go(FSBrowse.join(self.dir, e.name))
    else
        self:doImport()
    end
end

function ImportScene:getButtons()
    local list = { UI.backButton(function() gotoScene('CharacterSelectScene') end) }
    local row = UI.row(40, 408, 720, 44, 8, {
        { label = 'SUBIR', fn = function() self:go(FSBrowse.parent(self.dir)) end },
        { label = 'DOWNLOAD', fn = function() self:go(FSBrowse.join(FSBrowse.home(), 'Download')) end },
        { label = 'INICIO', fn = function() self:go(FSBrowse.home()) end },
        { label = 'IMPORTAR', active = function() return true end, fn = function() self:doImport() end },
    })
    for _, b in ipairs(row) do list[#list + 1] = b end
    return list
end

function ImportScene:update(dt)
    UI.updateBackground(dt)
end

function ImportScene:draw()
    UI.drawBackground()
    UI.center('IMPORTAR PERSONAGEM', 18, 16, UI.colors.white)

    UI.panel(LIST_X - 8, 52, LIST_W + 16, 48)
    love.graphics.setFont(UI.font(10))
    love.graphics.setColor(0.99, 0.8, 0.2, 1)
    love.graphics.printf(self.dir, LIST_X, 60, LIST_W, 'left')
    love.graphics.setColor(1, 1, 1, 1)

    UI.panel(LIST_X - 8, LIST_Y - 8, LIST_W + 16, ROWS * ROW_H + 10)
    if self.error then
        UI.center('NAO FOI POSSIVEL LER ESTA PASTA', LIST_Y + 40, 10, UI.colors.red)
    elseif #self.entries == 0 then
        UI.center('PASTA VAZIA OU SEM PERMISSAO', LIST_Y + 40, 10, UI.colors.gray)
        UI.center('ANDROID: ATIVE "ACESSO A TODOS OS ARQUIVOS" NO APP', LIST_Y + 70, 10, UI.colors.gray)
    end
    for i = 1, ROWS do
        local idx = self.scroll + i
        local e = self.entries[idx]
        if e then
            local y = LIST_Y + (i - 1) * ROW_H
            UI.button(LIST_X, y, LIST_W, ROW_H - 4, '', false, idx == self.sel)
            local color = (idx == self.sel) and UI.colors.dark or UI.colors.white
            love.graphics.setFont(UI.font(10))
            love.graphics.setColor(color[1], color[2], color[3], 1)
            local label = ((e.kind == 'dir' or e.kind == 'char') and '> ' or '  ') .. e.name
            if #label > 46 then label = label:sub(1, 45) .. '.' end
            love.graphics.print(label, LIST_X + 10, y + 10)
            local tag = (e.kind == 'zip' and 'ZIP') or (e.kind == 'char' and 'PERSONAGEM') or ''
            if tag ~= '' then
                love.graphics.print(tag, LIST_X + LIST_W - love.graphics.getFont():getWidth(tag) - 10, y + 10)
            end
            love.graphics.setColor(1, 1, 1, 1)
        end
    end
    UI.center('TOQUE NA PASTA PARA ENTRAR, NO ZIP/PERSONAGEM PARA ESCOLHER', 370, 10, UI.colors.white)
    UI.center('DEPOIS TOQUE EM IMPORTAR', 388, 10, UI.colors.white)
    UI.drawButtons(self:getButtons())
end

function ImportScene:keypressed(key)
    local n = #self.entries
    if key == 'escape' then
        gotoScene('CharacterSelectScene')
    elseif key == 'backspace' then
        self:go(FSBrowse.parent(self.dir))
    elseif key == 'up' and n > 0 then
        self.sel = (self.sel - 2) % n + 1
    elseif key == 'down' and n > 0 then
        self.sel = self.sel % n + 1
    elseif key == 'return' then
        self:openSelected()
    end
    if self.sel <= self.scroll then self.scroll = self.sel - 1 end
    if self.sel > self.scroll + ROWS then self.scroll = self.sel - ROWS end
    if self.scroll < 0 then self.scroll = 0 end
end

function ImportScene:filedropped(file)
    local ok, msg = Characters.importFrom(file:getFilename())
    if ok then gotoScene('CharacterSelectScene', msg)
    else UI.toast('Falha ao importar: ' .. tostring(msg), 4, UI.colors.red) end
end

function ImportScene:directorydropped(path)
    local ok, msg = Characters.importFrom(path)
    if ok then gotoScene('CharacterSelectScene', msg)
    else UI.toast('Falha ao importar: ' .. tostring(msg), 4, UI.colors.red) end
end

function ImportScene:wheelmoved(dx, dy)
    self.scroll = math.max(0, math.min(math.max(0, #self.entries - ROWS), self.scroll - dy))
end

function ImportScene:rowAt(x, y)
    for i = 1, ROWS do
        local idx = self.scroll + i
        if self.entries[idx] and UI.inside(x, y, LIST_X, LIST_Y + (i - 1) * ROW_H, LIST_W, ROW_H - 4) then return idx end
    end
end

function ImportScene:mousepressed(x, y, button)
    if button ~= 1 then return end
    if UI.pressButtons(self:getButtons(), x, y) then return end
    if UI.inside(x, y, LIST_X, LIST_Y, LIST_W, ROWS * ROW_H) then
        self.drag = { y = y, s0 = self.scroll, moved = false, idx = self:rowAt(x, y) }
    end
end

function ImportScene:mousemoved(x, y)
    local d = self.drag
    if not d then return end
    if math.abs(y - d.y) > 10 then d.moved = true end
    if d.moved then
        local maxS = math.max(0, #self.entries - ROWS)
        self.scroll = math.max(0, math.min(maxS, d.s0 - math.floor((y - d.y) / ROW_H + 0.5)))
    end
end

function ImportScene:mousereleased(x, y, button)
    local d = self.drag
    self.drag = nil
    if not d or d.moved or not d.idx then return end
    self.sel = d.idx
    local e = self.entries[d.idx]
    if e and e.kind == 'dir' then self:openSelected() end   -- pasta comum: entra direto
end
