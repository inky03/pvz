local TrackerChannel = class('TrackerChannel')

function TrackerChannel:init(id, sound)
	self.sources = {}
	self.sound = sound
	self.id = id
	
	self.volume = 64
	self.currentSample = nil
	self.source = love.audio.newQueueableSource(44100, 16, 1)
	
	self.baseNote = TrackerNote.stringToNote('E-7') -- ??? lol
end

function TrackerChannel:play(note) -- todo dont freaking tie this to xm(if i ever add support for more formats anyway)
	if not note or note.note == TrackerNote.NONE and note.volume == TrackerNote.NONE and note.effect == TrackerNote.NONE then return end
	
	local instrument = note.instrument
	local sample = (instrument and instrument.sampleMap[note.note] or nil)
	
	if sample then self.currentSample = sample end
	if note.note ~= TrackerNote.NONE and note.note ~= TrackerNote.OFF and self.currentSample then
		self.source:setPitch(TrackerNote.noteToPitch(note.note + (self.currentSample.fine - 100) / 0x80 + self.currentSample.relativeNote - self.baseNote))
	end
	
	if sample then self.volume = (note.volume > 0x10 and note.volume - 0x10 or 0x40) end
	if note.effect ~= TrackerNote.NONE then self:processEffect(note.effect, note.param) end
	
	local sampleVolume = (self.currentSample and self.currentSample.volume or 0)
	self.source:setVolume(self.sound.channelMute[self.id] and 0 or (sampleVolume / 64 * self.volume / 64 * self.sound.channelVolume[self.id] / 64))
	
	if sample and sample.soundData then
		self.source:stop()
		self.source:queue(sample.soundData)
		self.source:play()
	end
	
	-- trace('play ' .. TrackerNote.noteToString(note.note) .. ' . ' .. (note.instrument and note.instrument.instrumentName or '?'))
end

function TrackerChannel:processEffect(effect, param)
	if param == TrackerNote.NONE then return end
	
	if effect == 0xa then
		self.volume = (self.volume + param)
	elseif effect == 0xf then
		if param < 0x20 then
			self.sound.ticksPerRow = param
		else
			self.sound.tempo = param
		end
	end
end

return TrackerChannel
