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
	
	self.patterns = container.patterns
	self.channelCount = container.channelCount
	self.channels = table.populate(container.channelCount, function(i) return TrackerChannel:new(i, self) end, true)
	self.channelMute = table.populate(container.channelCount, false)
	self.channelVolume = table.populate(container.channelCount, 64)
	
	self:setSongIndex(1)
end

function TrackerSound:setTempo(tempo, ticksPerRow)
	self.tempo, self.ticksPerRow = (tempo or container.tempo), (ticksPerRow or container.ticksPerRow)
end

function TrackerSound:soloChannel(index)
	for i = 1, self.channelCount do self.channelMute[i] = (i ~= index) end
end
function TrackerSound:muteChannel(index, mute)
	self.channelMute[index] = (mute == nil and true or mute)
end

function TrackerSound:setSongIndex(index)
	self.songIndex = index
	self:setPatternIndex(self.container.patternOrder[index])
end

function TrackerSound:setPatternIndex(index)
	self.patternIndex = index
	self.pattern = self.patterns[self.patternIndex]
end

function TrackerSound:update(dt)
	local prevRow = self.row
	self.row = (self.row + dt / (2.5 / self.tempo * self.ticksPerRow)) -- hello https://modarchive.org/forums/index.php?topic=2095.0
	
	if self.row > self.pattern.rowCount then
		self:process(self.pattern.rowCount, prevRow)
		
		self.row = (self.row - self.pattern.rowCount)
		self:setSongIndex(math.wrap(self.songIndex + 1, 1, self.songLength))
		
		self:process(self.row, 0)
	else
		self:process(self.row, prevRow)
	end
	
	for i = 1, self.channelCount do
		self.channels[i]:update(dt)
	end
end

function TrackerSound:process(row, prevRow)
	local curRow, toRow = math.ceil(prevRow - 1), math.floor(row - 1)
	
	while curRow <= toRow do
		curRow = (curRow + 1)
		
		for i = 1, self.channelCount do
			self.channels[i]:play(self.pattern.rows[i][curRow])
		end
	end
end

return TrackerSound
