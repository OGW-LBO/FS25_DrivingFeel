# Fahr-Gefühl

Fahrphysik aller Fahrzeuge einstellbar: Reifen, Federung, Pedalverlauf.

Im Landwirtschafts-Simulator fährt jedes Fahrzeug wie auf Schienen. Diese Mod nimmt das ein Stück zurück.

Sie ersetzt keine Fahrzeugwerte, sondern rechnet Faktoren auf die Reifen- und Federungswerte, die jedes Fahrzeug selbst mitbringt. Ein 90-PS-Traktor fühlt sich also weiterhin anders an als ein Großschlepper. Und weil die Mod an den Rädern ansetzt und nicht an den Fahrzeugdateien, erreicht sie auch die Fahrzeuge des Basisspiels, an die man sonst nicht herankommt.

Regler gibt es für Seitenführung (die Reifen schieben in der Kurve und am Hang früher zur Seite), Antrieb (die Räder drehen unter Last früher durch), Reibung (der Grip auf jedem Untergrund), Bremskraft sowie Federhärte und Dämpfung. Zugfahrzeuge und Anhänger sind dabei getrennt, denn zu wenig Seitenführung am Hänger lässt ihn hinter dem Traktor pendeln - ab Werk stehen die Anhänger deshalb auf Serie.

Wer nicht jeden einzelnen Regler anfassen will, nimmt eine der vier Voreinstellungen: Serie, Sanft, Deutlich oder Realistisch. Serie heißt, jedes Fahrzeug fährt genau wie ohne die Mod. Realistisch ist dabei keine Geschmacksfrage, sondern gerechnet: die Fahrzeuge des Spiels federn im Mittel mit 3,15 Hz, eine gefederte Traktor-Vorderachse liegt in Wirklichkeit bei 2,0 bis 2,5 Hz.

Zu finden ist alles unter ESC - Allgemeine Einstellungen - Fahr-Gefühl. Ein Wert wirkt sofort, auch auf Fahrzeuge, die schon draußen stehen. Im Mehrspieler gehören die Werte dem Server und nur ein Admin stellt sie, zusätzlich kann aber jeder Spieler eigene Werte einschalten, die dann nur für die Fahrzeuge gelten, in denen er selbst sitzt.

Seit 1.2.0.0 zählt die Last mit: Federhärte und Dämpfung haben je einen Wert für leer und einen für voll beladen, dazwischen wird nach der Last gemischt, die jedes Rad gerade trägt. Eine Feder ist für ihre Nennlast gebaut und leer deshalb zu hart - genau das lässt sich damit nachstellen. Kabine, Sitz und Fahrerfigur werden ab Werk straffer gehalten, damit das Bild in der Innenansicht ruhiger steht, und Gas und Bremse lassen sich träger stellen, damit eine schwere Maschine sich auch so anfühlt.

Seit 1.4.0.0 haben Vorder- und Hinterachse eigene Federfaktoren. Steht vorn weicher als hinten, taucht die Maschine beim Bremsen und beim Heben einer vollen Schaufel ein und wippt nach dem Überfahren nach; einachsige Fahrzeuge bleiben unberührt. Dazu kommt eine Anlaufzeit für die Hydraulik: Arme, Zylinder und Klappen laufen an und wieder aus, statt in einem einzigen Rechenschritt auf Vollgeschwindigkeit zu springen. Was ein Fahrzeugautor dort selbst eingetragen hat, bleibt stehen.

Für den Mehrspieler kommt noch eine Sache dazu. Dort rechnet die Radphysik allein der Server, ein Client bekommt die Raddrehzahl nur gedeckelt und geglättet - durchdrehende Räder fallen deshalb kaum auf. Die Mod schickt den Schlupf vom Server nach, damit Staub, Dreck und Radbild wieder so aussehen wie im Einzelspieler. Der Schalter steht unter Mehrspieler und ist im Einzelspieler ausgeblendet.

Konsole: fgStatus, fgSet, fgReload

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

Die neue ZIP einfach ueber die alte legen, der Dateiname bleibt gleich.

Ein neuer Spielstand ist nicht noetig. Die Mod schreibt nichts in den
Spielstand - ihre Werte liegen in `modSettings/FS25_DrivingFeel`. Die
Server-Vorgabe und die persoenlichen Werte bleiben deshalb erhalten, auch
der Schalter fuer den Radschlupf, falls er eingeschaltet war. Dass dieser
Schalter seit 1.3.1.0 ab Werk aus steht, gilt nur fuer eine frische
Installation; eine vorhandene Einstellung wird nicht ueberschrieben.

Tasten sind unveraendert. Die drei neuen Regler stehen in den
Voreinstellungen Serie und Sanft auf Werten, die nichts aendern; wer eine
aeltere Einstellungsdatei hat, findet seine Voreinstellung also weiterhin
so vor, wie er sie verlassen hat.

Im Mehrspieler sollten Server und Mitspieler zusammen umziehen. Zwischen
ihnen laufen seit 1.4.0.0 drei Werte mehr - die beiden Achsfaktoren und
die Anlaufzeit. Treffen zwei Fassungen aufeinander, bricht nichts: beide
Seiten zaehlen die Werte und verwerfen eine Meldung, die nicht passt, mit
einem Hinweis im Log. Die Server-Vorgabe oder die persoenlichen Werte
kommen dann aber nicht beim anderen an.

## Stand

Version 1.4.0.0, gebaut gegen descVersion 115 - laeuft also ab Patch 1.25.

## Discord

Fragen, Fehler und Ideen zur Mod am besten auf unserem Discord-Server
"Furchenpfuscher": https://discord.gg/vsAhgaf43w

## Lizenz

Alle Rechte vorbehalten, Einzelheiten in LICENSE.txt. Der Quelltext liegt
offen, damit man sieht, was die Mod tut - eine Freigabe zur
Weiterverwendung ist das nicht.
