local LawnPrepareCutscene = Cutscene:extend('LawnPrepareCutscene')

LawnPrepareCutscene.timeSeedBankStart = 0
LawnPrepareCutscene.timeSeedBankEnd = 250

LawnPrepareCutscene.lawnMowerStart = { 300 ; 250; 200 ; 150 ; 100 ; 50 }
LawnPrepareCutscene.lawnMowerDuration = 250

LawnPrepareCutscene.curve = Curve.QUAD_IN_OUT

LawnPrepareCutscene.duration = math.max(LawnPrepareCutscene.timeSeedBankEnd, LawnPrepareCutscene.lawnMowerStart[1] + LawnPrepareCutscene.lawnMowerDuration)

function LawnPrepareCutscene:init(challenge)
	Cutscene.init(self, challenge)
	
	self.cutscenePhase = 0
	
	challenge.seeds.y = -challenge.seeds.h
	challenge.seeds:revive()
	
	if challenge.fog then
		challenge.fogBlownCountdown = challenge.fogIntroReturnTime
		challenge.animateFog = true
	end
end

function LawnPrepareCutscene:update(dt)
	Cutscene.update(self, dt)
	
	self.state.seeds.y = math.round(Curve.animate(self.timeSeedBankStart, self.timeSeedBankEnd, self.counter, -self.state.seeds.h, 0, self.curve))
	
	local fogFinished = (not self.state.fog or self.state.fogBlownCountdown <= 0)
	if self.counter >= self.duration and fogFinished then
		self:finish()
	end
end

return LawnPrepareCutscene