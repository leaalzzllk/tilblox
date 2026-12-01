import { spawn } from "node:child_process";
import { readdir, readFile, stat } from "node:fs/promises";
import path from "node:path";
import { createInterface } from "node:readline";
import { fileURLToPath } from "node:url";

const root = fileURLToPath(new URL("../", import.meta.url));
process.loadEnvFile(path.join(root,".env"));
const versions = path.join(process.env.LOCALAPPDATA, "Roblox", "Versions");
const candidates = [];
for (const folder of await readdir(versions)) {
  const exe = path.join(versions, folder, "StudioMCP.exe");
  const info = await stat(exe).catch(() => null);
  if (info?.isFile()) candidates.push({ exe, time: info.mtimeMs });
}
if (!candidates.length) throw new Error("StudioMCP.exe não encontrado. Abra o Roblox Studio.");
const proc = spawn(candidates.sort((a,b) => b.time-a.time)[0].exe, ["--stdio"], {windowsHide:true});
const pending = new Map();
let seq = 0;
createInterface({input:proc.stdout}).on("line", line => {
  let data;
  try { data = JSON.parse(line); } catch { return; }
  if (data.id !== undefined) pending.get(data.id)?.(data);
});
proc.stderr.resume();
function call(method, params) {
  const id = ++seq;
  return new Promise((resolve,reject) => {
    const timer = setTimeout(() => { pending.delete(id); reject(new Error("Studio demorou a responder: "+method)); }, 45000);
    pending.set(id, msg => {
      pending.delete(id); clearTimeout(timer);
      if (msg.error) reject(new Error(msg.error.message)); else resolve(msg.result);
    });
    proc.stdin.write(JSON.stringify({jsonrpc:"2.0",id,method,params})+"\n");
  });
}
async function tool(name, args) {
  const r = await call("tools/call",{name, arguments:args});
  if (r.isError) throw new Error("O Studio recusou a operação "+name);
  return r.content.map(v=>v.text??"").join("");
}
const targets = [
  ["TikBlox.server.lua","ServerScriptService","Script","TikBlox"],
  ["Palco.lua","ServerScriptService","ModuleScript","Palco"],
  ["Transmissao.client.lua","StarterPlayer","LocalScript","Transmissao"]
];
try {
  await call("initialize",{protocolVersion:"2024-11-05",capabilities:{},clientInfo:{name:"TikBlox",version:"1"}});
  proc.stdin.write(JSON.stringify({jsonrpc:"2.0",method:"notifications/initialized"})+"\n");
  const {studios} = JSON.parse(await tool("list_roblox_studios",{}));
  const selected = studios.filter(s=>s.mode==="Edit" && (!process.env.TIKBLOX_STUDIO_ID || s.id===process.env.TIKBLOX_STUDIO_ID));
  if (selected.length!==1) throw new Error("Abra apenas o lugar TIKBLOX em edição ou defina TIKBLOX_STUDIO_ID.");
  const studio_id = selected[0].id;
  const run = code => tool("execute_luau",{studio_id,datamodel_type:"Edit",code});
  const marker = await run('return game:GetService("ServerScriptService"):GetAttribute("TikBloxProjeto") or "ausente"');
  if (!marker.includes("tikblox-palco") && !process.argv.includes("--vincular")) throw new Error("Este lugar ainda não está vinculado ao TIKBLOX.");
  for (const [file,service,cls,name] of targets) {
    const source = (await readFile(path.join(root,"roblox",file),"utf8")).replace(/^\uFEFF/,"").replace(/\r\n/g,"\n");
    let eq = "=";
    while(source.includes("]"+eq+"]")) eq+="=";
    const literal="["+eq+"["+source+"]"+eq+"]";
    const parent='game:GetService("'+service+'")'+(cls==="LocalScript"?".StarterPlayerScripts":"");
    const code='local p='+parent+' local s=p:FindFirstChild("'+name+'") or Instance.new("'+cls+'") assert(s.ClassName=="'+cls+'") s.Name="'+name+'" local src='+literal+' game:GetService("ScriptEditorService"):UpdateSourceAsync(s,function() return src end) s.Parent=p return "sincronizado"';
    const reply = await run(code);
    if (!reply.includes("sincronizado")) throw new Error("Falha ao sincronizar "+file);
  }
  const localToken = process.env.ROBLOX_BRIDGE_TOKEN;
  const port = Number(process.env.PORT || 3000);
  if (!localToken || !Number.isInteger(port) || port<1 || port>65535) throw new Error("Verifique PORT e ROBLOX_BRIDGE_TOKEN no .env");
  const secretLiteral = '"'+Array.from(Buffer.from(localToken), b=>'\\'+String(b).padStart(3,"0")).join("")+'"';
  const setup = await run('local s=game.ServerScriptService.TikBlox s:SetAttribute("StudioBridgeUseLocal",true) s:SetAttribute("StudioBridgePort",'+port+') s:SetAttribute("StudioBridgeToken",'+secretLiteral+') return "pronto"');
  if (!setup.includes("pronto")) throw new Error("Falha ao configurar a ponte de teste.");
  await run('game:GetService("ServerScriptService"):SetAttribute("TikBloxProjeto","tikblox-palco") return true');
  console.log("Scripts sincronizados com "+selected[0].name);
} finally { proc.kill(); }
