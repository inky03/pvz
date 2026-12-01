Resources = require 'pvz.data.Resources'
Deflate = require 'lib.deflate.deflatelua'
Gif = require 'lib.gifload'

local major = love.getVersion()

local Cache = {
	cached = {
		images = {}; -- file type
		sounds = {};
		shaders = {};
		
		font = {}; -- data type
		reanim = {};
		particles = {};
		mod = {};
		
		levels = {}; -- module
		entities = {};
	};
	
	openFile = (major >= 12 and love.filesystem.openFile or love.filesystem.newFile);
}

local cached = Cache.cached

function Cache.module(path)
	local path = path:gsub('%.lua$', '')
	
	if cached.entities[path] then
		return cached.entities[path]
	end
	
	local success, result = pcall(require, path)
	
	if success then
		cached.entities[path] = result
		return result
	else
		if result:find('module \'') then
			trace('Module ' .. path .. ' not found')
		else
			trace('Module ' .. path .. ' had errors:\n' .. result)
		end
		return nil
	end
end

Cache.bleedAlphaThreshold = (5 / 255)
Cache.bleedAlphaOffsets = { 1, 0 ; 0, 1 ; -1, 0 ; 0, -1 ; 1, -1 ; 1, 1 ; -1, 1 ; -1, -1 }
function Cache.fixImageData(imageData)
	--[[
	basically just tries to fix the colors on neighboring transparent pixels of an image
	to prevent white edges when rendering
	]]
	
	local w, h = imageData:getDimensions()
	local thresh, offsets = Cache.bleedAlphaThreshold, Cache.bleedAlphaOffsets
	
	imageData:mapPixel(function(x, y, r, g, b, a)
		if a < thresh then
			for i = 1, 15, 2 do
				local xx, yy = (x + offsets[i]), (y + offsets[i + 1])
				
				if xx >= 0 and yy >= 0 and xx < w and yy < h then
					local rr, gg, bb, aa = imageData:getPixel(xx, yy)
					
					if aa > thresh then return rr, gg, bb, a end
				end
			end
		end
		
		return r, g, b, a
	end)
	
	return imageData
end

function Cache.image(path, folder, eval, maskPath)
	if path == nil then return nil end
	
	local img
	local key = path:lower()
	local folder = (folder and folder .. '/' or '')
	if not cached.images[key] then
		local fpathMaskPng, fpathMaskJpg = Cache.path(folder .. (maskPath or path .. '_') .. '.png'), Cache.path(folder .. (maskPath or path .. '_') .. '.jpg')
		local fpathPng, fpathJpg = Cache.path(folder .. path .. '.png'), Cache.path(folder .. path .. '.jpg')
		local fpath = (
			(love.filesystem.getInfo(fpathPng) and fpathPng) or
			(love.filesystem.getInfo(fpathJpg) and fpathJpg)
		)
		local fpathMask = (
			(love.filesystem.getInfo(fpathMaskPng) and fpathMaskPng) or
			(love.filesystem.getInfo(fpathMaskJpg) and fpathMaskJpg)
		)
		if fpath then
			if fpathMask then
				local image = love.image.newImageData(fpath)
				local mask = love.image.newImageData(fpathMask)
				
				image:mapPixel(function(x, y, r, g, b)
					local a = mask:getPixel(x, y)
					return r, g, b, a
				end)
				
				img = love.graphics.newImage(Cache.fixImageData(image), {mipmaps = true})
				goto loaded
			else
				img = love.graphics.newImage(Cache.fixImageData(love.image.newImageData(fpath)), {mipmaps = true})
				goto loaded
			end
		end
		
		local fpathPngAlpha = Cache.path(folder .. '_' .. path .. '.png')
		if love.filesystem.getInfo(fpathPngAlpha) then
			local image = love.image.newImageData(fpathPngAlpha)
			
			image:mapPixel(function(x, y, r, g, b) return 1, 1, 1, r end)
			
			img = love.graphics.newImage(image, {mipmaps = true})
			goto loaded
		end
		
		local fpathGifAlpha = Cache.path(folder .. '_' .. path .. '.gif')
		if love.filesystem.getInfo(fpathGifAlpha) then
			local gif = Cache.loadGifFile(fpathGifAlpha, 1).imgs[3]
			
			gif:mapPixel(function(x, y, r, g, b) return 1, 1, 1, r end)
			
			img = love.graphics.newImage(gif, {mipmaps = true})
			goto loaded
		end
		
		if eval then return nil end
		trace('Resource for ' .. folder .. path .. ' doesn\'t exist')
		return Cache.unknownTexture
	else
		return cached.images[key]
	end
	
	::loaded::
	cached.images[key] = img
	local mipmap = img:getMipmapFilter()
	if mipmap ~= 'none' then img:setMipmapFilter('linear', .75) end
	
	return img
