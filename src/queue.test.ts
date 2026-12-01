import assert from "node:assert/strict";
import test from "node:test";
import {
  GiftActionQueue,
  GiftConfigurationRegistry,
  parseRobloxUsername,
  RequestQueue
} from "./queue.js";

const profile = { userId: 123, name: "Example_User", displayName: "Example" };

test("aceita apenas nome Roblox simples ou comando join", () => {
  assert.equal(parseRobloxUsername("Example_User"), "Example_User");
  assert.equal(parseRobloxUsername("!join Example_User"), "Example_User");
  assert.equal(parseRobloxUsername("oi, Example_User"), null);
  assert.equal(parseRobloxUsername("ab"), null);
});

test("enfileira, entrega uma vez e conclui o pedido", async () => {
  const queue = new RequestQueue(async () => profile, 30_000);
  const item = await queue.enqueue("Example_User", "TikTok @viewer123", {
    uniqueId: "viewer123",
    nickname: "Visitante",
    profilePictureUrl: "https://example.com/avatar.webp"
  });

  assert.equal(queue.snapshot()[0]?.id, item.id);
  assert.equal(queue.snapshot()[0]?.tiktokNickname, "Visitante");
  assert.equal(queue.snapshot()[0]?.tiktokUniqueId, "viewer123");
  assert.equal(queue.snapshot()[0]?.tiktokProfilePictureUrl, "https://example.com/avatar.webp");
  assert.equal(queue.claimNext()?.id, item.id);
  assert.equal(queue.claimNext(), null);
  assert.equal(queue.complete(item.id), true);
  assert.deepEqual(queue.snapshot(), []);
});

test("bloqueia pedidos repetidos e usernames inválidos", async () => {
  const queue = new RequestQueue(async () => profile, 30_000);
  await queue.enqueue("Example_User", "Teste");
  await assert.rejects(queue.enqueue("Example_User", "Teste"), /recentemente/);
  await assert.rejects(queue.enqueue("x!", "Teste"), /válido/);
});

test("enfileira presentes e entrega cada ação uma única vez", () => {
  const queue = new GiftActionQueue();
  const item = queue.enqueue({
    giftId: "5655",
    giftName: "Rosa",
    sender: "viewer123",
    source: "TikTok",
    count: 3,
    action: "aura",
    amount: 1
  });

  assert.equal(queue.claimNext()?.id, item.id);
  assert.equal(queue.claimNext(), null);
});

test("limita a fila de ações de presentes", () => {
  const queue = new GiftActionQueue(1);
  const gift = {
    giftId: "5655",
    giftName: "Rosa",
    sender: "viewer123",
    source: "TikTok" as const,
    count: 1,
    action: "aura" as const,
    amount: 1
  };
  queue.enqueue(gift);

  assert.throws(() => queue.enqueue(gift), /fila de presentes está cheia/);
});

test("salva, atualiza, lista e remove configurações de presentes", () => {
  const registry = new GiftConfigurationRegistry();
  const config = registry.save({ giftId: "5655", giftName: "Rosa", amount: 1.5 });

  assert.deepEqual(config, { giftId: "5655", giftName: "Rosa", action: "aura", amount: 1.5 });
  assert.equal(registry.get("5655")?.amount, 1.5);
  assert.deepEqual(registry.list(), [config]);
  assert.equal(registry.remove("5655"), true);
  assert.deepEqual(registry.list(), []);
});

test("rejeita configurações de presente inválidas", () => {
  const registry = new GiftConfigurationRegistry();

  assert.throws(() => registry.save({ giftId: "rose", giftName: "Rosa", amount: 1 }), /ID do presente/);
  assert.throws(() => registry.save({ giftId: "123", giftName: "", amount: 1 }), /nome do presente/);
  assert.throws(() => registry.save({ giftId: "123", giftName: "Rosa", amount: 11 }), /no máximo 10/);
});
