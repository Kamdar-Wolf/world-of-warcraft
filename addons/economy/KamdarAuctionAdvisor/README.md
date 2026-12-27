# Kamdar Auction Advisor

**Verze 1.0.1 · WoW 3.3.5a · LastHavens**

[Stáhnout ZIP](downloads/KamdarAuctionAdvisor-1.0.1.zip) · [Zdrojový kód](src/KamdarAuctionAdvisor/)

Pasivně eviduje výsledky, které skutečně ručně otevřeš v aukci: cenu za kus, minimum, medián, velikost a stáří vzorku, do 30 změněných vzorků na předmět. Porovná výhodnost prodeje rudy nebo zpracovaného slitku s nastaveným aukčním poplatkem a náklady, upozorní na pozorované nabídky pod 80 % posledního mediánu. Eviduje ručně zadané čisté prodejní výnosy. Automaticky neprohledává celou aukci, nic nekupuje ani neprodává. Malé a zastaralé vzorky omezují spolehlivost.

| Příkaz | Funkce |
|---|---|
| `/kaa` nebo `/kaa help` | Zobrazí nápovědu v chatu. |
| `/kaa ore` | Otevře porovnání rudy a slitků a odhad zisku. |
| `/kaa bargains` | Zachycené nabídky pod 80 % předchozího mediánu. |
| `/kaa history Copper Ore` | Historie pozorovaných cen; anglický název nebo ID předmětu. |
| `/kaa sales` | Historie ručně zaznamenaných čistých výnosů. |
| `/kaa fee 5` | Nastaví aukční poplatek v procentech (0–100, výchozí 5). |
| `/kaa cost 100` | Dodatečný náklad na slitek v mědi (100 mědi = 1 stříbro). |
| `/kaa sale 10000 Copper Ore` | Záznam čistého výnosu v mědi (10000 = 1 zlato) a poznámky. |
| `/kaa close` | Zavře okno addonu. |

Přeneseno beze změny ze zdrojového repozitáře [Hry](https://github.com/Kamdar-Wolf/Hry/tree/a928abfef78d4052820b0779754f54b42aadde84).
