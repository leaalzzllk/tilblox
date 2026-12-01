local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local BRIDGE_URL = "https://tikblox-bridge.onrender.com/api/roblox"
local BRIDGE_TOKEN = "YOUR_ROBLOX_BRIDGE_TOKEN" -- o MESMO segredo do .env do seu servidor
local POLL_INTERVAL_SECONDS = 3

if game:GetService("RunService"):IsStudio() and script:GetAttribute("StudioBridgeToken") then
	BRIDGE_TOKEN = script:GetAttribute("StudioBridgeToken")
end
if game:GetService("RunService"):IsStudio()
	and script:GetAttribute("StudioBridgeUseLocal") == true
	and script:GetAttribute("StudioBridgePort") then
	BRIDGE_URL = "http://127.0.0.1:" .. script:GetAttribute("StudioBridgePort") .. "/api/roblox"
	BRIDGE_TOKEN = script:GetAttribute("StudioBridgeToken")
end
local function sendRequest(path, method, body)
	local options = {
		Url = BRIDGE_URL .. path,
		Method = method,
		Headers = {
			["x-bridge-token"] = BRIDGE_TOKEN,
			["Content-Type"] = "application/json",
		},
	}
	if body then
		options.Body = HttpService:JSONEncode(body)
	end
	return HttpService:RequestAsync(options)
end

local Palco = require(script.Parent:WaitForChild("Palco"))
local maquete = workspace:FindFirstChild("TikBloxPalco")
if maquete and maquete:GetAttribute("PreviaDoEditor") then maquete:Destroy() end
local palco = Palco.montar()
palco:SetAttribute("Centro", Palco.origem)
local fila = {}
local atual
local fim = 0
local previa
local ativoNaPonte = false
local function concluir(id)
	if not id then return end
	task.spawn(function()
		for tentativa = 1, 3 do
			local ok, resposta = pcall(sendRequest,"/complete","POST",{id=id})
			if ok and (resposta.Success or resposta.StatusCode == 404) then return end
			task.wait(tentativa*2)
		end
		warn("TikBlox: falhou a confirmação do pedido.")
	end)
end
local function retirar()
	if atual then
		local id = atual:GetAttribute("Pedido")
		atual:Destroy()
		atual = nil
		concluir(id)
	end
end
local function animarSaida(model)
	local root = model:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local duracao = 1.25
	local inicio = workspace:GetServerTimeNow()
	model:SetAttribute("Saida",inicio)
	local origem = root.CFrame
	local altura = model:GetAttribute("Altura") or 5
	local tween = game:GetService("TweenService")
	for _, parte in ipairs(model:GetDescendants()) do
		if parte:IsA("BasePart") or parte:IsA("Decal") then
			tween:Create(parte,TweenInfo.new(0.7,Enum.EasingStyle.Sine,Enum.EasingDirection.In,0,false,0.55),{Transparency=1}):Play()
		end
	end
	while model.Parent do
		local t = math.clamp((workspace:GetServerTimeNow()-inicio)/duracao,0,1)
		local curva = t*t*(3-2*t)
		root.CFrame = origem * CFrame.new(0,altura*0.62*curva,0) * CFrame.Angles(0,math.pi*1.5*curva,0)
		if t>=1 then break end
		game:GetService("RunService").Heartbeat:Wait()
	end
end
local sequencia = 0
local repertorio = {
	R6 = {182435998, 182436842, 182436935},
	R15 = {507771019, 507776043, 507777268},
}

local catalogoUrl = "https://catalogroblox-1.onrender.com/catalog/emotes?keyword=dance&limit=10&skipThumbnails=true"
local insertService = game:GetService("InsertService")
local dancasCatalogo = {}
local function carregarCatalogo()
	local resposta = HttpService:RequestAsync({Url=catalogoUrl, Method="GET"})
	if not resposta.Success then error("HTTP " .. resposta.StatusCode) end
	local itens = HttpService:JSONDecode(resposta.Body).items
	local anteriores = {}
	for _,danca in ipairs(dancasCatalogo) do anteriores[danca.item] = danca end
	local novas, vistos = {}, {}
	for _,item in ipairs(itens) do
		local id = tonumber(item.id)
		if item.animationKind ~= "emote" or not id or vistos[id] then continue end
		vistos[id] = true
		local danca = anteriores[id]
		if not danca then
			local ok, pacote = pcall(insertService.LoadAsset,insertService,id)
			if ok then
				local animacao = pacote:FindFirstChildWhichIsA("Animation",true)
				local clipe = animacao and animacao.AnimationId:match("^rbxassetid://(%d+)$")
				if clipe then danca = {item=id, clipe=tonumber(clipe)} end
				pacote:Destroy()
			end
		end
		if danca then
			table.insert(novas,danca)
			if #dancasCatalogo == 0 then dancasCatalogo = {danca} end
		end
	end
	if #novas == 0 then error("nenhum emote utilizável na resposta") end
	dancasCatalogo = novas
