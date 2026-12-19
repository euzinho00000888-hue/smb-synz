-- Cache de arquivos do jogo em memoria.
-- No Android o .love fica numa copia em cache e as leituras tardias de arquivos de dentro dele podem falhar
-- ("Could not open file ... (not found)"). Lemos tudo que e carregado depois da inicializacao logo no começo.
DataCache = { files = {}, count = 0 }

local realRead = love.filesystem.read
local realNewImageData = love.image.newImageData

local function walk(dir, filter)
    for _, item in ipairs(love.filesystem.getDirectoryItems(dir)) do
        local path = dir .. '/' .. item
        local info = love.filesystem.getInfo(path)
        if info then
            if info.type == 'directory' then
                walk(path, filter)
            elseif info.type == 'file' and filter(path) then
                local data = realRead(path)
                if data then
                    DataCache.files[path] = data
                    DataCache.count = DataCache.count + 1
                end
            end
        end
    end
end

function DataCache.preload()
    walk('assets/data', function(p) return p:match('%.csv$') or p:match('%.json$') end)
    walk('assets/sprites/blocks', function(p) return p:match('%.blockmap$') end)
    walk('characters', function(p) return p:match('%.png$') or p:match('%.json$') end)
end

love.filesystem.read = function(name, ...)
    if type(name) == 'string' and select('#', ...) == 0 then
        local d = DataCache.files[name]
        if d then return d, #d end
    end
    return realRead(name, ...)
end

love.image.newImageData = function(a, ...)
    if type(a) == 'string' and select('#', ...) == 0 then
        local d = DataCache.files[a]
        if d then return realNewImageData(love.filesystem.newFileData(d, a)) end
    end
    return realNewImageData(a, ...)
end
