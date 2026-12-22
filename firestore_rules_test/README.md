# Testy reguł Firestore (emulator)

Uruchomienie z korzenia repo:

    cd firestore_rules_test && npm install
    npx firebase-tools emulators:exec --only firestore --project qa-secret-santa "npm test"

Dane wyłącznie testowe (emulator, projekt `qa-secret-santa`), bez produkcji.

## Ograniczenia (ważne)

- `firestore.rules` zawiera tylko blok `/groups/{groupId}`. Aktywnych reguł produkcyjnych nie dało się
  odczytać przez Firebase CLI (brak logowania). Przed wdrożeniem scal blok z aktywnymi regułami;
  reguły `/users` i inne uprawnienia zostają bez zmian.
- `inviteCode` jest czytelny dla każdego zalogowanego (`allow read: if signedIn()`), więc reguły
  NIE dowodzą posiadania kodu i kod nie jest barierą prywatności. Reguła zawęża tylko zapis:
  zalogowany może dopisać wyłącznie siebie (`participantsUIDs` + `participants[uid]='confirmed'`),
  tylko w grupie w stanie `draft`, bez zmiany innych pól. Realne ukrycie kodu wymagałoby zmiany modelu
  danych (np. osobna kolekcja z kodami albo Cloud Function) - poza zakresem.
