local TrackerSound = class('TrackerSound')

TrackerFormat = require 'pvz.audio.data.TrackerFormat'

function TrackerSound:init(container)
	self.container = container
	self.globalVolume = 64
	
	self.tempo = container.tempo
	self.ticksPerRow = container.ticksPerRow
	
	self.row = 1
	self.songIndex = 1
	self.songLength = container.songLength
	
	self.canSetPosition, self.setPositionNext, self.setPositionRow = true, nil, 1
	
	self.patterns = container.patterns
	self.channelCount = container.channelCount
	self.channels = table.populate(container.channelCount, function(i) return TrackerChannel:new(i, self) end, true)
	self.channelMute = table.populate(container.channelCount, false)
	self.channelVolume = table.populate(container.channelCount, 64)
	
	self.justStarted = 2
	self.paused = false
	
	self:setSongIndex(1)
end

function TrackerSound:setTempo(tempo, ticksPerRow)
	self.tempo, self.ticksPerRow = (tempo or container.tempo), (ticksPerRow or container.ticksPerRow)
end

function TrackerSound:soloChannel(index)
	for i = 1, self.channelCount do self.channelMute[i] = (i ~= index) end
end
function TrackerSound:setChannelVolume(index, volume)
	self.channelVolume[index] = (volume or 64)
end
function TrackerSound:muteChannel(index, mute)
	self.channelMute[index] = (mute == nil and true or mute)
end
function TrackerSound:unmuteChannel(index, mute)
	self:muteChannel(index, false)
end

function TrackerSound:pause(paused)
	self.paused = (paused == nil and true or paused)
	
	for i = 1, self.channelCount do self.channels[i]:pause(self.paused) end
	
	if not self.paused then self.justStarted = 1 end
end
function TrackerSound:resume()
	TrackerSound:pause(false)
end
function TrackerSound:play()
	TrackerSound:pause(false)
end

function TrackerSound:setSongIndex(index)
	if self.songLength == 0 then return end
	
	self.songIndex = math.wrap(index, 1, self.songLength)
	self:setPatternIndex(self.container.patternOrder[index])
end

function TrackerSound:setPatternIndex(index)
	if self.songLength == 0 or #self.patterns == 0 then return end
	
	self.patternIndex = math.wrap(index, 1, #self.patterns)
	self.pattern = self.patterns[self.patternIndex]
end

function TrackerSound:update(dt)
	if self.songLength == 0 or self.paused then return end
	if self.justStarted > 0 then
		self.justStarted = (self.justStarted - 1)
		dt = 0
	end
	
	self:updateRow(dt * self.tempo / 2.5 / self.ticksPerRow)
	
	for i = 1, self.channelCount do
		self.channels[i]:update(dt)
	end
end

function TrackerSound:updateRow(dt)
	local prevRow = self.row
	self.row = (self.row + dt) -- hello https://modarchive.org/forums/index.php?topic=2095.0
	
	if self.row >= (self.pattern.rowCount + 1) then
		self:process(self.pattern.rowCount, prevRow)
		
		self.row = (self.row - self.pattern.rowCount)
		self:setSongIndex(math.wrap(self.songIndex + 1, 1, self.songLength))
		
		self:process(self.row, 0)
	else
		self:process(self.row, prevRow)
	end
end

function TrackerSound:process(row, prevRow)
	local curRow, toRow = math.ceil(prevRow - 1), math.floor(row - 1)
	
	while curRow <= toRow do
		if self.setPositionNext then
			local rowM = (row % 1)
			local offset = (toRow - curRow)
			
			self.row = self.setPositionRow
			self:setSongIndex(self.setPositionNext)
			self.setPositionNext, self.setPositionRow = nil, 1
			
			return self:updateRow(rowM + offset)
		else
			curRow = (curRow + 1)
		end
		
		for i = 1, self.channelCount do
			self.channels[i]:play(self.pattern.rows[i][curRow])
		end
	end
end

function TrackerSound:destroy()
	for i = 1, self.channelCount do self.channels[i]:destroy() end
	self.songLength = 0
	
	TrackerPlayback.remove(self)
end

return TrackerSound
