KAMDAR CHAT ARCHIVE – ANDROID 1.5.0
==================================
Pro WoW 3.3.5a / LastHavens v prohlížeči.
Android 8.0+ (API 26), sestaveno pro API 35 (Android 15).
Na Androidu 14+ lze v systémovém výběru zvolit jen okno herní aplikace.
Skutečný telefon a nasazení Google Apps Scriptu je nutné otestovat.

AKTUALIZACE Z 1.4.0
Nainstaluj nový APK přímo přes starou aplikaci, NEODINSTALOVÁVEJ ji.
Aplikace má stejné ID a stejný podpis, verze databáze se aktualizuje
bez mazání tabulky zpráv. Před aktualizací doporučujeme export JSONL.
Google Disk a klíč zůstanou nastavené; není potřeba znovu nasazovat Code.gs.
Herní addon zůstává 1.3.0.

NOVÝ CHAT A LOKÁLNÍ WEB
- Hlavní obrazovka je Chat, ostatní funkce jsou v pěti záložkách:
  Skupiny, Klíčová slova, Statistiky, Vzhled, Připojení a historie.
- V poslední záložce je nyní Spustit/Zastavit záznam, Google Disk,
  Synchronizovat, Import souborů, Export archivu, Otevřít v prohlížeči.
- Jen chat skryje celé rozhraní i systémové lišty (pokud to Android
  umožňuje). Menu ⋯ nabízí návrat, stránkování, sledování konce.
- Okno chatu otevře vybraný chat v Android prohlížeči na localhostu.
  Prohlížeč může použít novou kartu namísto samostatného okna.
- http://127.0.0.1:8765/ na telefonu zobrazuje stejnou SQLite databázi
  jako aplikace. Lokální web funguje, dokud běží proces aplikace nebo
  záznamová služba. Android může proces na pozadí ukončit. Po otevření
  aplikace se server znovu spustí. Port je pouze lokální, nikoli síťový.
  /health ověří server, /chat je samotný chat. Nastavení vzhledu a
  skupin v prohlížeči a ve vestavěném WebView jsou oddělená.
- Při každém načtení se od začátku načítá uložená historie (po dávkách
  1000). Místní DB funguje i bez internetu. Google Disk je volitelná
  záloha, nikoli živý databázový server.
- V Připojení a historie lze použít Import souborů a vybrat více JSONL
  z Disku (nebo HTML/TXT). Zachová se ID, duplicity JSONL/HTML se
  vynechají. Obnovení z Disku je ruční, nikoliv automatické stažení.
  Maximální velikost jednoho souboru při nativním importu je 32 MB.
- Po odinstalování se lokální DB smaže. Zálohuj ji do JSONL nebo na Disk.

OBSAH
- Kamdar-Chat-Archive-Android-1.5.0.apk – podepsaný instalační APK.
- KamdarChatArchive-1.3.0.zip – stávající kompatibilní herní addon.
- drive/Code.gs – serverová část, kterou si nasadíš na svém Google účtu.
- drive/appsscript.json – volitelný manifest Apps Scriptu.
- app/ – kompletní zdroj Android aplikace, včetně HTML rozhraní.
- tests/ – simulované testy dekodéru, cloudového endpointu a HTML.

1. INSTALACE V TELEFONU
-----------------------
1) Stáhni APK do telefonu a otevři jej. Android může vyžadovat povolení
   instalace aplikací z tohoto konkrétního zdroje, protože APK není z Play.
   Nepovoluj zbytečně instalaci z dalších zdrojů. Pokud Android instalaci
   bezpečnostně odmítne, neobcházej jeho zabezpečení – pošli chybové hlášení.
2) V LastHavens Addon Manageru aktivuj KamdarChatArchive 1.3.0.
   Pokud už ho používáš, není nutné addon znovu instalovat.
3) V mobilní aplikaci otevři Připojení a historie a klepni na „Spustit záznam“ a potvrď systémové
   povolení sdílení obrazovky. Doporučeno povolit upozornění,
   které umožňuje přenos kdykoli zastavit.
4) Na Androidu 14+ vyber pokud dostupné „Jedna aplikace“ a herní
   prohlížeč, ve kterém právě běží LastHavens.
5) Přepni se do hry a zadej:
       /kca bridge bright
       /kca resetpos
       /kca test
   V záložce Připojení a historie se objeví čitelný pruh a záznamy.
   Bright má vyšší kontrast a je pro první test na telefonu doporučený.
   Když funguje, zkus méně rušivý /kca bridge mini.
   Při nečitelnosti zvětši na /kca bridge normal.
