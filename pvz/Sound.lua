local Sound = {}

Sound.musicVolume = 1
Sound.volume = 1

function Sound.play(path, deviation, pitch, kind, autoPlay)
	if not path or path == '' then return nil end
	
	if type(path) == 'table' and class.isInstance(path) then return Sound.playMod(path, autoPlay) end
	
	local path = (type(path) == 'table' and random.object(path) or path)
	local snd = Cache.sound(path, true, kind)
	
	if snd then
		local snd, pitch, deviation = snd:clone(), (pitch or 1), (deviation or 0)
		
		snd:setPitch(random.number(pitch, pitch + deviation / 100))
		snd:setVolume(Sound.volume)
		
		if autoPlay ~= false then snd:play() end
		
		return snd
	else
		local mod = Cache.mod(path, true)
		
		if mod then return Sound.playMod(mod, autoPlay) end
	end
	
	return nil
end

function Sound.playMod(mod, autoPlay)
	local snd = TrackerSound:new(mod)
	
	if autoPlay == false then snd:pause() end
	
	return TrackerPlayback.add(snd)
end

function Sound.playRandom(paths, deviation, pitch) -- deprecated
	return Sound.play(paths, deviation, pitch)
end

return Sound
