-- Navegacao em pastas reais do aparelho (usa o shell via io.popen).
-- No Android precisa da permissao "Acesso a todos os arquivos" (o build do GitHub Actions ja declara).
FSBrowse = {}

local function safe(path)
    return type(path) == 'string' and path ~= '' and not path:find('["`$\\\n]')
end

function FSBrowse.join(dir, name)
    if dir:sub(-1) == '/' then return dir .. name end
    return dir .. '/' .. name
end

function FSBrowse.parent(dir)
    local p = dir:gsub('/+$', ''):match('^(.*)/[^/]*$')
    if p == nil or p == '' then return '/' end
    return p
end

function FSBrowse.home()
    if love.system.getOS() == 'Android' then return '/storage/emulated/0' end
    return os.getenv('HOME') or os.getenv('USERPROFILE') or '/'
end

-- Retorna lista de { name, kind } ou nil, erro. kind: 'dir' | 'char' (pasta com config.json) | 'zip' | 'file'
function FSBrowse.list(dir)
    if not safe(dir) then return nil, 'caminho invalido' end
    local script = 'cd "' .. dir .. '" 2>/dev/null && for f in *; do [ -e "$f" ] || continue; ' ..
        'if [ -d "$f" ]; then if [ -f "$f/config.json" ]; then echo "C:$f"; else echo "D:$f"; fi; ' ..
        'else echo "F:$f"; fi; done'
    local ok, h = pcall(io.popen, script)
    if not ok or not h then return nil, 'sem acesso ao shell' end
    local out = {}
    for line in h:lines() do
        local tag, name = line:match('^(%u):(.+)$')
        if tag then
            local kind
            if tag == 'D' then kind = 'dir'
            elseif tag == 'C' then kind = 'char'
            elseif name:lower():match('%.zip$') then kind = 'zip' end
            if kind then out[#out + 1] = { name = name, kind = kind } end
        end
    end
    h:close()
    local order = { char = 1, dir = 2, zip = 3 }
    table.sort(out, function(a, b)
        if order[a.kind] ~= order[b.kind] then return order[a.kind] < order[b.kind] end
        return a.name:lower() < b.name:lower()
    end)
    return out
end

function FSBrowse.readFile(path)
    local f = io.open(path, 'rb')
    if not f then return nil end
    local d = f:read('*a')
    f:close()
    return d
end

function FSBrowse.hasConfig(dir)
    local f = io.open(FSBrowse.join(dir, 'config.json'), 'rb')
    if f then f:close() return true end
    return false
end

-- nomes de todos os arquivos (nao pastas) de uma pasta
function FSBrowse.listFiles(dir)
    if not safe(dir) then return nil end
    local ok, h = pcall(io.popen, 'cd "' .. dir .. '" 2>/dev/null && for f in *; do [ -f "$f" ] && echo "$f"; done')
    if not ok or not h then return nil end
    local out = {}
    for line in h:lines() do out[#out + 1] = line end
    h:close()
    return out
end
