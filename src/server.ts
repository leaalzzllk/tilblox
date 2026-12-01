import "dotenv/config";
import express, { type Request, type Response, type NextFunction } from "express";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import {
  GiftActionQueue,
  GiftConfigurationRegistry,
  RequestQueue,
  parseRobloxUsername,
  type GiftEventRecord
} from "./queue.js";
import {
  getTikTokCommentText,
  getTikTokSender,
  TikTokLiveAdapter,
  type TikTokChatMessage,
  type TikTokGiftMessage
} from "./tiktok.js";

const app = express();
const port = Number(process.env.PORT ?? 3000);
const bridgeToken = process.env.ROBLOX_BRIDGE_TOKEN;
const queue = new RequestQueue();
const giftQueue = new GiftActionQueue();
const giftConfigurations = new GiftConfigurationRegistry();
const recentGifts: GiftEventRecord[] = [];
const projectRoot = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const requestCounts = new Map<string, { count: number; startedAt: number }>();

app.use(express.json({ limit: "16kb" }));
app.use(express.static(resolve(projectRoot, "public")));

function requireRobloxToken(request: Request, response: Response, next: NextFunction): void {
  if (!bridgeToken) {
    response.status(503).json({ error: "Configure ROBLOX_BRIDGE_TOKEN no arquivo .env." });
    return;
  }
  if (request.header("x-bridge-token") !== bridgeToken) {
    response.status(401).json({ error: "Token da ponte inválido." });
    return;
  }
  next();
}

function limitTestRequests(request: Request, response: Response, next: NextFunction): void {
  const key = request.ip ?? "unknown";
  const now = Date.now();
  const current = requestCounts.get(key);
  if (!current || now - current.startedAt >= 60_000) {
    requestCounts.set(key, { count: 1, startedAt: now });
    next();
    return;
  }
  if (current.count >= 10) {
    response.status(429).json({ error: "Muitos pedidos de teste. Aguarde um minuto." });
    return;
  }
  current.count += 1;
  next();
}

async function handleTikTokComment(message: TikTokChatMessage): Promise<void> {
  const username = parseRobloxUsername(getTikTokCommentText(message));
  if (!username) return;

  const senderData = getTikTokSender(message);
  const sender = senderData.uniqueId || senderData.nickname || "TikTok";
  try {
    const request = await queue.enqueue(username, `TikTok @${sender}`, {
      uniqueId: senderData.uniqueId,
      nickname: senderData.nickname,
      profilePictureUrl: senderData.profilePictureUrl
    });
    console.info(`Pedido na fila: ${request.name} (@${sender})`);
  } catch (error) {
    console.info(`Pedido ignorado de @${sender}: ${error instanceof Error ? error.message : error}`);
  }
}

async function handleTikTokGift(message: TikTokGiftMessage): Promise<void> {
  if (message.giftDetails?.giftType === 1 && !message.repeatEnd) return;

  const giftId = String(message.giftId ?? "").trim();
  const giftName = String(message.giftDetails?.giftName ?? "").trim();
  const count = Number(message.repeatCount ?? 1);
  if (!giftId || !Number.isSafeInteger(count) || count < 1) {
    console.warn("Presente TikTok ignorado: ID ou quantidade inválida.");
    return;
  }

  const sender = message.user?.uniqueId ?? message.user?.displayId ?? message.user?.nickname ?? "TikTok";
  const configuration = giftConfigurations.get(giftId);
  const receivedGift: GiftEventRecord = {
    id: crypto.randomUUID(),
    giftId,
    giftName: giftName || configuration?.giftName || `Presente ${giftId}`,
    sender,
    source: "TikTok",
    count,
    createdAt: new Date().toISOString(),
    configured: Boolean(configuration)
  };
  recentGifts.unshift(receivedGift);
  recentGifts.length = Math.min(recentGifts.length, 20);
  if (!configuration) {
    console.info(`Presente detectado sem ação configurada: ${receivedGift.giftName} (ID ${giftId}) x${count} (@${sender})`);
    return;
  }

  try {
    const gift = giftQueue.enqueue({
      giftId,
      giftName: giftName || configuration.giftName,
      sender,
      source: "TikTok",
      count,
      action: configuration.action,
      amount: configuration.amount
    });
    console.info(`Presente na fila: ${giftName || "Presente"} (ID ${giftId}) x${count} (@${sender})`);
  } catch (error) {
    console.warn(`Presente ignorado de @${sender}: ${error instanceof Error ? error.message : error}`);
  }
}

const tiktok = new TikTokLiveAdapter(handleTikTokComment, console.error, undefined, handleTikTokGift);

