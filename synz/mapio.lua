-- Leitura/escrita de mapas customizados (mesmo formato CSV + properties.json das fases originais)
MapIO = {}

MapIO.DIR      = 'maps'
MapIO.HEIGHT   = 15
MapIO.MIN_W    = 30
MapIO.MAX_W    = 400
MapIO.LAYERS   = { 'bg', 'fg', 'ab', 'en', 'co' }
MapIO.FILES    = {
    fg = 'Foreground', bg = 'Background', ab = 'Above_Foreground',
    en = 'Enemies', co = 'Collectibles', ug = 'Underground',
}

local EMPTY = -1
local GROUND_ROWS = { 14, 15 } -- linhas (1-based) do chao padrao

function MapIO.sanitizeName(name)
    name = tostring(name or ''):gsub('[^%w%-_]', '_')
    if name == '' then name = 'mapa' end
    return name:sub(1, 24)
end

local function emptyLayer(w, h)
    local layer = {}
    for y = 1, h do
        local row = {}
        for x = 1, w do row[x] = EMPTY end
        layer[y] = row
    end
    return layer
end

function MapIO.fillGround(map, x1, x2)
    local id = Tiles.themedId(384, map.theme)
    for _, y in ipairs(GROUND_ROWS) do
        for x = x1, x2 do
            map.layers.fg[y][x] = id
        end
    end
end

function MapIO.new(name, width, themeIndex)
    width = math.max(MapIO.MIN_W, math.min(MapIO.MAX_W, math.floor(width or 120)))
    themeIndex = themeIndex or 1
    local theme = Tiles.themes[themeIndex]
    local map = {
        name = MapIO.sanitizeName(name),
        w = width,
        h = MapIO.HEIGHT,
        theme = themeIndex,
        levelType = theme.levelType,
        bgColor = theme.bg,
        start = { x = 2, y = 12 },
        layers = {},
    }
    for _, key in ipairs(MapIO.LAYERS) do
        map.layers[key] = emptyLayer(width, map.h)
    end
    MapIO.fillGround(map, 1, width)
    return map
end

function MapIO.inBounds(map, x, y)
    return x >= 1 and y >= 1 and x <= map.w and y <= map.h
end

-- Redimensiona o mapa (mantém o conteúdo à esquerda)
function MapIO.resize(map, newW)
    newW = math.max(MapIO.MIN_W, math.min(MapIO.MAX_W, math.floor(newW)))
    if newW == map.w then return end
    for _, key in ipairs(MapIO.LAYERS) do
        local layer = map.layers[key]
        for y = 1, map.h do
            local row = layer[y]
            if newW > map.w then
                for x = map.w + 1, newW do row[x] = EMPTY end
            else
                for x = map.w, newW + 1, -1 do row[x] = nil end
            end
        end
    end
    local old = map.w
    map.w = newW
    if newW > old then MapIO.fillGround(map, old + 1, newW) end
    if map.start.x > newW then map.start.x = 2 end
end

-- Cola um carimbo com o canto superior esquerdo em (x, y), 1-based.
function MapIO.pasteStamp(map, stamp, x, y)
    if stamp.h >= map.h then y = 1 end
    for _, key in ipairs({ 'bg', 'fg', 'ab' }) do
        local rows = stamp[key]
        if rows then
            for r = 1, #rows do
                for c = 1, #rows[r] do
                    local v = rows[r][c]
                    local tx, ty = x + c - 1, y + r - 1
                    if v ~= EMPTY and MapIO.inBounds(map, tx, ty) then
                        map.layers[key][ty][tx] = Tiles.themedId(v, map.theme)
                    end
                end
            end
        end
    end
end

---------------------------------------------------------------------------
-- Disco
---------------------------------------------------------------------------
local function csvOf(layer, w, h)
    local rows = {}
    for y = 1, h do
        local cells = {}
        for x = 1, w do cells[x] = tostring(layer[y][x]) end
        rows[y] = table.concat(cells, ',')
    end
    return table.concat(rows, '\n') .. '\n'
end

function MapIO.dirOf(name)
    return MapIO.DIR .. '/' .. name
end

