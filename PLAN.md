# Timegris – plan

iPhone-app for stempling inn/ut og en timebank som viser pluss/minus mot normen. Kun timer, ikke penger.

## 1. Regler

### Beregning per dag

```
tilstede   = sum av alle perioder (inn → ut) den dagen
arbeidstid = tilstede − lunsj − frokost
```

- **Lunsj:** 30 min som standard, kan justeres per dag i etterkant. Trekkes én gang per dag, og kun når tilstede er over 5 t (gjelder alle dager, også helg).
- **Frokost:** 15 min. Global innstilling «trekk alltid frokost» + bryter per dag som overstyrer.

### Timebank-bidrag (hverdag)

| Arbeidstid | Bidrag |
|---|---|
| over 8,0 t | + (arbeidstid − 8,0) |
| 7,5–8,0 t | 0 |
| under 7,5 t | − (7,5 − arbeidstid) |

Eksempler: 07:00–16:00 → +0,5 t · 07:00–15:30 → 0 · 07:00–14:30 → −0,5 t

### Andre dager

- **Dag uten stempling:** 0 (ferie, sykdom osv. avtales med leder og føres ikke).
- **Helg:** kun manuell stempling, all arbeidstid er rent pluss.
- **Avspasering:** aktivt valg, trekker et valgt antall timer fra banken (typisk 7,5 t for en hel dag). Går du tidlig, gir stemplingen allerede minus, så da skal du *ikke* føre avspasering i tillegg.
- **Manuell justering av saldo:** antall timer (+/−) og en påkrevd beskrivelse. Startsaldoen legges inn slik.

### Logg

Alt som endrer banken eller en stempling logges med tidspunkt, gammel/ny verdi og ev. beskrivelse: stemplinger (manuell/geofence/snarvei), redigeringer, lunsj/frokost-endringer, avspasering, justeringer.

## 2. Funksjoner

### Stempling
- Stor knapp inn/ut på hovedskjermen.
- Flere perioder per dag er lov (går du ut og kommer tilbake).
- Alle perioder kan redigeres, slettes eller legges til i etterkant.

### Geolokasjon
- Arbeidssted settes i appen (kart + radius, f.eks. 150 m). Lagres kun på telefonen/iCloud, aldri i koden.
- **Tidsvindu for automatikk:** eget vindu for inn (f.eks. 05:00–10:00) og ut (f.eks. 13:00–20:00), kun hverdager. Utenfor vinduene skjer ingenting.
- **Utstempling med 10 min margin:** ved utgang registreres ut-tiden med en gang som tidspunktet du forlot området. Kommer du tilbake innen 10 min, slås periodene sammen som om du aldri gikk.
- Varsel ved automatisk stempling med «Angre»-knapp (varselet for ut sendes først etter 10 min, og avbrytes hvis du kommer tilbake).

### Varsler
- Påminnelse hvis du fortsatt er innstemplet etter valgt klokkeslett (f.eks. 18:00).

### Snarveier og Siri
- Handlingene «Stemple inn», «Stemple ut» og «Hva er saldoen?» i Snarveier-appen. Reserveløsning hvis geofence svikter, og gir mulighet for egne automasjoner.

### Visning
- **Hovedskjerm:** status (inne/ute, siden kl.), dagens arbeidstid så langt, når du når 7,5 t og 8 t, timebank-saldo.
- **Historikk:** uke- og månedsvisning med bidrag per dag.
- **Logg:** alle endringer.
- **Innstillinger:** arbeidssted, tidsvinduer, frokost, påminnelse, eksport.

## 3. Teknisk

| Del | Valg |
|---|---|
| Språk / UI | Swift + SwiftUI |
| Minste iOS | 26 (testes på iPhone 17 Pro, iOS 27) |
| Lagring | SwiftData, lokalt på telefonen |
| Synk / backup | iCloud via CloudKit (privat database, gratis) + eksport til JSON-fil |
| Geofence | Core Location `CLMonitor` – iOS vekker appen ved inn/ut også når den er lukket |
| Varsler | Lokale varsler (`UserNotifications`) |
| Snarveier | App Intents |
| Widget / låseskjerm | WidgetKit + Live Activity (fase 3) |
| Prosjektfil | XcodeGen (`project.yml`), så prosjektet kan styres uten Xcode |
| Bygg | GitHub Actions (macOS) → TestFlight |

### Arkitektur

```
TimegrisCore/   Swift-pakke: regler og beregning, ingen UI. Enhetstestes automatisk.
Timegris/       Appen: SwiftUI-skjermer, SwiftData-modeller, geofence, varsler, App Intents.
.github/        Bygg og opplasting til TestFlight.
```

Regnelogikken holdes adskilt slik at den kan testes grundig uten iPhone, og alle reglene over blir testtilfeller.

### Datamodell (foreløpig)

- **Periode:** start, slutt (tom = pågår), kilde (manuell / geofence / snarvei)
- **Dagsjustering:** dato, lunsjminutter, frokost på/av (overstyrer standard)
- **Bankpost:** dato, timer (+/−), type (avspasering / justering), beskrivelse
- **Loggpost:** tidspunkt, hva, gammel verdi, ny verdi, beskrivelse
- **Innstillinger:** arbeidssted, radius, tidsvinduer, frokost-standard, påminnelse

Saldo regnes alltid ut fra periodene + bankposter, i stedet for å lagres som et tall. Da blir den riktig også når noe redigeres bakover i tid.

Modellene lages CloudKit-kompatible fra start (valgfrie felter/standardverdier, ingen unike felter).

## 4. Bygg og distribusjon

1. Koden pushes til GitHub.
2. GitHub Actions kjører testene for regnelogikken, bygger appen og laster den opp til TestFlight.
3. Du oppdaterer appen i TestFlight på iPhonen.

Krever: Apple Developer Program (99 USD/år) og en App Store Connect API-nøkkel lagt inn som hemmeligheter i GitHub-repoet.

## 5. Faser

| Fase | Innhold |
|---|---|
| 0. Oppsett | Repo, utviklerkonto, API-nøkkel, bygg-pipeline. Mål: en tom «Timegris» på telefonen via TestFlight. |
| 1. Kjerne | Manuell stempling, beregning, timebank, lunsj/frokost, avspasering, justering, historikk, logg, iCloud-synk. |
| 2. Geofence | Arbeidssted, tidsvinduer, auto inn/ut med margin, varsler med angre, påminnelse. |
| 3. Ekstra | Snarveier/Siri, widget, Live Activity, eksport/import, app-ikon. |
| 4. App Store | Hvis ønskelig: personvernerklæring, skjermbilder, innsending. |

## 6. Avklart

- Lunsj trekkes kun når tilstede er over 5 t, uansett ukedag.
- Testenhet: iPhone 17 Pro, iOS 27.2.1.

## 7. Gjøremål

- [x] Opplasting til TestFlight via GitHub Actions (signering + API-nøkkel). Oppskrift i TESTFLIGHT.md
- [x] Nye skjermbilder: «Glemt å stemple ut», Data-seksjonen, logg for automatisk stempling, regler og notat
- [ ] (Bruker) Fullføre TESTFLIGHT.md når utviklerkontoen er godkjent
- [ ] (Bruker) Finne nåværende saldo i timebanken på jobb, legges inn som startsaldo
