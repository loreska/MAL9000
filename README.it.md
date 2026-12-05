# MAL 9000 - Misura Altezza Lievito

Un monitor dell'altezza del lievito madre con **ESP32-C3**, sensore **VL53L0X**, dashboard sul Wi-Fi locale, notifiche Telegram con verifica TLS e storico LittleFS. Firmware **5.8.1**.

[Manuale PDF di costruzione e utilizzo](docs/Manuale_MAL9000_IT.pdf)

![Collegamenti del sensore](docs/collegamenti.svg)

[English](README.md) · [Guida in inglese](docs/MAL9000_Manual_EN.pdf)

In inglese MAL significa **Monitoring Active Leavening**. In italiano resta **Misura Altezza Lievito**.

## Avviatore Windows e lingue

Apri `apps/windows/Avvia_MAL9000.cmd`, scegli la rete del monitor e premi **CERCA SULLA RETE**, poi **APRI DASHBOARD**. Per l'inglese usa `Launch_MAL9000.cmd`. Sono inclusi immagine e icona MAL 9000; non servono credenziali e non viene salvato uno storico degli IP.

La ricerca riguarda IPv4 privati e al massimo la porzione /24 vicina al computer. Una rete ospiti isolata o una VPN possono impedire il ritrovamento. Le prove su un ESP32 fisico restano da eseguire. Vedi `apps/windows/LEGGIMI.txt` per limiti e avvio su Windows.

Il firmware italiano si trova in `firmware/MAL9000/`, quello inglese in `firmware/MAL9000_EN/`. Carica una sola variante. Le anteprime locali `demo/MAL9000-IT.html` e `demo/MAL9000-EN.html` usano dati simulati. La grafica è incorporata compressa nella flash e l'occhio pulsa nel browser; il riflesso del pane è statico.

I testi di interfaccia e notifiche sono localizzati. I nomi dei campi API restano compatibili. Per modificare la pagina, cambia `interfaccia.html` nella cartella della variante scelta ed esegui `python rebuild_ui.py`, poi ricompila.

## Cosa fa

- Registra un campione al minuto, con altezza filtrata e media delle letture grezze.
- Calcola crescita e raddoppio dal minimo iniziale stabilizzato, poi fissato dopo una ripresa confermata.
- Valuta plateau locali e discesa graduale e sospende la valutazione del picco dopo cali rapidi.
- Offre curve morbide selezionabili, marcatori e recupero automatico delle richieste della dashboard.
- Esporta un unico JSON diagnostico con campioni, parametri, eventi e motivi delle notifiche.

La temperatura è un'annotazione manuale. Le indicazioni di picco e plateau sono sperimentali e possono cambiare con la superficie del lievito e il montaggio. Un plateau locale può essere seguito da nuova crescita.

## Materiale e cablaggio

Servono una scheda di sviluppo ESP32-C3 con USB, un breakout VL53L0X compatibile con alimentazione e segnali a 3,3 V, quattro collegamenti, cavo USB dati, vasetto a pareti regolari e supporto rigido con sensore rivolto verso il basso. Il manuale usa come riferimento elettrico il breakout Adafruit, alimentabile a 3,3 V. Verifica le etichette del tuo modulo.

| ESP32-C3 | Breakout VL53L0X | Funzione |
|---|---|---|
| 3V3 | VIN / ingresso alimentazione 3,3 V | Alimentazione |
| GND | GND | Massa comune |
| GPIO4 | SDA | Dati I2C |
| GPIO5 | SCL | Clock I2C |