function MapIO.propertiesPath(name)
    return MapIO.dirOf(name) .. '/' .. name .. '_properties.json'
end

function MapIO.save(map)
    local name = map.name
    local dir = MapIO.dirOf(name)
    love.filesystem.createDirectory(MapIO.DIR)
    love.filesystem.createDirectory(dir)

    for key, suffix in pairs(MapIO.FILES) do
        local layer = map.layers[key] or emptyLayer(map.w, map.h)
        local ok, err = love.filesystem.write(dir .. '/' .. name .. '_' .. suffix .. '.csv', csvOf(layer, map.w, map.h))
        if not ok then return false, err end
    end

    local props = {
        PLAYER_START = { map.start.x, map.start.y },
        CAMERA_START = { 0, 0 },
        CAMERA_MAX = math.max(0, map.w - 25),
        LEVEL_TYPE = map.levelType,
        NEXT_LEVEL = { 0, 0 },
        BACKGROUND_COLOR = map.bgColor,
        FLOATING_TEXT = {},
        WARP_PIPE = {},
        MOVING_PLATFORM = {},
        FIRE_BAR = {},
        VINE = {},
        PLATFORM_LEVEL = {},
    }
    local ok, err = love.filesystem.write(MapIO.propertiesPath(name), JSON.encode(props))
    if not ok then return false, err end

    local meta = { name = name, w = map.w, theme = map.theme, version = 1 }
    love.filesystem.write(dir .. '/meta.json', JSON.encode(meta))
    return true
end