app.get("/api/status", (_request, response) => {
  response.json({ ...tiktok.status, bridgeConfigured: Boolean(bridgeToken) });
});

app.get("/api/queue", (_request, response) => {
  response.json({ items: queue.snapshot() });
});

app.get("/api/gifts", (_request, response) => {
  response.json({ items: recentGifts });
});

app.get("/api/gift-config", (_request, response) => {
  response.json({ items: giftConfigurations.list() });
});

app.post("/api/gift-config", limitTestRequests, (request, response) => {
  try {
    const giftId = String(request.body?.giftId ?? "");
    const giftName = String(request.body?.giftName ?? "");
    const amount = Number(request.body?.amount);
    const item = giftConfigurations.save({ giftId, giftName, amount });
    response.status(201).json({ item });
  } catch (error) {
    response.status(400).json({
      error: error instanceof Error ? error.message : "Não foi possível salvar o presente."
    });
  }
});

app.delete("/api/gift-config/:giftId", limitTestRequests, (request, response) => {
  const giftId = String(request.params.giftId);
  if (!giftConfigurations.remove(giftId)) {
    response.status(404).json({ error: "Configuração de presente não encontrada." });
    return;
  }
  response.json({ deleted: true });
});

app.post("/api/test", limitTestRequests, async (request, response) => {
  const username = String(request.body?.username ?? "").trim();
  try {
    const item = await queue.enqueue(username, "Teste do painel");
    response.status(201).json({ item });
  } catch (error) {
    response.status(400).json({ error: error instanceof Error ? error.message : "Não foi possível criar o pedido." });
  }
});

app.post("/api/test-gift", limitTestRequests, (request, response) => {
  const giftId = String(request.body?.giftId ?? "").trim();
  const count = Number(request.body?.count ?? 1);
  const configuration = giftConfigurations.get(giftId);
  if (!configuration) {
    response.status(400).json({ error: "Configure esse presente antes de testá-lo." });
    return;
  }
  if (!Number.isSafeInteger(count) || count < 1 || count > 1000) {
    response.status(400).json({ error: "A quantidade deve ser um número inteiro entre 1 e 1000." });
    return;
  }

  try {
    const item = giftQueue.enqueue({
      giftId,
      giftName: configuration.giftName,
      sender: "Painel",
      source: "Teste do painel",
      count,
      action: configuration.action,
      amount: configuration.amount
    });
    recentGifts.unshift(item);
    recentGifts.length = Math.min(recentGifts.length, 20);
    response.status(201).json({ item });
  } catch (error) {
    response.status(400).json({
      error: error instanceof Error ? error.message : "Não foi possível testar o presente."
    });
  }
});

app.post("/api/tiktok/connect", async (request, response) => {
  const uniqueId = String(request.body?.uniqueId ?? "").trim().replace(/^@/, "");
  if (!/^[A-Za-z0-9._]{2,24}$/.test(uniqueId)) {
    response.status(400).json({ error: "Informe o @ da conta que está transmitindo." });
    return;
  }
  try {
    await tiktok.connect(uniqueId);
    response.status(202).json({ ...tiktok.status, message: "Tentando conectar ao chat da live." });
  } catch (error) {
    response.status(500).json({
      error: error instanceof Error ? error.message : "Não foi possível conectar à live."
    });
  }
});

app.post("/api/tiktok/disconnect", async (_request, response) => {
  try {
    await tiktok.disconnect();
    response.json({ ...tiktok.status });
  } catch (error) {
    response.status(500).json({ error: error instanceof Error ? error.message : "Falha ao desconectar." });
  }
});

app.get("/api/roblox/next", requireRobloxToken, (_request, response) => {
  response.json({ item: queue.claimNext() });
});

app.get("/api/roblox/gifts/next", requireRobloxToken, (_request, response) => {
  response.json({ item: giftQueue.claimNext() });
});

app.post("/api/roblox/complete", requireRobloxToken, (request, response) => {
  const id = String(request.body?.id ?? "");
  if (!id) {
    response.status(400).json({ error: "ID do pedido é obrigatório." });
    return;
  }
  response.json({ completed: queue.complete(id) });
});

app.get("*", (_request, response) => {
  response.sendFile(resolve(projectRoot, "public", "index.html"));
});

app.listen(port, process.env.TIKBLOX_HOST || "0.0.0.0", () => {
  console.info(`TikBlox disponível em http://localhost:${port}`);
  if (!bridgeToken) console.warn("A ponte Roblox está desativada até ROBLOX_BRIDGE_TOKEN ser configurado.");
});
