# tape_buddy

## English
Tool for creating mixtapes on cassette or reel-to-reel. It runs in the browser on Mac and PC, with nothing to install: download `tape-buddy.html` and open it.

- Cassette (C60/C90) or reel tape (360–1080 m at 9.5 / 19 / 38 cm/s)
- Drag or paste tracks and Apple Music links, or search the Apple catalogue (internet needed)
- Preview every track (30 seconds) to check it is the right one
- Load a playlist export (.txt) or audio files, or type tracks
- Split onto side A and B: best fit or keep the order
- Tapes are kept automatically; save any tape as a template for new ones
- Print J-card and labels, or a box insert (scale 100 %)
- Languages: German, English, French, Spanish
- Colours: 80s, Windows XP, macOS 15
- Play side A or B in Apple Music via a copied AppleScript (Mac only, tracks must be in your library, not yet tested)

### Mac app
Plays a whole side straight from Apple Music, no library entries or scripts needed. Requires macOS 14+, an Apple Music subscription and Apple's free Command Line Tools. Run `bash mac/build.sh`; it builds and opens `mac/Tape Buddy.app`. Lossless playback could not be verified. The needle meters can show the real level (macOS 14.2+, asks for system audio permission; only the loudness is measured, nothing is stored). Otherwise they are labelled as animation.

## Deutsch
Tool zum Erstellen von Mixtapes auf Kassette oder Tonband. Es läuft im Browser auf Mac und PC ohne Installation: `tape-buddy.html` herunterladen und öffnen.

- Kassette (C60/C90) oder Tonband (360–1080 m bei 9,5 / 19 / 38 cm/s)
- Titel und Apple-Music-Links ziehen oder einfügen, oder im Apple-Katalog suchen (Internet nötig)
- Jeden Titel vorhören (30 Sekunden), um die Version zu prüfen
- Playlist-Export (.txt) oder Audiodateien laden, oder Titel eintippen
- Auf Seite A und B verteilen: optimal füllen oder Reihenfolge behalten
- Tapes werden automatisch gespeichert, jedes lässt sich als Vorlage sichern
- J-Card und Labels bzw. Schachteleinleger drucken (Skalierung 100 %)
- Sprachen: Deutsch, Englisch, Französisch, Spanisch
- Farben: 80er, Windows XP, macOS 15
- Seite A oder B in Apple Music abspielen per kopiertem AppleScript (nur Mac, Titel müssen in der Mediathek sein, noch ungetestet)

### Mac-App
Spielt eine ganze Seite direkt aus Apple Music ab, ohne Mediathek und ohne Skript. Braucht macOS 14+, ein Apple-Music-Abo und Apples kostenlose Command Line Tools. `bash mac/build.sh` baut und öffnet `mac/Tape Buddy.app`. Ob die Wiedergabe lossless ist, ließ sich nicht prüfen. Die Zeiger können den echten Pegel zeigen (ab macOS 14.2, fragt nach dem Systemton; gemessen wird nur die Lautstärke, gespeichert nichts). Sonst sind sie als Animation gekennzeichnet.
