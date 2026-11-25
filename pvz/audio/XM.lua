TrackerChannel = require 'pvz.audio.TrackerChannel'
TrackerNote = require 'pvz.audio.TrackerNote'
TrackerSample = require 'pvz.audio.TrackerSample'
TrackerPattern = require 'pvz.audio.TrackerPattern'
TrackerInstrument = require 'pvz.audio.TrackerInstrument'

local XM = class('XM')

function XM:init(moduleName)
	self.moduleName = (moduleName or 'unknown')
	self.trackerName = 'unknown'
	self.version = { minor = 0; major = 0; }
	
	self.restartPosition = 0
	self.songLength = 1
	
	self.ticksPerRow = 5
	self.bpm = 100
	
	self.instruments = {}
	self.channels = {}
	self.patterns = {}
	self.patternOrder = {}
end

local U32, S32, F32, STRING = 0, 1, 2, 3
function XM.load(path)
	local bytePos = 0
	
	local data = Cache.openFile(path, 'r'):read()
	local function readByte(kind, count) -- todo parity and rewirte this stupid function i guess
		local prevByte, count = bytePos, (count or 4)
		
		bytePos = (bytePos + count)
		local v = data:sub(prevByte + 1, bytePos)
		
		if kind == U32 then return (love.data.unpack(count < 4 and ('<I' .. count) or '<I4', v))
		elseif kind == S32 then return (love.data.unpack(count < 4 and ('<i' .. count) or '<i4', v))
		elseif kind == F32 then return (love.data.unpack('f', v))
		elseif kind == STRING then return v end
	end
	
	readByte(STRING, 17)
	local xm = XM:new(readByte(STRING, 20):rtrim())
	bytePos = (bytePos + 1)
	xm.trackerName = readByte(STRING, 20):rtrim()
	xm.version = {
		minor = readByte(U32, 1);
		major = readByte(U32, 1);
	}
	local patternOffset = bytePos
	patternOffset = (patternOffset + readByte(U32))
	
	xm.songLength = readByte(U32, 2)
	xm.restartPosition = readByte(U32, 2)
	
	if xm.songLength < 1 or xm.songLength > 256 then error(('Invalid song length %d'):format(xm.songLength)) end
	
	for i = 1, readByte(U32, 2) do table.insert(xm.channels, TrackerChannel:new()) if #xm.channels > 256 then error('Too many channels') end end
	for i = 1, readByte(U32, 2) do table.insert(xm.patterns, TrackerPattern:new(#xm.channels)) if #xm.patterns > 256 then error('Too many patterns') end end
	for i = 1, readByte(U32, 2) do table.insert(xm.instruments, TrackerInstrument:new()) if #xm.instruments > 256 then error('Too many instruments') end end
	
	readByte(U32, 2)
	
	xm.ticksPerRow = readByte(U32, 2)
	xm.bpm = readByte(U32, 2)
	
	for i = 1, xm.songLength do table.insert(xm.patternOrder, readByte(U32, 1)) end
	
	bytePos = patternOffset
	
	for i, pattern in ipairs(xm.patterns) do
		local patternDataOffset = bytePos
		patternDataOffset = (patternDataOffset + readByte(U32))
		
		readByte(U32, 1)
		local rows = readByte(U32, 2)
		local size = readByte(U32, 2)
		
		bytePos = patternDataOffset
		
		if rows > 256 or size > 0xffff then error('Overflow') end
		
		local row = 1
		local channel = 1
		while (row <= rows and bytePos < patternDataOffset + size) do
			local msb = readByte(U32, 1)
			
			local packed = (bit.band(msb, 0x80) ~= 0)
			local note = TrackerNote:new(packed and 0 or msb, channel)
			
			if packed and (bit.band(msb, 0x01) ~= 0) then note.note = readByte(U32, 1) end
			if not packed or (bit.band(msb, 0x02) ~= 0) then note.instrument = xm.instruments[readByte(U32, 1) + 1] end
			if not packed or (bit.band(msb, 0x04) ~= 0) then note.volume = readByte(U32, 1) end
			if not packed or (bit.band(msb, 0x08) ~= 0) then note.effect = readByte(U32, 1) end
			if not packed or (bit.band(msb, 0x10) ~= 0) then note.param = readByte(U32, 1) end
			
			table.insert(pattern.rows[channel], note)
			
			channel = (channel + 1)
			if channel > #xm.channels then
				channel = (channel % #xm.channels)
				row = (row + 1)
			end
		end
	end
	
	--local s = love.audio.newQueueableSource(44100, 16, 1, 64) TEST
	for i, instrument in ipairs(xm.instruments) do
		local instrumentDataOffset = bytePos
		instrumentDataOffset = (instrumentDataOffset + readByte(U32))
		
		instrument.instrumentName = readByte(STRING, 22):rtrim()
		readByte(U32, 1)
		local samples = readByte(U32, 2)
		
		if samples > 96 then error('Overflow') end
		
		instrument.samples = table.populate(samples, TrackerSample:new())
		
		local sampleDataOffset = bytePos
		sampleDataOffset = (sampleDataOffset + readByte(U32))
		
		if samples > 0 then
			for i = 1, 96 do instrument.sampleMap[i] = instrument.samples[readByte(U32, 1) + 1] end
			
			for i = 1, (48 / 4) do table.insert(instrument.volume.envelope, { frame = readByte(U32, 2); y = readByte(U32, 2); }) end
			for i = 1, (48 / 4) do table.insert(instrument.pan.envelope, { frame = readByte(U32, 2); y = readByte(U32, 2); }) end
			
			local volumePoints, panPoints = readByte(U32, 1), readByte(U32, 1)
			if volumePoints > (48 / 4) or panPoints > (48 / 4) then error('Too many envelope points') end
			table.resize(instrument.volume.envelope, volumePoints)
			table.resize(instrument.pan.envelope, panPoints)
			
			instrument.volume.sustain = readByte(U32, 1)
			instrument.volume.loopStart = readByte(U32, 1)
			instrument.volume.loopEnd = readByte(U32, 1)
			instrument.pan.sustain = readByte(U32, 1)
			instrument.pan.loopStart = readByte(U32, 1)
			instrument.pan.loopEnd = readByte(U32, 1)
			instrument.volume.loopType = readByte(U32, 1)
			instrument.pan.loopType = readByte(U32, 1)
			instrument.vibrato.type = readByte(U32, 1)
			instrument.vibrato.sweep = readByte(U32, 1)
			instrument.vibrato.depth = readByte(U32, 1)
			instrument.vibrato.rate = readByte(U32, 1)
			
			instrument.fadeOut = readByte(U32, 2)
			readByte(STRING, 22)
			
			-- trace(instrument.instrumentName)
			
			for i, sample in ipairs(instrument.samples) do
				sample.sampleCount, sample.loopStart, sample.loopEnd = readByte(U32), readByte(U32), readByte(U32)
				sample.volume, sample.fine = readByte(U32, 1), readByte(S32, 1)
				local type = readByte(U32, 1)
				sample.pan, sample.relativeNote, sample._packing = readByte(U32, 1), readByte(U32, 1), readByte(U32, 1)
				sample.sampleCount = (sample.sampleCount * 8 / sample.bits)
				sample.sampleName = readByte(STRING, 22):rtrim()
				
				sample.loopType, sample.bits = bit.band(type, 0x01), (bit.band(type, 0x10) == 0 and 8 or 16)
				if sample.sampleCount > 0 then sample.soundData = love.sound.newSoundData(sample.sampleCount, 44100, sample.bits, 1) end
				
				instrument.samples[i] = sample
			end
			
			for i, sample in ipairs(instrument.samples) do
				if not sample.soundData then
					-- lol
				elseif sample._packing == 0xad then
					trace('adpcm')
				else
					local soundData = sample.soundData
					
					local value = 0
					for i = 0, (sample.sampleCount - 1) do
						local delta = readByte(S32, sample.bits / 8)
						value = (math.wrap(value + delta, -0x8000, 0x8000) / 0x8000 * 4) -- idk what the volume math is(cries)
						
						soundData:setSample(i, value)
					end
					
					-- if i == math.floor(#instrument.samples / 2) then s:queue(soundData) end
				end
			end
		end
	end
	--s:play()
	
	return xm
end

return XM
