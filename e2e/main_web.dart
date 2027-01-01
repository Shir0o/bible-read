// The real website, with Firebase pointed at the local emulators.
import 'package:bible_read/main.dart' as app;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: const FirebaseOptions(
      apiKey: 'demo-key',
      authDomain: 'demo-bible-read.firebaseapp.com',
      projectId: 'demo-bible-read',
      appId: '1:1:web:1',
      messagingSenderId: '1',
    ),
  );
  // A release build forgets the Auth emulator across page reloads unless this
  // is on. Without it a reload restores the reader against production first,
  // and the test guard stops that request.
  FirebaseAuth.persistWebEmulatorOrigin = true;
  // Auth starts first so Firestore shares the same signed-in Auth instance.
  await FirebaseAuth.instance.useAuthEmulator('127.0.0.1', 9099);
  // The same settings as lib/main.dart. On the web the first use fixes them.
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    webPersistentTabManager: WebPersistentMultipleTabManager(),
  );
  FirebaseFirestore.instance.useFirestoreEmulator('127.0.0.1', 8080);
  app.main();
}
