local TrackerChannel = class('TrackerChannel')

function TrackerChannel:init(id, sound)
	self.sources = {}
	self.sound = sound
	self.id = id
	
	self.paused = false
	
	self.note, self.targetNote, self.noteSpeed = TrackerNote.NONE, TrackerNote.NONE, 1
	self.volume, self.targetVolume, self.fadeOutVolume = 64, 64, 65536
	self.arpeggio, self.arpeggioLow, self.arpeggioHigh = 0, 0, 0
	self.volumeEnvelopeFrame, self.panEnvelopeFrame = 0, 0
	self.portaNote = TrackerNote.NONE
	self.delay = 0
	self.on = false
	
	self.currentSample, self.currentInstrument = nil, nil
	self.source = love.audio.newQueueableSource(8363, 16, 1, 16)
	
	self.baseNote = TrackerNote.KEY.C5
end

function TrackerChannel:pause(paused)
	self.paused = (paused == nil and true or paused)
	
	if self.paused then self.source:pause() else self.source:play() end
end

function TrackerChannel:play(note) -- todo dont freaking tie this to xm(if i ever add support for more formats anyway)
	if self.paused or not note or note.note == TrackerNote.NONE and note.volume == TrackerNote.NONE and note.effect == TrackerNote.NONE and note.param == TrackerNote.NONE then return end
	
	local instrument, sample = note.instrument, nil
	local porta, sampleOffset = false, 0
	
	if instrument then self.currentInstrument = instrument end
	
	if note.note == TrackerNote.OFF then
		self.on = false
	elseif note.note ~= TrackerNote.NONE then
		self.currentSample = instrument.sampleMap[note.note]
		sample = self.currentSample
		
		self.volumeEnvelopeFrame, self.panEnvelopeFrame = 0, 0
		self.portaNote = TrackerNote.NONE
		self.fadeOutVolume = 65536
		self.delay = 0
		self.on = true
	end
	
	if note.volume ~= TrackerNote.NONE or (note.note ~= TrackerNote.OFF and note.note ~= TrackerNote.NONE) then
		self.volume = (note.volume >= 0x10 and (note.volume - 0x10) or self.currentSample.defaultVolume)
		self.targetVolume = self.volume
	end
	
	-- efect stuff
	self:processEffect(note.effect, note.param, note.note)
	if note.effect == 0x9 and self.currentSample then -- seto ffset
		sampleOffset = (note.param * 0x100 * 2)
	end
	
	if note.note ~= TrackerNote.NONE and note.note ~= TrackerNote.OFF and self.portaNote == TrackerNote.NONE then
		self.note, self.targetNote = note.note, note.note
	end
	
	self:updateSource()
	
	if self.portaNote == TrackerNote.NONE and sample and sample.soundData then
		local target = (sample.loopStart == 0 and sample.soundData:getSize() or sample.loopEnd)
		
		self.source:stop()
		
		self.source:queue(sample.soundData, sampleOffset, target - sampleOffset)
		self:queueLoop()
		
		if self.delay == 0 then self.source:play() end
		
		-- if not self.sound.channelMute[self.id] then trace(instrument.volume) end
		-- if sample.loopStart > 0 then trace(sample, sample.loopStart, sample.loopEnd) end
	end
	
	-- trace('play ' .. TrackerNote.noteToString(note.note) .. ' . ' .. (note.instrument and note.instrument.instrumentName or '?'))
end

function TrackerChannel.evaluateEnvelope(points, frame)
	for i = #points, 1, -1 do
		local point, nextPoint = points[i], points[i + 1]
		
		if frame >= point.frame then
			if not nextPoint then return point.y end
			
			return math.remap(frame, point.frame, nextPoint.frame, point.y, nextPoint.y)
		end
	end
end

