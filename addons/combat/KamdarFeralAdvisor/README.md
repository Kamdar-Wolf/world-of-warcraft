# Kamdar Feral Advisor

**Verze 1.0.0 · WoW 3.3.5a · LastHavens**

[Stáhnout ZIP](downloads/KamdarFeralAdvisor-1.0.0.zip) · [Zdrojový kód](src/KamdarFeralAdvisor/)

Samostatný grafický HUD s jednou velkou ikonou doporučeného spellu, zeleným zvýrazněním připravené schopnosti, červeným stavem ČEKEJ, ukazatelem energie a pěti combo pointy. Doporučení zohledňuje naučené spelly, energii, cooldown, dosah, buffy/debuffy, zbývající HP a skutečné vlastní DPS v daném boji. Není nutné mít Feral Damage.

**Omezení 3.3.5a:** během boje nelze dynamicky měnit bezpečný cast button na základě DPS, HP, energie nebo combo pointů. Proto velká ikona nemůže sesílat doporučený spell. Volitelná samostatná řada obsahuje pevná tlačítka pro ručně zvolený spell (Claw, Mangle, Rake, Rip, Ferocious Bite, Savage Roar, Tiger's Fury, Shred). Zvýrazní se doporučené tlačítko; jednotlivé spelly se přiřadí pouze mimo boj. Můžeš také použít své běžné klávesy ve spell baru nebo vytvořit jednotlivá pevná makra přes `/kfa macros`. Shred je dostupný pro ruční použití, rádce nemůže spolehlivě ověřit pozici za cílem. Při ČEKEJ žádné kouzlo nesesílá automaticky; stav ale neblokuje ruční stisk jiných spellů. Funkčnost posledního vydání na LastHavens potvrdil uživatel 22. 12. 2026.

| Příkaz | Funkce |
|---|---|
| `/kfa` nebo `/kfa help` | Česká nápověda v chatu. |
| `/kfa unlock` | Odemkne ikonu pro přesun. |
| `/kfa lock` | Uzamkne a uloží ikonu. |
| `/kfa center` | Vrátí ikonu do výchozí polohy. |
| `/kfa toggle` | Zobrazí/skryje grafické doporučení. |
| `/kfa scale 1.2` | Velikost ikony (0.5–2). |
| `/kfa opacity 0.7` | Krytí (0.3–1). |
| `/kfa buttons` | Zapne/vypne pevnou řadu mimo boj. |
| `/kfa barunlock` | Odemkne řadu mimo boj (táhni za okraj). |
| `/kfa barlock` | Uzamkne řadu a uloží polohu mimo boj. |
| `/kfa barscale 1.2` | Velikost řady mimo boj (0.5–2). |
| `/kfa macros` | Vypíše jednotlivá makra s pevnými kouzly pro spell bar. |
| `/kfa reset` | Výchozí nastavení mimo boj. |

Přeneseno beze změny ze zdrojového repozitáře [Hry](https://github.com/Kamdar-Wolf/Hry/tree/a928abfef78d4052820b0779754f54b42aadde84).
