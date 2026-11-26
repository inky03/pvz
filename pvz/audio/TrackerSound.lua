local TrackerSound = class('TrackerSound')

TrackerFormat = require 'pvz.audio.data.TrackerFormat'

function TrackerSound:init(container)
	self.container = container
	self.globalVolume = 64
	
	self.time = 0
	self.channels = table.populate(container.channelCount, TrackerChannel:new())
end

function TrackerSound:update(dt)
	self.time = (self.time + dt)
	
	self:process()
end

function TrackerSound:process()
	
end

return TrackerSound
