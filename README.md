# Brick Arena

Ball-Shooter mit Zahlensteinen – Solo-Rekordjagd oder Arena gegen 9 Gegner.

- `index.html` – das komplette Spiel (aktuell Version 1.05)
- `js/cloud.js` – automatisches Cloud-Speichern und Online-Ranglisten über Supabase
- `version.json` – aktuelle Versionsnummer; bei jedem Update mit erhöhen
- `thumb.jpg` – Vorschaubild für geteilte Links

Updates werden mit Claude gebaut und hier hochgeladen.

## Versionen

| Version | Datum | Was ist neu |
| --- | --- | --- |
| 1.27 | 25.12.2026 | Diamanten-Shop fertig im Testmodus (Supabase: ba_wallet/ba_inventory/ba_shop_items/ba_packs/ba_purchases, Edge Functions shop + shop-webhook, Stripe Sandbox), Shop kompakter, Münzen- und Diamanten-Reiter, Fehler-Meldungen (ba_errors) |
| 1.26.3 | 25.12.2026 | Start-Jingle (Higgsfield, snd/start.mp3) beim Tippen auf den Ladebildschirm, Menü-Musik startet danach automatisch |
| 1.26.2 | 25.12.2026 | Ladebildschirm erneut nach 3 Min. ohne Eingabe im Startmenü, nach >5 Min. weg (Tab/App) und bei Zurück-Cache; boot.js versioniert |
| 1.26.1 | 25.12.2026 | Code-Feld beim E-Mail-Login nimmt 8-stellige Codes (Supabase schickt 8 Ziffern) |
| 1.26 | 24.12.2026 | Animierter Ladebildschirm (js/boot.js, Higgsfield-Hintergrund), E-Mail-Login an (Resend + Supabase SMTP), Impressum & Datenschutz, Schrift und supabase-js selbst gehostet (kein Google Fonts/jsDelivr), Shop-Video größer, Shop-Musik leiser, Arena ohne Weltwechsel |
| 1.25.1 | 24.12.2026 | Eigener Platz unter der Top 10 (sql/rang-solo.sql), Shop ohne Glanzstreifen + leise Shop-Musik + Video halb so hoch, linke Knöpfe kleiner, Freundes-Status bei zweitem Konto, Solo-Basic-Welt ab Winter-Ende (WINTER_ON) |
| 1.25 | 24.12.2026 | Shop-Vorschau (nur ansehen, keine Preise, nichts kaufbar) mit Gameplay-Video, Knopf über Freunde; Bots in der Solo-Top-10 (sql/bots-solo.sql); enthält 1.24.1 (Liga-Balance) |
| 1.24.1 | 24.12.2026 | Ligen schwerer: weniger Ruhm/mehr Abzug ab Gold, Gegner ab oberem Gold stärker, Serienbonus ab Meister kleiner (sql/update-1.24.1.sql) |
| 1.24 | 24.12.2026 | 4 neue animierte Arena-Maps (zufällig pro Match, Lobby passend), Finale-Musik, Konto per E-Mail-Code (Spielstand sichern/übernehmen), Steine animiert + dünnere Ränder, Zielen abbrechen, Musik/Klicks leiser, Performance (max. 2x Pixel), Solo leichter + Welten früher, Arena ab Meister schwerer, Arena-Ruhm-Fix (sql/update-1.24.sql), Rangliste jede Minute |
| 1.23.2 | 24.12.2026 | Team-Nachricht im Postfach: Frohe Weihnachten + 100 Münzen (einmal pro Spieler, bis 6.1.) |
| 1.23.1 | 24.12.2026 | Weihnachtsgruß, „✎ Name bearbeiten“ im Profil, Profilkarte passt auf kleine Handys |
| 1.23 | 24.12.2026 | Liga Unreal ab 2000 Ruhm (animiertes Wappen + Rahmen), Level 1–100 mit XP, Freunde + Postfach (über dem Zahnrad, ohne Chat), letzte 5 Arena-Matches im Profil, Ruhmesweg bis 2000 – braucht sql/update-1.23.sql |
| 1.22.2 | 24.12.2026 | Spielstart überschreibt den Namen nicht mehr (kein „Spieler“, keine Kürzung auf 14 Zeichen), Mutator-Glücksrad ca. 2,4 s, „Rahmen: …“ im Profil entfernt |
| 1.22.1 | 24.12.2026 | Fehler behoben: Ende eines Arena-Matches hat den Solo-Spielstand gelöscht |
| 1.22 | 24.12.2026 | Top-10-Ranglisten (Arena + Solo) im Prunk-Design mit Auf-/Abstiegspfeilen; Bots 2.0 (Spielstile, Ghost-Verläufe, Matches zählen für Bots, zuletzt aktiv, Pausen, echtere Namen); Namen eindeutig, 1× pro Tag ändern, Punkte wandern mit; Rang-Abzeichen nur Arena; Emblem-Punkt ausgeblendet, Arena 25 s Start/Finale, Mutator-Glücksrad, Ball-Designs bis 320 Bälle – braucht sql/update-1.22.sql |
| 1.21.1 | 23.12.2026 | Arena-Top-10 auf der Startseite war im Arena-Modus ausgeblendet – jetzt sichtbar |
| 1.21 | 23.12.2026 | Rang-Abzeichen (Platz 1–3, Top 10/50/100/250, 2000 Ruhm; sql/rang-1.21.sql), Arena-Top-10 auf der Startseite, Profile mit Ruhm aus der Rangliste, Namens-Bug behoben (Feld verschwand nach 1. Buchstaben), Combo kompakter, Bälle schneller ohne Steine, Ruhm-Tabelle je Liga, Info & Regeln aufgeräumt |
| 1.20 | 23.12.2026 | Spielerprofile zum Antippen (Solo-Bestenliste, Arena-Top-5); fester Bot-Stamm in Supabase (sql/bots-1.20.sql) – spielt selbst, lernt, steigt auf, erscheint in Top 5 und als Arena-Gegner |
| 1.19 | 23.12.2026 | Ball-Designs je Welt (Arena zufällig), animierte Rahmen, Siege pro Saison, kleinere Profilkarte, Menü aufgeräumt, Solo-Speicherschutz |
| 1.18.2 | 23.12.2026 | Ton-Fix 2 fürs iPhone (stilles Audio-Element schaltet den Ton auch bei Stummschalter frei), Ton-Status im Menü; Combo kompakt; Musik/Effekte als Knöpfe; Profilrahmen seltener (Frost 150 Spiele, Lava Runde 80, Drache 100 Siege, Krone Diamant, Kosmos Runde 120, Champion nur Meister), Bots fast immer Basic |
| 1.18.1 | 23.12.2026 | Ton-Fix fürs iPhone: Ton wird auch bei touchend/Klick freigeschaltet und nach App-Wechsel (Zustand „interrupted“) wieder fortgesetzt; Steine ohne blauen Schimmer, Menü-Knöpfe kleiner, Ton-Regler im Knopf-Stil |
| 1.18 | 23.12.2026 | Echte Sounds (Higgsfield, leise abgemischt) und Arena-Musik, Regler für Musik und Effekte, Combo-Stufen SUPER/MEGA/MONSTER/ULTRA mit eigenen Schriftzügen, untere Leiste mittig und immer sichtbar, Spielerliste klappt beim Arena-Start nicht mehr auf |
| 1.17 | 23.12.2026 | Neues Startmenü, Gegnersuche, dunkle Arena-Lobby mit Rahmen und Ruhm-Leiste, 6 Profilrahmen zum Freischalten, neue Liga-Wappen, Stein-Designs je Welt (Arena gemischt) mit Rissen, neue Sonderteile, Kanone mittig und ein Stück verschiebbar, Siege statt Serie, mehr Münzen je Liga (Arena-Plätze 1–5, Saison bis 800), leiserer Sound; alle Bilder liegen jetzt im Repo |
| 1.16 | 23.12.2026 | Arena: zweite Map „Frost-Kolosseum“ dazu, pro Match zufällig eine der beiden (gleiche Animation) |
| 1.15 | 23.12.2026 | Neue Solo-Welten (Higgsfield): Winterwald 1–20, Vulkan 21–40, Dschungel 41–60, Unterwasser 61–80, Neon 81–100, Schatzkammer/Thronsaal ab 101 – je Welt 2 Bilder à 10 Runden, jede animiert; neue Arena-Map „Winter-Champions-Arena“ mit Polarlicht, Feuerwerk und Schnee; Combo kleiner, Punktzahl am Arena-Ende ohne Schatten, Arena-Knopf ohne Schwerter |
| 1.14 | 23.12.2026 | Arena immer mit der Winter-Map (ganzjährig); Solo: Welt 1 (Runde 1–10) mit der Winter-Map, andere Welten vorerst unverändert |
| 1.13 | 23.12.2026 | Winter-Maps von Kevin für Arena und Solo (Dezember–Februar) mit Animation: Schnee in zwei Schichten, Polarlicht, flackernde Feuer/Laternen, Funkeln; Kevins Designs: Flammen-Streifen mit Goldschiene, Glaskolben-Kanone, Combo-Anzeige (Zahl live), Pokale für Platz 1–3 auf dem Arena-Podest;  Ruhmesweg in den Reiter „Belohnungen“ (roter Punkt dort), „So bekommst du Ruhm“ ins Fenster „Wie funktioniert die Arena?“; Arena-Reiter deutlich kürzer |
| 1.12 | 23.12.2026 | Flammen neu im Cartoon-Stil (große runde Zungen mit dunklem Rand, gelb-weißer Kern); Shop-Knopf nur noch als runder Einkaufswagen; Ballanzahl weicht den Knöpfen aus; „Wie funktioniert die Arena?“ ganz unten; Zeitanzeige und ↻-Knopf an der Rangliste entfernt (aktualisiert weiter alle 10 s von selbst) |
| 1.11 | 23.12.2026 | Neues Design unten: gemalte, flackernde Flammen über einer Goldschiene, Glaskolben-Kanone auf Goldsockel; Arena-Reiter: Ligen und Saison-Belohnung vor Ruhmesweg, „Letzte Arenen“ entfernt, großer Knopf „Wie funktioniert die Arena?“, Regeln beim ersten Arena-Spiel einmal automatisch |
| 1.10 | 23.12.2026 | Arena-Reiter: Top 5 ganz oben, Info & Regeln hinter „ⓘ Regeln“; Zielen bricht unter der Linie nicht mehr ab (nur weit unten); Solo-Anfang sanfter (bis Runde 15 ca. 20 % leichter, dicke Steine ab 18/35, Obergrenze ×5, mehr +1-Bälle) – Bot-Simulation: Median Runde 31 → 36; Arena-Bronze 15 % leichter; Schneeflocken im Startmenü bis 6. Januar; Ausgeschieden-Banner kleiner; keine echten Spielernamen mehr in der Lobby (Ghost-Läufe bekommen erfundene Namen) |
| 1.09 | 23.12.2026 | Ranglisten: jeder Name nur einmal (doppelte Einträge vom alten Gerät oder der alten Adresse werden zusammengefasst, der beste Wert zählt) |
| 1.08 | 23.12.2026 | Start-Shop im Solo (Extra-Bälle, Schild, Fieber, Start ab Runde 10/20/30) und Wiedereinstieg bis zur eigenen besten Runde (50 + 5 Münzen je Runde, jeder weitere Einstieg am Tag +50 %); beide Shops wechseln stündlich; mehr Vibration, auf dem iPhone über den iOS-18-Trick; Profil mit großen Bildern und Kurzzahlen (13k); Arena-Reiter und Info & Regeln neu gestaltet; Ghost-Gegner: nie der eigene Name, Wechsel zwischen den Matches; Spielstand-Codes BA2 mit Prüfsumme (BA1 nur noch bis 01.02.2027 und mit Grenzen); Datenbank-Schutz in sql/schutz-1.08.sql |
| 1.07 | 23.12.2026 | Krone nur auf Platz 1–3; Leiste zeigt im Wechsel den Spieler hinter dir mit Punkten und Abstand; viele neue Gegnernamen; Reiter „Ranked“ heißt „Arena“; Top 5 nach Ruhm (ab Meister); Ruhm neu verteilt, Minus jetzt auch in Bronze und mehr in Silber; Ranglisten alle 10 s mit Aktualisieren-Knopf und „Stand“; Update-Hinweis zum Antippen, Prüfung jede Minute |
| 1.06 | 23.12.2026 | Neue Arena-Anzeige (Runde, Platz mit Krone, Punkte, Bestwert); neuer Arena-Endbildschirm mit Podest; Banner „… ist ausgeschieden“; neue Liga-Wappen überall (Stufe I/II/III als Abzeichen); Mutator-Bilder; Ligen-Karten mit Saison-Belohnung 20/40/80/150/250; langsamerer Aufstieg (Ruhm je Liga, stärkere Gegner); Saisonwechsel: eine Liga tiefer statt Ruhm halbieren; frühere Saisons im Profil; neues Link-Vorschaubild |
| 1.05 | 23.12.2026 | „Was ist neu?“ und „Feedback“ im Menü als richtige Knöpfe |
| 1.04 | 23.12.2026 | Feineres Zielen; Ghost-Spieler aus echten Arena-Läufen; Ruhm je Liga (Bronze schnell, ab Diamant Grind); Weiterspielen im Solo gegen Münzen; Shop auf 4 Hilfen; Münzen seltener, täglicher Bonus 5–50; Feedback senden; „Was ist neu?“; Beta-Abzeichen; Tutorial zeigt Menü und Shop klarer |
| 1.03 | 23.12.2026 | Neue Versionen laden sich automatisch, ohne neuen Link (Prüfung über version.json) |
| 1.02 | 23.12.2026 | Liga-Wappen im Profil rechts neben dem Namen; Arena-Lobby kürzer (ca. 5 Sekunden, Bereit-Knopf bleibt); Menümusik auf dem iPhone auch bei Stummschalter |
| 1.01 | 23.12.2026 | Arena-Rangliste nur noch für Meister (ab 1500 Ruhm), Top 5; Teilen überarbeitet: Bild teilen mit Link, Bild speichern, Link kopieren; Spiel-Adresse auf der Ergebnis-Karte |
| 1.0 | 23.12.2026 | Start der Online-Version: eigene Adresse, automatisches Cloud-Speichern, Online-Ranglisten für alle Spieler |

Vorgeschichte: Die Versionen 1.0 bis 1.21.2 liefen als claude.ai-Artefakt. Mit dem Umzug auf die eigene Online-Version beginnt die Zählung neu bei 1.0.
