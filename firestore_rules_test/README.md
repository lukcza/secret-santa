# Testy reguł Firestore (emulator)

    cd firestore_rules_test && npm install && cd ..
    npx firebase-tools emulators:exec --config firestore_rules_test/firebase.emulator.json \
      --only firestore --project qa-secret-santa "cd firestore_rules_test && npm test"

Dane wyłącznie testowe (emulator, projekt `qa-secret-santa`). Główny `firebase.json` nie wskazuje reguł
ani emulatorów - nic nie wdrażamy; `firebase.emulator.json` służy tylko do testów.

## Model zaproszeń (Firestore-only, bez Cloud Functions)

`firestore.rules` zawiera KOMPLETNY zestaw: `/users` (bez zmian: create/read/update tylko własny uid,
brak delete i podkolekcji), `/groups` (read/create dla zalogowanych, update/delete autor) oraz:

- `/invites/{kod}` - losowy kod (12 znaków, `Random.secure`), `get` dla zalogowanych, **brak `list`**.
  Tworzy tylko autor grupy, dokument nie może być nadpisany (kolizja = odmowa), usuwa autor.
- `/groups/{id}/secrets/invite` - aktualny kod, czytelny wyłącznie dla autora. Kod NIE leży już
  w dokumencie grupy (czytelnym dla każdego zalogowanego).
- `/groups/{id}/joins/{uid}` - dowód zaproszenia zapisywany przez dołączającego w tym samym batchu co
  update grupy; kod musi być **aktualny w sekrecie grupy** (stare, nieusunięte zaproszenie nie działa).
- Dołączenie (batch): dopisanie wyłącznie siebie (`participantsUIDs` + `participants[uid]='confirmed'`)
  albo zmiana własnego statusu `invited -> confirmed`; tylko gdy `matches` jest puste (po losowaniu nie).
- Tworzenie grupy to jeden atomowy batch (grupa + zaproszenie + sekret); kolizja kodu odrzuca cały batch,
  aplikacja ponawia go z nowym kodem i tym samym id grupy. Rotacja kodu to jedna transakcja
  (nowe zaproszenie + nowy sekret + usunięcie starego + usunięcie legacy pola `inviteCode`).

## Ograniczenia i blokady wdrożenia

- **Kolejność wdrożenia: najpierw reguły, potem aplikacja.** Nowa aplikacja zapisuje /invites i sekrety;
  przy starych regułach tworzenie grupy zostanie odrzucone (aplikacja zgłasza wtedy oryginalny błąd
  `permission-denied`, a nie „kolizję kodu").
- Zaproszony e-mailem, który dołącza kodem, zastępuje swój wpis e-mail swoim UID (reguła porównuje
  `request.auth.token.email`; token nie musi mieć zweryfikowanego e-maila - kod i tak jest wymagany).
- „Add more" dopisuje e-maile polami (`arrayUnion` + `participants.<mail>`), nie nadpisuje dokumentu grupy.

- Reguły są sprawdzone tylko na emulatorze; **nic nie wdrożono** (bez `firebase deploy`). Wdrożenie
  zastępuje całe aktywne reguły, więc przed nim trzeba porównać plik z aktywnymi regułami produkcji.
- Grupy sprzed zmiany nie mają sekretu: stary `inviteCode` (czytelny dla zalogowanych) **przestaje działać**.
  Organizator musi użyć „Generate invite code" w widoku grupy; ta akcja usuwa też stare pole.
- Podgląd po kodzie czyta dokument grupy (read dla zalogowanych to kontrakt produkcyjny), więc nie jest
  „wąski" - zawężenie wymagałoby zmiany kontraktu odczytu grup.
- Kod z 12 znaków (~60 bitów) chroni przed zgadywaniem, ale `get` po kodzie nie ma limitu zapytań
  (Firestore-only, bez App Check / Functions). Kod widzi i może przekazać każdy, kto go dostał.
- Przy włączonym limicie operacji w batchu/regułach (maks. 10 dostępów do dokumentów na żądanie) reguła
  dołączenia używa 4 - jest zapas.
- `leaveGroup` (wyjście z grupy) nie jest objęte tą zmianą i przy tych regułach działa tylko dla autora.
