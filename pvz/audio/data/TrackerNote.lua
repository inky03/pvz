local TrackerNote = class('TrackerNote')

TrackerNote.keys = { 'C-' ; 'C#' ; 'D-' ; 'D#' ; 'E-' ; 'F-' ; 'F#' ; 'G-' ; 'G#' ; 'A-' ; 'A#' ; 'B-' }
TrackerNote.NONE = 0
TrackerNote.OFF = 97

function TrackerNote.stringToNote(str)
	local str = (str and str:upper() or '')
	
	for i, sub in ipairs(TrackerNote.keys) do
		if str:find(sub:gsub('%-', '%%-')) then -- die
			return (i + tonumber(str:sub(#sub + 1)) * 12 - 12)
		end
	end
	
	return (str == 'NOTE OFF' and TrackerNote.OFF or TrackerNote.NONE)
end
function TrackerNote.noteToString(note)
	if note == 0 then
		return 'No note'
	elseif note < 97 then
		return (TrackerNote.keys[(note - 1) % #TrackerNote.keys + 1] .. math.ceil(note / #TrackerNote.keys))
	elseif note == 97 then
		return 'Note off'
	end
end
function TrackerNote.noteToPitch(note)
	return math.pow(2, note / 12)
end

function TrackerNote:__tostring()
	local info = {}
	if self.note > 0 then table.insert(info, 'note: ' .. TrackerNote.noteToString(self.note)) end
	if self.instrument then table.insert(info, 'instrument: ' .. tostring(self.instrument)) end
	
	return ('TrackerNote(%s)'):format(table.concat(info, ', '))
end

return TrackerNote
