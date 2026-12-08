# LeliCloud-app (fase 2)

De telefoon-app voor LeliCloud, voor Android en iPhone, gemaakt met Flutter.

- **Automatische back-up** van je foto's en video's naar je eigen LeliCloud-server
- Bij de eerste start kies je wat er geback-upt wordt: **hele camerarol**, **alleen gekozen albums** of **niets**, en of dat **alleen via wifi** mag of **ook via mobiele data**. Video's aan of uit. Alles is later te wijzigen onder *Back-up → Instellingen wijzigen*
- **Foto's**: je tijdlijn per dag, favorieten, schermvullend bekijken met vegen en inzoomen, video's afspelen, details (datum, plaats, camera)
- **Albums**: je eigen albums en wat met jou gedeeld is, foto's toevoegen, en **delen** met andere gebruikers of via een link (die deel je meteen via WhatsApp, mail, enz.)
- **Account**: opslaggebruik en limiet, uitloggen
- Inloggen met tweestapsverificatie (code of herstelcode) wordt ondersteund

De server hoeft niet aangepast te worden: de app gebruikt dezelfde API als de website (vanaf LeliCloud 0.5.0).

---

## Hoe de back-up werkt

| | Android | iPhone |
|---|---|---|
| Als je de app opent | meteen | meteen |
| Op de achtergrond | ongeveer elk half uur (bij wifi, als je dat gekozen hebt, en niet bij een bijna lege batterij) | nee, alleen als de app open is |

Een zelf geïnstalleerde app (via SideStore, zonder betaald Apple-account) mag op iPhone vrijwel niets op de achtergrond doen. Open LeliCloud af en toe, dan worden nieuwe foto's meteen bewaard. Bij veel foto's kun je de app het beste even open laten staan.

- De app onthoudt welke foto's al geüpload zijn. Ook als dat verloren gaat (bijvoorbeeld na opnieuw installeren), komen er geen dubbele foto's: de server herkent ze.
- Op Android vraagt de app ook toegang tot de **locatie in je foto's**. Zonder die toestemming haalt Android de GPS-gegevens uit de foto en werkt het filter op plaats niet.
- Is je opslag in LeliCloud vol, dan stopt de back-up en zie je dat onder *Back-up*.

---

## Bouwen met GitHub Actions

De app wordt niet op je pc gebouwd maar door GitHub, net als bij Jachtseizoen.

### 1. Repository maken
Maak op GitHub een nieuwe **private** repository, bijvoorbeeld `LeliCloud-app`, en zet de inhoud van deze map erin: `lib/`, `assets/`, `ci/`, `.github/`, `pubspec.yaml`, `analysis_options.yaml`, `.gitignore` en deze README.

> **Let op:** de map `.github` is verborgen en gaat bij slepen in de browser vaak niet mee. Maak dat bestand dan in GitHub zelf aan: **Add file → Create new file**, typ als naam `.github/workflows/build.yml` en plak de inhoud erin.

De mappen `android/` en `ios/` staan er bewust niet in. GitHub maakt die bij elke build zelf aan (`flutter create`), en `ci/patch_platforms.py` zet de juiste rechten, naam en instellingen erin.

### 2. Vaste ondertekensleutel voor Android
Zonder vaste sleutel krijgt elke build een andere handtekening. Dan kun je een update niet over de oude app heen installeren, en raak je bij elke update je instellingen kwijt. Dit hoef je maar één keer te doen.

In PowerShell op je pc (Java moet geïnstalleerd zijn):

```powershell
keytool -genkeypair -v -keystore debug.keystore -storepass android -alias androiddebugkey -keypass android -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=LeliCloud,O=Lelibyte,C=NL"
[Convert]::ToBase64String([IO.File]::ReadAllBytes("$PWD\debug.keystore")) | Set-Content -NoNewline sleutel.txt
notepad sleutel.txt
```

Ga in GitHub naar **Settings → Secrets and variables → Actions → New repository secret**. Gebruik als naam `DEBUG_KEYSTORE_BASE64` en plak de **hele** inhoud van `sleutel.txt` als waarde. Kopieer uit het bestand, niet uit het PowerShell-venster: dat knipt lange regels af. Bewaar `debug.keystore` goed.

### 3. Bouwen
Elke push naar `main` start een build. Je kunt ook handmatig starten via **Actions → LeliCloud-app bouwen → Run workflow**. Na ongeveer 10 minuten staan onderaan de run twee downloads:

- **LeliCloud-android**: een zip met `LeliCloud.apk`
- **LeliCloud-ios**: een zip met `LeliCloud.ipa`

Mislukt een build? Open de rode stap, kopieer de laatste 30 regels van de foutmelding en plak die in de chat.

---

## Installeren

**Android:** pak de zip uit en open `LeliCloud.apk` op je telefoon. Sta *installeren uit onbekende bronnen* toe voor je browser of bestandsbeheer.

**iPhone:** zet `LeliCloud.ipa` op je telefoon en open hem met **SideStore** (net als Jachtseizoen). Vernieuw de app elke 7 dagen in SideStore; dat gaat meestal automatisch.

**Eerste start**
1. Vul het serveradres in (`https://cloud.lelibyte.nl`), je gebruikersnaam en wachtwoord, en zo nodig de code uit je authenticator-app.
2. Kies wat je wilt back-uppen en wanneer.
3. Geef toegang tot je foto's (op Android: *Alles toestaan*, zodat de hele camerarol meegaat).

---

## De code

| Bestand | Wat het doet |
|---|---|
| `lib/main.dart` | start, inlogcontrole, de vijf tabbladen, back-up starten als de app opent |
| `lib/api.dart` | alle verzoeken naar de LeliCloud-server |
| `lib/settings.dart` | instellingen (serveradres, back-upkeuzes) en de inlogsleutel (versleuteld opgeslagen) |
| `lib/backup.dart` | de back-up: foto's zoeken, wifi controleren, uploaden, achtergrondtaak op Android |
| `lib/screens/` | de schermen: opstartscherm (`splash_screen.dart`), inloggen, back-up instellen, foto's, viewer, albums en delen, personen, bestanden, back-up, account |
| `lib/widgets/` | het logo en de previews |
| `ci/patch_platforms.py` | Android-/iOS-instellingen (rechten, naam, versies) |
| `.github/workflows/build.yml` | het bouwen bij GitHub |

De Flutter-versie staat vast op 3.24.5 in de workflow, zodat de build niet ineens anders wordt als Flutter een nieuwe versie uitbrengt.
