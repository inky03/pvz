local TrackerFormat = class('TrackerFormat')

TrackerNote = require 'pvz.audio.data.TrackerNote'
TrackerSample = require 'pvz.audio.data.TrackerSample'
TrackerInstrument = require 'pvz.audio.data.TrackerInstrument'

function TrackerFormat:init(moduleName)
	self.moduleName = (moduleName or 'unknown')
	self.trackerName = 'unknown'
	
	self.restartPosition = 0
	self.songLength = 1
	
	self.ticksPerRow = 5
	self.tempo = 100
	
	self.channelCount = 4
	self.instruments = {}
	self.patterns = {}
	self.patternOrder = {}
end

return TrackerFormat
