local TrackerPattern = class('TrackerPattern')

function TrackerPattern:init(channels)
	self.rows = table.populate(channels, {})
end

return TrackerPattern
