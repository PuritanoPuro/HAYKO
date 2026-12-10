# HAYKO per Apple Watch

L'app watchOS SwiftUI è incorporata nella build iOS di HAYKO (`Runner.app/Watch/HAYKOWatch.app`).
Per il simulatore si può anche aprire `HAYKOWatch.xcodeproj` ed eseguire lo schema `HAYKOWatch`.

## Collegamento e dati

L'orologio usa `WatchConnectivity` per chiedere all'iPhone la partita di calcio in corso creata
dall'utente, oppure la partita programmata più vicina. L'iPhone usa l'account HAYKO già connesso
e le RPC Supabase esistenti. Senza una sessione autenticata mostra un invito ad aprire HAYKO
sull'iPhone; i dati dimostrativi sono riservati alle anteprime SwiftUI.

`WatchSessionStore` conserva l'ultimo snapshot e una coda persistente dei comandi. I comandi
`start_match`, `add_goal` ed `end_match` sono trasmessi in ordine. Il server conferma ciascun
comando tramite il suo ID univoco; solo allora viene rimosso dalla coda. La RPC rende il comando
idempotente, così un ritentativo non registra lo stesso gol due volte.

Il piano portieri (fisso o a rotazione) e i colori dei giocatori arrivano dalla partita reale.
Il timer del turno segue la durata configurata nell'app.

## Verifica

```sh
cd mobile
flutter test test/apple_watch_relay_test.dart
flutter analyze
flutter build ios --simulator
```

Per un test completo con dati reali, installare la build iOS su un iPhone con Apple Watch abbinato,
aprire HAYKO con un utente autenticato e avviare l'app sull'orologio. I comandi possono restare
in coda se l'iPhone non è raggiungibile; l'app mostra l'ultimo stato finché la sincronizzazione
non riesce.
