import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../data/kitchen_items.dart';
import 'account.dart';
import 'config.dart';
import 'kitchen_store.dart';

/// Starts Firebase from build flags. Returns false when it is not set up or
/// cannot start, and the app carries on with local storage.
Future<bool> startFirebase() async {
  if (!Config.hasFirebase) return false;
  try {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: Config.firebaseApiKey,
        appId: Config.firebaseAppId,
        messagingSenderId: Config.firebaseSenderId,
        projectId: Config.firebaseProjectId,
        authDomain: Config.firebaseAuthDomain == '' ? null : Config.firebaseAuthDomain,
      ),
    );
    return true;
  } catch (e) {
    debugPrint('Alfredo: Firebase did not start, staying on this device. $e');
    return false;
  }
}

class FirebaseAccount implements Account {
  final _auth = FirebaseAuth.instance;

  static Person? _person(User? u) => u == null ? null : Person(id: u.uid, email: u.isAnonymous ? null : u.email);

  @override
  bool get available => true;
  @override
  Person? get person => _person(_auth.currentUser);
  @override
  Stream<Person?> get changes => _auth.userChanges().map(_person);

  Future<void> _try(Future<Object?> Function() action) async {
    try {
      await action();
    } on FirebaseAuthException catch (e) {
      throw AccountProblem(switch (e.code) {
        'invalid-credential' || 'wrong-password' || 'user-not-found' => 'That email and password do not match.',
        'invalid-email' => 'That is not a complete email address.',
        'email-already-in-use' || 'credential-already-in-use' => 'There is already an account with that email. Sign in instead.',
        'weak-password' => 'Use at least six characters for the password.',
        'network-request-failed' => 'No connection. Everything is still saved on this device.',
        'too-many-requests' => 'Too many tries. Wait a minute and try again.',
        'operation-not-allowed' => 'This way of signing in is not switched on in the Firebase project.',
        _ => 'Firebase could not sign you in (${e.code}).',
      });
    }
  }

  @override
  Future<void> signInAsGuest() => _try(_auth.signInAnonymously);

  @override
  Future<void> signIn(String email, String password) =>
      _try(() => _auth.signInWithEmailAndPassword(email: email, password: password));

  @override
  Future<void> create(String email, String password) => _try(() {
    final user = _auth.currentUser;
    if (user != null && user.isAnonymous) {
      return user.linkWithCredential(EmailAuthProvider.credential(email: email, password: password));
    }
    return _auth.createUserWithEmailAndPassword(email: email, password: password);
  });

  @override
  Future<void> signOut() => _auth.signOut();
}

/// Writes locally first, then to `kitchens/{uid}`. Reads other devices live.
/// The meal being cooked stays on the device that is cooking it.
class SyncedKitchenStore implements KitchenStore {
  SyncedKitchenStore(this._local, this._account);

  final KitchenStore _local;
  final Account _account;
  final _device = '${DateTime.now().microsecondsSinceEpoch}';

  DocumentReference<Map<String, dynamic>>? get _doc {
    final id = _account.person?.id;
    return id == null ? null : FirebaseFirestore.instance.collection('kitchens').doc(id);
  }

  @override
  Future<KitchenData?> load() => _local.load();

  @override
  Future<void> save(KitchenData data) async {
    await _local.save(data);
    // Firestore queues this by itself when there is no connection.
    unawaited(
      _doc
          ?.set({
            ...data.toJson()..remove('session'),
            'device': _device,
            'updatedAt': FieldValue.serverTimestamp(),
          })
          .catchError((Object e) => debugPrint('Alfredo: not synced yet. $e')),
    );
  }

  @override
  Stream<KitchenData> get remote async* {
    var person = _account.person;
    final people = StreamController<Person?>()..add(person);
    final sub = _account.changes.listen(people.add);
    try {
      await for (person in people.stream.distinct((a, b) => a?.id == b?.id)) {
        if (person == null) continue;
        yield* _changes(person.id).takeUntil(_account.changes.where((p) => p?.id != person?.id));
      }
    } finally {
      await sub.cancel();
      await people.close();
    }
  }

  Stream<KitchenData> _changes(String id) => FirebaseFirestore.instance
      .collection('kitchens')
      .doc(id)
      .snapshots()
      .where((s) => s.exists && !s.metadata.hasPendingWrites && s.data()!['device'] != _device)
      .map((s) => KitchenData.fromJson(s.data()!))
      .handleError((Object e) => debugPrint('Alfredo: sync paused. $e'));
}

extension<T> on Stream<T> {
  Stream<T> takeUntil(Stream<Object?> stop) {
    late StreamController<T> out;
    StreamSubscription<T>? a;
    StreamSubscription<Object?>? b;
    Future<void> end() async {
      await b?.cancel();
      await a?.cancel();
      if (!out.isClosed) await out.close();
    }

    out = StreamController<T>(
      onListen: () {
        a = listen(out.add, onError: out.addError, onDone: end);
        b = stop.listen((_) => end());
      },
      onCancel: end,
    );
    return out.stream;
  }
}
