local TrackerNote = class('TrackerNote')

TrackerNote.keyStrings = { 'C-' ; 'C#' ; 'D-' ; 'D#' ; 'E-' ; 'F-' ; 'F#' ; 'G-' ; 'G#' ; 'A-' ; 'A#' ; 'B-' }

TrackerNote.NONE = 0
TrackerNote.OFF = 97
TrackerNote.KEY = {}

for i = 1, 96 do
	local key = TrackerNote.keyStrings[(i - 1) % #TrackerNote.keyStrings + 1]:gsub('%-', ''):gsub('#', 'S')
	TrackerNote.KEY[key .. math.ceil(i / 12)] = i
end

function TrackerNote.stringToNote(str)
	local str = (str and str:upper() or '')
	
	if TrackerNote.keyStrings[str] then return TrackerNote.keyStrings[str] end
	for i, sub in ipairs(TrackerNote.keyStrings) do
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
		return (TrackerNote.keyStrings[(note - 1) % 12 + 1] .. math.ceil(note / 12))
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
