KAMDAR CHAT ARCHIVE 1.5.0
Autor: Kamdar | WoW 3.3.5a | Windows 10/11, Python 3.9+
=========================================================

AKTUALIZACE A TRVALÁ HISTORIE
1. Ukonči staré START.bat (Ctrl+C). Před aktualizací zazálohuj původní
   složku Archiv, ideálně celou dosavadní instalaci.
2. Rozbal nový ZIP. Stávající herní addon KamdarChatArchive 1.3.0
   je kompatibilní. Je přiložen pro novou instalaci.
3. Nový archiv má pevnou výchozí cestu:
   %LOCALAPPDATA%\Kamdar Chat Archive\Archiv
   Pokud rozbalíš aktualizaci do staré složky, při spuštění se automaticky
   importuje původní Archiv (SQLite > JSONL > HTML > TXT). Soubory ve
   starém adresáři se nemažou. Stejná ID se nezapíšou dvakrát.
   Pokud rozbalíš na jiné místo, spusť IMPORT-HISTORIE.bat a vlož cestu
   k předchozí složce Archiv, nebo k jeho archive.sqlite3, Archiv.jsonl,
   Archiv.html či Archiv.txt. Server při importu z BAT vypni.
   Preferuj SQLite nebo JSONL/HTML; obyčejný TXT nezachová přesná ID itemů.
4. Spusť START.bat (A pro optický přenos), ponech černé okno otevřené.
   Pro klasický klient lze použít START.bat --log "C:\WoW\Logs\WoWChatLog.txt".
5. Otevři http://127.0.0.1:8765/ a stiskni Ctrl+F5, pokud je stránka stará.
   Live stránka načítá SQLite od začátku v blocích po 1000 zpráv. Zobrazuje
   uložené zprávy bez ohledu na to, zda hra momentálně běží.
   Záznam pokračuje i při pozastavení živého zobrazení.
6. Záložka Připojení a historie: import více TXT/JSONL/HTML souborů,
   Znovu načíst celou historii, JSONL export a informace o úložišti.
   Pro doplnění zmeškaných zpráv ve hře použij /kca replay recent.
   Hra musí zprávy ještě znát; nepřijatý a již neuložený text nelze obnovit.

NOVÉ ROZHRANÍ
- Chat: zobrazí aktuálně zvolené kanály a vyhledávání. Další filtry
  obsahují datum, itemy, pořadí, panely Vedle sebe, sledování konce a TXT.
- Jen chat: skryje horní lištu, filtry, panely nastavení, stránkování i
  navigaci. Malé tlačítko ⋯ v pravém horním rohu nabízí starší/novější
  zprávy, sledování konce, celou obrazovku a návrat do archivu. Esc také
  ukončí režim v hlavním okně.
- Okno chatu: samostatné okno/karta s vybranými kanály a filtry.
  Každé okno načítá vlastní pohled ze stejné databáze; lze otevřít více.
  Prohlížeč rozhoduje, zda otevře kartu nebo okno, a může blokovat popup.
- Skupiny, Klíčová slova, Statistiky, Vzhled, Připojení a historie jsou
  samostatné záložky – jen jedna je zobrazena v daném okamžiku.
- V mobilním rozložení se záložky posouvají vodorovně, kanály se vybírají
  v rozbalovací nabídce. Panely více kanálů se řadí pod sebe.
- Archiv.html a Archiv.jsonl jsou samostatné soubory pro zálohu. Live
  stránka je nezávislá na případném zpoždění exportu.
- Port je lokální, není přístupný z jiného zařízení v síti.

CO JE NOVÉ VE VERZI 1.3.0
- Menší JSON datové pakety: kratší klíče, nepoužité položky nejsou vysílány.
  Odkazy, diakritika, odstíny a původní ID zůstávají zachované.
- Rychlejší optický příjem, menší oblast čtení, prohledávání plochy po
  částech namísto jednoho velkého skenu. První se kontroluje levý dolní roh.
- Nové zprávy mají přednost, následně se vysílají znovu. Při nečinnosti
  se opakují poslední desítky zpráv a postupně i celá historie.
- Vyšší kontrast tmavých profilů mini a medium pro lepší čitelnost.
- Příjem, databázový zápis a generování TXT/HTML jsou oddělené úlohy.
  DB se zapisuje průběžně, export se slučuje v krátkých intervalech.
  Pokud si textový editor zamkne TXT, HTML se může dál obnovovat, databáze
  přijímá zprávy a export TXT se opakovaně zkouší. Po uvolnění se doplní.
- Jediné přírůstkové HTTP volání přibližně jednou za sekundu; velké
  dávky jsou rozdělené na bloky po 1000 zprávách. Živý web už není
  závislý na průběžném přepisu offline souboru Archiv.html.
