local TrackerChannel = class('TrackerChannel')

function TrackerChannel:init(id, sound)
	self.sources = {}
	self.sound = sound
	self.id = id
	
	self.volumeEnvelopeFrame, self.panEnvelopeFrame = 0, 0
	self.volume, self.fadeOutVolume = 64, 65536
	self.currentNote = TrackerNote.NONE
	self.portaNote = TrackerNote.NONE
	self.delay = 0
	self.on = false
	
	self.currentSample, self.currentInstrument = nil, nil
	self.source = love.audio.newQueueableSource(8363, 16, 1, 2)
	
	self.baseNote = TrackerNote.KEY.C5
end

function TrackerChannel:play(note) -- todo dont freaking tie this to xm(if i ever add support for more formats anyway)
	if not note or note.note == TrackerNote.NONE and note.volume == TrackerNote.NONE and note.effect == TrackerNote.NONE then return end
	
	local instrument, sample = note.instrument, nil
	local porta, sampleOffset = false, 0
	
	if instrument then self.currentInstrument = instrument end
	
	if note.note == TrackerNote.OFF then
		self.on = false
	elseif note.note ~= TrackerNote.NONE then
		self.volumeEnvelopeFrame, self.panEnvelopeFrame = 0, 0
		self.portaNote = TrackerNote.NONE
		self.fadeOutVolume = 65536
		self.delay = 0
		self.on = true
	end
	
	if note.volume ~= TrackerNote.NONE or (note.note ~= TrackerNote.OFF and note.note ~= TrackerNote.NONE) then self.volume = (note.volume >= 0x10 and (note.volume - 0x10) or 0x40) end
	if note.effect ~= TrackerNote.NONE then
		self:processEffect(note.effect, note.param, note.note)
		
		if note.effect == 0x9 then -- seto ffset
			sampleOffset = (note.param * 0x100)
		end
	end
	if note.note ~= TrackerNote.NONE and note.note ~= TrackerNote.OFF and self.portaNote == TrackerNote.NONE then
		self.currentSample = instrument.sampleMap[note.note]
		self.currentNote = note.note
		
		sample = self.currentSample
	end
	
	self:updateSource()
	
	if self.portaNote == TrackerNote.NONE and sample and sample.soundData then
		local target = (sample.loopStart == 0 and sample.soundData:getSize() or TrackerChannel.roundSample(sample.loopStart / sample.bytes, sample.bytes))
		
		self.source:stop()
		
		if sampleOffset > target and sample.loopStart ~= 0 then target = TrackerChannel.roundSample(sample.loopEnd / sample.bytes, sample.bytes) end
		self.source:queue(sample.soundData, sampleOffset, TrackerChannel.roundSample(target - sampleOffset, sample.bytes))
		
		if self.delay == 0 then self.source:play() end
		
		-- if not self.sound.channelMute[self.id] then trace(instrument.volume) end
		-- if sample.loopStart > 0 then trace(sample, sample.loopStart, sample.loopEnd) end
	end
	
	-- trace('play ' .. TrackerNote.noteToString(note.note) .. ' . ' .. (note.instrument and note.instrument.instrumentName or '?'))
end

function TrackerChannel.roundSample(n, bytes)
	return (math.floor(n / bytes) * bytes)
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
	
	if dt then self.volumeEnvelopeFrame = (self.volumeEnvelopeFrame + dt) end
	
	local envelopeVolume = 64
	
	local instrument = self.currentInstrument
	if instrument.volume.loopType > 0 then --TODO more envelope stuff
		local sustainPoint = instrument.volume.envelope[instrument.volume.sustain + 1]
		
		if sustainPoint and self.on then
			self.volumeEnvelopeFrame = math.min(self.volumeEnvelopeFrame, sustainPoint.frame)
		end
		
		envelopeVolume = TrackerChannel.evaluateEnvelope(instrument.volume.envelope, self.volumeEnvelopeFrame)
	end
	
	if dt and self.fadeOutVolume > 0 then
		if not self.on then self.fadeOutVolume = math.max(self.fadeOutVolume - dt * instrument.fadeOut, 0) end
		
		if self.source:getFreeBufferCount() > 0 and sample.loopType ~= 0 and sample.loopStart > 0 and sample.loopEnd > sample.loopStart then
			if sample.bidiSoundData then
				self.source:queue(sample.bidiSoundData)
			else
				self.source:queue(
					sample.soundData,
					TrackerChannel.roundSample(sample.loopStart / sample.bytes, sample.bytes),
					TrackerChannel.roundSample((sample.loopEnd - sample.loopStart) / sample.bytes, sample.bytes)
				)
			end
		end
	end
	
	self.source:setVolume(self.sound.channelMute[self.id] and 0 or (self.fadeOutVolume / 56636 * envelopeVolume / 64 * sample.volume / 64 * self.volume / 64 * self.sound.channelVolume[self.id] / 64))
	self.source:setPitch(TrackerNote.noteToPitch(self.currentNote + sample.fine / 0x80 + sample.relativeNote - self.baseNote))
end

function TrackerChannel:processEffect(effect, param, note)
	if effect == 0xc then -- set volume
		self.volume = param
	elseif effect == 0xe then
		local type = bit.band(param, 0xf0)
		local val = bit.band(param, 0x0f)
		
		if type == 0xd0 then -- note delay
			self.delay = val
		end
	end
	
	if param == TrackerNote.NONE then return end
	
	if effect == 0x01 then -- porta up
		self.currentNote = (self.currentNote + param / 8)
	elseif effect == 0x02 then -- porta down
		self.currentNote = (self.currentNote - param / 8)
	elseif effect == 0x03 then -- porta slide
		if note ~= TrackerNote.NONE then self.portaNote = note end
		
		local delta = (param / 3)
		self.currentNote = (self.currentNote + math.clamp(self.portaNote - self.currentNote, -delta, delta))
	elseif effect == 0xa then -- volume slide
		local delta = (bit.rshift(param, 4) - bit.band(param, 0xf))
		self.volume = math.clamp(self.volume + delta, 0, 64)
	elseif effect == 0xf then -- tempo
		if param < 0x20 then
			self.sound.ticksPerRow = param
		else
			self.sound.tempo = param
		end
	end
end

function TrackerChannel:update(dt)
	local dt = (dt * self.sound.tempo / 2.5)
	
	if self.delay > 0 then
		self.delay = math.max(0, self.delay - dt)
		
		if self.delay <= 0 then
			self.source:play()
		end
	end
	
	self:updateSource(dt)
end

return TrackerChannel
