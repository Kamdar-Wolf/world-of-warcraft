# Kamdar Druid Gear Advisor v1.1

Samostatná česká aplikace pro **World of Warcraft 3.3.5a / LastHavens**, bez instalace, AI a API klíče.

## Použití

1. [Stáhni celý HTML soubor](https://raw.githubusercontent.com/Kamdar-Wolf/world-of-warcraft/main/tools/Kamdar-Druid-Gear-Advisor/Kamdar-Feral-Gear-Advisor.html) (na GitHubu případně použij tlačítko Download raw file).
2. Otevři uložený soubor v běžném prohlížeči.
3. Vyber specializaci (Feral Cat DPS nebo Restoration Healer), level a fázi výbavy.
4. Najdi oba předměty pomocí názvu, ID nebo odkazu z Wowheadu. Vyber správnou náhodnou příponu; případně uprav statistiky podle tooltipu ve hře.

Aplikace má v jediném HTML souboru zdrojový kód, styly i vlastní offline databázi 30 202 předmětů. Nastavení ukládá lokálně v prohlížeči. Tlačítko Ukázka předvede srovnání pro aktuální specializaci.

## Hodnocení

- Feral: Agility, Strength, AP, FAP, Crit, Hit, Expertise, ArP a Haste; limity ratingů na levelu 80.
- Restoration: Spell Power, Intellect, Spirit, MP5, Haste a Crit; soft cap 735/856 nebo vlastní cíl.
- Profily levelování, pre-raid, endgame a vlastní váhy; volba specializace přepočítá zvolené předměty.
- Údaje o slotu, požadovaném levelu, socketech, bonusu a efektech.

Váhy jsou orientační, nikoli simulace skutečného DPS/HPS. Procy, set bonusy, škálování, gemy a enchanty mohou vyžadovat ruční posouzení. Data LastHavens nejsou samostatně ověřena. Předvolby healer haste capu předpokládají plný Gift of the Earthmother a příslušné raidové buffy.

## Databáze a zdroje

Snapshot 30. 12. 2026: [AzerothCore WotLK](https://github.com/azerothcore/azerothcore-wotlk) (item_template a item_enchantment_template, zdrojový projekt AGPL/GPL) a [Kaev/AzerothcoreDBCToSQL](https://github.com/Kaev/AzerothcoreDBCToSQL) (tabulky náhodných přípon, enchantů, rozpočtu statistik a názvů efektů). HTML obsahuje odvozená strukturovaná data, ne klienta WoW. Odkazy na Wowhead slouží k ověření, nejde o živý přístup k jeho databázi.

## Verze

- 1.1 – Restoration Healer, vlastní váhy podle specializace, soft cap haste a aktualizovaná nápověda.
- 1.0 – Feral Cat DPS a offline databáze.

Autor: Kamdar Wolf.
