-- Sistema de personagens no formato Mari0 (pasta com config.json + animations*.png)
-- Layout de frames (20px de largura, lidos da esquerda para a direita):
--   Pequeno (19): 1 parado | 2-4 andar | 5 derrapar | 6 pulo | 7 morte | 8-9 escalar | 10-11 cerca | 12-16 nadar | 18-19 crescer
--   Grande  (17): 1 parado | 2-4 andar | 5 derrapar | 6 pulo | 7 tiro  | 8-9 escalar | 10-11 cerca | 12-16 nadar | 17 abaixar
-- Camadas: animationsN.png (N=0 estática; 1..3 máscaras brancas tingidas com as cores do personagem).
Characters = {}

Characters.list  = {}
Characters.cache = {}

local CLASSIC_ID = '__classic'
Characters.CLASSIC_ID = CLASSIC_ID

local F = {
    IDLE = 1, RUN = 2, SLIDE = 5, JUMP = 6, DEAD = 7, SHOOT = 7,
    CLIMB = 8, SWIM = 12, DUCK = 17,
}

local function loadData(path)
    if not love.filesystem.getInfo(path) then return nil end
    local ok, d = pcall(love.image.newImageData, path)
    if ok then return d end
    return nil
end

local function safeId(s)
    s = tostring(s or 'personagem'):gsub('[^%w%-_]', '_')
    if s == '' then s = 'personagem' end
    return s
end

---------------------------------------------------------------------------
-- Descoberta de personagens
---------------------------------------------------------------------------
-- Lê um config.json tolerando BOM e lixo depois do objeto (comum em mods do Mari0)
function Characters.parseConfig(raw)
    if type(raw) ~= 'string' then return nil end
    raw = raw:gsub('^\239\187\191', '')
    local ok, cfg = pcall(JSON.decode, raw)
    if ok and type(cfg) == 'table' then return cfg end
    local start = raw:find('{', 1, true)
    if not start then return nil end
    local depth, inStr, esc = 0, false, false
    for i = start, #raw do
        local c = raw:sub(i, i)
        if inStr then
            if esc then esc = false
            elseif c == '\\' then esc = true
            elseif c == '"' then inStr = false end
        elseif c == '"' then inStr = true
        elseif c == '{' then depth = depth + 1
        elseif c == '}' then
            depth = depth - 1
            if depth == 0 then
                local ok2, cfg2 = pcall(JSON.decode, raw:sub(start, i))
                if ok2 and type(cfg2) == 'table' then return cfg2 end
                return nil
            end
        end
    end
    return nil
end

function Characters.loadDefinition(id, dir)
    local raw = love.filesystem.read(dir .. '/config.json')
    if not raw then return nil end
    local cfg = Characters.parseConfig(raw)
    if not cfg then return nil end
    if not love.filesystem.getInfo(dir .. '/animations.png') then return nil end
    if not love.filesystem.getInfo(dir .. '/biganimations.png') then return nil end
    return { id = id, dir = dir, cfg = cfg, name = tostring(cfg.name or id) }
end

function Characters.scan()
    Characters.list = {}
    Characters.cache = {}
    table.insert(Characters.list, { id = CLASSIC_ID, name = 'Classico (original)', classic = true })

    local seen = {}
    local items = love.filesystem.getDirectoryItems('characters')
    table.sort(items)
    for _, item in ipairs(items) do
        local dir = 'characters/' .. item
        local info = love.filesystem.getInfo(dir)
        if info and info.type == 'directory' and not seen[item] then
            seen[item] = true
            local ch = Characters.loadDefinition(item, dir)
            if ch then table.insert(Characters.list, ch) end
        end
    end
end

function Characters.byId(id)
    for _, c in ipairs(Characters.list) do
        if c.id == id then return c end
    end
    return nil
end

-- Retorna o personagem selecionado, ou nil se for o clássico / inexistente.
function Characters.current()
    local ch = Characters.byId(Settings.get('character'))
    if ch and not ch.classic then return ch end
    return nil
end

