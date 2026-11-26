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
	for _, sound in ipairs(TrackerPlayback:getInstance().sounds) do
		sound:update(dt)
	end
end

local instance = TrackerPlayback:new()
function TrackerPlayback:getInstance() return instance end -- semi singleton

return TrackerPlayback
