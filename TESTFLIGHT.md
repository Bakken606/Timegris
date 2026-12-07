# Slik får du Timegris på iPhonen via TestFlight

Dette gjøres én gang, etter at Apple har godkjent utviklerkontoen. Alt gjøres i nettleseren, du trenger ikke Mac.

## 1. Registrer app-ID-ene og app-gruppen

På [developer.apple.com/account/resources/identifiers](https://developer.apple.com/account/resources/identifiers/list):

1. **App-gruppe:** trykk **+** → **App Groups** → Description `Timegris`, Identifier `group.com.bakken606.timegris` → **Register**.
2. **Appen:** trykk **+** → **App IDs** → **App**. Description `Timegris`, Bundle ID **Explicit** `com.bakken606.timegris`. Huk av **App Groups** → **Continue** → **Register**.
3. **Widgetene:** samme som over, men Description `Timegris Widgets` og Bundle ID `com.bakken606.timegris.widgets`.
4. Åpne hver av de to app-ID-ene, trykk **Configure** ved App Groups, velg `group.com.bakken606.timegris` og lagre.

## 2. Opprett appen i App Store Connect

1. Gå til [appstoreconnect.apple.com/apps](https://appstoreconnect.apple.com/apps), trykk **+** → **New App**.
2. Platform: **iOS**. Name: `Timegris` (er navnet tatt, bruk f.eks. `Timegris – timebank`). Primary language: **Norwegian Bokmål**.
3. Bundle ID: velg `com.bakken606.timegris`. SKU: `timegris`. User Access: **Full Access**.

## 3. Lag en API-nøkkel

1. I App Store Connect: **Users and Access** → **Integrations** → **App Store Connect API** → **Team Keys**.
2. Trykk **+**. Name: `GitHub`. Access: **Admin** (trengs for at GitHub skal kunne lage signeringssertifikat).
3. Last ned nøkkelen (`AuthKey_XXXXXXXXXX.p8`). **Den kan bare lastes ned én gang.**
4. Noter **Key ID** (står ved nøkkelen) og **Issuer ID** (står øverst på siden).

## 4. Finn Team ID

[developer.apple.com/account](https://developer.apple.com/account) → **Membership details** → **Team ID** (10 tegn).

## 5. Legg inn hemmelighetene i GitHub

Gå til repoet → **Settings** → **Secrets and variables** → **Actions** → **New repository secret**, og legg inn fire hemmeligheter:

| Navn | Verdi |
|---|---|
| `APPLE_TEAM_ID` | Team ID fra steg 4 |
| `ASC_KEY_ID` | Key ID fra steg 3 |
| `ASC_ISSUER_ID` | Issuer ID fra steg 3 |
| `ASC_KEY_P8` | Hele innholdet i `.p8`-filen, inkludert `-----BEGIN PRIVATE KEY-----` og `-----END PRIVATE KEY-----` |

Åpne `.p8`-filen i Notisblokk (eller TextEdit) for å kopiere innholdet.

## 6. Bygg og last opp

1. Repoet → **Actions** → **TestFlight** → **Run workflow**.
2. Etter ca. 15 minutter er bygget lastet opp. Apple bruker så 5–15 minutter på å behandle det.
3. I App Store Connect → appen → **TestFlight** → **Internal Testing**: lag en gruppe og legg til deg selv. Du får en e-post med invitasjon.
4. Åpne invitasjonen på iPhonen, og installer Timegris fra TestFlight-appen.

Nye versjoner: kjør **TestFlight**-jobben igjen. TestFlight-appen varsler når en ny versjon er klar.
