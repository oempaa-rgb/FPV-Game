# FINAL FREQUENCY – multiplayer-server (relay)

Een kleine Node-server die twee spelers aan elkaar koppelt via een **lobbycode** (4 letters) en hun berichten doorgeeft. Er wordt niets opgeslagen.

## Online zetten op Render (gratis)
1. Ga naar https://render.com en log in met je **GitHub**-account.
2. Klik **New → Blueprint** en kies de repository **FPV-Game**. Render leest `render.yaml` in de hoofdmap en maakt de service `final-frequency-relay` aan.
   - Lukt Blueprint niet: **New → Web Service**, kies de repo, en vul in: *Root Directory* `server`, *Build Command* `npm install`, *Start Command* `node relay.js`, *Instance Type* **Free**.
3. Wacht tot de deploy klaar is (groen *Live*). Bovenaan staat je adres, bijvoorbeeld `https://final-frequency-relay.onrender.com`.
4. Open dat adres in je browser: je ziet `FINAL FREQUENCY relay ok, rooms: 0`. Dan werkt hij.
5. In het spel: **MULTIPLAYER** → veld **SERVER** → vul in `wss://<jouw-naam>.onrender.com` (dus `wss://` in plaats van `https://`) → **SAVE**. Heet je service precies `final-frequency-relay`, dan staat het goede adres er al standaard in.

**Let op:** de gratis server gaat na ±15 minuten zonder spelers slapen. De eerste verbinding kan dan tot ongeveer 1 minuut duren; het spel wacht daar op (*Connecting…*).

## Lokaal testen
```
cd server
npm install
node relay.js
```
Zet in het spel SERVER op `ws://localhost:8080` en start het spel twee keer.
