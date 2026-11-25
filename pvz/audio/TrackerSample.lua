local TrackerSample = class('TrackerSample')

function TrackerSample:init(sampleName)
	self.sampleName = (sampleName or 'unknown')
	
	self.sampleCount, self.loopStart, self.loopEnd = 0, 0, 0
	self.volume, self.fine, self.pan, self.relativeNote = 255, 0, 0, 0
	self.loopType, self.bits = 0, 16
end

function TrackerSample:__tostring()
	return ('TrackerSample(sampleName: %s, sampleCount: %d, volume: %d, fine: %d, pan: %d, relativeNote: %s)'):format(
		self.sampleName,
		self.sampleCount,
		self.volume, self.fine, self.pan, TrackerNote.noteToString(self.relativeNote)
	)
end

return TrackerSample
