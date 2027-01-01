# Tape Buddy

Plan, fill and record mixtapes on cassette or reel-to-reel, then print the J-card.

*[Deutsche Anleitung weiter unten](#deutsch)*

![Tape Buddy recording side A](docs/deck-en.png)

## English

### What it does
- Splits your tracks across side A and B: best fit, or in your own order by dragging
- Cassette (C60/C90) or reel tape (360–1080 m at 9.5 / 19 / 38 cm/s)
- Plays a whole side with a countdown and real gaps, so you only press record on your deck
- Searches the Apple catalogue and previews tracks, or uses your own audio files
- Prints J-card and labels, or a box insert for reels
- Keeps your tapes automatically and saves templates
- German, English, French, Spanish

| | Mac app | Browser (Mac, PC) |
|---|---|---|
| Plan, preview, print | yes | yes |
| Play your own audio files | yes | yes |
| Play Apple Music | yes, with your own subscription | no (Mac: via AppleScript) |

### Mac app
Needs macOS 14 or later and Apple's free Command Line Tools (the script offers to install them).

1. Click **Code → Download ZIP** above and unpack it.
2. Open Terminal, type `bash ` with a space, drag `mac/build.sh` into the window and press Enter.
3. The app opens. Move `mac/Tape Buddy.app` to your Applications folder if you like.

The app is built on your own Mac, there is no ready-made download.

### Browser
Download `tape-buddy.html` and open it. Nothing to install.

### Recording
1. Add tracks and click **Best fit**.
2. Click **Record side A** and press record on your deck during the countdown.
3. Turn the tape when the side is finished, then record side B.

Turn on Do Not Disturb first, otherwise notification sounds end up on the tape. Print at 100 % scale.

### Good to know
- The needles are an animation by default. In the Mac app, Settings can switch on real level metering (macOS 14.2+). It measures loudness only and stores nothing. Check whether the terms of your music service allow this.
- For Apple Music, lossless playback could not be verified.

### Please use it fairly
For private, non-commercial use only. Tape Buddy saves no music and bypasses no copy protection. You need your own Apple Music subscription to play Apple Music. Whether private recording is allowed depends on the law in your country and on the terms of your music service, so please check both. Do not sell or publish recordings.

Tape Buddy is an independent hobby project. It is not affiliated with or endorsed by Apple or Microsoft. Apple Music, iTunes and macOS are trademarks of Apple Inc., Windows is a trademark of Microsoft. Previews are provided courtesy of iTunes.

![Printed J-card and labels](docs/jcard.png)

---

## Deutsch

Mixtapes für Kassette oder Tonband planen, füllen und aufnehmen, dazu die J-Card drucken.

![Tape Buddy im Tonbandmodus](docs/tonband-de.png)

### Was es kann
- Verteilt Titel auf Seite A und B: optimal gefüllt oder per Ziehen in deiner Reihenfolge
- Kassette (C60/C90) oder Tonband (360–1080 m bei 9,5 / 19 / 38 cm/s)
- Spielt eine ganze Seite mit Countdown und echten Pausen ab, du drückst nur am Deck auf Aufnahme
- Sucht im Apple-Katalog und spielt Hörproben, oder nutzt eigene Audiodateien
- Druckt J-Card und Labels oder einen Schachteleinleger für Tonbänder
- Speichert Tapes automatisch und legt Vorlagen an
- Deutsch, Englisch, Französisch, Spanisch

| | Mac-App | Browser (Mac, PC) |
|---|---|---|
| Planen, vorhören, drucken | ja | ja |
| Eigene Audiodateien abspielen | ja | ja |
| Apple Music abspielen | ja, mit eigenem Abo | nein (Mac: per AppleScript) |

### Mac-App
Braucht macOS 14 oder neuer und Apples kostenlose Command Line Tools (das Skript bietet die Installation an).

1. Oben auf **Code → Download ZIP** klicken und entpacken.
2. Terminal öffnen, `bash ` mit Leerzeichen eintippen, `mac/build.sh` ins Fenster ziehen und Enter drücken.
3. Die App öffnet sich. `mac/Tape Buddy.app` kannst du in den Ordner „Programme“ ziehen.

Die App wird auf deinem eigenen Mac gebaut, einen fertigen Download gibt es nicht.

### Browser
`tape-buddy.html` herunterladen und öffnen. Keine Installation nötig.

### Aufnehmen
1. Titel hinzufügen und **Optimal füllen** anklicken.
2. **Seite A aufnehmen** anklicken und während des Countdowns am Deck auf Aufnahme drücken.
3. Ist die Seite fertig, Band umdrehen und Seite B aufnehmen.

Vorher „Nicht stören“ einschalten, sonst landen Mitteilungstöne auf dem Band. Mit Skalierung 100 % drucken.

### Gut zu wissen
- Die Zeiger sind standardmäßig nur Animation. In der Mac-App lässt sich unter „Einstellungen“ der echte Pegel einschalten (ab macOS 14.2). Gemessen wird nur die Lautstärke, gespeichert wird nichts. Bitte prüfe, ob die Bedingungen deines Musikdienstes das erlauben.
- Ob Apple Music dabei lossless läuft, ließ sich nicht prüfen.

### Bitte fair nutzen
Nur für private, nicht kommerzielle Zwecke. Tape Buddy speichert keine Musik und umgeht keinen Kopierschutz. Für Apple Music brauchst du ein eigenes Abo. Ob private Aufnahmen erlaubt sind, hängt vom Recht in deinem Land und von den Bedingungen deines Musikdienstes ab, bitte prüfe beides. Aufnahmen nicht verkaufen oder veröffentlichen.

Tape Buddy ist ein unabhängiges Hobbyprojekt und steht in keiner Verbindung zu Apple oder Microsoft. Apple Music, iTunes und macOS sind Marken von Apple Inc., Windows ist eine Marke von Microsoft. Hörproben werden von iTunes bereitgestellt.

---

License / Lizenz: [MIT](LICENSE)