end

function Cache.sound(snd, eval, kind)
	local key = snd:lower()
	if not cached.sounds[key] then
		local fpathOgg = Cache.path('sounds/' .. snd .. '.ogg')
		local fpath = (
			(love.filesystem.getInfo(fpathOgg) and fpathOgg)
		)
		if fpath then
			cached.sounds[key] = love.audio.newSource(fpath, kind or 'static')
		elseif eval then
			return nil
		else
			trace('Resource for ' .. snd .. ' doesn\'t exist')
			return Cache.unknownSound
		end
	end
	
	return cached.sounds[key]
end

function Cache.mod(snd, eval)
	local t = os.clock()
	local key = snd:lower()
	if not cached.mod[key] then
		local fpathXm = Cache.path('sounds/' .. snd .. '.xm')
		local fpathMo3 = Cache.path('sounds/' .. snd .. '.mo3')
		local format = ''
		
		if love.filesystem.getInfo(fpathXm) then
			format = 'Extended Module'
			cached.mod[key] = XM.fromPath(fpathXm)
		elseif love.filesystem.getInfo(fpathMo3) then
			trace('MO3 currently unsupported') -- 🥺
			return Cache.unknownMod
		end
		if not cached.mod[key] then
			if eval then return nil end
			
			trace('Resource for ' .. snd .. ' doesn\'t exist')
			return Cache.unknownMod
		end
		trace(('%s Module (%s) (%.2fms)'):format(snd, format, (os.clock() - t) * 1000))
	end
	
	return cached.mod[key]
end

function Cache.reanim(kind, folder)
	if kind == nil then return nil end
	
	local t = os.clock()
	local key = kind:lower()
	if not cached.reanim[key] then
		local path = (folder and (folder .. '/' .. kind) or ('compiled/reanim/' .. kind))
		local fpathCompiled = Cache.path(path .. '.reanim.compiled')
		local fpath = Cache.path(path .. '.reanim')
		local format = ''
		
		if love.filesystem.getInfo(fpath) then
			format = 'XML'
			cached.reanim[key] = Reanim.loadXML(fpath, kind)
		end
		if not cached.reanim[key] and love.filesystem.getInfo(fpathCompiled) then
			format = 'Binary'
			cached.reanim[key] = Reanim.loadBinary(fpathCompiled, kind)
		end
		if not cached.reanim[key] then
			trace('Resource for ' .. fpath .. ' doesn\'t exist')
			return Cache.unknownReanim
		end
		trace(('%s Reanimation (%s) (%.2fms)'):format(kind, format, (os.clock() - t) * 1000))
	end
	
	return cached.reanim[key]
end

function Cache.particle(kind, folder)
	if kind == nil then return nil end
	
	local t = os.clock()
	local key = kind:lower()
	if not cached.particles[key] then
		local path = (folder and (folder .. '/' .. kind) or ('compiled/particles/' .. kind))
		local fpathCompiled = Cache.path(path .. '.xml.compiled')
		local fpath = Cache.path(path .. '.xml')
		local format = ''
		
		if love.filesystem.getInfo(fpath) then
			format = 'XML'
			cached.particles[key] = Particles.loadXML(fpath, kind)
		elseif love.filesystem.getInfo(fpathCompiled) then
			format = 'Binary'
			cached.particles[key] = Particles.loadBinary(fpathCompiled, kind)
		else
			trace('Resource for ' .. fpath .. ' doesn\'t exist')
			return Cache.unknownParticle
		end
		trace(('%s Particle (%s) (%.2fms)'):format(kind, format, (os.clock() - t) * 1000))
	end
	
	return cached.particles[key]
