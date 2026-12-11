# HAYKO per Apple Watch

L'app watchOS SwiftUI è incorporata nella build iOS di HAYKO (`Runner.app/Watch/HAYKOWatch.app`).
Per il simulatore si può anche aprire `HAYKOWatch.xcodeproj` ed eseguire lo schema `HAYKOWatch`.

## Collegamento e dati

L'orologio usa `WatchConnectivity` per chiedere all'iPhone la partita di calcio amatoriale in corso
creata dall'utente, oppure la partita amatoriale programmata più vicina. Le competizioni restano
gestite dall'app mobile. L'iPhone usa l'account HAYKO già connesso
e le RPC Supabase esistenti. Senza una sessione autenticata mostra un invito ad aprire HAYKO
sull'iPhone; i dati dimostrativi sono riservati alle anteprime SwiftUI.

`WatchSessionStore` conserva l'ultimo snapshot e una coda persistente dei comandi. I comandi
`start_match`, `add_goal` ed `end_match` sono trasmessi in ordine. Il server conferma ciascun
comando tramite il suo ID univoco; solo allora viene rimosso dalla coda. La RPC rende il comando
idempotente, così un ritentativo non registra lo stesso gol due volte.

Le risposte e lo snapshot viaggiano come `Data` JSON dentro `WatchConnectivity`: lo snapshot
può contenere valori `null`, che non sono validi come oggetti diretti nel payload del framework.
Le richieste differite usano lo stesso formato di risposta. Se l'iPhone non è raggiungibile,
«Riprova» mostra subito lo stato di indisponibilità e la richiesta resta accodata.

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

I vecchi comandi creati dall'orologio per partite di competizione sono riconosciuti tramite
`bc_list` e rimossi dalla coda come non supportati, separatamente dagli ACK del server. In questo
modo non bloccano comandi successivi di leghe amatoriali.

La build iOS 23 è stata verificata su iPhone 17 Pro e Apple Watch Ultra 2: l'iPhone ha ricevuto
la richiesta di sincronizzazione, ha risposto `ready` e l'orologio ha mostrato la partita reale.
