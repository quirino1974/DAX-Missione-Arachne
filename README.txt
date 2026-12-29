DAX: MISSIONE ARACHNE
Autore: Quirino Scaramastra - https://www.mdsc.it

ENGLISH (SHORT)
---------------
DAX: Missione Arachne is a free first-person horror adventure built with Godot 4.8 for
Android, Linux and Windows. You explore a sealed Soviet underground base with a robot dog
and a scout drone. All in-game text and voices are in English. It is a trial game, provided
without any support. The Windows build has not been tested on a Windows computer; the APK is
signed with a debug (test) key. Code: MIT. Original game content: CC BY 4.0. Exclusions are
listed in LICENSE. The documentation of this repository is in Italian.

COS'E'
------
Avventura horror in prima persona. Il protagonista, Dax, entra in una base sovietica
sotterranea sigillata nel 1992, accompagnato dal cane robot Rex (DogBot Series 999) e dal
drone esploratore Moschito (FlyBot 1200). Storia, personaggi, luoghi, marchi e creature
sono inventati. Il gioco e' gratuito, senza pubblicita' e senza acquisti.
Testi e voci del gioco sono solo in inglese.

AVVISI
------
- E' un gioco di prova, senza supporto.
- La versione Windows NON e' stata provata su un computer Windows.
- L'APK per Android e' firmato con la chiave di prova (debug): non e' adatto al Play Store.
- La scena e' ambientata in una base sovietica: ci sono simboli sovietici (stella rossa,
  falce e martello, ritratti di Lenin) usati solo come elementi di scena. In alcuni Paesi
  l'esposizione di questi simboli e' soggetta a limiti.
- Scene di orrore, sangue, cadaveri e ragni. Nelle impostazioni si puo' ridurre il sangue.
- Alcune immagini (manifesti, insegne, schermate del titolo, icona) sono state generate con
  Google Gemini e poi adattate: non ne viene rivendicata l'esclusiva.

SCARICARE IL GIOCO
------------------
I pacchetti pronti non stanno nel repository: si trovano nella pagina "Releases" del
progetto. I requisiti sono in PREREQUISITES.txt.

Android
  1. Copia il file .apk sul telefono.
  2. Aprilo e consenti l'installazione da questa origine.

Linux x86_64 (installazione per il solo utente, senza sudo)
  1. tar -xzf DAX-Missione-Arachne-linux-x86_64.tar.gz
  2. cd dax-missione-arachne
  3. sh install.sh
  Si puo' anche avviare senza installare: ./dax-missione-arachne.x86_64
  Rimozione: sh ~/.local/share/dax-missione-arachne/uninstall.sh

Windows x86_64 (non provato)
  Esegui DAX-Missione-Arachne-setup.exe. Installazione per il solo utente, senza diritti di
  amministratore. Il programma non e' firmato: SmartScreen puo' mostrare un avviso.
  Rimozione: Impostazioni > App, oppure dal menu Start.

I salvataggi restano anche dopo la disinstallazione su Linux e Windows.

COMANDI SU PC
-------------
  W A S D o frecce    muoversi             SHIFT            correre in avanti
  Mouse               guardare             Tasto sinistro   sparare
  Tasto destro o B    due canne insieme    R                ricaricare
  Q o rotellina       cambiare arma        X                tipo di cartuccia
  E o SPAZIO          usare (porte, treno, ascensore, cabinati)
  F                   torcia               T                proiettili traccianti
  G                   granata a gas        V                attacco del drone
  M                   mappa                TAB              diario e obiettivi
  ESC                 pausa, chiudi, libera il mouse
  F11 o ALT+INVIO     schermo intero / finestra
  Sala giochi         frecce o WASD, SPAZIO, ESC per uscire

COMANDI TOUCH (ANDROID)
-----------------------
La leva virtuale sul lato sinistro muove, il trascinamento sul lato destro guarda. Un tocco
con l'arma carica sposta il mirino e spara; tenendo premuto si continua a sparare.
Pulsanti: FIRE, RELOAD, WEAPON, USE, TORCH, TRACE, GAS (granate insetticide), tipo di
cartuccia e due canne insieme quando disponibili. In alto a destra: diario, mappa, modalita'
del drone, impostazioni, informazioni e qualita' grafica.

ARMI
----
Fucile, pistola, fucile a pompa, doppietta (anche con cartucce dum dum), pugnale,
lanciafiamme, mitragliatrice M60, coppia di mitragliette, coppia di revolver .44,
lanciagranate, coppia di pistole .50, granate insetticide.

APRIRE IL PROGETTO
------------------
  1. Installa Godot 4.8 stabile (versione standard, senza .NET).
  2. godot --headless --path . --import      (solo la prima volta, richiede alcuni minuti)
  3. godot --path .                          (scena principale: scenes/main.tscn)

CREARE I PACCHETTI
------------------
In export_presets.cfg ci sono i preset "Android debug", "Android emulatore",
"Windows desktop" e "Linux desktop". Servono i modelli di esportazione di Godot 4.8; per
Android anche JDK e Android SDK, impostati nell'editor.
  godot --headless --path . --export-debug "Android debug" ../dax-godot.apk
  godot --headless --path . --export-release "Linux desktop" ../dax-missione-arachne.x86_64
  godot --headless --path . --export-release "Windows desktop" ../DAX-Missione-Arachne.exe
I pacchetti di installazione Linux e Windows si creano con tools/packaging/build.sh (le
istruzioni sono in testa allo script; per Windows serve NSIS).
Nel repository non ci sono chiavi di firma: per una versione da distribuire serve una
propria chiave, da non aggiungere mai al repository.

RIGENERARE MODELLI, AUDIO E IMMAGINI (FACOLTATIVO)
--------------------------------------------------
Gli script Blender sono in tools/blender/ e si lanciano dalla cartella del progetto:
  blender -b --python tools/blender/pista_i/rex.py -- part=body q=alta
Variabili d'ambiente:
  DAX_ROOT    cartella del progetto (predefinita: la cartella corrente)
  DAX_TMP     cartella per i file di prova degli script (predefinita: tmp)
  BLENDER     comando di Blender usato dagli script .sh (predefinito: blender)
  PIPER_DIR   cartella di Piper per le voci, con venv/bin/python e modelli/*.onnx
              (predefinita: piper; Piper e i modelli vocali non sono nel repository)
Le immagini originali di Google Gemini non sono nel repository.

PROVE AUTOMATICHE (SOLO BUILD DI SVILUPPO DA PC)
------------------------------------------------
  godot --headless --path . -- --selftest --level=1
  godot --headless --path . -- --selftest --level=0
Gli argomenti di prova sono ignorati su Android e nelle versioni di rilascio.

CARTELLE
--------
  scripts/       codice del gioco (GDScript)
  scenes/        scene Godot
  shaders/       shader
  assets/        modelli, texture, audio, caratteri, geometria dei livelli
  localization/  testi del gioco (dax.csv)
  gamedata/      dati di gioco e registro dell'origine dei modelli
  tools/         script Blender, audio, immagini e pacchetti di installazione

LICENZE
-------
Codice sorgente: licenza MIT. Contenuti originali del gioco: CC BY 4.0, con menzione
dell'autore. Leggere in LICENSE le esclusioni. Crediti in CREDITS.txt, testi delle licenze
di terzi in THIRD-PARTY-LICENSES.txt.
