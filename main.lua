Concord = require 'libraries.concord'
Object  = require 'libraries.classic'
Input   = require 'libraries.boipushy.Input'
JSON    = require 'libraries.json'
MAX_FPS = 60
MUTED   = false

function love.load()
    require 'synz.datacache'
    DataCache.preload()
    require 'globals'
    require 'assets'
    require 'AABBCollision'
    
    love.graphics.setDefaultFilter("nearest", "nearest")
    love.window.setMode(SCREEN_WIDTH, SCREEN_HEIGHT, {resizable = true, minwidth = 400, minheight = 240})
    local icon = love.image.newImageData('assets/icon.png')
    love.window.setIcon(icon)
    love.window.setTitle("Super Mario Bros SYNZ'Z Remaster")

    -- módulos do Remaster
    require 'synz.settings'
    require 'synz.tiles'
    require 'synz.mapio'
    require 'synz.characters'
    require 'synz.ui'
    require 'synz.touch'
    require 'synz.fsbrowse'
    Settings.load()
    Settings.applyGameplay()
    Characters.scan()
    Screen.init()
    Touch.init()

    local object_files = {}
    recursiveEnumerate('objects', object_files)
    requireFiles(object_files)

    local component_files = {}
    recursiveEnumerate('components', component_files)
    requireFiles(component_files)

    local system_files = {}
    recursiveEnumerate('systems', system_files)
    requireFiles(system_files)

    local scene_files = {}
    recursiveEnumerate('scenes', scene_files)
    requireFiles(scene_files)

    input = Input()
    initInput()

    CameraInstance = Camera()
    CommandScheduler = CommandScheduler()
    MapInstance = Map()
    MapInstance:loadBlockIDS()
    MapInstance:loadEnemyIDS()
    MapInstance:loadPlayerIDS()
    MapInstance:loadIrregularBlockReferences()
    setMusicVolume(1.0)
    setSoundVolume(1.0)

    if Settings.get('fullscreen') then
        love.window.setFullscreen(true, 'desktop')
    end

    gotoScene('SynzMenuScene')
end

function love.update(dt)
    UI.updateToasts(dt)
    Touch.update()
    CurrentScene:update(dt)
    CommandScheduler:run()
    if input:released('MAKE_SCREENSHOT') then
        --Uncomment if you want to make screenshot
        --love.graphics.captureScreenshot(os.time() .. ".png")
    end

    if input:released('TOGGLE_MUTE') and not TypingText then
        MUTED = not MUTED
        if MUTED then
            setMusicVolume(0.0)
            setSoundVolume(0.0)
        else
            setMusicVolume(1.0)
            setSoundVolume(1.0)
        end
    end
end

function love.draw()
    -- desenha tudo num canvas fixo (800x480) e escala para a janela
    Screen.beginFrame()
    CurrentScene:draw()
    UI.drawToasts()
    Screen.endFrame()
    Touch.draw()
    if Settings.get('showFps') then
        love.graphics.setFont(NORMAL_FONT_10)
        love.graphics.setColor(1, 1, 0, 1)
        love.graphics.print('FPS ' .. love.timer.getFPS(), 4, 4)
        love.graphics.setColor(1, 1, 1, 1)
    end
end

---------------------------------------------------------------------------
-- Tela virtual (canvas 800x480 escalado, janela redimensionável / tela cheia)
---------------------------------------------------------------------------
Screen = { scale = 1, ox = 0, oy = 0 }

function Screen.init()
    Screen.canvas = love.graphics.newCanvas(SCREEN_WIDTH, SCREEN_HEIGHT)
    Screen.canvas:setFilter('nearest', 'nearest')
    Screen.update()
end

-- area util da janela (evita notch / barra de status no celular)
function Screen.safe()
    local w, h = love.graphics.getDimensions()
    if love.window.getSafeArea then
        local ok, sx, sy, sw, sh = pcall(love.window.getSafeArea)
        if ok and sw and sw > 0 and sh > 0 then return sx, sy, sw, sh end
    end
    return 0, 0, w, h
end

function Screen.update()
    local sx, sy, w, h = Screen.safe()
    local s = math.min(w / SCREEN_WIDTH, h / SCREEN_HEIGHT)
    if s >= 1 then s = math.max(1, math.floor(s * 4) / 4) end
    Screen.scale = s
    Screen.ox = math.floor(sx + (w - SCREEN_WIDTH * s) / 2)
    Screen.oy = math.floor(sy + (h - SCREEN_HEIGHT * s) / 2)
end

function Screen.beginFrame()
    Screen.update()
    local bg = {love.graphics.getBackgroundColor()}
    love.graphics.setCanvas(Screen.canvas)
    love.graphics.clear(bg[1], bg[2], bg[3], 1)
end

function Screen.endFrame()
    love.graphics.setCanvas()
    love.graphics.clear(0, 0, 0, 1)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(Screen.canvas, Screen.ox, Screen.oy, 0, Screen.scale, Screen.scale)
end

function Screen.toGame(x, y)
    return (x - Screen.ox) / Screen.scale, (y - Screen.oy) / Screen.scale
end

function Screen.mouse()
    local x, y = love.mouse.getPosition()
    return Screen.toGame(x, y)
end

function Screen.toggleFullscreen()
    local fs = not love.window.getFullscreen()
    love.window.setFullscreen(fs, 'desktop')
    Settings.set('fullscreen', fs)
end

---------------------------------------------------------------------------
-- Encaminhamento de eventos para a cena atual
---------------------------------------------------------------------------
local function forward(name, ...)
    local scene = CurrentScene
    if scene and scene[name] then
        return scene[name](scene, ...)
    end
end

