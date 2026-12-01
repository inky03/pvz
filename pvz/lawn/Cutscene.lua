local Cutscene = UIContainer:extend('Cutscene')

Cutscene.duration = 0

function Cutscene:init(state)
	UIContainer.init(self, 0, 0, state.w, state.h)
	
	self.pauseState = false
	self.state = state
	self.counter = 0
end

function Cutscene:update(dt)
	UIContainer.update(self, dt)
	
	self.counter = math.min(self.counter + dt * Constants.tickPerSecond * 10, self.duration)
end

function Cutscene:finish()
	self.state:startNextCutscene()
	self:destroy()
end

return Cutscene