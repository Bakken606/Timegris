# Slik får du Timegris på iPhonen via TestFlight

Gjøres én gang. Bruk en PC eller Mac med nettleser. Mange av sidene fungerer dårlig på mobil.

Apple endrer av og til navn på knapper. Ser noe litt annerledes ut, se etter det som ligner mest.

---

## Steg 1A: Registrer app-gruppen

> **Hvorfor:** App-gruppen er en felles mappe som appen og widgetene deler. Appen skriver saldoen dit, og widgetene leser den. Uten den ser widgetene ingenting.

1. Gå til **developer.apple.com/account** og logg inn.
2. Under **Certificates, IDs & Profiles**, klikk **Identifiers**.
3. Klikk den blå **+**-knappen ved siden av overskriften **Identifiers**.
4. Velg **App Groups** i listen. Klikk **Continue** (øverst til høyre).
5. Fyll ut:
   - **Description:** `Timegris`
   - **Identifier:** `group.com.bakken606.timegris`
     (Står det allerede `group.` foran feltet, skriv bare `com.bakken606.timegris`.)
6. Klikk **Continue**.
7. Sjekk at alt stemmer. Klikk **Register**.

## Steg 1B: Registrer app-ID for appen

> **Hvorfor:** Bundle ID er appens unike ID hos Apple. Signering, tillatelser og TestFlight knyttes til den, og den må stemme nøyaktig med koden.

1. Du er tilbake på **Identifiers**. Klikk den blå **+**-knappen igjen.
2. Velg **App IDs**. Klikk **Continue**.
3. Velg **App** (ikke App Clip). Klikk **Continue**.
4. Fyll ut:
   - **Description:** `Timegris`
   - **Bundle ID:** velg **Explicit**, og skriv `com.bakken606.timegris`
5. Rull ned til listen **Capabilities**. Huk av **App Groups**. Ikke huk av noe annet.
6. Klikk **Continue** (øverst til høyre).
7. Sjekk at alt stemmer. Klikk **Register**.

## Steg 1C: Registrer app-ID for widgetene

> **Hvorfor:** Widgetene er en egen liten app inne i Timegris, og trenger sin egen ID.

1. Du er tilbake på **Identifiers**. Klikk den blå **+**-knappen igjen.
2. Velg **App IDs**. Klikk **Continue**.
3. Velg **App**. Klikk **Continue**.
4. Fyll ut:
   - **Description:** `Timegris Widgets`
   - **Bundle ID:** velg **Explicit**, og skriv `com.bakken606.timegris.widgets`
5. Rull ned til **Capabilities**. Huk av **App Groups**. Ikke huk av noe annet.
6. Klikk **Continue**.
7. Sjekk at alt stemmer. Klikk **Register**.

## Steg 1D: Koble appen til app-gruppen

> **Hvorfor:** Å huke av App Groups sier bare at appen *kan* bruke en gruppe. Her velger du *hvilken*.

1. På **Identifiers**, klikk raden **Timegris** (`com.bakken606.timegris`).
2. Rull ned til **App Groups** i listen over Capabilities. Klikk **Configure** (eller **Edit**) til høyre på raden.
3. Huk av `group.com.bakken606.timegris`. Klikk **Continue** (eller **Save**).
4. Klikk **Save** øverst til høyre.
5. Får du spørsmålet **Modify App Capabilities**, klikk **Confirm**.

## Steg 1E: Koble widgetene til app-gruppen

1. Klikk **Identifiers** i menyen til venstre for å komme tilbake til listen.
2. Klikk raden **Timegris Widgets** (`com.bakken606.timegris.widgets`).
3. Rull ned til **App Groups**. Klikk **Configure** (eller **Edit**).
4. Huk av `group.com.bakken606.timegris`. Klikk **Continue** (eller **Save**).
5. Klikk **Save** øverst til høyre.
6. Får du spørsmålet **Modify App Capabilities**, klikk **Confirm**.

---

## Steg 2: Opprett appen i App Store Connect

> **Hvorfor:** En opplasting må ha en «app» å havne i. Ingenting blir publisert. Appen er privat til du selv sender den til gjennomgang.

1. Gå til **appstoreconnect.apple.com** og logg inn.
2. Klikk **Apps**.
3. Klikk den blå **+**-knappen øverst til venstre. Velg **New App**.
4. Fyll ut:
   - **Platforms:** huk av **iOS**
   - **Name:** `Timegris`
     (Er navnet tatt, skriv `Timegris – timebank`. Navnet under ikonet på telefonen blir uansett «Timegris».)
   - **Primary Language:** **Norwegian Bokmål**
   - **Bundle ID:** velg `Timegris - com.bakken606.timegris` i nedtrekkslisten
   - **SKU:** `timegris` (en intern referanse, vises ingen steder)
   - **User Access:** **Full Access**
5. Klikk **Create**.

---

## Steg 3: Lag en API-nøkkel

> **Hvorfor:** GitHub-Macen må logge inn på Apple-kontoen din for å signere og laste opp. Den kan ikke bruke passord og tofaktorkode, så den bruker denne nøkkelen. **Behandle den som et passord.** Ikke send den på e-post eller i chat.

