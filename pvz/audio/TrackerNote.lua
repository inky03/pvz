local TrackerNote = class('TrackerNote')

TrackerNote.keys = { 'C-' ; 'C#' ; 'D-' ; 'D#' ; 'E-' ; 'F-' ; 'F#' ; 'G-' ; 'G#' ; 'A-' ; 'A#' ; 'B' }

function TrackerNote:init(note, channel)
	self.note = note
	self.channel = channel
	
	self.instrument = nil
	self.volume = 0
	self.effect = 0
	self.param = 0
end

function TrackerNote.noteToString(note)
	if note == 0 then
		return 'No note'
	elseif note < 97 then
		return (TrackerNote.keys[(note - 1) % #TrackerNote.keys + 1] .. math.ceil(note / #TrackerNote.keys))
	else
		return 'Note off'
	end
end

function TrackerNote:__tostring()
	local info = {}
	if self.note > 0 then table.insert(info, 'note: ' .. TrackerNote.noteToString(self.note)) end
	if self.instrument then table.insert(info, 'instrument: ' .. tostring(self.instrument)) end
	
	return ('TrackerNote(%s)'):format(table.concat(info, ', '))
end

return TrackerNote
