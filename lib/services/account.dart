/// Who is signed in, if anyone. The app does not need an account.
class Person {
  const Person({required this.id, this.email});
  final String id;

  /// Null for a guest: synced, but only reachable from this device.
  final String? email;
  bool get isGuest => email == null;
}

class AccountProblem implements Exception {
  const AccountProblem(this.message);
  final String message;
}

abstract interface class Account {
  /// False when the app was built without Firebase.
  bool get available;
  Person? get person;
  Stream<Person?> get changes;
  Future<void> signInAsGuest();
  Future<void> signIn(String email, String password);

  /// Keeps what a guest already saved.
  Future<void> create(String email, String password);
  Future<void> signOut();
}

class NoAccount implements Account {
  const NoAccount();
  static const _off = AccountProblem('This build has no sync. Everything stays on this device.');

  @override
  bool get available => false;
  @override
  Person? get person => null;
  @override
  Stream<Person?> get changes => const Stream.empty();
  @override
  Future<void> signInAsGuest() async => throw _off;
  @override
  Future<void> signIn(String email, String password) async => throw _off;
  @override
  Future<void> create(String email, String password) async => throw _off;
  @override
  Future<void> signOut() async {}
}
