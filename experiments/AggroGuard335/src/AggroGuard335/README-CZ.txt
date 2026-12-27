AggroGuard335 3.1.0-experiment – WotLK 3.3.5a

Odstraň starou verzi v addon manageru, obnov stránku, importuj ZIP a znovu
obnov celou stránku. Zapni jmenovky klávesou V. /ag nastaveni otevře české
nastavení, změny se projeví ihned. Ověření: /run print(GetAddOnMetadata("AggroGuard335","Version"))

Elipsy jsou 2D grafika přichycená pod jmenovkou. Nejsou na skutečném terénu;
nezohledňují hloubku, kameru, překážky, skutečnou velikost NPC ani přesnou
vzdálenost hráče. Nejsou zárukou bezpečného průchodu. Výchozí velikost je
5 UI pixelů na yard; je to ručně kalibrovatelný grafický poměr, nikoli měření.
Přerušovaný obrys značí nejistotu. Neznámá úroveň = žádná elipsa.
Při Prowl jsou elipsy standardně skryté; volitelně fialový normální dosah.
Červená jmenovka může v původním API patřit také nepřátelskému hráči.

Kalibrace: na rovině nastav stálou kameru. U jednoho běžného nepřítele se
přibliž pomalu až k útoku. V dalším pokusu nastav velikost, perspektivu a
posun podle pozorované hranice. Změny kamery nebo terénu vyžadují novou
kalibraci. Nevyvozuj bezpečí z absence elipsy.

/ag nastaveni – grafické nastavení
/ag diagnostika – verze, počet jmenovek a elips
/ag zap | vyp – zapnutí / vypnutí
/ag text – přepnout číselné popisky
/ag prowl – přepnout fialový běžný dosah při skrytí
/ag reset – výchozí hodnoty této verze
/ag meritko 5 | perspektiva 45 | posun 45 | vodorovne 0
/ag vypln 10 | obrys 90 | tloustka 3 | rezerva 0

Testování mimo hru; vykreslení a české fonty přímo na LastHavens neověřeny.

PRAVIDLA POLOMĚRU (NOVÉ)
/ag pravidla – samostatné české okno s 41 pravidly, 5 stránek.
Rozdíl = level NPC minus level hráče. Výchozí poloměr = 20 + rozdíl,
nejméně 5 a nejvíce 45 yd. Třídy −15 a +25 zahrnují i všechny krajní
rozdíly. Vlastní hodnoty 1–80 yd, tlačítka −/+ po 0,5 yd. Hvězdička
značí ručně přepsanou hodnotu.
/ag pravidlo -3 19 – vlastní poloměr 19 yd pro rozdíl −3.
/ag pravidlo -3 vychozi – odstraní toto pravidlo.
/ag rozsah -5 -1 18 – nastaví všechny rozdíly −5 až −1 na 18 yd.
/ag rozsah -5 -1 vychozi – obnoví výchozí hodnoty pro tento rozsah.
/ag pravidlareset – odstraní pouze vlastní pravidla úrovní.

KOREKCE NPC
Označ nepřátelské NPC, /ag npc 3 přidá 3 yd, /ag npc -2 ubere 2 yd.
Korekce se ukládá podle názvu (nikoli unikátního ID); platí pro všechny
rozpoznané jmenovky stejného názvu. Při nestandardní jmenovce nemusí být
název dostupný, a korekce se pak nepoužije. /ag npc vychozi odstraní
korekci aktuálního NPC, /ag npcreset odstraní všechny. Lze měnit i v okně
pravidel. Rozsah korekce −30 až +30 yd.
Výsledný grafický vodorovný poloměr = (poloměr po korekci + rezerva)
× měřítko. Poloměr po korekci je omezen na 1–110 yd.
Prowl nemá automatický vlastní výpočet; fialový režim ukazuje normální
dosah, ne dosah odhalení. Pravidla nejsou měřením skutečného aggra.
Předchozí nastavení v3.0 se zachová. /ag reset odstraní i nová pravidla.
Ověřeno: 18 testů simulovaného API v Lua 5.3 (LuaTeX), nikoli ve hře.
