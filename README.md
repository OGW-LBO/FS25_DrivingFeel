# Fahr-Gefühl

Fahrphysik aller Fahrzeuge einstellbar: Reifen, Federung, Schwerpunkt, Kupplung, Untergrund.

Das **Spielhandbuch** erklärt alles Schritt für Schritt mit Bildern und Tabellen:
[im Browser ansehen](docs/handbuch/FahrGefuehl_Spielhandbuch.pdf) oder
[als PDF herunterladen](https://github.com/OGW-LBO/FS25_DrivingFeel/raw/main/docs/handbuch/FahrGefuehl_Spielhandbuch.pdf).
In der heruntergeladenen Datei lässt sich das Inhaltsverzeichnis anklicken.

Im Landwirtschafts-Simulator fährt jedes Fahrzeug wie auf Schienen. Diese Mod nimmt das ein Stück zurück.

Sie ersetzt keine Fahrzeugwerte, sondern rechnet Faktoren auf die Werte, die jedes Fahrzeug selbst mitbringt. Ein 90-PS-Traktor fühlt sich also weiterhin anders an als ein Großschlepper. Sie setzt am Fahrzeug an und nicht an seinen Dateien, deshalb erreicht sie auch die Fahrzeuge des Basisspiels.

Zugfahrzeuge, Anhänger und Anbaugeräte werden getrennt eingestellt:
- Seitenführung, Antrieb, Reibung und Bremskraft
- Federhärte und Dämpfung, jeweils für leer und für beladen
- Höhe des Schwerpunkts und Massenträgheit
- Stützlast, Steifigkeit der Kupplung und Pendeldämpfung für Anhänger und Anbaugeräte

Dazu kommen:
- Grip und Federhärte für Vorder- und Hinterachse, für Unter- und Übersteuern
- Grip auf Asphalt, Feldweg und Acker, und was davon bei Nässe übrig bleibt
- trägere Pedale und eine Hydraulik, die anläuft und ausläuft
- eine ruhigere Kabine

Einstellen ist einfach: eine Auswahl genügt, Original, Sanft, Deutlich oder Realistisch. Wer mag, stellt fünf Themen wie Rutschen, Federn oder Regen einzeln auf Leicht, Mittel oder Stark. Alle Einzelwerte gibt es auf Wunsch dazu. Original heißt, jedes Fahrzeug fährt genau wie ohne die Mod.

Ganz oben im Menü stellst du genau das Fahrzeug ein, in dem du sitzt, und alles, was daran hängt: Reifen und Achsen, Kupplung, Kabine, Hydraulik. Angezeigt wird nur, was das Fahrzeug wirklich hat. Jeder Spieler hat dafür eigene Werte.

Hat ein Fahrzeug eine Reifendruckanlage, gibt es dazu Straße, Feld, Automatisch oder Manuell mit eigener Taste (STRG+P). Der Druck steht im Tacho, und das Pumpen ist zu hören. Im Grundspiel hat kein Fahrzeug so eine Anlage, bei Mods wählt man sie oft beim Kauf mit den Rädern aus.

Zu finden ist alles unter ESC - Allgemeine Einstellungen - Fahr-Gefühl. Ein Wert wirkt sofort.

Helfer fahren immer mit Originalwerten, damit Spur, Bremsweg und Arbeitsstellung genau bleiben.

Im Mehrspieler stellt ein Admin die Server-Vorgabe ein. Jeder Spieler kann mit eigenen Werten fahren, solange der Admin das nicht abstellt. Der Server schickt Raddrehzahl, Schlupf und Federweg mit dem Fahrzeug mit, damit Räder und Staub zu dem passen, was er rechnet. Die Mod muss in derselben Fassung auf dem Server und bei jedem Mitspieler liegen.

Umstehende hören im Mehrspieler auch rollende Reifen, Druckluftbremse, Kompressor, Lüfter, Zapfwelle und klappernde Geräte der Mitspieler. Das ermittelt jeder Rechner selbst, übertragen wird dafür nichts.

Konsole: fgStatus, fgSet, fgReload, fgPressure. fgStatus zeigt im Fahrzeug auch, welche Werte der Server dafür benutzt und wie stark die Räder durchdrehen.

Skript-Mod, läuft daher nur auf PC und Mac.

## Installation

Die ZIP aus den [Releases](../../releases) herunterladen und in den
Mods-Ordner legen:

    Dokumente\My Games\FarmingSimulator2025\mods

Auf einem Dedicated Server gehoert sie in dessen Mods-Ordner.

## Andere Physik-Mods

RealVehicleDynamics und Realistic Physics von RMark greifen an denselben
Werten an: Reibung, Seitenfuehrung und Federung. Laeuft eine davon mit,
multiplizieren sich die Faktoren, und hinterher findet keine der beiden
Mods zu den Werkswerten zurueck - jede haelt fuer den Originalwert, was
die andere bereits veraendert hat. Deshalb immer nur eine davon laden.

Realistic Physics bringt einen Schalter mit, der seine Grip-Aenderung
abschaltet. Selbst damit ueberschneiden sich aber noch die Federungen,
weil Realistic Physics `spring`, `damper` und `suspTravel` direkt
umschreibt, waehrend diese Mod mit Multiplikatoren arbeitet.

## Update von einer aelteren Fassung

Die neue ZIP ueber die alte legen, der Dateiname bleibt gleich. Ein neuer
Spielstand ist nicht noetig, die Mod schreibt nichts in den Spielstand.

Server und alle Mitspieler muessen gemeinsam auf 2.2.0.0 umziehen: Der
Radzustand reist mit den normalen Fahrzeugdaten, beide Seiten muessen
dieselbe Fassung haben.

Die Einstellungen liegen in `modSettings/FS25_DrivingFeel`, ab 2.0.0.3 in
`serverSettings.xml` und `personalSettings.xml`, ab 2.2.0.0 kommt
`vehicleSettings.xml` fuer einzelne Fahrzeuge dazu. Wer von 2.0.0.3 kommt,
behaelt seine Einstellungen. Von 1.4.0.0 werden beim ersten Start
`settings.xml` und `eigene.xml` uebernommen:

- Eine Voreinstellung wird zur heutigen Voreinstellung gleichen Namens.
- Eigene Werte bleiben, wie sie sind. Anhaenger und Anbaugeraete bekommen
  beide die alten Anhaengerwerte, alles Neue steht neutral.

Die alten Dateien bleiben unveraendert liegen, ein Rueckweg auf 1.4.0.0 ist
also moeglich. Persoenliche Werte gelten nur noch im Mehrspieler.

## Aufbau

- `scripts/settings` - Einstellungen, Voreinstellungen, Dateien, Konsole
- `scripts/events` - Abgleich zwischen Server und Mitspielern
- `scripts/vehicle` - Spezialisierung und je ein Modul fuer Reifen und
  Federung, Untergrund, Antrieb, Schwerpunkt, Kupplung, Hydraulik, Pedale, Kabine
  und Radzustand, dazu Reifendruck, Klaenge und die Werte je Fahrzeug
- `scripts/gui` - Seite in den Allgemeinen Einstellungen

## Stand

Version 2.2.0.0, gebaut gegen descVersion 117.

## Discord

Fragen, Fehler und Ideen zur Mod am besten auf unserem Discord-Server
"Furchenpfuscher": https://discord.gg/vsAhgaf43w

## Lizenz

Alle Rechte vorbehalten, Einzelheiten in LICENSE.txt. Der Quelltext liegt
offen, damit man sieht, was die Mod tut - eine Freigabe zur
Weiterverwendung ist das nicht.
