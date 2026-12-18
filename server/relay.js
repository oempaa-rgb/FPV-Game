// Lobby- en relayserver voor FINAL FREQUENCY.
// Spelers verbinden via WebSocket. De host maakt een kamer en krijgt een code van 4 letters;
// de tweede speler komt binnen met die code. Daarna stuurt de server alle berichten van de een
// gewoon door naar de ander (de server rekent zelf niets uit).
//
// Berichten zijn JSON:
//   {t:"host", info:{...}}   -> {t:"room", code:"ABCD"}
//   {t:"join", code:"ABCD"}  -> {t:"joined", info:{...}}  en de host krijgt {t:"peer_joined"}
//   alles anders            -> doorgestuurd naar de andere speler
//   als iemand wegvalt      -> de ander krijgt {t:"peer_left"}
const http = require("http");
const { WebSocketServer } = require("ws");

const PORT = process.env.PORT || 8080;
const LETTERS = "ABCDEFGHJKLMNPQRSTUVWXYZ"; // geen I en O (lijken op 1 en 0)
const rooms = new Map(); // code -> {host, guest, info, created}

function newCode() {
  for (let tries = 0; tries < 1000; tries++) {
    let c = "";
    for (let i = 0; i < 4; i++) c += LETTERS[Math.floor(Math.random() * LETTERS.length)];
    if (!rooms.has(c)) return c;
  }
  return null;
}

function send(ws, obj) {
  if (ws && ws.readyState === 1) ws.send(JSON.stringify(obj));
}

function leave(ws) {
  const code = ws.room;
  if (!code || !rooms.has(code)) return;
  const r = rooms.get(code);
  const other = r.host === ws ? r.guest : r.host;
  send(other, { t: "peer_left" });
  if (r.host === ws) {
    // Host weg: kamer dicht
    if (r.guest) r.guest.room = null;
    rooms.delete(code);
  } else {
    r.guest = null;
  }
  ws.room = null;
}

const server = http.createServer((req, res) => {
  // Health check (Render) en een simpele statuspagina
  res.writeHead(200, { "Content-Type": "text/plain" });
  res.end("FINAL FREQUENCY relay ok, rooms: " + rooms.size + "\n");
});

const wss = new WebSocketServer({ server, maxPayload: 64 * 1024 });

wss.on("connection", (ws) => {
  ws.room = null;
  ws.alive = true;
  ws.on("pong", () => { ws.alive = true; });
  ws.on("message", (data, isBinary) => {
    let msg = null;
    if (!isBinary) {
      try { msg = JSON.parse(data.toString()); } catch (e) { msg = null; }
    }
    if (msg && msg.t === "host") {
      leave(ws);
      const code = newCode();
      if (!code) return send(ws, { t: "error", msg: "Server full" });
      rooms.set(code, { host: ws, guest: null, info: msg.info || {}, created: Date.now() });
      ws.room = code;
      return send(ws, { t: "room", code });
    }
    if (msg && msg.t === "join") {
      const code = String(msg.code || "").toUpperCase().trim();
      const r = rooms.get(code);
      if (!r) return send(ws, { t: "error", msg: "No game with code " + code });
      if (r.guest) return send(ws, { t: "error", msg: "That game is already full" });
      leave(ws);
      r.guest = ws;
      ws.room = code;
      send(ws, { t: "joined", code, info: r.info });
      return send(r.host, { t: "peer_joined", info: msg.info || {} });
    }
    if (msg && msg.t === "leave") return leave(ws);
    if (msg && msg.t === "ping") return send(ws, { t: "pong", c: msg.c });
    // Doorsturen naar de andere speler in de kamer
    const r = ws.room && rooms.get(ws.room);
    if (!r) return;
    const other = r.host === ws ? r.guest : r.host;
    if (other && other.readyState === 1) other.send(data, { binary: isBinary });
  });
  ws.on("close", () => leave(ws));
  ws.on("error", () => leave(ws));
});

// Dode verbindingen opruimen en oude lege kamers sluiten
setInterval(() => {
  for (const ws of wss.clients) {
    if (!ws.alive) { leave(ws); ws.terminate(); continue; }
    ws.alive = false;
    ws.ping();
  }
  const now = Date.now();
  for (const [code, r] of rooms) {
    if (!r.guest && now - r.created > 30 * 60 * 1000) {
      send(r.host, { t: "error", msg: "Room expired" });
      rooms.delete(code);
    }
  }
}, 20000);

server.listen(PORT, () => console.log("FINAL FREQUENCY relay op poort " + PORT));
