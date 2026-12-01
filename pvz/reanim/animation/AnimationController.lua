local AnimationController = class('AnimationController')

Animation = require 'pvz.reanim.animation.Animation'

function AnimationController:init(reanim)
	self.list = {}
	
	self.onFinish = Signal:new()
	self.onFrame = Signal:new()
	self.onLoop = Signal:new()
	
	self.groundVelocity = 0
	self.loop = true
	
	self.frame = 0
	self.frameFloat = 0
	self.length = 0
	
	self.crossFadeLength = 0
	self.crossFade = 0
	
	if reanim then self:setReanim(reanim) end
	
	self:reset()
end

function AnimationController:setReanim(reanim)
	if not reanim then return end
	
	self.reanim = reanim
	
	table.clear(self.list)
	
	self._prev = nil
	self._cur = self:add('')
	self._ghost = Animation:new(self, reanim)
	self.current = Animation:new(self, reanim)
	
	self:reset()
end

function AnimationController:reset()
	self.name = ''
	
	self.finished = false
	self.paused = false
	self.speed = 1
end

function AnimationController:setFrameRate(fps)
	self.speed = (fps / self.reanim.fps)
end
function AnimationController:update(dt, noDiff)
	if self.paused or not self.reanim then return end
	
	self.truncateActive = self._cur.truncateActive
	
	for i = 1, #self.list do
		local anim = self.list[i]
		if anim == self._cur or anim == self._prev or anim.parallel then
			anim:update(dt * self.speed, anim == self._cur)
		end
	end
	
	local ground, groundX = self._cur:getLayer('_ground'), 0
	if ground then groundX = ground.x end
	
	self._cur.loop = self.current.loop
	self.current.lerp = self._cur.lerp
	self.current.next = self._cur.next
	self.current.frame = self._cur.frame
	self.current.finished = self._cur.finished
	self.finished = self._cur.finished
	self._cur:updateFrame(0)
	
	self.length = self._cur.length
	self.frame = self.current.frame
	self.frameFloat = math.lerp(self.current.frame, self.current.next, self.current.lerp)
	
	self.groundVelocity = (ground and ground.active and not self._cur.justFinished and (groundX - ground.x) or 0)
	
	if self.crossFade < 1 then
		if self._prev then
			local ground, groundX = self._prev:getLayer('_ground'), 0
			if ground then groundX = ground.x end
			
			self._prev:updateFrame(0)
			
			self.groundVelocity = (ground and ground.active and not self._prev.justFinished and (groundX - ground.x) or 0)
		end
		
		if self.crossFadeLength > 0 then
			self.crossFade = math.min(1, self.crossFade + dt * self.speed / self.crossFadeLength)
		else
			self.crossFade = 1
		end
	end
	
	self:updateFrame(dt)
end
function AnimationController:updateFrame(dt)
	for i = 1, #self.current.layers do
		local layer = self.current.layers[i]:lerp(
			self._ghost.layers[i],
			self._cur.layers[i],
			self.crossFade,
			self.truncateActive
		)
		
		if layer.active then
			for i = 1, #layer.attachments do
				if layer.attachments[i].update then
					layer.attachments[i].object:update(dt)
				end
			end
			
			if layer.attachment then layer.attachment:update(dt) end
		end
		
		layer:updateAttacher()
	end
end

function AnimationController:framesToSeconds(n)
	return (n / self.reanim.fps / self.speed)
end

function AnimationController:attach(layer, object, basePose, after, update)
	local basePose = (basePose or (#self.name > 0 and self.name or nil))
	local baseLayer = self:getLayer(layer)
	
	if baseLayer then
		local transform = ReanimFrame:new()
		
		if basePose then
			local base = Animation:new(self, self.reanim)
			local reanimTrack = self.reanim:getTrack(basePose)
			
			if reanimTrack then
				base:setTrack(reanimTrack, after)
				base:reset()
				base:updateFrame(0)
				
				transform:copy(base:getLayer(layer)):negate()
			else
				print(('%s: Track %s doesn\'t exist'):format(self.reanim.name, basePose))
				return
			end
		end
		
		return baseLayer:attach(object, transform, update)
	else
		print(('%s: Layer %s doesn\'t exist'):format(self.reanim.name, layer))
		
		return nil
	end
end
function AnimationController:detach(layer, object, destroy)
	local baseLayer = self:getLayer(layer)
	
	if baseLayer then
		baseLayer:detach(object, destroy)
	else
		print(('%s: Layer %s doesn\'t exist'):format(self.reanim.name, layer))
		
		return nil
	end
end
function AnimationController:detachAll(layer, destroy)
	local baseLayer = self:getLayer(layer)
	
	if baseLayer then
		baseLayer:detachAll(destroy)
	else
		print(('%s: Layer %s doesn\'t exist'):format(self.reanim.name, layer))
		
		return nil
	end
end

function AnimationController:get(name)
	return lambda.find(self.list, function(anim) return anim.name == name end)
end
function AnimationController:remove(name)
	for i, anim in ipairs(self.list) do
		if anim.name == name then
			table.remove(self.list, i)
			return
		end
	end
end
function AnimationController:add(name, track, loop)
	local anim = self:get(name)
	if anim then
		print(('%s: Animation %s already exists'):format(self.reanim.name, name))
		return anim
	end
	
	anim = Animation:new(self, self.reanim, name)
	anim.loop = (loop == nil and true or loop)
	
	if track then
		local reanimTrack = self.reanim:getTrack(track)
		if reanimTrack then
			anim:setTrack(reanimTrack)
		else
			print(('%s: Track %s doesn\'t exist'):format(self.reanim.name, track))
		end
	end
	anim:reset()
	
	table.insert(self.list, anim)
	return anim
end
function AnimationController:play(name, force, crossFade, reset, frameRate)
	if not name then
		self:play('')
	elseif force or self.current.name ~= name or self.finished then
		local reset = (reset == nil and true or reset)
		local anim = self:get(name)
		if anim then
			self._prev = self._cur
			
			lambda.foreach(self._ghost.layers, function(layer, i) layer:copy(self.current.layers[i]) end)
			
			self._cur = anim
			self.current.name = anim.name
			self.current.loop = anim.loop
			self.current.length = anim.length
			self.current.track = anim.track
			self.current.first = anim.first
			self.current.last = anim.last
			self.current.fps = anim.fps
			self.loop = anim.loop
			self.name = name
			
			self.crossFade = 0
			self.crossFadeLength = (crossFade or (force and 0 or self:framesToSeconds(3)))
			
			if frameRate then anim:setFrameRate(frameRate) end
			if reset then anim:reset() end
			
			self:update(0)
		else
			print(('%s: Animation %s doesn\'t exist'):format(self.reanim.name, name))
		end
	else
		-- let animation play ..
	end
end
function AnimationController:setLoop(loop)
	self.current.loop = loop
	self.loop = loop
	return loop
end
function AnimationController:setFrame(index, next, lerp)
	self._cur:setFrame(index, next, lerp)
	self:update(0)
end
function AnimationController:setTime(perc)
	self._cur:setTime(perc)
	self:update(0)
end
function AnimationController:getFrame()
	return self._cur
end

function AnimationController:getDurationInSeconds()
	return self._cur:getDurationInSeconds()
end

function AnimationController:getLayer(find)
	return self.current:getLayer(find)
end

return AnimationController