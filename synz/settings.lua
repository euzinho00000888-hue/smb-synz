-- Configurações persistentes do SMB SYNZ'Z Remaster (salvas em settings.json no diretório de save)
Settings = {}

Settings.file = 'settings.json'
Settings.data = {}
Settings.defaults = {
    character     = 'mario',   -- id do personagem ('__classic' = sprites originais do jogo)
    colorSet      = 1,         -- 1..4 (defaultcolors do personagem)
    gravity       = 1.0,       -- multiplicador de gravidade
    speed         = 1.0,       -- multiplicador de aceleração do jogador
    infiniteLives = false,
    showFps       = false,
    fullscreen    = false,
    lastMap       = '',
    lastImportDir = '',        -- ultima pasta usada no importador de personagens
    touchControls = 'auto',    -- 'auto' | 'on' | 'off' (controles de toque na tela)
}

Settings.base = nil

function Settings.load()
    local d = {}
    for k, v in pairs(Settings.defaults) do d[k] = v end
    local raw = love.filesystem.read(Settings.file)
    if raw then
        local ok, t = pcall(JSON.decode, raw)
        if ok and type(t) == 'table' then
            for k, v in pairs(t) do d[k] = v end
        end
    end
    Settings.data = d
end

function Settings.save()
    pcall(function()
        love.filesystem.write(Settings.file, JSON.encode(Settings.data))
    end)
end

function Settings.get(key)
    return Settings.data[key]
end

function Settings.set(key, value)
    Settings.data[key] = value
    Settings.save()
end

-- Aplica gravidade / velocidade nas constantes globais do jogo base.
function Settings.applyGameplay()
    if not Settings.base then
        Settings.base = {
            GRAVITY = GRAVITY,
            MARIO_ACCELERATION_X = MARIO_ACCELERATION_X,
        }
    end
    GRAVITY = Settings.base.GRAVITY * (Settings.data.gravity or 1)
    MARIO_ACCELERATION_X = Settings.base.MARIO_ACCELERATION_X * (Settings.data.speed or 1)
end
