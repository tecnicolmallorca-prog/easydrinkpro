import 'package:firebase_auth/firebase_auth.dart';

Future<void> ensureWebAuthPersistence() async {
  await FirebaseAuth.instance.setPersistence(Persistence.LOCAL);
}