- Diagnostika optického přenosu v panelu Připojení a import historie.

ROZHRANÍ
* Jméno skutečného hráče je odkazem do Armory na LastHavens:
  https://lasthavens.com/armory/character?name=Kamdar
  Jméno je bezpečně zakódované; systémové záznamy, NPC a Battle.net
  jména nejsou považována za hráčské odkazy. Nelze ověřit, zda každá
  postava v importované historii stále existuje.
* Zaškrtni více kanálů v seznamu nebo v postranním panelu.
  Společně = časová osa, Vedle sebe = vlastní panel, posuv a stránky.
  Prázdný výběr znamená všechny kanály.
* Vlastní skupiny kanálů: vyber kanály, zadej název (např. Přátelé),
  klikni na Uložit aktuální výběr. Stejný název skupinu aktualizuje.
  Vyber skupinu z nabídky nebo z postranního panelu.
* Samostatné okno: tlačítko na liště otevírá vybrané kanály, v režimu
  Vedle sebe má každý panel vlastní šipku. Lze otevřít také celou
  uloženou skupinu. Okna mají vlastní výběr, posuv a stav synchronizace.
  Prohlížeč může otevřít kartu místo okna nebo vyžadovat povolení popupů.
* Záložky: hvězdička u zprávy přidá/odebere záložku. Tlačítko Záložky
  zobrazí jen vybrané zprávy; filtrovaný TXT lze stáhnout také pro ně.
* Klíčová slova: odděluj čárkou, středníkem nebo novým řádkem.
  Výchozí klíčové slovo je Kamdar. Zvýraznění funguje také v offline
  archivu. Zvuk je volitelný; po načtení stránky může prohlížeč vyžadovat
  kliknutí nebo Otestovat zvuk. Upozorňují jen nové zprávy do 2 minut
  od herního času; při načítání starší historie se zvuk nespouští.
  Samostatná okna zvuk nepřehrávají, aby zbytečně nezvonila vícekrát.
  Použit je krátký syntetický signál, bez externí hudby nebo služby.
* Statistiky: hráči, kanály, kategorie, posledních 14 dnů se zprávami,
  aktivita podle hodin dne a počet zpráv s itemy. Lze omezit na filtr.
* Skupiny, záložky, nastavení vzhledu, výběr a klíčová slova jsou
  uložené v localStorage pro daný prohlížeč/origin. Chceme-li je uchovat,
  nemaž data stránky. Záznamy zpráv samotné zůstávají na disku, nezávisle
  na nastavení HTML. Offline soubor může mít jiná nastavení než localhost.

DIAGNOSTIKA A ZMEŠKANÉ ZPRÁVY
1. Je-li server nedostupný, zkontroluj START.bat a TEST-SERVER.bat.
   Otevři http://127.0.0.1:8765/health; očekávej version 1.5.0.
   Pokud je port obsazený, ukonči starý server.
2. Jestliže server odpovídá, ale pruh není čitelný, odkryj herní okno.
   Zkus /kca bridge bright nebo /kca bridge medium.
3. Pokud se zprávy zpožďují, otevři Připojení a import historie:
   - pakety: počet odlišných přijatých optických paketů,
   - složené zprávy: počet kompletně dekódovaných záznamů v této relaci
     (včetně opakování, která mohou už existovat v databázi),
   - neúplné: počet rozpracovaných vícečástových zpráv,
   - fronta hry: nové zprávy čekající na odvysílání (z heartbeat),
   - opakování: fronta druhého odeslání (z heartbeat),
   - zápis: zprávy čekající na databázový zápis,
   - poslední kompletní zpráva, heartbeat a počet herních záznamů.
   Neúplný počet ani rozdíl počtu na disku a ve hře NENÍ přesný počet
   ztracených zpráv: archiv může obsahovat importy a historii z více relací.
4. Zadej /kca replay recent pro prioritu posledních 300 záznamů.
   Pokud stále chybí stará zpráva, použij /kca replay nebo ruční export.
5. Pokud byl některý TXT/HTML soubor uzamčen editorem, zavři jej.
   Web a SQLite nejsou podmíněny úspěšným exportem.
6. Při chybě mi pošli stav /kca status, text stavu webu a hodnoty
   diagnostiky (neposílej token ani soukromé zprávy).
   Podrobnosti jsou v %LOCALAPPDATA%\Kamdar Chat Archive\Archiv\KCA-diagnostika.log.
7. Staré záznamy v Ostatní / nerozpoznané nejsou mazány ani automaticky
   překlasifikovány. Mohou pocházet z dřívějšího TXT importu. Nové zdroje
   mají uložené označení source v SQLite/HTML datech.

