# RYDGO Mobile

RYDGO is a Flutter Android/iOS application backed by Appwrite Cloud.

## Status

Current engineering status: Flutter analysis and the widget test have passed in CI. Android API 36 build compatibility is being fixed; APK artifact is not yet verified. Email/password auth and profile/driver application functions are implemented in source, but live account tests, database row access policies, dispatch, GPS tracking, payments, SOS operations and store releases are not production-ready. Do not accept real bookings.

## Appwrite project
- Project ID: `rydgo`
- Endpoint: `https://sgp.cloud.appwrite.io/v1`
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
