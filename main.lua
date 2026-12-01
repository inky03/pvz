gameWidth, gameHeight = love.graphics.getDimensions()
hoveringElement = nil
draggingElement = nil
username = 'Player'
accumulator = 0
total = 0

local gc = 0
local objs = 0
local stats = nil
local gcTimer = 0
local fpsCount = 0
local drawtime = {}

local major, minor, rev = love.getVersion()
local rendererInfo = {love.graphics.getRendererInfo()}

function love.load(arguments)
	require 'import' trace('PVZ')
	
	shaders = true
	complex = flags.complex
	debugMode = (table.find(arguments, '-debug') or flags.debugMode)
	secondsPerTick = (flags.maxFramerate > 0 and (1 / flags.maxFramerate) or -1)
	math.randomseed(os.clock())
	reloadCursors()
	
	love.graphics.setLineWidth(1)
	love.graphics.setLineStyle('rough')
	love.mouse.setCursor(cursors.pointer)
	
	Strings.reload()
	Resources.reload()
	Cache.createDefaults()
	game = UIContainer:new(0, 0, gameWidth, gameHeight)
	-- state = game:addElement(Cache.module('pvz.lawn.states.ReanimatedMusicVideo'):new())
	state = game:addElement(Cache.module('pvz.lawn.challenges.DayChallenge'):new(9))
	debugInfo = Font:new('Pico12', 9, 0, 0, 400, 60)
	debugInfo:setLayerColor('Main')
	debugInfo.debug = false -- hm
	
	debugCanvas = love.graphics.newCanvas(400, 200)
end

function love.mousepressed(mouseX, mouseY, button, isTouch, presses)
	local mouseX, mouseY = windowToGame(mouseX, mouseY)
	updateHover(mouseX, mouseY)
	game:mousePressedAnywhere(mouseX, mouseY, button, isTouch, presses)
	
	if hoveringElement then
		hoveringElement:mousePressed(mouseX, mouseY, button, isTouch, presses)
		
		if hoveringElement.canDrag and button == hoveringElement.dragButton then
			draggingElement = hoveringElement
			draggingElement.dragging = true
			draggingElement:mouseGrabbed(mouseX, mouseY, button, isTouch, presses)
		end
	end
end
function love.mousereleased(mouseX, mouseY, button, isTouch, presses)
	local mouseX, mouseY = windowToGame(mouseX, mouseY)
	
	if draggingElement and button == draggingElement.dragButton then
		draggingElement.dragging = false
		draggingElement:mouseDropped(mouseX, mouseY, button, isTouch, presses)
		draggingElement = nil
	end
	
	updateHover(mouseX, mouseY)
	game:mouseReleasedAnywhere(mouseX, mouseY, button, isTouch, presses)
	if hoveringElement then hoveringElement:mouseReleased(mouseX, mouseY, button, isTouch, presses) end
end
function love.mousemoved(mouseX, mouseY, deltaX, deltaY, touch)
	local aspect = getAspectRatio()
	local mouseX, mouseY = windowToGame(mouseX, mouseY)
	local deltaX, deltaY = (deltaX / aspect), (deltaY / aspect)
	
	if draggingElement then draggingElement:mouseDrag(mouseX, mouseY, deltaX, deltaY, touch) end
	
	updateHover(mouseX, mouseY)
	game:mouseMovedAnywhere(mouseX, mouseY, deltaX, deltaY, touch)
	if hoveringElement then hoveringElement:mouseMoved(mouseX, mouseY, deltaX, deltaY, touch) end
end

function updateHover(mouseX, mouseY)
	if draggingElement then return end
	
	local prevHovering = hoveringElement
	hoveringElement = game:getHoveringElement(mouseX, mouseY)
	
	if prevHovering ~= hoveringElement and prevHovering then prevHovering:setHovering(false) end
	if hoveringElement then hoveringElement:setHovering(true) end
end
function updateCursor()
	if draggingElement then
		love.mouse.setCursor(cursors.drag)
	elseif hoveringElement and (hoveringElement.cursor or hoveringElement.useHand) and hoveringElement:canBeClicked() then
		love.mouse.setCursor(hoveringElement.cursor and cursors[hoveringElement.cursor] or cursors.hand)
	else
		love.mouse.setCursor(cursors.pointer)
	end
end
function reloadCursors()
	cursors = {
		pointer = love.mouse.newCursor(love.image.newImageData('resources/cursor.png'));
		drag = love.mouse.newCursor(love.image.newImageData('resources/drag.png'), 9, 6);
		hand = love.mouse.newCursor(love.image.newImageData('resources/hand.png'), 4);
	}
end

