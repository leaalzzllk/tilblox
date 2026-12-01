local Lighting = game:GetService("Lighting")
local Palco = {}
Palco.origem = Vector3.new(0, 32, 0)

function Palco.montar()
	local existente = workspace:FindFirstChild("TikBloxPalco")
	if existente then return existente end
	local palco = Instance.new("Model")
	palco.Name = "TikBloxPalco"
	palco.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local rng = Random.new(735)
	local cor = Color3.fromRGB
	local function peca(nome, tamanho, x, y, z, material, tinta)
		local p = Instance.new("Part")
		p.Name = nome
		p.Anchored = true
		p.CanCollide = nome == "Tabua"
		p.Size = tamanho
		p.Position = Palco.origem + Vector3.new(x,y,z)
		p.Material = material
		p.Color = tinta
		p.Parent = palco
		return p
	end
	for i = -10,10 do
		local v = rng:NextInteger(0,22)
		peca("Tabua",Vector3.new(42,0.4,0.98),0,-0.2,i,Enum.Material.WoodPlanks,cor(116+v,64+v,38+v))
	end
	for i = -7,7 do
		local x,z = i*7, rng:NextInteger(27,44)
		local h = rng:NextInteger(9,25)
		peca("Predio",Vector3.new(6.8,h,6),x,h/2-4,z,Enum.Material.Slate,cor(24,23,43))
		for y = 1,h-2,3 do
			for j = -1,1 do
				if rng:NextNumber() > 0.36 then
					local tom = rng:NextNumber() > 0.3 and cor(255,190,99) or cor(156,200,230)
					peca("Janela",Vector3.new(0.85,1.25,0.1),x+j*1.9,y-3,z-3.05,Enum.Material.Neon,tom)
				end
			end
		end
	end
	for k = 0,1 do
		local anterior
		for i = -12,12 do
			local x,y,z = i*2.2, 7+k*2.2+(i/8)^2, 7+k*5
			local lampada = peca("Lampada",Vector3.one*0.32,x,y,z,Enum.Material.Neon,cor(255,224,167))
			lampada.Shape = Enum.PartType.Ball
			if anterior then
				local a,b = anterior,lampada.Position
				local fio = peca("Fio",Vector3.new(0.06,0.06,(b-a).Magnitude),0,0,0,Enum.Material.Metal,cor(29,24,31))
				fio.CFrame = CFrame.lookAt((a+b)/2,b)
			end
			anterior = lampada.Position
		end
	end
	for _, x in ipairs({-5,5}) do
		local suporte = peca("Luz de palco",Vector3.one,x,6,-6,Enum.Material.SmoothPlastic,cor(0,0,0))
		suporte.Transparency = 1
		local luz = Instance.new("PointLight")
		luz.Brightness = 3.5
		luz.Range = 22
		luz.Color = x < 0 and cor(255,205,158) or cor(196,208,255)
		luz.Parent = suporte
	end
	Lighting.ClockTime = 0
	Lighting.Ambient = cor(64,54,81)
	Lighting.OutdoorAmbient = cor(72,70,97)
	local sky = Lighting:FindFirstChildOfClass("Sky") or Instance.new("Sky",Lighting)
	sky.MoonAngularSize = 21
	local lua = peca("Lua",Vector3.one,3,24,69,Enum.Material.SmoothPlastic,cor(255,255,255))
	lua.Transparency = 1
	local disco = Instance.new("BillboardGui")
	disco.Size = UDim2.fromScale(18,18)
	disco.LightInfluence = 0
	disco.Parent = lua
	local imagem = Instance.new("ImageLabel")
	imagem.Size = UDim2.fromScale(1,1)
	imagem.BackgroundTransparency = 1
	imagem.Image = sky.MoonTextureId
	imagem.Parent = disco
	sky.MoonAngularSize = 0
	palco.Parent = workspace
	return palco
end
return Palco
