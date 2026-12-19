-- Dados do editor: temas, itens, inimigos, carimbos (stamps)
Tiles = {}

Tiles.SHEET_COLS = 48   -- BlockTileSheet: 48 colunas x 22 linhas (tiles de 16px com 1px de margem)
Tiles.EMPTY = -1

-- Cada tema ocupa uma região de 16x11 tiles da sheet: id = (linha+dy)*48 + (coluna+dx)
Tiles.themes = {
    { key = 'OVERWORLD',   name = 'SUPERFICIE',  dx = 0,  dy = 0,  levelType = 'OVERWORLD',   bg = 'BLUE'  },
    { key = 'UNDERGROUND', name = 'SUBTERRANEO', dx = 16, dy = 0,  levelType = 'UNDERGROUND', bg = 'BLACK' },
    { key = 'UNDERWATER',  name = 'SUBMERSO',    dx = 32, dy = 0,  levelType = 'UNDERWATER',  bg = 'BLUE'  },
    { key = 'CASTLE',      name = 'CASTELO',     dx = 0,  dy = 11, levelType = 'CASTLE',      bg = 'BLACK' },
}

function Tiles.themeIndexByKey(key)
    for i, t in ipairs(Tiles.themes) do
        if t.key == key then return i end
    end
    return 1
end

function Tiles.themedId(baseId, themeIndex)
    local t = Tiles.themes[themeIndex] or Tiles.themes[1]
    return baseId + t.dx + t.dy * Tiles.SHEET_COLS
end

-- Itens que ficam dentro de blocos (camada "itens"). IDs-base do tema Superficie.
-- Um item colocado numa celula vazia vira um bloco invisivel (bloco escondido).
Tiles.items = {
    { name = 'COGUMELO/FLOR', id = 608, fixed = true, col = 32, row = 12 },
    { name = 'ESTRELA',       id = 96,  col = 0, row = 2 },
    { name = '1UP',           id = 52,  col = 4, row = 1 },
    { name = 'MOEDAS',        id = 144, col = 0, row = 3 },
    { name = 'CIPO',          id = 148, col = 4, row = 3 },
}

-- Inimigos: ids validos extraidos das fases originais (EnemySpriteSheet: 35 colunas, tiles 16px sem margem)
Tiles.enemies = {
    { name = 'GOOMBA',       id = 70  },
    { name = 'GOOMBA SUB.',  id = 175 },
    { name = 'GOOMBA CAST.', id = 385 },
    { name = 'KOOPA',        id = 38,  tall = true },
    { name = 'KOOPA SUB.',   id = 143, tall = true },
    { name = 'KOOPA VERM.',  id = 455, tall = true },
    { name = 'PARATROOPA',   id = 40,  tall = true },
    { name = 'PARATR. SUB.', id = 355, tall = true },
    { name = 'PLANTA',       id = 44,  tall = true },
    { name = 'PLANTA SUB.',  id = 149, tall = true },
    { name = 'PLANTA CAST.', id = 359, tall = true },
    { name = 'BUZZY',        id = 87  },
    { name = 'BUZZY SUB.',   id = 192 },
    { name = 'BUZZY CAST.',  id = 402 },
    { name = 'BLOOPER',      id = 258, tall = true },
    { name = 'CHEEP',        id = 291 },
    { name = 'CHEEP VERM.',  id = 498 },
    { name = 'LAKITU',       id = 50,  tall = true },
    { name = 'HAMMER BRO',   id = 56,  tall = true },
    { name = 'HAMMER SUB.',  id = 371, tall = true },
    { name = 'BOLHA LAVA',   id = 504 },
    { name = 'BOWSER',       id = 61,  big = true },
}

function Tiles.enemyInfo(id)
    for _, e in ipairs(Tiles.enemies) do
        if e.id == id then return e end
    end
    return nil
end

-- Carimbos (stamps). Cada camada = matriz de linhas; -1 = transparente. IDs-base (Superficie).
local function pipe(h, name)
    local fg = { { 150, 151 } }
    for _ = 2, h do fg[#fg + 1] = { 198, 199 } end
    return { name = name, w = 2, h = h, fg = fg }
end

local function stairs(n, up)
    local fg = {}
    for r = 1, n do
        local row = {}
        for c = 1, n do
            local col = up and c or (n - c + 1)
            row[c] = (col >= n - r + 1) and 197 or -1
        end
        fg[r] = row
    end
    return fg
end

Tiles.stamps = {
    pipe(2, 'CANO 2'),
    pipe(3, 'CANO 3'),
    pipe(4, 'CANO 4'),
    pipe(5, 'CANO 5'),
    { name = 'ESCADA SOBE', w = 5, h = 5, fg = stairs(5, true) },
    { name = 'ESCADA DESCE', w = 5, h = 5, fg = stairs(5, false) },
    { name = 'FILEIRA ?/TIJOLO', w = 5, h = 1, fg = { { 289, 192, 289, 192, 289 } } },
    { name = '5 MOEDAS', w = 5, h = 1, fg = { { 144, 144, 144, 144, 144 } } },
    { name = 'NUVEM', w = 3, h = 2, bg = { { 205, 206, 207 }, { 253, 254, 255 } } },
    { name = 'NUVEM LONGA', w = 5, h = 2, bg = { { 205, 206, 206, 206, 207 }, { 253, 254, 254, 254, 255 } } },
    { name = 'ARBUSTO', w = 3, h = 1, bg = { { 301, 302, 303 } } },
    { name = 'ARBUSTO LONGO', w = 5, h = 1, bg = { { 301, 302, 302, 302, 303 } } },
}

do
    local ok, extra = pcall(require, 'synz.stamps_data')
    if ok and type(extra) == 'table' then
        for _, s in ipairs(extra) do
            table.insert(Tiles.stamps, s)
        end
    end
end

-- Tile sheet helpers (usados pelo editor para desenhar)
function Tiles.blockQuad(sheetImg, id)
    local col = id % Tiles.SHEET_COLS
    local row = math.floor(id / Tiles.SHEET_COLS)
    return love.graphics.newQuad(1 + col * 17, 1 + row * 17, 16, 16, sheetImg:getDimensions())
end

function Tiles.enemyQuad(sheetImg, id, h, w)
    local col = id % 35
    local row = math.floor(id / 35)
    return love.graphics.newQuad(1 + col * 16, 1 + row * 16, w or 16, h or 16, sheetImg:getDimensions())
end