function love.run()
	if love.load then love.load(love.arg.parseGameArguments(arg), arg) end
	if love.timer then love.timer.step() end
	
	local accumulator = 0
	return function()
		love.event.pump()
		for name, a,b,c,d,e,f in love.event.poll() do
			if name == 'quit' then
				if not love.quit or not love.quit() then
					return (a or 0)
				end
			end
			love.handlers[name](a,b,c,d,e,f)
		end
		
		local redraw = false
		if flags.useFrameskip then
			accumulator = (accumulator + love.timer.step() * Constants.tickPerSecond)
			
			if accumulator >= 1 then
				if love.update then 
					for i = 1, math.floor(math.min(accumulator, flags.maxFrameskip)) do
						love.update(1 / Constants.tickPerSecond)
					end
				end
				
				redraw = true
				accumulator = (accumulator % 1)
			end
		else
			accumulator = (accumulator + love.timer.step())
			
			if accumulator >= secondsPerTick then
				if love.update then
					love.update(math.min(accumulator, flags.maxFrameskip / Constants.tickPerSecond))
				end
				
				redraw = true
				accumulator = 0
			end
		end
		
		TrackerPlayback.update(love.timer.getDelta())
		
		if redraw and love.graphics and love.graphics.isActive() then
			love.graphics.origin()
			love.graphics.clear(love.graphics.getBackgroundColor())
			
			if love.draw then love.draw() end
			
			love.graphics.present()
		end
		
		love.timer.sleep(.0001)
	end
end
function love.update(dt)
	total = (total + dt * Constants.tickPerSecond)
	
	game:update(dt)
	
	updateHover(windowToGame(love.mouse:getPosition()))
	updateCursor()
	
	gcTimer = (gcTimer - dt)
end
function love.draw()
	love.graphics.setCanvas(debugCanvas)
	love.graphics.clear()
	love.graphics.setCanvas()
	
	local ratio = getAspectRatio()
	local winW, winH = love.graphics.getDimensions()
	local gameOffsetX, gameOffsetY = windowToGame(0, 0)
	
	love.graphics.push()
	love.graphics.setColor(1, 1, 1)
	love.graphics.scale(ratio, ratio)
	love.graphics.translate(-gameOffsetX, -gameOffsetY)
	
	game:draw(game.x, game.y)
	game:drawTop(game.x, game.y)
	
	love.graphics.pop()
	love.graphics.setColor(0, 0, 0)
	
	local borderW, borderH = (gameOffsetX * ratio), (gameOffsetY * ratio)
	local wr, hr = (winW / gameWidth), (winH / gameHeight)
	if wr > hr then
		love.graphics.rectangle('fill', 0, -borderH, -borderW, gameHeight * ratio)
		love.graphics.rectangle('fill', winW + borderW, -borderH, -borderW, gameHeight * ratio)
	elseif wr < hr then
		love.graphics.rectangle('fill', -borderW, 0, gameWidth * ratio, -borderH)
		love.graphics.rectangle('fill', -borderW, winH + borderH, gameWidth * ratio, -borderH)
	end
	
	game:drawWindow()
	drawDebug()
end

function getAspectRatio()
	local winW, winH = love.graphics.getDimensions()
	return math.min(
		winW / gameWidth,
		winH / gameHeight
	)
end
function windowToGame(x, y)
	local ratio = getAspectRatio()
	local winW, winH = love.graphics.getDimensions()
	return (math.round(x - (winW - gameWidth * ratio) * .5) / ratio), (math.round(y - (winH - gameHeight * ratio) * .5) / ratio)
end
function gameToWindow(x, y)
	local ratio = getAspectRatio()
	local winW, winH = love.graphics.getDimensions()
	return (math.round(x + (winW / ratio - gameWidth) * .5) * ratio), (math.round(y + (winH / ratio - gameHeight) * .5) * ratio)
end
function rectToWindow(x, y, w, h)
	local ratio = getAspectRatio()
	local x, y = gameToWindow(x or 0, y or 0)
	return x, y, math.max(w * ratio, 0), math.max(h * ratio, 0)
end

function drawDebug()
	if gcTimer <= 0 then
		gcTimer = (gcTimer + 1 / 15)
		gc = collectgarbage('count')
		stats = love.graphics.getStats()
		objs = game:getCount()
	end
	
	local time = love.timer.getTime()
	table.insert(drawtime, time)
	while drawtime[1] < (time - 1) do
		table.remove(drawtime, 1)
	end
	local fps = math.min(math.round((fpsCount + #drawtime) / 2), flags.maxFramerate)
	fpsCount = #drawtime
	
	love.graphics.setCanvas(debugCanvas)
	
	local text = ('LOVE %d.%d.%d\n%s\n%s, %d fps, %dmb gc, %dmb tex, %d object, %d draw'):format(major, minor, rev, rendererInfo[4], rendererInfo[1], fps, gc / 1024, stats.texturememory / 1024 / 1024, objs, stats.drawcalls)
	love.graphics.setColor(1, 1, 1)
	debugInfo:setText(text)
	debugInfo:draw(5, 5)
	
	love.graphics.setCanvas()
	
	love.graphics.setColor(0, 0, 0)
	for ang = 0, 7 do
		local rad = (ang * math.pi * .25)
		love.graphics.draw(debugCanvas, math.round(math.cos(rad)), math.round(math.sin(rad)))
	end
	love.graphics.setColor(1, 1, 1)
	love.graphics.draw(debugCanvas)
end
