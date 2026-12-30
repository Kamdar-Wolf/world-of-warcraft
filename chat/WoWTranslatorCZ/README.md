# WoWTranslator CZ

Offline překladač pro WoW 3.3.5a a LastHavens.

## Aktuální verze 3.3.1

[Stáhnout WoWTranslator-CZ-3.3.1-Offline.zip](downloads/WoWTranslator-CZ-3.3.1-Offline.zip)

- Automatický překlad angličtiny, španělštiny a ruštiny do češtiny v herním chatu.
- Nastavení: Options → AddOns → WoWTranslator CZ (`/wtr`).
- Volba kanálů, vlastního slovníku a zobrazení originálu.
- Originální zpráva je v režimu na stejném nebo samostatném řádku celá šedá; v samostatném okně má menší písmo. Odkazy v chatu zůstávají klikací.
- Nativní chat WoW 3.3.5a nepodporuje kurzívu pouze části textu.

## Oprava 3.3.1

- Opravená inicializace: slovníky se načítají postupně ze souborů TOC, nikoli jednorázově při přihlášení.
- Samostatná registrace filtrů a grafického nastavení; diagnostika `/wtr status`.
- Zachován blacklist, uložené opravy, statistiky, barva a odsazení originálu, nastavení dle kanálu, ochrana odkazů a volitelné filtrování opakovaných zpráv.
- Ověřeno: syntaxe 72 souborů Lua 5.1 a simulace klienta (40 filtrů, všechna nastavení, EN/ES/RU, migrace nastavení). Živý klient nebyl součástí testu.

## Instalace

LastHavens: importuj celý ZIP správcem addonů a proveď `/reload`. Klasický klient: rozbal složku `WoWTranslatorCZ` do `Interface/AddOns` (nahraď starou verzi stejného addonu). Uchovej SavedVariables.

ZIP obsahuje kompletní zdrojové soubory Lua, slovníky, českou dokumentaci a licence. Překlad je lokální, bez API nebo externího programu. Překladač je pravidlový, nikoli neuronový, proto se může u složitých nebo nejednoznačných zpráv mýlit.

SHA-256: `73AAB07B4A60B7A7E9FD2B3BE81531EC1AAEF3C0E4CD75FACA0F9C99CB16FF70`
