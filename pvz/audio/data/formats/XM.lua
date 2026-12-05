local XM = class('XM')

function XM:init(moduleName)
	TrackerFormat.init(self, moduleName)
	
	self.version = { minor = 0; major = 0; }
end

function XM.fromPath(path) -- well TODO the same with the other data classes (or jsut phase this out)
	return XM.load(Cache.openFile(path, 'r'):read())
end

local U32, S32, F32, STRING = 0, 1, 2, 3
function XM.load(data)
	local unpk = love.data.unpack
	
	local bytePos = 0
	local function readByte(kind, count) -- todo parity and rewirte this stupid function i guess
		local prevByte, count = bytePos, (count or 4)
		
		bytePos = (bytePos + count)
		local v = data:sub(prevByte + 1, bytePos)
		
		if kind == U32 then return (unpk(count < 4 and ('<I' .. count) or '<I4', v))
		elseif kind == S32 then return (unpk(count < 4 and ('<i' .. count) or '<i4', v))
		elseif kind == F32 then return (unpk('f', v))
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
	
	xm.channelCount = readByte(U32, 2)
	if xm.channelCount > 256 then error('Too many channels') end
	for i = 1, readByte(U32, 2) do table.insert(xm.patterns, { rows = table.populate(xm.channelCount, {}); rowCount = 0; }) if #xm.patterns > 256 then error('Too many patterns') end end
	for i = 1, readByte(U32, 2) do table.insert(xm.instruments, TrackerInstrument:new()) if #xm.instruments > 256 then error('Too many instruments') end end
	
	readByte(U32, 2)
	
	xm.ticksPerRow = readByte(U32, 2)
	xm.tempo = readByte(U32, 2)
	
	for i = 1, xm.songLength do table.insert(xm.patternOrder, readByte(U32, 1) + 1) end
	
	bytePos = patternOffset
	
	for i, pattern in ipairs(xm.patterns) do
		local patternDataOffset = bytePos
		patternDataOffset = (patternDataOffset + readByte(U32))
		
		readByte(U32, 1)
		local rows = readByte(U32, 2)
		local size = readByte(U32, 2)
		
		bytePos = patternDataOffset
		
		if rows > 256 or size > 0xffff then error('Overflow') end
		
		local row, channel = 1, 1
		while (bytePos < patternDataOffset + size) do
			local msb = readByte(U32, 1)
			
			local packed = (bit.band(msb, 0x80) ~= 0)
			local note = {
				note = (packed and 0 or msb);
				channel = channel;
				
				instrument = nil;
				volume = 0;
				effect = 0;
				param = 0;
			}
			
			if packed and (bit.band(msb, 0x01) ~= 0) then note.note = readByte(U32, 1) end
			if not packed or (bit.band(msb, 0x02) ~= 0) then note.instrument = xm.instruments[readByte(U32, 1)] end
			if not packed or (bit.band(msb, 0x04) ~= 0) then note.volume = readByte(U32, 1) end
			if not packed or (bit.band(msb, 0x08) ~= 0) then note.effect = readByte(U32, 1) end
			if not packed or (bit.band(msb, 0x10) ~= 0) then note.param = readByte(U32, 1) end
			
			pattern.rows[channel][row] = note
			
			channel = (channel + 1)
			if channel > xm.channelCount then
				channel = (channel % xm.channelCount)
				row = (row + 1)
				
				if row > rows then break end
			end
		end
		
		pattern.rowCount = rows
	end
	
	-- local s = love.audio.newQueueableSource(44100, 16, 1, 64) --TEST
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
			for i = 1, (48 / 4) do table.insert(instrument.pan.envelope, { frame = readByte(U32, 2); y = (readByte(U32, 2) - 0x20); }) end
			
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
				sample.defaultVolume, sample.fine = readByte(U32, 1), readByte(S32, 1)
				local type = readByte(U32, 1)
				sample.pan, sample.relativeNote, sample._packing = (readByte(U32, 1) - 0x80), readByte(S32, 1), readByte(U32, 1)
				sample.sampleName = readByte(STRING, 22):rtrim()
				
				sample.loopType, sample.bits = bit.band(type, 0b11), (bit.band(type, 0x10) == 0 and 8 or 16)
				sample.bytes = (sample.bits / 8)
				sample.loopEnd = (sample.loopStart + sample.loopEnd)
				
				if sample.sampleCount > 0 then sample.soundData = love.sound.newSoundData(sample.sampleCount, 8363, 16, 1) end
			end
			
			for i, sample in ipairs(instrument.samples) do
				if not sample.soundData then
					-- lol
				elseif sample._packing == 0xad then
					trace('adpcm')
				else
					local samples = ffi.cast('int' .. sample.bits .. '_t*', sample.soundData:getFFIPointer())
					local bytes, form = sample.bytes, ('<i' .. sample.bytes)
					
					local value = 0
					for i = 0, (sample.sampleCount / bytes - 1) do
						local delta = unpk(form, data:sub(bytePos + 1, bytePos + bytes))
						value, bytePos = (value + delta), (bytePos + bytes)
						
						if sample.bytes == 2 then
							samples[i] = value
						else
							samples[i * 2] = value
							samples[i * 2 + 1] = value
						end
					end
					
					if sample.loopType == 2 then
						sample.bidiSoundData = love.sound.newSoundData((sample.loopEnd - sample.loopStart) * 2 / sample.bytes, 8363, 16, 1)
						
						local bidiSamples = ffi.cast('int16_t*', sample.bidiSoundData:getFFIPointer())
						local loopSampleCount, loopStart, loopEnd = (sample.loopEnd - sample.loopStart), sample.loopStart, sample.loopEnd
						
						for i = 0, (loopSampleCount / bytes - 1) do
							bidiSamples[i] = samples[loopEnd / bytes - i - 1]
							bidiSamples[i + loopSampleCount / bytes] = samples[loopStart / bytes + i]
						end
					end
					
					-- if i == math.floor(#instrument.samples / 2) then s:queue(sample.soundData) end
				end
			end
		end
	end
	-- s:play()
	
	return xm
end

return XM