PROFILY PRUHU
/kca bridge mini   – výchozí; 100 × 38 UI jednotek, středně tmavý
/kca bridge micro  – 75 × 28,5, tmavý (citlivější na UI scale)
/kca bridge medium – 150 × 57, vyšší kontrast
/kca bridge bright – 100 × 38, plný jas
/kca bridge normal – 200 × 76, původní velký jasný profil
Skutečné pixely závisejí na UI měřítku.
/kca move – přetáhni pruh myší; po uvolnění se uloží pozice.
/kca resetpos – vrátí pruh dolů vlevo.
/kca bridge – zap/vyp přenosu.

DALŠÍ PŘÍKAZY
/kca nebo /kca export – otevře ruční export
/kca status – stav addonu, počet herních záznamů a fronta
/kca test – lokální testovací zpráva (neposílá nic ostatním)
/kca replay recent – zopakuje posledních 300 zpráv
/kca replay – zopakuje veškerou dostupnou historii
/kca on, /kca off – záznam addonu
/kca native – zap/vyp standardního WoW chatlogu
/kca channels – kategorie a stav záznamu
/kca toggle WHISPER – přepnutí záznamu zvolené kategorie
/kca help – nápověda

RUČNÍ EXPORT A KLASICKÝ WOW KLIENT
Ve hře /kca, označit vše a Ctrl+C. V HTML Připojení a import historie
vlož text a Importovat. Export je po 150 řádcích, tlačítka další/předchozí.
Addon drží nejnovějších přibližně 19–20 tisíc zpráv ve SavedVariables;
uložení herní paměti závisí na reload/logout chování klienta. Historie
mimo toto omezení musí už být na disku, jinak ji nelze získat.
Ruční export a optický přenos používají stejná ID, databáze duplicity
ignoruje. Nativní log je samostatný zdroj s jiným ID.
Při klasickém WoW klientu lze použít:
START.bat --log "C:\WoW\Logs\WoWChatLog.txt"
Při otázce o optickém přenosu zvol N. Ve hře /kca native (pokud OFF).
Nepoužívej souběžně nativní a optický přenos týchž zpráv.

OMEZENÍ A SOUKROMÍ
LastHavens je webový klient, není zdokumentované průběžné přímé
rozhraní addonu pro zápis dat na uživatelův disk. Pruh musí být
viditelný, nezakrytý; při minimalizovaném okně se přenos pozastaví.
Přenos je jednosměrný, bez potvrzení klientovi. Ani opakované vysílání
nemůže garantovat bezeztrátové doručení, zejména při dlouhém zakrytí
nebo velkém počtu souběžných zpráv. Delší zprávy potřebují více paketů.
Vlastní addony nejsou oficiálně podporovány dle podmínek Lasthavens.
https://lasthavens.com/terms
Python čte viditelnou obrazovku pouze lokálně, pomocí Windows GDI.
Snímky obrazovky se NEUKLÁDAJÍ ani NEODESÍLAJÍ. Server naslouchá pouze
na 127.0.0.1. Žádné zásahy do WASM, paměti hry, síťových paketů ani
automatizace hraní. Armory a Wowhead se otevřou jen po kliknutí.
Zachycený chat může obsahovat soukromá data; archiv nesdílej veřejně.

TESTOVÁNÍ
Ověřeno: Lua syntakticky a simulovanými herními událostmi, optické RGB
ve více měřítkách, částečně ztracený multipart paket a opakování,
UTF-8 a odkazy, zátěž HTTP a 1100 importovaných zpráv, oddělený export,
zachování databáze, chování UI v JS simulaci (filtry, skupiny, záložky,
Armory URL, klíčová slova a statistiky).
Neověřeno na skutečném Windows herním klientovi: obrazový příjem,
vzhled a interakce v živém prohlížeči, otevření popupu a zvukové
upozornění. Při potížích použij výše uvedenou diagnostiku.

VÝSTUPY (v %LOCALAPPDATA%\Kamdar Chat Archive\Archiv)
Archiv/archive.sqlite3 – hlavní databáze s deduplikací
Archiv/Archiv.txt – čitelný text s Wowhead URL u itemů
Archiv/Archiv.html – offline samostatný archiv s filtry
Archiv/Archiv.jsonl – přesný přenositelný archiv s ID
Archiv/KCA-diagnostika.log – lokální diagnostika
DEMO-1.5.0.html – ilustrační vzorek, žádná uživatelská data

Testy 1.5.0: migrace 2305 záznamů, restart, doplnění nové zprávy,
stránkování HTTP, deduplikace a obnovení z HTML/JSONL; simulace UI
záložek a čistého chatu. Skutečný Windows prohlížeč neověřen.