end

function Cache.font(name, folder, eval)
	if name == nil then return nil end
	
	local key = name:lower()
	if not cached.font[key] then
		local folder = Cache.path(folder and folder .. '/' or 'data/')
		local fpath = (folder .. name .. '.txt')
		
		if love.filesystem.getInfo(fpath) then
			cached.font[key] = FontData.load(name, folder)
		elseif eval then
			return nil
		else
			trace('Resource for ' .. fpath .. ' doesn\'t exist')
			return Cache.unknownFont
		end
	end
	
	return cached.font[key]
end

function Cache.shader(name)
	if name == nil then return nil end
	
	local key = name:lower()
	local fpathFrag, fpathVert = Cache.path('shaders/' .. name .. '.frag'), Cache.path('shaders/' .. name .. '.vert')
	local frag, vert =
		(love.filesystem.getInfo(fpathFrag) and love.filesystem.read(fpathFrag)),
		(love.filesystem.getInfo(fpathVert) and love.filesystem.read(fpathVert))
	
	if frag or vert then
		cached.shaders[key] = love.graphics.newShader(frag, vert)
	else
		trace('No frag or vert code exists for ' .. name)
	end
	
	return cached.shaders[key]
end

function Cache.fileList(path, recursive, filter)
	local filePaths = {}
	local path = path:gsub('%.', '/')
	local files = love.filesystem.getDirectoryItems(path)
	
	for _, file in ipairs(files) do
		local filePath = (path .. '/' .. file)
		local info = love.filesystem.getInfo(filePath)
		
		if info then
			if filter and not file:gmatch(filter) then
				-- nothing
			elseif recursive and info.type == 'directory' then
				local otherFiles = Cache.filelist(file)
				for i = 1, #otherFiles do table.insert(filePaths, otherFiles[i]) end
			else
				table.insert(filePaths, filePath)
			end
		end
	end
	
	return filePaths
end

function Cache.resources(path)
	return ('resources/' .. path)
end
function Cache.main(path)
	return Cache.resources('main/' .. path)
end
function Cache.love(path)
	return Cache.resources('love/' .. path)
end
function Cache.path(path)
	local l = Cache.love(path)
	
	if love.filesystem.getInfo(l) then
		return l
	else
		return Cache.main(path)
	end
end
function Cache.plants(path)
	return ('pvz.lawn.plants.' .. path)
end
function Cache.zombies(path)
	return ('pvz.lawn.zombies.' .. path)
end
function Cache.modifiers(path)
	return ('pvz.lawn.modifiers.' .. path)
end
function Cache.projectiles(path)
	return ('pvz.lawn.projectiles.' .. path)
end

function Cache.decompressFile(path)
	local file = Cache.openFile(path, 'r')
	local val = file:read(4)
	local int = love.data.unpack('<i4', val)
	
	if int == -559022380 then -- zlib compressed
		local bytes = {}
		local output = Deflate.inflate_zlib({
			input = file:read():sub(5);
			output = function(b) table.insert(bytes, string.char(b)) end;
		})
		
		return table.concat(bytes) -- mayb i shoudl just read table data lmao
	else
		return file:read()
	end
end

function Cache.loadGifFile(path, frames)
	local file = Cache.openFile(path, 'r')
	local gif = Gif()
	
	while true do
		local data = file:read(65536)
		if not data or data == '' then break end
		gif:update(data)
		if frames and gif.ncomplete >= frames then break end
	end
	
	file:close()
	return gif:done()
end

function Cache.createDefaults()
	Cache.unknownTexture = love.graphics.newImage(Cache.resources('noTexture.png'))
	Cache.unknownTexture:setFilter('nearest', 'nearest')
	Cache.unknownSound = love.sound.newSoundData(1)
	Cache.unknownParticle = Particles:new()
	Cache.unknownReanim = Reanim:new()
	Cache.unknownFont = FontData:new()
	Cache.unknownMod = TrackerFormat:new()
end

return Cache