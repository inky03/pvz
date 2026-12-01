local TrackerSample = class('TrackerSample')

function TrackerSample:init(sampleName)
	self.sampleName = (sampleName or 'unknown')
	
	self.sampleCount, self.loopStart, self.loopEnd = 0, 0, 0
	self.defaultVolume, self.fine, self.pan, self.relativeNote = 64, 0, 0, 0
	self.loopType, self.bits = 0, 16
	
	self.soundData, self.loopSoundData = nil, nil
end

function TrackerSample:__tostring()
	return ('TrackerSample(sampleName: %s, sampleCount: %d, loopType: %d, volume: %d, fine: %d, pan: %d)'):format(
		self.sampleName,
		self.sampleCount,
		self.loopType,
		self.volume, self.fine, self.pan
	)
end

return TrackerSample