I numeri sono **GPIO**, non posizioni sul connettore. La disposizione dei pin varia tra le schede. XSHUT/SHDN e l'uscita interrupt restano liberi nella configurazione di riferimento con un solo sensore. Il breakout deve tenere XSHUT alto come previsto dal produttore. L'indirizzo usato è `0x29`. Collega i fili con USB scollegata. Riferimenti elettrici nel [pinout Adafruit](https://learn.adafruit.com/adafruit-vl53l0x-micro-lidar-distance-sensor-breakout/pinouts) e nella [guida ESP32-C3](https://docs.espressif.com/projects/esp-idf/en/v5.0/esp32c3/hw-reference/esp32c3/user-guide-devkitm-1.html).

## Installazione

1. Installa Arduino IDE e il pacchetto **esp32 di Espressif**, core **3.x**. Se aggiorni un monitor esistente, mantieni la configurazione già funzionante.
2. Installa **Adafruit VL53L0X** dal Gestore librerie, con le dipendenze richieste.
3. Apri `firmware/MAL9000/MAL9000.ino`.
4. Copia `secrets.example.h` in **`secrets.h` nella stessa cartella**. Il file di esempio deve restare generico. `secrets.h` è escluso da Git.
5. Nella copia locale inserisci `WIFI_SSID`, `WIFI_PASS`, `BOT_TOKEN` e `CHAT_ID`, tutti tra virgolette doppie. Token e chat ID si ottengono dal proprio bot Telegram; la procedura è nel PDF. Usa una rete Wi-Fi 2,4 GHz raggiungibile dal dispositivo.
6. Scegli **ESP32C3 Dev Module** e la porta della scheda. Con USB nativa abilita **USB CDC On Boot**. Con convertitore USB-UART conserva l'impostazione adatta alla scheda. [Guida Espressif USB CDC](https://docs.espressif.com/projects/arduino-esp32/en/latest/tutorials/cdc_dfu_flash.html)
7. Esegui **Verifica**. Carica lo sketch solo dopo compilazione riuscita e verifica dello spazio nella partizione applicazione.
8. Riavvia con RESET/RST/EN, apri il monitor seriale a **115200 baud** e usa l'IP indicato per aprire la dashboard da un dispositivo sulla stessa rete.

La compilazione produce un errore esplicito se `secrets.h` manca.

### Prima installazione su scheda vuota

Scegli uno schema partizioni con area filesystem e mantienilo per tutti i caricamenti seguenti. Se LittleFS è già montabile, il firmware lo usa. Su una memoria nuova può servire prepararlo una volta con `tools/PreparaLittleFS/PreparaLittleFS.ino`.

Il tool separato richiede sia l'abilitazione esplicita nel sorgente, sia il comando seriale `FORMATTA`. Usalo solo su una scheda nuova senza dati da conservare. Poi ricarica il firmware principale con **le stesse partizioni** e cancellazione completa della flash disabilitata. La procedura completa è nel PDF.

### Aggiornamento di una scheda già usata

Esporta prima `/storico` e `/stato`, oppure `/diagnostica` dalla 5.8.1. A fine ciclo premi **Termina** per richiedere il salvataggio finale. Mantieni **lo stesso schema partizioni**, la stessa dimensione flash e **Erase All Flash Before Sketch Upload = Disabled**. Carica soltanto il firmware di monitoraggio. Il tool di preparazione filesystem è destinato alle prime installazioni su schede nuove.

Il firmware principale monta con `LittleFS.begin(false)` e conserva le intestazioni degli archivi v1, v56 e v57. La 5.8.1 aggiunge `/lievito.v58`. Al primo caricamento di un archivio precedente ricalcola l'analisi; percentuali, picco e plateau possono quindi cambiare sui campioni già memorizzati. I JSON esportati sono consultabili, ma il firmware non offre un comando per reimportarli.

## Calibrazione e primo ciclo

Fissa il sensore sopra il centro del vasetto, diretto verso la superficie. L'ottica deve avere una vista libera, con cablaggio e supporto immobili. A vasetto vuoto e sessione ferma premi **Calibra barattolo vuoto**, oppure inserisci la distanza fondo misurata. Dopo aver aggiunto il lievito riposiziona il vasetto esattamente sul riferimento e premi **Inizia**.

Il monitor usa `altezza = distanza_fondo - distanza_superficie`. Dopo l'assestamento cerca il minimo stabilizzato e lo fissa dopo una ripresa confermata. Con una base di esempio di 30 mm, il target di raddoppio è 60 mm. Temperatura e rapporto di rinfresco sono modificabili dalla dashboard. Il rapporto predefinito è 1,5 farina : 1 lievito : 1 acqua; la temperatura predefinita è 20,5 °C.

## Telegram

Crea un bot con [BotFather](https://t.me/BotFather), conserva il token nella tua copia di `secrets.h` e apri una chat privata con il bot inviando `/start`. Per ricavare il chat ID puoi eseguire localmente, con Python 3, `python tools/get_chat_id.py --language it`. Il tool chiede il token senza stamparlo e legge gli aggiornamenti della chat dal servizio Telegram. È pensato per un bot dedicato a questo progetto, senza webhook configurato. [Documentazione Telegram](https://core.telegram.org/bots/features#botfather)

Dalla dashboard premi **Test Telegram**. La risposta “in coda” indica la presa in carico; l'esito effettivo è mostrato dopo l'invio. Wi-Fi e orologio NTP devono essere disponibili per TLS.

## Diagnostica e dati

Premi **Esporta diagnostica** o apri `/diagnostica`. La memoria conserva gli ultimi 1440 campioni, 160 eventi del sensore e 96 registrazioni diagnostiche. Gli eventi più vecchi omessi sono conteggiati nell'export. Una nuova sessione sostituisce lo storico corrente. Il salvataggio ordinario avviene ogni cinque minuti, con richieste aggiuntive a Termina ed Esporta diagnostica.

La dashboard è servita via HTTP sulla rete locale e non richiede autenticazione. Usala su una rete fidata, senza inoltro della porta HTTP verso Internet. L'export non include le credenziali, ma contiene tempi e parametri della sessione: controllalo prima di pubblicarlo.

## Stato delle verifiche

Le simulazioni delle funzioni di analisi, adattate meccanicamente a JavaScript, e i controlli di sintassi/JSON della dashboard sono passati. La compilazione ESP32-C3 della 5.8.1 non è stata completata nell'ambiente di preparazione. Verifica compilazione, dimensioni del firmware, ripristino dello storico e funzionamento fisico sulla scheda prima di usarlo per una sessione. Non sono inclusi binari precompilati o dati di sessioni reali.

## Struttura

```text
firmware/MAL9000/       Sketch e configurazione di esempio
firmware/MAL9000_EN/    Firmware in inglese
apps/windows/          Avviatore bilingue Windows
demo/                  Anteprime con dati simulati
docs/                  Manuali IT/EN e schemi SVG
tools/PreparaLittleFS/        Preparazione manuale di una scheda nuova
tools/get_chat_id.py        Lettura locale del chat ID Telegram
```

## Caricamento su GitHub

Crea un repository vuoto e carica soltanto il contenuto di questa cartella. Mantieni `secrets.h`, esportazioni, backup e dati personali fuori dal caricamento. Se usi Git, controlla i file in staging prima del commit: `.gitignore` non rimuove un file già tracciato e il caricamento manuale via browser non applica le sue regole. Il pacchetto di distribuzione include solo il modello `secrets.example.h`.

La licenza di distribuzione è da scegliere dal titolare del progetto.
