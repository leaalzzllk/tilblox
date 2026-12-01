local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local player = Players.LocalPlayer
local palco = workspace:WaitForChild("TikBloxPalco")
while palco:GetAttribute("PreviaDoEditor") do
	task.wait()
	palco = workspace:WaitForChild("TikBloxPalco")
end
local origem = palco:GetAttribute("Centro")
while not origem do
	palco:GetAttributeChangedSignal("Centro"):Wait()
	origem = palco:GetAttribute("Centro")
end
local gui = Instance.new("ScreenGui")
gui.Name = "TikBloxTransmissao"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")
local function linha(parent, texto, altura, tamanho, cor)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1,0,0,altura)
	label.Font = Enum.Font.GothamBold
	label.TextSize = tamanho
	label.TextColor3 = cor
	label.TextStrokeTransparency = 0.6
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Text = texto
	label.Parent = parent
	return label
end
local branco = Color3.fromRGB(250,248,243)
local titulo = linha(gui,"COMENTE SEU NICK DO ROBLOX",28,18,branco)
titulo.Position = UDim2.new(0,16,0,8)
local cartao = Instance.new("Frame")
cartao.Position = UDim2.fromOffset(16,43)
cartao.Size = UDim2.fromOffset(244,68)
cartao.BackgroundColor3 = Color3.fromRGB(20,19,29)
cartao.BackgroundTransparency = 0.18
cartao.Parent = gui
Instance.new("UICorner",cartao).CornerRadius = UDim.new(0,12)
local foto = Instance.new("ImageLabel")
foto.Size = UDim2.fromOffset(50,50)
foto.Position = UDim2.fromOffset(9,9)
foto.BackgroundColor3 = Color3.fromRGB(53,67,67)
foto.Parent = cartao
Instance.new("UICorner",foto).CornerRadius = UDim.new(1,0)
local nome = linha(cartao,"Palco aberto",22,16,branco)
local nick = linha(cartao,"Aguardando o próximo avatar",17,12,Color3.fromRGB(199,199,208))
local aura = linha(cartao,"",16,12,Color3.fromRGB(248,204,129))
for i,label in ipairs({nome,nick,aura}) do
	label.Position = UDim2.fromOffset(68,({5,28,46})[i])
	label.Size = UDim2.new(1,-75,0,label.Size.Y.Offset)
end
local aviso = linha(gui,"",22,13,branco)
aviso.Position = UDim2.fromOffset(18,115)
player:GetAttributeChangedSignal("TikBloxAviso"):Connect(function()
	aviso.Text = player:GetAttribute("TikBloxAviso") or ""
end)
local entrada = os.clock()
local ativo
local conexao
local function chegada(model)
	local idade = workspace:GetServerTimeNow() - (model:GetAttribute("Inicio") or 0)
	if idade > 3 then return end
	local altura = model:GetAttribute("Altura") or 5
	local function pulso(nome, tamanho, final, centro, cor, tempo, alpha)
		local p = Instance.new("Part")
		p.Name = nome
		p.Shape = Enum.PartType.Cylinder
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Color = cor
		p.Transparency = alpha
		p.Size = tamanho
		p.CFrame = CFrame.new(centro)*CFrame.Angles(0,0,math.pi/2)
		p.Parent = workspace
		TweenService:Create(p,TweenInfo.new(tempo,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),
			{Size=final,Transparency=1}):Play()
		game:GetService("Debris"):AddItem(p,tempo+0.1)
	end
	local violeta = Color3.fromRGB(211,124,255)
	local h = altura*4
	pulso("FeixeDeEntrada",Vector3.new(h,1.3,1.3),Vector3.new(h,0.08,0.08),origem+Vector3.yAxis*h/2,violeta,0.68,0.16)
	pulso("OndaDeEntrada",Vector3.new(0.06,0.8,0.8),Vector3.new(0.06,altura*2.4,altura*2.4),origem+Vector3.yAxis*0.07,violeta,0.92,0.28)
end
local function atualizar()
	local novo = palco:FindFirstChild("NoPalco")
	if novo == ativo then return end
	if conexao then conexao:Disconnect() end
	ativo = novo
	entrada = os.clock()
	if not ativo then
		nome.Text = "Palco aberto"
		nick.Text = "Aguardando o próximo avatar"
		aura.Text = ""
		foto.Image = ""
		return
	end
	chegada(ativo)
	local tikTokNickname = ativo:GetAttribute("TikTokNickname")
	local tikTokUniqueId = ativo:GetAttribute("TikTokUniqueId")
	nome.Text = tikTokNickname and tikTokNickname ~= "" and tikTokNickname or (ativo:GetAttribute("DisplayName") or ativo:GetAttribute("Nick"))
	if tikTokUniqueId and tikTokUniqueId ~= "" then
		nick.Text = "@" .. tikTokUniqueId .. " · Roblox @" .. ativo:GetAttribute("Nick")
	else
		nick.Text = "@" .. ativo:GetAttribute("Nick")
	end
	local tikTokFoto = ativo:GetAttribute("TikTokProfilePictureUrl")
	-- URLs externas do CDN do TikTok não são exibidas diretamente pelo Roblox.
	-- Mantemos o cabeçalho reconhecido pelo cartão e usamos o avatar Roblox aprovado.
	foto.Image = "rbxthumb://type=AvatarHeadShot&id=" .. ativo:GetAttribute("UserId") .. "&w=150&h=150"
	local function pontos()
		aura.Text = string.format("%.1f AURA",ativo:GetAttribute("Aura") or 0):gsub("%.",",")
	end
	pontos()
	conexao = ativo:GetAttributeChangedSignal("Aura"):Connect(pontos)
