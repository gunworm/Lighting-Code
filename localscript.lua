local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local minTransparency = 0.875
local threshold = 0.875

-- Cache of valid, active beams currently in the Workspace
local activeBeams = {}
-- Store event connections so we can clean them up later
local activeConnections = {}

local function onPartAdded(part)
	local beamConnection
	local ancestryConnection

	-- Evaluate if the part is valid and in the Workspace
	local function updateTracking()
		local beam = part:FindFirstChildOfClass("Beam")
		
		if beam and part:IsDescendantOf(workspace) then
			activeBeams[part] = beam
			-- If we found the beam, we can stop listening for child additions
			if beamConnection then
				beamConnection:Disconnect()
				beamConnection = nil
			end
		else
			activeBeams[part] = nil
			-- If the beam doesn't exist yet, wait for it to be added
			if not beam and not beamConnection then
				beamConnection = part.ChildAdded:Connect(function(child)
					if child:IsA("Beam") then
						updateTracking()
					end
				end)
			end
		end
	end

	updateTracking()

	-- Dynamically track if the part enters/leaves Workspace or gets parented to nil
	ancestryConnection = part.AncestryChanged:Connect(updateTracking)

	activeConnections[part] = {
		Ancestry = ancestryConnection,
		ChildAdded = beamConnection
	}
end

local function onPartRemoved(part)
	activeBeams[part] = nil
	
	-- Clean up connections to prevent memory leaks
	local connections = activeConnections[part]
	if connections then
		if connections.Ancestry then connections.Ancestry:Disconnect() end
		if connections.ChildAdded then connections.ChildAdded:Disconnect() end
		activeConnections[part] = nil
	end
end

-- Initialize
for _, part in CollectionService:GetTagged("BeamEffect") do
	task.spawn(onPartAdded, part)
end

CollectionService:GetInstanceAddedSignal("BeamEffect"):Connect(onPartAdded)
CollectionService:GetInstanceRemovedSignal("BeamEffect"):Connect(onPartRemoved)

-- The ultra-streamlined loop: completely free of conditional safety checks!
local function updateBeamTransparency()
	local camera = workspace.CurrentCamera
	if not camera then return end

	local cameraLook = camera.CFrame.LookVector

	for part, beam in activeBeams do
		local dotProduct = cameraLook:Dot(part.CFrame.UpVector)

		if dotProduct > threshold then
			local ratio = (dotProduct - threshold) / (1 - threshold)
			beam.Transparency = NumberSequence.new(minTransparency + ((1 - minTransparency) * ratio), 1)
		else
			beam.Transparency = NumberSequence.new(minTransparency, 1)
		end
	end
end

RunService:BindToRenderStep(
	"UpdateBeamTransparency",
	Enum.RenderPriority.Camera.Value + 1,
	updateBeamTransparency
)
