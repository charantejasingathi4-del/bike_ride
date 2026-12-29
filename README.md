# RYDGO Mobile

Flutter starter for the RYDGO rider and driver platform (Android + iOS).

## Status

This repository contains the initial Flutter application scaffold and Appwrite client configuration. It is not a production ride-hailing app yet. Authentication, secure database permissions, dispatch, live GPS, payments, safety escalation and store release still require implementation and testing.

## Appwrite project
- Project ID: `rydgo`
- Endpoint: `https://cloud.appwrite.io/v1`
- Database ID: `rydgo_main`
- Android application ID: `com.rydgo.app`
- iOS bundle identifier: `com.rydgo.app`

Never put an Appwrite API key or server secret in this mobile application. Use only the project endpoint and project ID. Configure table permissions before allowing real users.

## Run
1. Install Flutter stable and Android Studio / Xcode.
2. Run `flutter create . --platforms=android,ios` if native platform folders are not present.
3. Run `flutter pub get`.
4. Run `flutter run`.

The UI currently uses demo fare estimates only; it does not create live rides.
