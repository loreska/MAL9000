/* Preparazione manuale LittleFS per una scheda NUOVA.
 * Usare le stesse partizioni del firmware di monitoraggio.
 * La formattazione cancella il filesystem. Il tool rifiuta di formattare
 * un filesystem gia' montabile. Il firmware principale non formatta.
 */
#include <Arduino.h>
#include <LittleFS.h>

constexpr bool CONSENTO_PREPARAZIONE_SCHEDA_NUOVA = false;

void setup() {
  Serial.begin(115200);
  Serial.setTimeout(300);
  delay(2000);
  if (LittleFS.begin(false)) {
    Serial.println("LittleFS gia' disponibile: nessuna modifica eseguita.");
    LittleFS.end();
    return;
  }
  if (!CONSENTO_PREPARAZIONE_SCHEDA_NUOVA) {
    Serial.println("Preparazione disabilitata. Leggi il manuale prima di abilitarla.");
    return;
  }
  Serial.println("Solo per scheda nuova: la preparazione cancella il filesystem.");
  Serial.println("Per confermare, invia FORMATTA entro 60 secondi, con fine riga.");
  uint32_t started = millis();
  while (millis() - started < 60000) {
    if (Serial.available()) {
      String answer = Serial.readStringUntil('\n');
      answer.trim();
      if (answer != "FORMATTA") {
        Serial.println("Conferma non valida. Nessuna modifica eseguita.");
        return;
      }
      if (!LittleFS.format() || !LittleFS.begin(false)) {
        Serial.println("Preparazione fallita. Controlla schema e area filesystem.");
        return;
      }
      LittleFS.end();
      Serial.println("LittleFS pronto. Ricarica il monitor con le stesse partizioni.");
      return;
    }
    delay(10);
  }
  Serial.println("Tempo scaduto. Nessuna modifica eseguita.");
}

void loop() { delay(1000); }