end
task.spawn(function()
	while true do
		local ok, erro = pcall(carregarCatalogo)
		if not ok then warn("TikBlox: catálogo de danças indisponível",erro) end
		task.wait(ok and 600 or 30)
	end
end)

local function coreografar(model, humanoid, root, centro, altura, inicio, indice)
	local duracao = 1.45
	local RunService = game:GetService("RunService")
	while model.Parent and not model:GetAttribute("Saida") do
		local t = math.clamp((workspace:GetServerTimeNow() - inicio) / duracao, 0, 1)
		local queda = math.max(0, 1-t/0.32)
		local apoio = math.sin(math.pi * math.clamp((t-0.05)/0.95, 0, 1))^2
		root.CFrame = centro * CFrame.new(0, altura*(0.52*queda^2 - 0.17*apoio), 0)
			* CFrame.Angles(-0.65*apoio, 0.5*queda, -0.24*apoio)
		if t >= 1 then break end
		RunService.Heartbeat:Wait()
	end
	if not model.Parent then return end
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator", humanoid)
	local reservas = repertorio[humanoid.RigType.Name]
	local anterior
	while model.Parent and not model:GetAttribute("Saida") do
		local clipe = Instance.new("Animation")
		local danca
		if humanoid.RigType == Enum.HumanoidRigType.R15 and #dancasCatalogo > 0 then
			danca = dancasCatalogo[(indice-1)%#dancasCatalogo+1]
		end
		local id = danca and danca.clipe or reservas[(indice-1)%#reservas+1]
		clipe.AnimationId = "rbxassetid://" .. id
		local ok, faixa = pcall(animator.LoadAnimation, animator, clipe)
		clipe:Destroy()
		if ok then
			faixa.Priority = Enum.AnimationPriority.Action
			faixa.Looped = true
			faixa:Play(0.25)
			model:SetAttribute("EmoteCatalogoId",danca and danca.item)
		end
		if anterior then
			anterior:Stop(0.25)
			local antiga = anterior
			task.delay(0.3,function() antiga:Destroy() end)
		end
		anterior = ok and faixa or nil
		task.wait(4.8)
		indice += 1
	end
	if anterior then anterior:Destroy() end
end
local function apresentar(pedido)
	local id = pedido.userId or Players:GetUserIdFromNameAsync(pedido.name)
	local model
	if pedido.previa and pedido.player then
		local char = pedido.player.Character
		if char and char:FindFirstChildOfClass("Humanoid") then
			local original = char.Archivable
			char.Archivable = true
			model = char:Clone()
			char.Archivable = original
		end
	end
	if not model then model = Players:CreateHumanoidModelFromUserIdAsync(id) end
	for _, obj in ipairs(model:GetDescendants()) do
		if obj:IsA("LuaSourceContainer") or obj:IsA("Tool") then obj:Destroy()
		elseif obj:IsA("BasePart") then obj.CanCollide = false end
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root then model:Destroy() error("avatar sem rig") end
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	root.Anchored = true
	model.Name = "NoPalco"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	model:PivotTo(CFrame.new(Palco.origem))
	local caixa,tamanho = model:GetBoundingBox()
	model:PivotTo(model:GetPivot()+Vector3.new(0,Palco.origem.Y-caixa.Y+tamanho.Y/2,0))
	model:SetAttribute("Altura",tamanho.Y)
	model:SetAttribute("Nick",pedido.name)
	model:SetAttribute("DisplayName",pedido.displayName or pedido.name)
	model:SetAttribute("TikTokUniqueId",pedido.tiktokUniqueId or "")
	model:SetAttribute("TikTokNickname",pedido.tiktokNickname or "")
	model:SetAttribute("TikTokProfilePictureUrl",pedido.tiktokProfilePictureUrl or "")
	local tiktokFallback = pedido.tiktok or pedido.tiktokUsername or pedido.tiktokHandle or pedido.handle or pedido.sender or pedido.from
	if type(tiktokFallback) == "string" and tiktokFallback ~= "" and not pedido.tiktokUniqueId then
		model:SetAttribute("TikTokUniqueId",tiktokFallback:gsub("^@",""))
	end
	model:SetAttribute("UserId",id)
	model:SetAttribute("Aura",math.random(0,100)/10)
	model:SetAttribute("Pedido",pedido.id)
	sequencia += 1
	local indice = (sequencia-1)%3+1
	local centro = root.CFrame
	if atual then animarSaida(atual) end
	retirar()
	local inicio = workspace:GetServerTimeNow()+0.25
	model:SetAttribute("Inicio",inicio)
	model:SetAttribute("Passo",indice)
	root.CFrame = centro * CFrame.new(0,tamanho.Y*0.52,0)
	model.Parent = palco
	atual = model
	ativoNaPonte = not pedido.previa
	fim = os.clock() + 10
	task.spawn(coreografar,model,humanoid,root,centro,tamanho.Y,inicio,indice)
end
local ultimoAviso = {}
local function buscar(path)
	if not HttpService.HttpEnabled then return nil end
	local ok, resposta = pcall(sendRequest,path,"GET")
	if ok and resposta.Success then
		local valido, dados = pcall(HttpService.JSONDecode,HttpService,resposta.Body)
		if valido and type(dados) == "table" and type(dados.item) == "table" then return dados.item end
	elseif os.clock()-(ultimoAviso[path] or -60)>60 then
		ultimoAviso[path] = os.clock()
		warn("TikBlox: ponte indisponível em "..path.." ("..tostring(ok and resposta.StatusCode or "rede")..")")
	end
	return nil
end
local function conectar(player)
	player.Chatted:Connect(function(msg)
		local nick = msg:match("^!dancar%s+@?([%w_]+)$")
		if nick and #nick<=20 and #fila<100 then table.insert(fila,{name=nick})
		elseif msg=="!limpar" then table.clear(fila) retirar()
		elseif msg=="!fila" then player:SetAttribute("TikBloxAviso",#fila .. " na fila do chat do jogo") task.delay(4,function() if player.Parent then player:SetAttribute("TikBloxAviso","") end end) end
	end)
	local function preparar()
		if not previa then previa = {userId=player.UserId,name=player.Name,displayName=player.DisplayName,player=player,previa=true} end
	end
	player.CharacterAppearanceLoaded:Connect(preparar)
	if player.Character then preparar() end
	player.CharacterAdded:Connect(function() task.delay(2,preparar) end)
end
Players.PlayerAdded:Connect(conectar)
for _,player in ipairs(Players:GetPlayers()) do conectar(player) end
task.spawn(function()
	while true do
		local presente = buscar("/gifts/next")
		if presente and atual and presente.action=="aura" and type(presente.amount)=="number" then
			atual:SetAttribute("Aura",math.clamp(atual:GetAttribute("Aura")+presente.amount*math.max(1,tonumber(presente.count) or 1),0,10))
		end
		task.wait(POLL_INTERVAL_SECONDS)
	end
end)
local proximaConsulta = 0
while true do
	if not atual or not ativoNaPonte or os.clock()>=fim then
		local pedido = table.remove(fila,1)
		if not pedido and os.clock()>=proximaConsulta then
			proximaConsulta = os.clock()+POLL_INTERVAL_SECONDS
			pedido = buscar("/next")
		end
		if not pedido and not atual then pedido = previa end
		if pedido then
			local ok, erro = pcall(apresentar,pedido)
			if not ok then warn("TikBlox: avatar indisponível",erro) concluir(pedido.id) end
			if pedido.previa then previa=nil end
		elseif atual and ativoNaPonte and os.clock()>=fim then
			-- O último participante continua dançando enquanto a fila estiver vazia.
			local id = atual:GetAttribute("Pedido")
			atual:SetAttribute("Pedido",nil)
			concluir(id)
		end
	end
	task.wait(0.3)
end
