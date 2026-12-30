# World of Warcraft – Kamdar Wolf

Centrální repozitář českých nástrojů a addonů pro **WoW 3.3.5a / LastHavens**.
Každý addon lze importovat samostatně přes správce addonů; v klasickém klientu se rozbalí do Interface/AddOns. Neinstaluj dvě verze stejného addonu.

## Projekty a stažení

| Projekt | Verze | Funkce | Příkaz |
|---|---|---|---|
| [KamdarFeralDamage](addons/combat/KamdarFeralDamage/) | [ZIP 1.4.0](addons/combat/KamdarFeralDamage/downloads/KamdarFeralDamage-1.4.0.zip) | HUD Rip a Ferocious Bite | `/kfd` |
| [KamdarFeralAdvisor](addons/combat/KamdarFeralAdvisor/) | [ZIP 1.0.0](addons/combat/KamdarFeralAdvisor/downloads/KamdarFeralAdvisor-1.0.0.zip) | Doporučení Feral rotace | `/kfa` |
| [KamdarCombatMonitor](addons/combat/KamdarCombatMonitor/) | [ZIP 1.1.0](addons/combat/KamdarCombatMonitor/downloads/KamdarCombatMonitor-1.1.0.zip) | DPS, HP a historie bojů | `/kcm` |
| [KamdarMiningIntelligence](addons/professions/KamdarMiningIntelligence/) | [ZIP 1.0.1](addons/professions/KamdarMiningIntelligence/downloads/KamdarMiningIntelligence-1.0.1.zip) | Mapa vlastních těžeb, trasy a statistiky | `/kmi` |
| [KamdarAuctionAdvisor](addons/economy/KamdarAuctionAdvisor/) | [ZIP 1.0.1](addons/economy/KamdarAuctionAdvisor/downloads/KamdarAuctionAdvisor-1.0.1.zip) | Pozorované ceny aukce a výnosy | `/kaa` |
| [WoWTranslator CZ](chat/WoWTranslatorCZ/) | [ZIP 3.2.1](chat/WoWTranslatorCZ/downloads/WoWTranslator-CZ-3.2.1-Offline.zip) | Offline překlad EN/ES/RU do češtiny přímo v herním chatu | `/wtr` |
| [Kamdar Chat Archive](chat/Kamdar-Chat-Archive/) | [Windows 1.5.0](chat/Kamdar-Chat-Archive/downloads/Kamdar-Chat-Archive-1.5.0.zip) / [APK 1.5.0](chat/Kamdar-Chat-Archive/downloads/Kamdar-Chat-Archive-Android-1.5.0.apk) | Archiv chatu, optický přenos, lokální DB a Google Disk | `/kca` |
| [LastHavens Addon Manager](userscripts/LastHavens-Addon-Manager/) | [0.3.6](https://raw.githubusercontent.com/Kamdar-Wolf/world-of-warcraft/main/userscripts/LastHavens-Addon-Manager/Lasthavens-Addon-Manager.user.js) | Import ZIP addonů do webového klienta | menu správce userscriptů |
| [Kamdar Druid Gear Advisor](tools/Kamdar-Druid-Gear-Advisor/) | [HTML 1.1](tools/Kamdar-Druid-Gear-Advisor/Kamdar-Feral-Gear-Advisor.html) | Offline porovnání výbavy – Feral Cat DPS a Restoration Healer | prohlížeč |

## Vývojové a pozastavené projekty

- [Kamdar Chat Translator](experiments/KamdarChatTranslator/) – offline překlad frází a starší překladové pokusy; bez potvrzené funkčnosti.
- [AggroGuard335](experiments/AggroGuard335/) – archiv experimentů, nikoli stabilní vydání.
- [Historie vydání addonů z Hry](archive/Hry/) – všechny zachované zdrojové snapshoty včetně testů a nápověd.

## Orientace

- `addons/combat/` – boj, DPS, Feral.
- `addons/professions/` – těžba.
- `addons/economy/` – aukce.
- `tools/` – samostatné pomocné aplikace (např. srovnání výbavy).
- `chat/` – překlad a archivace chatu, Lua addony, desktop, Android a Apps Script.
- `userscripts/` – správce addonů.
- `experiments/` – neověřené / pozastavené projekty.
- `archive/` – historické zdrojové snapshoty.
- [Protokol migrace](MIGRATION.md) – původ, stav a rozsah.

Při přesunu nebyly původní repozitáře smazány ani upraveny. Staré odkazy tedy fungují; pro budoucí aktualizace používej tento repozitář. Osobní herní historie, přístupové údaje a podpisové klíče zde nepatří.
