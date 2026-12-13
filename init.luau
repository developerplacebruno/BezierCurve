--!strict
--!native
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

type Instance = BasePart | Model | GuiObject
type Point = vector | Vector3 | Vector2 | UDim2 | Instance

local buffer: { vector } = {}

local BezierCurve = {}

local function toVector(point: Point): vector
	local pointType = typeof(point)

	if pointType == "vector" then
		return point :: vector
	elseif pointType == "Vector3" then
		return vector.create((point :: Vector3).X, (point :: Vector3).Y, (point :: Vector3).Z)
	elseif pointType == "Vector2" then
		return vector.create((point :: Vector2).X, (point :: Vector2).Y, 0)
	elseif pointType == "UDim2" then
		return vector.create((point :: UDim2).X.Scale, (point :: UDim2).Y.Scale, 0)
	elseif pointType == "Instance" then
		local instance = point :: Instance

		if instance:IsA("BasePart") then
			return instance.Position :: any
		elseif instance:IsA("Model") then
			return instance:GetPivot().Position :: any
		elseif instance:IsA("GuiObject") then
			return vector.create(instance.Position.X.Scale, instance.Position.Y.Scale, 0)
		end
	end
	error("Invalid point type")
end

function BezierCurve.Bezier(points: { Point }, t: number): vector
	local n = #points

	for i = 1, n do
		buffer[i] = toVector(points[i])
	end

	for j = 1, n - 1 do
		for i = 1, n - j do
			local a = buffer[i]
			local b = buffer[i + 1]
			buffer[i] = a + (b - a) * t
		end
	end

	return buffer[1]
end

function BezierCurve.Tween(
	instance: Instance,
	points: { Point },
	args: {
		duration: number?,
		easingDirection: Enum.EasingDirection?,
		easingStyle: Enum.EasingStyle?,
		lookAtDirection: boolean?,
		onCompleted: (() -> ())?,
		destroyOnCompleted: boolean?,
	}?
)
	local duration = 1 / ((args and args.duration) or 0.5) -- multiplication is faster for the CPU
	local easingDirection = (args and args.easingDirection) or Enum.EasingDirection.Out
	local easingStyle = (args and args.easingStyle) or Enum.EasingStyle.Quad
	local lookAtDirection = (args and args.lookAtDirection) or false
	local onCompleted = (args and args.onCompleted) or nil
	local destroyOnCompleted = (args and args.destroyOnCompleted) or true

	local isBasePart, isModel, isGuiObject = instance:IsA("BasePart"), instance:IsA("Model"), instance:IsA("GuiObject")

	local connection: RBXScriptConnection
	local destroyingConnection: RBXScriptConnection
	local elapsed: number = 0
	local lastVector: vector = BezierCurve.Bezier(points, 0)

	local function completed()
		connection:Disconnect()
		destroyingConnection:Disconnect()

		if destroyOnCompleted then
			instance:Destroy()
		end

		if onCompleted then
			onCompleted()
		end
	end

	connection = RunService.Heartbeat:Connect(function(dt)
		elapsed += dt

		local alpha = elapsed * duration
		local t = TweenService:GetValue(alpha, easingStyle, easingDirection)
		local vector: vector = BezierCurve.Bezier(points, t)

		if isBasePart or isModel then
			local cframe: CFrame
			
			if lookAtDirection then
				cframe = CFrame.lookAt(vector :: any, vector :: any + (vector :: any - lastVector :: any))
			else
				cframe = CFrame.new(vector :: any)
			end

			(instance :: BasePart | Model):PivotTo(cframe)
		elseif isGuiObject then
			(instance :: GuiObject).Position = UDim2.fromScale(vector.x, vector.y)
		end

		lastVector = vector

		if alpha >= 1 then
			completed()
		end
	end)

	destroyingConnection = instance.Destroying:Once(function()
		completed()
	end)

	return connection
end

return BezierCurve
