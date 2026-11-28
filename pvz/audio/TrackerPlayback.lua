local TrackerPlayback = class('TrackerPlayback')

TrackerChannel = require 'pvz.audio.TrackerChannel'
TrackerSound = require 'pvz.audio.TrackerSound'

function TrackerPlayback:init()
	self.sounds = {}
end

function TrackerPlayback.play(sound)
	table.insert(TrackerPlayback:getInstance().sounds, sound)
end

function TrackerPlayback.update(dt)
	local sounds = TrackerPlayback:getInstance().sounds
	for i = 1, #sounds do
		sounds[i]:update(dt)
	end
end

local instance = TrackerPlayback:new()
function TrackerPlayback:getInstance() return instance end -- semi singleton

return TrackerPlayback