love.keypressed = function(key, scancode, isrepeat)
    if key == 'f11' then
        Screen.toggleFullscreen()
        return
    elseif key == 'f12' then
        love.graphics.captureScreenshot('synz_' .. os.time() .. '.png')
        UI.toast('Screenshot salvo na pasta de save')
        return
    end
    forward('keypressed', key, scancode, isrepeat)
end

love.textinput = function(t) forward('textinput', t) end

love.mousepressed = function(x, y, button)
    local gx, gy = Screen.toGame(x, y)
    forward('mousepressed', gx, gy, button)
end

love.mousereleased = function(x, y, button)
    local gx, gy = Screen.toGame(x, y)
    forward('mousereleased', gx, gy, button)
end

love.mousemoved = function(x, y, dx, dy)
    local gx, gy = Screen.toGame(x, y)
    forward('mousemoved', gx, gy, dx / Screen.scale, dy / Screen.scale)
end

love.touchpressed = function(id, x, y) Touch.pressed(id, x, y) end
love.touchmoved = function(id, x, y) Touch.moved(id, x, y) end
love.touchreleased = function(id, x, y) Touch.released(id) end

love.wheelmoved = function(dx, dy) forward('wheelmoved', dx, dy) end
love.filedropped = function(file) forward('filedropped', file) end
love.directorydropped = function(path) forward('directorydropped', path) end

function recursiveEnumerate(folder, file_list)
    local items = love.filesystem.getDirectoryItems(folder)
    for _, item in ipairs(items) do
        local file = folder .. '/' .. item
        local fileInfo = love.filesystem.getInfo(file)
        if fileInfo.type == "file" then
            table.insert(file_list, file)
        elseif fileInfo.type == "directory" then
            recursiveEnumerate(file, file_list)
        end
    end
end

function requireFiles(files)
    for _, file in ipairs(files) do
        local file = file:sub(1, -5)
        require(file)
    end
end

function initInput()
    input:bind('d',     'RIGHT')
    input:bind('right', 'RIGHT')
    input:bind('left',  'LEFT')
    input:bind('a',     'LEFT')
    input:bind('s',     'DUCK')
    input:bind('down',  'DUCK')
    input:bind('lshift','Sprint')
    input:bind('q',     'FIREBALL')
    input:bind('space', 'JUMP')
    

    input:bind('right', 'MENU_RIGHT')
    input:bind('left',  'MENU_LEFT')
    input:bind('up',    'MENU_UP')
    input:bind('down',  'MENU_DOWN')
    input:bind('return','MENU_ACCEPT')
    input:bind('escape','MENU_ESCAPE')
    input:bind('escape','PAUSE')

    input:bind('c', 'MAKE_SCREENSHOT')
    input:bind('m', 'TOGGLE_MUTE')
end

function love.run()

	if love.math then
		love.math.setRandomSeed(os.time())
	end

	if love.load then love.load(arg) end

	-- We don't want the first frame's dt to include time taken by love.load.
	if love.timer then love.timer.step() end

	local dt = 0
    local accumulator = 0
    local fixed_dt = 1 / MAX_FPS

	-- Main loop time.
	while true do
		-- Process events.
		if love.event then
			love.event.pump()
			for name, a,b,c,d,e,f in love.event.poll() do
				if name == "quit" then
					if not love.quit or not love.quit() then
						return a
					end
				end
				love.handlers[name](a,b,c,d,e,f)
			end
		end

		-- Update dt, as we'll be passing it to update
		if love.timer then
			love.timer.step()
			dt = love.timer.getDelta()
		end

		-- Call update and draw
		--if love.update then love.update(dt) end -- will pass 0 if love.timer is disabled
 
        accumulator = accumulator + dt
        while accumulator >= fixed_dt do
            if love.update then love.update(fixed_dt) end
            accumulator = accumulator - fixed_dt
        end

		if love.graphics and love.graphics.isActive() then
			love.graphics.clear(love.graphics.getBackgroundColor())
			love.graphics.origin()
			if love.draw then love.draw() end
			love.graphics.present()
		end

		if love.timer then love.timer.sleep(0.001) end
	end

end

-- PendingReturn = {name = 'EditorScene', args = {...}}: para onde voltar ao sair de uma fase (teste do editor)
PendingReturn = nil

function gotoScene(name, ...)
    if name == 'MenuScene' then
        if PendingReturn then
            local r = PendingReturn
            PendingReturn = nil
            CurrentScene = _G[r.name]((table.unpack or unpack)(r.args or {}))
            return
        end
        name = 'SynzMenuScene'
    end
    CurrentScene = _G[name](...)
end

function processEntitiesWithComponents(world, requiredComponents, processFunction)
    for _, entity in ipairs(world:getEntities()) do
        local hasAllComponents = true

        for _, component in ipairs(requiredComponents) do
            if not entity:has(component) then
                hasAllComponents = false
                break
            end
        end

        if hasAllComponents then
            processFunction(entity)
        end
    end
end

function generateRandomNumber(min, max)
    return min + math.random() * (max - min)
end

function count_all(f)
    local seen = {}
    local count_table
    count_table = function(t)
        if seen[t] then return end
            f(t)
	    seen[t] = true
	    for k,v in pairs(t) do
	        if type(v) == "table" then
		    count_table(v)
	        elseif type(v) == "userdata" then
		    f(v)
	        end
	end
    end
    count_table(_G)
end

function type_count()
    local counts = {}
    local enumerate = function (o)
        local t = type_name(o)
        counts[t] = (counts[t] or 0) + 1
    end
    count_all(enumerate)
    return counts
end

global_type_table = nil
function type_name(o)
    if global_type_table == nil then
        global_type_table = {}
            for k,v in pairs(_G) do
	        global_type_table[v] = k
	    end
	global_type_table[0] = "table"
    end
    return global_type_table[getmetatable(o) or 0] or "Unknown"
end