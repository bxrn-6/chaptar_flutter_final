# Chaptar

Flutter e-book app: read, write and publish stories.
Local database: SQLite. Cloud: Firebase Auth + Cloud Firestore.

## Setup
1. Create a Firebase project. Enable Authentication > Email/Password and create a Firestore database.
2. Publish the Firestore rules and create the two composite indexes (see chat instructions):
   books(published ASC, updatedAt ASC) and books(ownerId ASC, updatedAt ASC).
3. In the project root:
   ```
   flutter create . --platforms=android,web
   dart pub global activate flutterfire_cli
   flutterfire configure        # overwrites lib/firebase_options.dart
   flutter pub get
   dart run sqflite_common_ffi_web:setup   # only needed for Chrome
   flutter run
   ```
   Android: set `minSdk = 23` in android/app/build.gradle(.kts).

Without `flutterfire configure` the app still runs with SQLite only (no cloud sync).

## Structure
- lib/db/ – SQLite (users, books, offline, progress)
- lib/state/ – Provider state: AuthState, LibraryState (sync), ReaderSettings, Store
- lib/screens/ – login/register, home shell, library, reader, author studio, profile
- lib/cloud.dart, lib/firebase_options.dart – Firebase wiring
