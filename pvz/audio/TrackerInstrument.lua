local TrackerInstrument = class('TrackerInstrument')

function TrackerInstrument:init(instrumentName)
	self.instrumentName = (instrumentName or 'unknown')
	
	self.sampleMap = {}
	self.samples = {}
	
	self.volume = {
		envelope = {};
		sustain = nil;
		loopType = nil;
		loopStart = nil;
		loopEnd = nil;
	}
	self.pan = {
		envelope = {};
		sustain = nil;
		loopType = nil;
		loopStart = nil;
		loopEnd = nil;
	}
	self.vibrato = {
		type = 0;
		sweep = 0;
		depth = 0;
		rate = 0;
	}
	self.fadeOut = 0
end

function TrackerInstrument:__tostring()
	return ('TrackerInstrument(instrumentName: %s, volume: %s, pan: %s, vibrato: %s, fadeOut: %d, samples: %s)'):format(
		self.instrumentName,
		tostr(self.volume), tostr(self.pan), tostr(self.vibrato), self.fadeOut, tostr(self.samples)
	)
end

return TrackerInstrument