6) V aplikaci je stejný archiv jako na PC, s filtry, statistikami,
   Armory, Wowhead, záložkami, skupinami, klíčovými slovy a zvukem.
   Na telefonu se kanály zobrazují společně nebo v samostatných panelech,
   nikoli v oddělených desktopových popup oknech.
   Živý záznam běží i když se vrátíš do herního prohlížeče.
7) Záznam zastavíš tlačítkem v aplikaci nebo systémovém oznámení.
   Android vyžaduje souhlas pro každou novou relaci MediaProjection.
   Po zamknutí telefonu, ukončení hry nebo odpojení sdílení nemusí
   optický přenos pokračovat. Ve hře /kca replay recent doplní až 300
   zpráv, /kca replay celou historii od nejnovějších.

2. JEDNORÁZOVÉ NASTAVENÍ GOOGLE DISKU
-------------------------------------
Používáme tvůj vlastní Google Apps Script. Nemusíš instalovat externí
desktopový server, mít veřejnou IP ani vytvářet OAuth klienta.
Google Apps Script běží pod tvým Google účtem, ne pod cizím účtem.
Na Disk neposíláme obrazovku ani tajný klíč ve formě souboru.
Zálohu zapínáš výslovně v nastavení Android aplikace.
Na PC je setup pohodlnější; můžeš jej udělat i v mobilním prohlížeči
s desktopovým zobrazením, pokud Google nabídne editor.

1) Přihlas se ke správnému Google účtu na https://script.google.com/
2) Vytvoř „Nový projekt“, pojmenuj „Kamdar Chat Archive Android“.
3) Otevři dodaný drive/Code.gs v textovém editoru, zkopíruj celý obsah
   do souboru Code.gs v Apps Scriptu a projekt ulož.
4) V nabídce funkcí nahoře vyber setup a klikni na Spustit.
   Google vyžádá oprávnění k Disku. Tento skript potřebuje DriveApp
   oprávnění k souborům ve tvém účtu, protože vytváří vlastní složku
   a soubory. Prohlédni si dodaný kód před autorizací.
   Nezadávej žádné přihlašovací údaje do aplikace Android.
5) V protokolu spuštění se zobrazí 64znakový TAJNÝ KLÍČ KCA.
   Zkopíruj jej a uchovej soukromě; nikomu ho neposílej.
   setup založí v kořeni tvého Disku složku Kamdar Chat Archive.
6) Klikni Nasadit / Deploy > Nové nasazení / New deployment.
   Typ: Webová aplikace / Web app.
   Spouštět jako / Execute as: Já (Me).
   Kdo má přístup / Who has access: Kdokoli (Anyone – i bez přihlášení).
   DŮLEŽITÉ: URL endpointu je technicky veřejná, ale samotný zápis
   vyžaduje 64znakový tajný klíč v těle HTTPS požadavku. doGet nikdy
   neposkytuje archiv. Skript nepřijímá libovolnou cestu ani název
   souboru. Dokumenty na Disku zůstávají privátní podle oprávnění
   vytvořené složky. Tento režim je určen pro vlastní osobní použití.
   Pokud tvůj Google Workspace nepovoluje přístup „Anyone“, tuto variantu
   nenasadíš; nepokoušej se obejít omezení správce.
7) Nasadit. Zkopíruj URL končící /exec (nikoli /dev).
   URL vypadá takto: https://script.google.com/macros/s/…/exec
8) V telefonu otevři „Google Disk“, vlož URL a klíč, zapni
   „Automatická záloha“ a klikni Uložit. Aplikace ověří spojení.
   „Synchronizovat“ zálohu spustí ručně. „Otevřít Disk“ otevře vlastní
   podsložku, jakmile se nahrál první záznam.

ZÁLOHOVÁNÍ
----------
Aplikace synchronizuje přibližně po 60 sekundách při běžícím záznamu
nebo pokud je aplikace otevřená. Zprávy ukládá nejprve lokálně do
SQLite (zůstávají i po zavření programu), pak posílá čekající data.
Offline režim nezastavuje lokální sběr. Pokud telefon proces ukončí,
při dalším otevření aplikace se nedokončené zálohy doplní. Nelze
zaručit synchronizaci na pozadí při násilném ukončení nebo bez internetu.

Struktura Disku (oddělená pro každou instalaci):
Kamdar Chat Archive/
  Android-<náhodný identifikátor instalace>/
    Archiv-000001.txt
    Archiv-000001.html
    Archiv-000001.jsonl
    Archiv-000002.txt
    Archiv-000002.html
    Archiv-000002.jsonl
    ...