local function parseCsv(path)
    local raw = love.filesystem.read(path)
    if not raw then return nil end
    local rows = {}
    for line in raw:gmatch('[^\r\n]+') do
        local row = {}
        for word in line:gmatch('([^,]+)') do
            row[#row + 1] = tonumber(word) or EMPTY
        end
        rows[#rows + 1] = row
    end
    return rows
end

function MapIO.exists(name)
    return love.filesystem.getInfo(MapIO.propertiesPath(name)) ~= nil
end

function MapIO.list()
    local names = {}
    local items = love.filesystem.getDirectoryItems(MapIO.DIR)
    table.sort(items)
    for _, item in ipairs(items) do
        local info = love.filesystem.getInfo(MapIO.DIR .. '/' .. item)
        if info and info.type == 'directory' and MapIO.exists(item) then
            names[#names + 1] = item
        end
    end
    return names
end

function MapIO.load(name)
    local dir = MapIO.dirOf(name)
    local rawProps = love.filesystem.read(MapIO.propertiesPath(name))
    if not rawProps then return nil, 'mapa nao encontrado' end
    local ok, props = pcall(JSON.decode, rawProps)
    if not ok or type(props) ~= 'table' then return nil, 'properties invalido' end

    local fg = parseCsv(dir .. '/' .. name .. '_Foreground.csv')
    if not fg or #fg == 0 then return nil, 'foreground invalido' end
    local w = #fg[1]
    local h = #fg

    local themeIndex = Tiles.themeIndexByKey(props.LEVEL_TYPE)
    local rawMeta = love.filesystem.read(dir .. '/meta.json')
    if rawMeta then
        local okM, meta = pcall(JSON.decode, rawMeta)
        if okM and type(meta) == 'table' and meta.theme then themeIndex = meta.theme end
    end

    local map = {
        name = name, w = w, h = MapIO.HEIGHT, theme = themeIndex,
        levelType = props.LEVEL_TYPE or 'OVERWORLD',
        bgColor = props.BACKGROUND_COLOR or 'BLUE',
        start = { x = (props.PLAYER_START or {})[1] or 2, y = (props.PLAYER_START or {})[2] or 12 },
        layers = {},
    }
    for _, key in ipairs(MapIO.LAYERS) do
        local rows = parseCsv(dir .. '/' .. name .. '_' .. MapIO.FILES[key] .. '.csv')
        local layer = emptyLayer(w, map.h)
        if rows then
            for y = 1, math.min(map.h, #rows) do
                for x = 1, math.min(w, #rows[y]) do
                    layer[y][x] = rows[y][x]
                end
            end
        end
        map.layers[key] = layer
    end
    return map
end

function MapIO.delete(name)
    local dir = MapIO.dirOf(name)
    for _, item in ipairs(love.filesystem.getDirectoryItems(dir)) do
        love.filesystem.remove(dir .. '/' .. item)
    end
    return love.filesystem.remove(dir)
end

---------------------------------------------------------------------------
-- Gerador aleatório de fases
---------------------------------------------------------------------------
local ENEMY_BY_THEME = {
    { walker = 70,  shell = 38  },   -- superficie
    { walker = 175, shell = 143 },   -- subterraneo
    { walker = 291, shell = 291 },   -- submerso (cheep)
    { walker = 385, shell = 143 },   -- castelo
}

function MapIO.generate(name, width, themeIndex, seed)
    local map = MapIO.new(name, width, themeIndex)
    local rng = love.math and love.math.newRandomGenerator(seed or os.time()) or nil
    local function rnd(a, b)
        if rng then return rng:random(a, b) end
        return math.random(a, b)
    end
    local th = themeIndex or 1
    local en = ENEMY_BY_THEME[th] or ENEMY_BY_THEME[1]
    local fgL, enL, coL = map.layers.fg, map.layers.en, map.layers.co
    local ground = Tiles.themedId(384, th)
    local solid = Tiles.themedId(197, th)
    local brick = Tiles.themedId(289, th)
    local qblock = Tiles.themedId(192, th)
    local coin = Tiles.themedId(144, th)
    local endX = map.w - 20

    local function stamp(s, x, y) MapIO.pasteStamp(map, s, x, y) end
    local pipes = { Tiles.stamps[1], Tiles.stamps[2], Tiles.stamps[3] }

    local x = 10
    while x < endX - 8 do
        local pick = rnd(1, 10)
        if pick <= 2 then
            -- buraco
            local gap = rnd(2, 4)
            for _, y in ipairs(GROUND_ROWS) do
                for gx = x, x + gap - 1 do fgL[y][gx] = EMPTY end
            end
            x = x + gap + rnd(4, 7)
        elseif pick <= 4 then
            -- cano (com ou sem inimigo ao lado)
            local p = pipes[rnd(1, #pipes)]
            stamp(p, x, 14 - p.h)
            x = x + 2 + rnd(4, 8)
        elseif pick <= 6 then
            -- fileira de blocos flutuantes com itens
            local len = rnd(3, 5)
            for i = 0, len - 1 do
                local bx = x + i
                if (i % 2) == 1 then
                    fgL[10][bx] = qblock
                    local r = rnd(1, 10)
                    coL[10][bx] = (r <= 6) and Tiles.themedId(144, 1) or ((r <= 9) and 608 or Tiles.themedId(96, 1))
                else
                    fgL[10][bx] = brick
                end
            end
            -- inimigo embaixo
            if rnd(1, 2) == 1 then enL[13][x + len + 1] = en.walker end
            x = x + len + rnd(4, 7)
        elseif pick <= 8 then
            -- escada
            local n = rnd(3, 5)
            for i = 1, n do
                for r = 0, i - 1 do fgL[13 - r][x + i - 1] = solid end
            end
            x = x + n + rnd(4, 7)
        else
            -- inimigos e moedas
            local n = rnd(1, 3)
            for i = 1, n do
                local ex = x + (i - 1) * 3
                if rnd(1, 4) == 1 and th ~= 3 then
                    enL[12][ex] = en.shell
                else
                    enL[13][ex] = en.walker
                end
            end
            if rnd(1, 2) == 1 then
                for i = 0, 3 do fgL[9][x + 2 + i] = coin end
            end
            x = x + n * 3 + rnd(4, 7)
        end
    end

    -- chao garantido na reta final + bandeira/castelo
    MapIO.fillGround(map, endX - 2, map.w)
    for _, s in ipairs(Tiles.stamps) do
        if s.name:find('Fim de fase', 1, true) then
            MapIO.pasteStamp(map, s, map.w - s.w + 1, 1)
            break
        end
    end
    -- limpa inimigos que caíram em cima de buracos/estruturas da área final
    for y = 1, map.h do
        for ex = endX - 2, map.w do enL[y][ex] = EMPTY end
    end
    return map
end