1. I App Store Connect, klikk **Users and Access**.
2. Klikk fanen **Integrations** øverst.
3. I menyen til venstre, klikk **App Store Connect API**.
4. Klikk fanen **Team Keys**.
5. Første gang: klikk **Request Access**, godta vilkårene og klikk **Submit**. Tilgangen gis vanligvis med en gang. Last siden på nytt.
6. Klikk **Generate API Key** (eller den blå **+**-knappen).
7. Fyll ut:
   - **Name:** `GitHub`
   - **Access:** **Admin**
     (Admin trengs for at GitHub skal kunne lage signeringssertifikatet. Med lavere tilgang feiler signeringen.)
8. Klikk **Generate**.
9. Klikk **Download** (eller **Download API Key**) på raden for nøkkelen. Bekreft med **Download**.
   Du får filen `AuthKey_XXXXXXXXXX.p8`. **Den kan bare lastes ned én gang.** Mister du den, lager du en ny nøkkel.
10. Noter disse to verdiene:
    - **Key ID:** står i kolonnen **Key ID** på raden (10 tegn)
    - **Issuer ID:** står øverst på siden, over tabellen. Klikk **Copy** ved siden av.

---

## Steg 4: Finn Team ID

> **Hvorfor:** Team ID sier hvilken utviklerkonto appen skal signeres med.

1. Gå til **developer.apple.com/account**.
2. Rull ned til **Membership details**.
3. Kopier **Team ID** (10 tegn).

---

## Steg 5: Legg inn hemmelighetene i GitHub

> **Hvorfor:** Hemmeligheter krypteres. Etter at de er lagret, kan ingen lese dem, verken du, jeg eller andre. Bare byggejobben får dem mens den kjører. Det er trygt selv om repoet er offentlig.

1. Gå til **github.com/Bakken606/Timegris**.
2. Klikk fanen **Settings** (tannhjul, helt til høyre i raden med faner).
3. I menyen til venstre, klikk **Secrets and variables**, deretter **Actions**.
4. Klikk den grønne knappen **New repository secret**.
5. Fyll inn **Name** og **Secret** som under, og klikk **Add secret**.
6. Gjenta punkt 4–5 til alle fire er lagt inn:

| Name (nøyaktig slik) | Secret |
|---|---|
| `APPLE_TEAM_ID` | Team ID fra steg 4 |
| `ASC_KEY_ID` | Key ID fra steg 3 |
| `ASC_ISSUER_ID` | Issuer ID fra steg 3 |
| `ASC_KEY_P8` | Hele innholdet i `.p8`-filen |

**Slik kopierer du `.p8`-filen:** Høyreklikk filen → **Åpne med** → **Notisblokk** (Windows) eller **TextEdit** (Mac). Marker alt med **Ctrl+A** / **Cmd+A**, kopier og lim inn i Secret-feltet. Ta med linjene `-----BEGIN PRIVATE KEY-----` og `-----END PRIVATE KEY-----`.

Til slutt skal du se fire hemmeligheter i listen. Verdiene vises ikke, og det er riktig.

---

## Steg 6: Start opplastingen

> **Hvorfor:** GitHub-Macen bygger appen, signerer den (Apples garanti for at den kommer fra deg) og laster den opp. Første gang lager Apple automatisk sertifikat og profil.

Si fra til Claude, eller gjør det selv:

1. Gå til **github.com/Bakken606/Timegris**.
2. Klikk fanen **Actions**.
3. I menyen til venstre, klikk **TestFlight**.
4. Klikk knappen **Run workflow** til høyre (over listen).
5. La **Branch: main** stå. Klikk den grønne **Run workflow**.
6. Vent 15–25 minutter. En grønn hake betyr at det gikk bra, et rødt kryss betyr at noe feilet. Si fra til Claude ved rødt kryss.
7. Apple behandler bygget i 5–15 minutter til.

---

## Steg 7: Legg deg til som tester

> **Hvorfor:** Interne testere (folk på din egen utviklerkonto) får nye bygg med en gang, uten gjennomgang hos Apple.

1. I App Store Connect, klikk **Apps** → **Timegris**.
2. Klikk fanen **TestFlight** øverst.
3. I menyen til venstre, ved **Internal Testing**, klikk **+**.
4. **Group Name:** `Meg`. Huk av **Enable automatic distribution**, så får du hvert nye bygg automatisk.
5. Klikk **Create**.
6. I gruppen, ved **Testers**, klikk **+** (eller **Add Testers**).
7. Huk av deg selv. Klikk **Add**.
8. Står bygget med status **Ready to Submit** eller **Missing Compliance**, klikk det. Svar **None of the algorithms mentioned above** på krypteringsspørsmålet og lagre. (Dette skal normalt ikke dukke opp, fordi svaret allerede står i koden.)

---

## Steg 8: Installer på iPhonen

1. Installer **TestFlight** fra App Store, hvis du ikke har gjort det.
2. Åpne e-posten **«You're invited to test Timegris»** på iPhonen. Trykk **View in TestFlight**.
3. Trykk **Accept**, deretter **Install**.
4. Åpne Timegris.

**Første gang i appen:**
1. Trykk **Tillat** på spørsmålet om varsler.
2. Stå på jobb. Gå til **Innstillinger** → **Bruk der jeg står nå** → **Tillat mens appen er i bruk**.
3. Slå på **Stemple automatisk**. Trykk **Gi posisjonstilgang «Alltid»**, og velg **Endre til Alltid** når iOS spør.
4. Gå til **Timebank** → **Juster saldo** → **Legg til**. Skriv inn saldoen fra jobb, og skriv «Startsaldo» i begrunnelsen.

Hvert bygg virker i 90 dager. Nye versjoner kommer automatisk i TestFlight, og dataene dine blir liggende.