Soubory obsahují bloky po maximálně 1 000 záznamech. Aktuální blok se
aktualizuje, staré zůstávají, opakování požadavku nevytváří další kopii.
JSONL je strojově čitelná historie pro opětovný import na PC nebo
Android. HTML je samostatný offline prohlížeč s filtry, TXT čitelný
archiv s Wowhead URL. Google Disk může ukazovat HTML pouze jako náhled;
pro funkční filtry stáhni HTML a otevři v běžném prohlížeči.
Na telefonu aplikace zobrazuje celou lokální databázi, nikoliv jen blok.
Lokální záložky, skupiny, formátování a klíčová slova se ukládají
v prohlížeči aplikace, nikoliv do cloudových TXT/HTML/JSONL souborů.
Na PC není zatím přímý automatický import nových Android souborů z Disku;
lze je stáhnout a importovat JSONL v existující aplikaci.

Bezpečnost: endpoint nevystavuje chat přes GET; zápis ověřuje hash klíče.
Tajný klíč se ukládá privátně v telefonu, používá se jen v HTTPS těle
požadavku. Pokud unikne, spusť v Apps Scriptu rotateToken a nastav nový
klíč v telefonu. Případně deaktivuj webové nasazení. Aplikace nesnímá,
neukládá ani neodesílá obrazovku jako soubor. Při povoleném přenosu čte
viditelné pixely v paměti, dekóduje jen přenosové KCA2 pakety s
kontrolním součtem. Žádné zásahy do paměti hry, WASM či síťových paketů.
Při výběru celé obrazovky má MediaProjection technicky přístup k celé
vybrané obrazovce; pro soukromí zvol jen herní aplikaci, pokud to systém
umožňuje. Pravidla LastHavens: https://lasthavens.com/terms

ZÁLOŽNÍ IMPORT/EXPORT
---------------------
V záložce Připojení a historie lze použít Export (HTML/TXT/JSONL) a Import pro lokální
soubor nebo přes systémový výběr souboru z poskytovatele cloudu.
V HTML panelu připojení lze vložit /kca export ručně. KCA1/JSONL zachovává
ID a deduplikaci. Prostý TXT import rozpozná základní formát, ale
ztracené item ID ani přesný herní typ zprávy nelze vždy rekonstruovat.
Filtrovaný TXT lze uložit také z rozhraní.
Neodinstalovávej aplikaci bez zálohy: lokální DB je v privátním prostoru
aplikace a odinstalace ji odstraní.

DIAGNOSTIKA
------------
- Začni /kca bridge bright, /kca test a zkontroluj stav pruhu.
- Pokud čtení selhává, odkryj pruh, zvětši ho nebo spusť novou relaci
  sdílení obrazovky; zkontroluj, zda byla vybraná herní aplikace.
- V HTML panelu Připojení a import historie najdeš pakety, počet složených
  zpráv, frontu hry a neúplné pakety. /kca status ve hře popíše addon.
- „Disk: synchronizace neúspěšná“: ověř /exec (ne /dev), klíč,
  nastavení nasazení a internet. Při kvótách služby se opakuje později.
- Prohlížeč/WebView může blokovat zvuk bez kliknutí; použij Otestovat zvuk.
- Jednosměrný optický přenos nedává potvrzení hernímu addonu, takže
  občasnou ztrátu při neviditelném pruhu nelze vyloučit.

TESTY A OMEZENÍ
---------------
APK byl sestaven s Android API 35 a oficiálními Android Build Tools
35.0.1. Podpis APK ověřen (v2/v3). Ověřeno Java dekódování skutečných
Lua rámců v 99 simulovaných kombinacích jasu, pozice a měřítka,
integrita dat a diakritiky, test logiky Apps Scriptu nad modelovým
Diskem (auth, idempotentní aktualizace, oddělené bloky, rotace klíče),
test JS filtrů, Armory, skupin, záložek, zvýraznění a statistik.
Skutečná instalace/MediaProjection na Samsungu, síťové nasazení
Apps Scriptu na tvém Google účtu, Android WebView a zvuk zatím nebyly
prakticky ověřeny na fyzickém zařízení. V 1.5.0 ověřena kompilace, podpis shodný s 1.4.0 a sdílené UI v simulaci. Skutečný lokální HTTP server na telefonu, migraci na zařízení a fullscreen je nutné ověřit prakticky.