end
local function mudou(obj) if obj.Name == "NoPalco" then atualizar() end end
palco.ChildAdded:Connect(mudou)
palco.ChildRemoved:Connect(mudou)
atualizar()
RunService:BindToRenderStep("TikBloxCamera",Enum.RenderPriority.Camera.Value+1,function()
	local camera = workspace.CurrentCamera
	if not camera then return end
	local t = os.clock()-entrada
	local aproximacao = TweenService:GetValue(math.clamp(t/2,0,1),Enum.EasingStyle.Sine,Enum.EasingDirection.InOut)
	local altura = ativo and ativo:GetAttribute("Altura") or 5.5
	local distancia = math.max(altura*1.9,10) + 4*(1-aproximacao)
	local saida = ativo and ativo:GetAttribute("Saida")
	if saida then
		local recuo = math.clamp((workspace:GetServerTimeNow()-saida)/1.25,0,1)
		distancia += 4*recuo*recuo*(3-2*recuo)
	end
	local foco = origem + Vector3.new(0,altura*0.54,0)
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 46
	camera.CFrame = CFrame.lookAt(origem+Vector3.new(math.sin(t*0.33)*0.85,altura*0.60,-distancia),foco)
	camera.Focus = CFrame.new(foco)
end)

-- Mantém uma coreografia local em rigs R6 e R15 quando o emote não carrega.
local rig
local novasJuntas
local juntas = {}
RunService.PreSimulation:Connect(function()
	if ativo ~= rig then
		rig = ativo
		table.clear(juntas)
		if novasJuntas then novasJuntas:Disconnect() end
		if rig then
			local function registrar(j)
				if j:IsA("Motor6D") or j:IsA("AnimationConstraint") then juntas[(j.Name:gsub(" ",""))] = j end
			end
			novasJuntas = rig.DescendantAdded:Connect(registrar)
			for _,j in ipairs(rig:GetDescendants()) do registrar(j) end
		end
	end
	if not rig then return end
	local idade = workspace:GetServerTimeNow() - (rig:GetAttribute("Inicio") or 0)
	local humanoid = rig:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if idade >= 1.45 and animator then
		for _,track in ipairs(animator:GetPlayingAnimationTracks()) do
			if track.Priority == Enum.AnimationPriority.Action and track.Length > 0 and track.WeightCurrent > 0 then return end
		end
	end
	local modo = ((rig:GetAttribute("Passo") or 1)-1+math.floor(math.max(0,idade-1.45)/4.8))%3
	local t = math.max(0,idade-1.45)*5.8
	local apoio = math.sin(math.pi*math.clamp(idade/1.45,0,1))^2
	local passo,contratempo = math.sin(t),math.cos(t)
	for nome,j in pairs(juntas) do
		if nome=="LeftShoulder" or nome=="RightShoulder" then
			local lado = nome=="LeftShoulder" and -1 or 1
			if idade < 1.45 then
				j.Transform = CFrame.Angles(-0.5*apoio,0,lado*(lado==1 and 2.6 or 0.55)*apoio)
			elseif modo == 1 then
				j.Transform = CFrame.Angles(1.35+0.45*contratempo,lado*0.65*passo,lado*(0.9+0.55*passo))
			elseif modo == 2 then
				j.Transform = CFrame.Angles(0.4+lado*passo*1.3,0,lado*(1.3-contratempo*0.7))
			else
				j.Transform = CFrame.Angles(0.5+lado*passo*0.85,lado*0.15,lado*(0.45+contratempo*0.25))
			end
		elseif nome=="LeftHip" or nome=="RightHip" then
			local lado = nome=="LeftHip" and -1 or 1
			j.Transform = CFrame.Angles(lado*passo*0.58+apoio*0.8,0,contratempo*0.09)
		elseif nome=="Root" or nome=="RootJoint" then
			j.Transform = CFrame.new(passo*0.27,math.abs(contratempo)*0.22,0)*CFrame.Angles(0,passo*0.22,passo*0.08)
		end
	end
end)
