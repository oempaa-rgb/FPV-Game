# Onderzoek macOS-crashes (testbranch)

Doel: onderscheid maken tussen grafische driver, Forward+-effecten, OS-spraak en een programmeerfout in het spel. Dit is geen bevestigde crashfix. De normale instellingen, saves, progressie, dronefysica (240 Hz) en campagne blijven onveranderd; testopties gelden alleen voor de huidige start.

## Wat de code toont

| Prioriteit | Observatie | Waarom testen? |
| --- | --- | --- |
| 1 | `project.godot`: Forward Plus. `scripts/gameplay/flight_session.gd`: SubViewport met SDFGI/SSAO standaard aan via GameState.gi_enabled. | [Godot issue #119933](https://github.com/godotengine/godot/issues/119933) beschrijft crashes bij de combinatie SubViewport/SDFGI (ook op macOS, in andere Godot-versies). Geen bewijs dat dit dezelfde crash is. |
| 2 | Meerdere 3D-scenes in de intro, SSR in intro/showroom, GPU-deeltjes met turbulentie, onbeperkte FPS (VSync uit). | Hoge GPU-belasting en shadercompilatie; [Godot issue #123481](https://github.com/godotengine/godot/issues/123481) beschrijft shader-deadlocks op bepaalde Macs. Een vastloper is iets anders dan een crash. |
| 3 | OS text-to-speech in Starbreaker en op het eiland. | Afzonderlijk uitsluiten; het bestaande TTS-vangnet is geschreven voor Windows en garandeert geen veiligheid op macOS. |
| 4 | Garage genereert 3D-thumbnails via SubViewport, MSAA en GPU-readback. | Als het gebeurt bij Garage: vergelijk low-FX en bekijk de laatste thumbnail in de log. |
| 5 | Veel levels worden procedureel opgebouwd; 240 fysicastappen/s. | Kijk naar het geheugen, node-aantallen en laatste bouwstap. Dit is een belastingrisico, geen aangetoonde crashoorzaak; de fysica is bewust niet aangepast. |

De README noemt Godot 4.6+, terwijl project.godot een 4.8-featuretag bevat. Dat is geen betrouwbaar bewijs van de gebruikte versie. Noteer de echte engineversie uit het exportlog en gebruik de exact bijbehorende exporttemplates. De exportpresets zelf staan niet op GitHub (gitignore), dus die zijn niet gecontroleerd.

## Verzamel gegevens van de oorspronkelijke crash

- Mac-model, Intel/Apple Silicon, RAM, macOS-versie.
- Welke modus/map en specifieke actie? Sluit het venster vanzelf (crash), stopt het beeld maar blijft de app open (hang), of loopt alleen het spel vast?
- Open op de Mac Finder → Ga → Ga naar map (Cmd+Shift+G) en plak:
  `~/Library/Application Support/Godot/app_userdata/FPV Trick Run/`
- Kopieer **`logs/godot.log` én `crumbs.txt` direct na de crash en vóór herstart**. Als er geen game-log is, gebruik Console → Crash Reports of Finder naar `~/Library/Logs/DiagnosticReports/` voor het relevante .ips-bestand. Deel alleen bestanden van dit spel.

## Test de branch-export

1. Checkout `investigate-macos-crashes` en exporteer een nieuwe macOS .zip met dezelfde Godot-versie plus bijbehorende templates, eerst met debug ingeschakeld. Bewaar de originele export apart.
2. Pak uit. Onderstaande Terminal-voorbeelden gaan ervan uit dat deze app `FinalFrequency.app` heet en in Downloads staat. Pas naam/pad aan. Sluit de game tussen elke test.
3. Herhaal exact dezelfde crashplek met dezelfde save en dezelfde instellingen; kopieer na elke test crumbs.txt.
4. Houd per test bij: crash/hang/OK, tijd/actie, FPS indien zichtbaar, en logbestand. Een succesvolle run is geen garantie: herhaal de probleemplek minimaal drie keer.

```sh
APP="$HOME/Downloads/FinalFrequency.app"
# A. Baseline met logging; geen verandering in effecten of spraak
open -n "$APP" --args --verbose --log-file "$HOME/Desktop/ff-A.log" -- --diagnostics
# B. Alleen de zware effecten beperken (renderer blijft hetzelfde)
open -n "$APP" --args --verbose --log-file "$HOME/Desktop/ff-B.log" -- --low-fx
# C. Alleen OS-spraak uitschakelen (ondertitels/8-bit piepjes blijven)
open -n "$APP" --args --verbose --log-file "$HOME/Desktop/ff-C.log" -- --no-tts
# D. Alleen intro overslaan; relevant bij crash tijdens starten
open -n "$APP" --args --verbose --log-file "$HOME/Desktop/ff-D.log" -- --skip-intro
# E. Alleen driver wisselen naar Vulkan/MoltenVK (op Apple Silicon, indien beschikbaar)
open -n "$APP" --args --verbose --rendering-driver vulkan --log-file "$HOME/Desktop/ff-E.log" -- --diagnostics
# F. Mobile renderer, minder geavanceerde effecten
open -n "$APP" --args --verbose --rendering-method mobile --log-file "$HOME/Desktop/ff-F.log" -- --diagnostics
# G. Compatibility renderer (OpenGL) — grafische look kan afwijken
open -n "$APP" --args --verbose --rendering-method gl_compatibility --log-file "$HOME/Desktop/ff-G.log" -- --diagnostics
# H. Gecombineerde workaround, niet om de oorzaak te isoleren
open -n "$APP" --args --verbose --rendering-method gl_compatibility --log-file "$HOME/Desktop/ff-H.log" -- --mac-safe
```

`--mac-safe` combineert `--low-fx`, `--no-tts`, `--skip-intro`; kiest zelf GEEN renderer. Low-FX schakelt SDFGI/SSAO/SSR in de relevante scenes uit, vermindert enkele decoratieve GPU-particles en hun turbulentie, schakelt de MSAA van de root en portret/thumbnail-viewports uit en begrenst de render-FPS op 60. Andere effecten en gameplay blijven werken. Zonder flags zijn de standaard Forward+-effecten onveranderd; Mobile/Compatibility vragen geen Forward+-specifieke SDFGI/SSAO/SSR meer aan.

De logs vermelden nu de echte Godot-versie, platform, CPU/GPU, driver/renderer, testopties, stappen tijdens screen/level-build, intro-shots, Garage-thumbnailreadback en de door Godot gerapporteerde node- en GPU-geheugentellingen. Een GPU-telling van nul kan betekenen dat de renderer die telling niet levert. Als het spel vóór GDScript-initialisatie crasht, hebben we de native crashreport nodig.

Godot-documentatie: [rendererkeuze](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html), [command-line opties](https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html), [SDFGI](https://docs.godotengine.org/en/stable/tutorials/3d/global_illumination/using_sdfgi.html).

## Interpretatie

- Alleen B stabiel: splits daarna SDFGI/SSAO, SSR, particles en FPS in losse tests.
- Alleen C stabiel, crash bij dialoog: onderzoek de TTS stack; overweeg platform-specifieke voorkeur/fallback.
- Alleen D stabiel: onderzoek de intro-shot in de crumbs.
- E stabiel, A niet: verdenk native Metal-driver; controleer werkelijke driver in de log.
- F/G stabiel, A/B niet: verdenk Forward+/RenderingDevice of een driver-/shaderprobleem; uiterlijk vergelijken en feature voor feature uitsluiten.
- Alle varianten op dezelfde actie stuk: native stack en GDScript-log analyseren; niet zomaar een renderer vervangen.
- Release- en debug-export kunnen verschillend reageren; na een gerichte fix ook de release opnieuw testen.

Status: statisch codeonderzoek; nog geen uitvoering of reproductie op macOS en geen bevestiging van een specifieke oorzaak.
