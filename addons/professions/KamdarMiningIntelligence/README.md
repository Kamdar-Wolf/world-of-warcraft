# Kamdar Mining Intelligence

**Verze 1.0.1 · WoW 3.3.5a · LastHavens**

[Stáhnout ZIP](downloads/KamdarMiningIntelligence-1.0.1.zip) · [Zdrojový kód](src/KamdarMiningIntelligence/)

Vytváří databázi z vlastních úspěšných těžeb, zobrazuje typ ložiska, požadovaný skill, počet těžeb, poslední těžbu a přibližnou polohu hráče na mapě. Navrhuje trasu po ověřených bodech, nabízí statistiku těžby za hodinu a pokud je instalovaný Auction Advisor, zobrazuje jeho ceny rudy a slitků. Začíná s prázdnou databází. Nezjišťuje skryté objekty serveru, aktuálně aktivní ložiska ani přesné časy jejich obnovy. Pro záznam je potřeba zavřená mapa a dostupné souřadnice.

| Příkaz | Funkce |
|---|---|
| `/kmi` nebo `/kmi help` | Zobrazí nápovědu v chatu. |
| `/kmi stats` | Počet bodů, zachycená ruda a odhad hodnoty těžby za hodinu od načtení. |
| `/kmi route` | Trasa k nejbližším ověřeným bodům; spusť se zavřenou mapou a potom ji otevři. |
| `/kmi prices` | Požadovaný skill a dostupné ceny rudy/slitku z Auction Advisor. |
| `/kmi toggle` | Zobrazí/skryje značky na mapě. |
| `/kmi mineable` | Zapne/vypne filtr podle těžební dovednosti. |
| `/kmi manual` | Zobrazí/skryje ruční a importované neověřené body. |
| `/kmi mark Copper Vein` | Ruční neověřený bod; použij anglický název ložiska, mapa zavřená. |
| `/kmi export` | Otevře textový export bodů. |
| `/kmi import` | Otevře okno pro vložení exportu; přenesené body jsou neověřené. |

Přeneseno beze změny ze zdrojového repozitáře [Hry](https://github.com/Kamdar-Wolf/Hry/tree/a928abfef78d4052820b0779754f54b42aadde84).
