# Changelog LeliCloud-app

## 0.3.1 (2026-12-08)
- **Opstartscherm**: bij het openen van de app ploppen de bollen van het logo op, vliegt de byte omhoog en schuift "lelicloud" erin, met drijvende stippen op de achtergrond (zelfde animatie als op de website)
- Na het inloggen: "Welkom terug, <naam>" wordt letter voor letter ontcijferd
- Het scherm blijft kort staan en gaat dan vloeiend over in de app; staat *minder beweging* aan op je telefoon, dan is het een rustig, kort scherm
- Het systeem-opstartscherm van Android en iOS is nu navy in plaats van wit, zodat er geen witte flits meer is

## 0.3.0 (2026-12-07)
Fase 5: Bestanden. Werkt met LeliCloud-server 0.8.0 of nieuwer.
- Nieuw tabblad **Bestanden**: bladeren door je mappen en door mappen die met je gedeeld zijn
- Uploaden vanaf je telefoon (meerdere bestanden tegelijk) en nieuwe mappen maken
- Tik op een bestand: foto's bekijk je in de app, al het andere open je met een andere app of deel je via het deelmenu
- Naam wijzigen en verwijderen (terugzetten kan via de website)
- **Back-up** staat nu onder **Account** (de onderbalk had anders zes tabbladen)
- Nieuw pakket: `file_picker` (bestanden kiezen op je telefoon)

## 0.2.0 (2026-12-07)
Fase 4: personen. Werkt met LeliCloud-server 0.7.0 of nieuwer.
- Nieuw tabblad **Personen**: iedereen die de server op je foto's heeft herkend, eerst met naam, daarna "nog geen naam"
- Persoon openen: al zijn of haar foto's, naam geven of wijzigen, samenvoegen met een andere persoon, verbergen
- Viewer: in het infovenster (i) zie je wie er op de foto staat. Tik op een gezicht om een naam te geven, te corrigeren of te negeren
- Staat gezichtsherkenning uit, dan kun je het aanzetten vanuit het tabblad Personen

## 0.1.2 (2026-12-07)
- Build: iPhone-build draait nu op `macos-15` met Xcode 16 (GitHub ondersteunt `macos-14` niet meer).

## 0.1.1 – 7 december 2026
- Nieuw LeliCloud-logo (wolk in lagen met het woordmerk "lelicloud") op het inlogscherm en onder Account
- Nieuw app-icoon: het beeldmerk op navy, ook als adaptief icoon op Android
- Accentkleur aangepast naar het byte-cyaan uit het logo (#06B6D4)

## 0.1.0 – 6 december 2026
Eerste versie (fase 2).

- Inloggen met serveradres, gebruikersnaam en wachtwoord, ook met tweestapsverificatie (code of herstelcode)
- Bij de eerste start kiezen: hele camerarol, alleen gekozen albums of geen back-up; alleen via wifi of ook mobiele data; video's aan/uit. Later te wijzigen onder Back-up
- Automatische back-up bij het openen van de app, en op Android ook ongeveer elk half uur op de achtergrond
- Back-upscherm met voortgang, "x van y staan in LeliCloud", Nu back-uppen en Stoppen
- Foto's: tijdlijn per dag, favorieten, selecteren (lang indrukken), aan album toevoegen, naar de prullenbak
- Viewer: vegen, inzoomen, video's afspelen, details, favoriet, verwijderen
- Albums: mijn albums en gedeeld met mij, nieuw album, foto's toevoegen, uit album halen, naam wijzigen, verwijderen of verlaten
- Delen: met gebruikers (mag bekijken / mag toevoegen) en via links, die je meteen via het deelmenu van je telefoon verstuurt
- Account: opslaggebruik met limiet, status van tweestapsverificatie, uitloggen
- Bouwen met GitHub Actions: Android-APK met vaste sleutel en IPA voor SideStore