function Characters.colorCount(ch)
    if ch and ch.cfg and type(ch.cfg.defaultcolors) == 'table' then
        return math.max(1, #ch.cfg.defaultcolors)
    end
    return 1
end

---------------------------------------------------------------------------
-- Composição de sprite sheets (camadas tingidas)
---------------------------------------------------------------------------
function Characters.compose(dir, prefix, colors)
    local l0 = loadData(dir .. '/' .. prefix .. '0.png')
    local layers = {}
    local complete = (l0 ~= nil) and (colors ~= nil)
    for i = 1, 3 do
        layers[i] = loadData(dir .. '/' .. prefix .. i .. '.png')
        if not layers[i] then complete = false end
    end
    if complete then
        local w, h = l0:getDimensions()
        for i = 1, 3 do
            if layers[i]:getWidth() ~= w or layers[i]:getHeight() ~= h then complete = false end
        end
        if complete then
            local out = love.image.newImageData(w, h)
            out:mapPixel(function(x, y)
                local r, g, b, a = l0:getPixel(x, y)
                if a > 0 then return r, g, b, a end
                for i = 1, 3 do
                    local lr, lg, lb, la = layers[i]:getPixel(x, y)
                    if la > 0 then
                        local c = colors[i] or { 255, 255, 255 }
                        return (c[1] / 255) * lr, (c[2] / 255) * lg, (c[3] / 255) * lb, la
                    end
                end
                return 0, 0, 0, 0
            end)
            return out
        end
    end
    return loadData(dir .. '/' .. prefix .. '.png')
end

-- size: 'small' | 'big'; variant: 'fire' ou número do conjunto de cores
function Characters.getSheet(ch, size, variant)
    local ck = ch.id .. '|' .. size .. '|' .. tostring(variant)
    local cached = Characters.cache[ck]
    if cached ~= nil then return cached or nil end

    local cfg = ch.cfg
    local prefix = (size == 'big') and 'biganimations' or 'animations'
    local colors
    if variant == 'fire' then
        colors = cfg.flowercolor
    elseif type(cfg.defaultcolors) == 'table' then
        colors = cfg.defaultcolors[variant] or cfg.defaultcolors[1]
    end

    local data = Characters.compose(ch.dir, prefix, colors)
    if not data then
        Characters.cache[ck] = false
        return nil
    end

    local qw = cfg[size .. 'quadwidth'] or 20
    local qh = cfg[size .. 'quadheight'] or ((size == 'big') and 36 or 20)
    local cx = cfg[size .. 'quadcenterX'] or math.floor(qw / 2)
    local iw, ih = data:getDimensions()
    local rows = math.max(1, math.floor(ih / qh))
    local row = rows - 1 -- última linha = versão sem arma de portal
    local n = math.max(1, math.floor(iw / qw))

    -- linha de base dos pés (frame parado): última linha com pixels visíveis
    local foot = qh
    local found = false
    for y = qh - 1, 0, -1 do
        for x = 0, qw - 1 do
            local _, _, _, a = data:getPixel(x, row * qh + y)
            if a > 0 then
                foot = y + 1
                found = true
                break
            end
        end
        if found then break end
    end

    local img = love.graphics.newImage(data)
    local quads = {}
    for i = 1, n do
        quads[i] = love.graphics.newQuad((i - 1) * qw, row * qh, qw, qh, iw, ih)
    end

    local sheet = { img = img, quads = quads, n = n, qw = qw, qh = qh, cx = cx, foot = foot }
    Characters.cache[ck] = sheet
    return sheet
end

---------------------------------------------------------------------------
-- Escolha de frame
---------------------------------------------------------------------------
local function cycle(t, fps, first, count)
    return first + (math.floor(t * fps) % count)
end

-- Retorna size('small'|'big'), fire(bool), frame
function Characters.pickFrame(ps, mario)
    local gs = ps.currentState
    local pstate = mario.player.playerState
    local pos = mario.position
    local t = love.timer.getTime()
    local vx, vy = 0, 0
    if mario:has('moving_component') then
        vx = mario.moving_component.velocity.x
        vy = mario.moving_component.velocity.y
    end

    local big = pstate ~= PLAYER_STATE.SMALL_MARIO
    local fire = pstate == PLAYER_STATE.FIRE_MARIO

    -- morte
    if gs == ANIMATION_STATE.GAMEOVER then
        return 'small', false, F.DEAD
    end

    -- animações de crescer/encolher/virar fogo (jogador congelado com animation_component)
    if mario:has('frozen_component') and mario:has('animation_component') then
        local alt = (math.floor(t * 12) % 2 == 0)
        local ids = mario.animation_component.frameIDs
        if ids and ids[1] == 350 then
            return 'big', alt, F.IDLE            -- virando fogo: alterna cores
        end
        if pos.scale.y > SCALED_CUBE_SIZE then
            return (alt and 'big' or 'small'), false, F.IDLE
        end
    end

    local size = big and 'big' or 'small'

    if gs == ANIMATION_STATE.STANDING then
        return size, fire, F.IDLE
    elseif gs == ANIMATION_STATE.WALKING then
        local fps = math.min(18, 6 + math.abs(vx) * 2.2)
        return size, fire, cycle(t, fps, F.RUN, 3)
    elseif gs == ANIMATION_STATE.DRIFTING then
        return size, fire, F.SLIDE
    elseif gs == ANIMATION_STATE.JUMPING then
        return size, fire, F.JUMP
    elseif gs == ANIMATION_STATE.DUCKING then
        if big then return size, fire, F.DUCK end
        return size, fire, F.IDLE
    elseif gs == ANIMATION_STATE.SWIMMING then
        return size, fire, cycle(t, 8, F.SWIM, 5)
    elseif gs == ANIMATION_STATE.SWIMMING_JUMP then
        return size, fire, cycle(t, 16, F.SWIM, 5)
    elseif gs == ANIMATION_STATE.SWIMMING_WALK then
        return size, fire, cycle(t, 5, F.RUN, 3)
    elseif gs == ANIMATION_STATE.LAUNCH_FIREBALL then
        if big then return size, fire, F.SHOOT end
        return size, fire, F.IDLE
    elseif gs == ANIMATION_STATE.CLIMBING then
        if math.abs(vy) > 0.05 then
            return size, fire, cycle(t, 6, F.CLIMB, 2)
        end
        return size, fire, F.CLIMB
    elseif gs == ANIMATION_STATE.SLIDING then
        return size, fire, F.CLIMB
    end
    return size, fire, F.IDLE
end

---------------------------------------------------------------------------
-- Desenho do jogador (chamado pelo RenderSystem). Retorna true se desenhou.
---------------------------------------------------------------------------
local STAR_COLORS = {
    { 1, 1, 1 }, { 1, 0.55, 0.55 }, { 0.6, 1, 0.6 }, { 0.6, 0.8, 1 },
}

function Characters.drawPlayer(ps, mario)
    local ch = Characters.current()
    if not ch then return false end

    local tex = mario.texture
    if not tex:isVisible() then return true end

    local size, fire, frame = Characters.pickFrame(ps, mario)
    local variant = fire and 'fire' or (Settings.get('colorSet') or 1)
    local sheet = Characters.getSheet(ch, size, variant)
    if not sheet then return false end

    local quad = sheet.quads[frame] or sheet.quads[1]
    local pos = mario.position
    local camX = CameraInstance:getCameraX()
    local camY = CameraInstance:getCameraY()
    local cx = pos.position.x + pos.scale.x / 2 - camX
    local bottom = pos.position.y + pos.scale.y - camY
    local flip = tex:isHorizontalFlipped()
    local s = CUBE_SCALE_FACTOR

    if ps:isSuperStar() then
        local c = STAR_COLORS[(math.floor(love.timer.getTime() * 14) % #STAR_COLORS) + 1]
        love.graphics.setColor(c[1], c[2], c[3], 1)
    else
        love.graphics.setColor(1, 1, 1, 1)
    end

    love.graphics.draw(sheet.img, quad, math.floor(cx), math.floor(bottom), 0,
        flip and -s or s, s, sheet.cx, sheet.foot)
    love.graphics.setColor(1, 1, 1, 1)
    return true
end

-- Desenho genérico para telas de menu/seleção: x,y = pés centralizados.
function Characters.drawPreview(ch, size, frame, x, y, scale, flip, colorSet)
    local sheet = Characters.getSheet(ch, size, colorSet or 1)
    if not sheet then return end
    local quad = sheet.quads[frame] or sheet.quads[1]
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(sheet.img, quad, math.floor(x), math.floor(y), 0,
        flip and -scale or scale, scale, sheet.cx, sheet.foot)
end

---------------------------------------------------------------------------
-- Importação (pasta ou .zip no formato Mari0)
---------------------------------------------------------------------------
local MOUNT = 'import_tmp'
local mountCounter = 0

local function findConfigDir(dir, depth)
    if love.filesystem.getInfo(dir .. '/config.json') then return dir end
    if depth <= 0 then return nil end
    for _, item in ipairs(love.filesystem.getDirectoryItems(dir)) do
        local sub = dir .. '/' .. item
        local info = love.filesystem.getInfo(sub)
        if info and info.type == 'directory' then
            local r = findConfigDir(sub, depth - 1)
            if r then return r end
        end
    end
    return nil
end

local function baseName(path)
    local name = tostring(path):gsub('\\', '/'):match('([^/]+)/*$') or 'personagem'
    return (name:gsub('%.[zZ][iI][pP]$', ''))
end

-- source = caminho (string) arrastado/escolhido, ou FileData/File de um .zip. Retorna ok, mensagem
function Characters.importFrom(source)
    local srcName
    if type(source) == 'string' then
        srcName = baseName(source)
    else
        srcName = baseName(source:getFilename() or 'personagem')
    end
    mountCounter = mountCounter + 1
    local mount = MOUNT .. mountCounter
    local okMount, res = pcall(love.filesystem.mount, source, mount)
    if not okMount or not res then
        return false, 'Nao consegui abrir: ' .. srcName
    end

    local result, message = false, 'config.json nao encontrado'
    local cfgDir = findConfigDir(mount, 3)
    if cfgDir then
        local cfg = Characters.parseConfig(love.filesystem.read(cfgDir .. '/config.json'))
        if cfg then
            local id = safeId((cfgDir == mount) and srcName or baseName(cfgDir))
            local target = 'characters/' .. id
            love.filesystem.createDirectory(target)
            local copied = 0
            for _, item in ipairs(love.filesystem.getDirectoryItems(cfgDir)) do
                local lower = item:lower()
                local info = love.filesystem.getInfo(cfgDir .. '/' .. item)
                if info and info.type == 'file' and lower ~= 'portalgun.png'
                    and (lower:match('%.png$') or lower == 'config.json') then
                    local data = love.filesystem.read(cfgDir .. '/' .. item)
                    if data then
                        love.filesystem.write(target .. '/' .. item, data)
                        copied = copied + 1
                    end
                end
            end
            if copied > 0 and love.filesystem.getInfo(target .. '/animations.png')
                and love.filesystem.getInfo(target .. '/biganimations.png') then
                result, message = true, id
            else
                message = 'faltam animations.png / biganimations.png'
            end
        else
            message = 'config.json invalido'
        end
    end

    if not pcall(love.filesystem.unmount, source) and type(source) ~= 'string' then
        pcall(love.filesystem.unmount, source:getFilename())
    end
    if result then
        Characters.scan()
    end
    return result, message
end

-- Importa uma pasta real do aparelho (lida com io.open). Procura config.json na pasta ou numa subpasta direta.
function Characters.importFromRealFolder(dir)
    local cfgDir
    if FSBrowse.hasConfig(dir) then
        cfgDir = dir
    else
        for _, e in ipairs(FSBrowse.list(dir) or {}) do
            if e.kind == 'char' then cfgDir = FSBrowse.join(dir, e.name) break end
        end
    end
    if not cfgDir then return false, 'config.json nao encontrado' end

    local cfg = Characters.parseConfig(FSBrowse.readFile(FSBrowse.join(cfgDir, 'config.json')))
    if not cfg then return false, 'config.json invalido' end

    local id = safeId(baseName(cfgDir))
    local target = 'characters/' .. id
    love.filesystem.createDirectory(target)
    local files = FSBrowse.listFiles(cfgDir)
    local copied = 0
    for _, name in ipairs(files or {}) do
        local lower = name:lower()
        if lower ~= 'portalgun.png' and (lower:match('%.png$') or lower == 'config.json') then
            local data = FSBrowse.readFile(FSBrowse.join(cfgDir, name))
            if data then
                love.filesystem.write(target .. '/' .. name, data)
                copied = copied + 1
            end
        end
    end
    if copied > 0 and love.filesystem.getInfo(target .. '/animations.png')
        and love.filesystem.getInfo(target .. '/biganimations.png') then
        Characters.scan()
        return true, id
    end
    return false, 'faltam animations.png / biganimations.png'
end
