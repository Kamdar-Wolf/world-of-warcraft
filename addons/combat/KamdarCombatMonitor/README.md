# Kamdar Combat Monitor

**Verze 1.1.0 · WoW 3.3.5a · LastHavens**

[Stáhnout ZIP](downloads/KamdarCombatMonitor-1.1.0.zip) · [Zdrojový kód](src/KamdarCombatMonitor/)

Grafický HUD: velká čísla vlastního a příchozího DPS, barevné ukazatele vlastního zdraví a zdraví cíle, odhad zbývající doby (bez léčení a DPS ostatních), sloupcový graf posledních přibližně 20 sekund (zelená = vlastní poškození/s, červená = přijaté), procento kritických zásahů, počet zásahů a zaznamenaných útočníků. Pět nejškodlivějších schopností zobrazuje s ikonou, barevným pruhem, součtem DMG a podílem na poškození. Historie posledních až 20 bojů má vlastní grafické okno a navigaci. Starší záznamy bez měření v čase nemají graf průběhu. Nejde o aggro metr.

| Příkaz | Funkce |
|---|---|
| `/kcm` nebo `/kcm help` | Zobrazí nápovědu v chatu. |
| `/kcm settings` | Otevře grafické nastavení. |
| `/kcm unlock` | Odemkne HUD pro přesunutí, také mimo boj. |
| `/kcm lock` | Uzamkne HUD a uloží polohu. |
| `/kcm toggle` | Zobrazí/skryje HUD; záznam bojů dál běží. |
| `/kcm compact` | Skryje/zobrazí přehled jednotlivých schopností. |
| `/kcm scale 1.2` | Nastaví velikost (0.5–2). |
| `/kcm smaller` / `/kcm larger` | Zmenší/zvětší o 0.1. |
| `/kcm opacity 0.7` | Nastaví krytí (0.3–1, 1 = plné krytí). |
| `/kcm fade` / `/kcm solid` | Zvýší/sníží průhlednost. |
| `/kcm reset` | Obnoví výchozí nastavení HUD; historii nemaže. |
| `/kcm history` | Otevře grafickou historii až 20 bojů. |
| `/kcm detail 1` | Otevře konkrétní uložený boj. |
| `/kcm historychat` | Vypíše historii v chatu. |

Přeneseno beze změny ze zdrojového repozitáře [Hry](https://github.com/Kamdar-Wolf/Hry/tree/a928abfef78d4052820b0779754f54b42aadde84).