function TrackerChannel:updateSource(dt)
	local sample = self.currentSample
	if not sample then return end
	
	local envelopeVolume, panOffset, arpeggioOffset = 64, 0, 0
	
	local instrument = self.currentInstrument
	if instrument.volume.loopType > 0 then --TODO more envelope stuff
		local volumeSustainPoint = instrument.volume.envelope[instrument.volume.sustain + 1]
		local panSustainPoint = instrument.pan.envelope[instrument.pan.sustain + 1]
		
		if volumeSustainPoint and self.on then self.volumeEnvelopeFrame = math.min(self.volumeEnvelopeFrame, volumeSustainPoint.frame) end
		if panSustainPoint and self.on then self.panEnvelopeFrame = math.min(self.panEnvelopeFrame, panSustainPoint.frame) end
		
		envelopeVolume = TrackerChannel.evaluateEnvelope(instrument.volume.envelope, self.volumeEnvelopeFrame)
		panOffset = TrackerChannel.evaluateEnvelope(instrument.pan.envelope, self.panEnvelopeFrame)
	end
	
	if dt then
		if not self.on and self.fadeOutVolume > 0 then
			self.fadeOutVolume = math.max(self.fadeOutVolume - dt * instrument.fadeOut, 0)
		end
		
		if self.arpeggio > 0 then
			arpeggioOffset = math.lerp(self.arpeggioHigh, self.arpeggioLow, math.wrap(self.arpeggio, 0, 1))
			self.arpeggio = math.max(self.arpeggio - dt, 0)
		end
		
		self.volumeEnvelopeFrame, self.panEnvelopeFrame = (self.volumeEnvelopeFrame + dt), (self.panEnvelopeFrame + dt)
	end
	
	self.source:setVolume(self.sound.channelMute[self.id] and 0 or (self.fadeOutVolume / 65536 * self.volume / 64 * envelopeVolume / 64 * self.sound.globalVolume / 64 * self.sound.channelVolume[self.id] / 64 * Sound.musicVolume))
	self.source:setPitch(TrackerNote.noteToPitch(self.note + sample.fine / 0x80 + sample.relativeNote - self.baseNote + arpeggioOffset))
	self.source:setPosition((sample.pan + panOffset) / 0x80, 0, 1)
	
	if dt then
		self.volume, self.note = math.lerp(self.volume, self.targetVolume, dt / (self.sound.ticksPerRow - 1) / 2), math.lerp(self.note, self.targetNote, math.min(dt * self.noteSpeed / 12, 1))
	end
end

function TrackerChannel:queueLoop()
	local sample = self.currentSample
	if not sample or sample.loopType == 0 then return end
	
	local max = 8
	while self.source:getFreeBufferCount() > 0 and max > 0 do
		max = (max - 1) -- this is meant to counter rly short looping samples but an unique wxtended sound for looping like bidi may be better  (todo)
		
		if sample.bidiSoundData then
			self.source:queue(sample.bidiSoundData)
		else
			self.source:queue(sample.soundData, sample.loopStart, sample.loopEnd - sample.loopStart)
		end
	end
end

function TrackerChannel:processEffect(effect, param, note)
	if effect == 0x00 then -- arpeggio
		self.arpeggio, self.arpeggioLow, self.arpeggioHigh = self.sound.ticksPerRow, bit.rshift(param, 4), bit.band(param, 0xf)
	elseif effect == 0xb and self.sound.canSetPosition then -- set position
		self.sound.setPositionNext = (param + 1)
	elseif effect == 0xc then -- set volume
		self.volume, self.targetVolume = param, param
	elseif effect == 0xd and self.sound.canSetPosition then -- pattern break
		self.sound.setPositionNext, self.sound.setPositionRow = (self.sound.songIndex + 1), (param + 1)
	elseif effect == 0xe then
		local type = bit.band(param, 0xf0)
		local val = bit.band(param, 0x0f)
		
		if type == 0xd0 then -- note delay
			self.delay = val
		end
	end
	
	if param == TrackerNote.NONE then return end
	
	if effect == 0x01 then -- porta up
		self.note, self.targetNote = (self.targetNote + param / 8)
		self.targetNote = self.note
	elseif effect == 0x02 then -- porta down
		self.note, self.targetNote = (self.targetNote - param / 8)
		self.targetNote = self.note
	elseif effect == 0x03 then -- porta slide
		if note ~= TrackerNote.NONE then self.portaNote = note end
		
		local delta = (param * self.sound.ticksPerRow / 12)
		self.targetNote, self.noteSpeed = (self.targetNote + math.clamp(self.portaNote - self.targetNote, -delta, delta)), param
	elseif effect == 0xa then -- volume slide
		local delta = (bit.rshift(param, 4) - bit.band(param, 0xf))
		self.targetVolume = math.clamp(self.targetVolume + delta * self.sound.ticksPerRow, 0, 64)
	elseif effect == 0xf then -- tempo
		if param < 0x20 then
			self.sound.ticksPerRow = param
		else
			self.sound.tempo = param
		end
	end
end

function TrackerChannel:update(dt)
	if self.paused then return end
	
	dt = (dt * self.sound.tempo / 2.5)
	
	if self.delay > 0 then
		self.delay = math.max(0, self.delay - dt)
		
		if self.delay <= 0 then self.source:play() end
	end
	
	self:updateSource(dt)
	self:queueLoop()
end

function TrackerChannel:destroy()
	local source = self.source
	self.source = nil
	
	source:stop()
	source:release()
end

return TrackerChannel
