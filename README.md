# RYDGO Mobile

RYDGO is a Flutter Android/iOS ride-booking application prototype backed by Appwrite Cloud.

## Current verified status — 2026-12-29

- Latest checked GitHub Actions run: `52526905710` — successful.
- Flutter analysis and widget tests passed.
- Android debug APK build passed and artifact uploaded.
- iOS simulator build passed.
- Type-checks for the Appwrite profile and driver functions passed.
- Appwrite profile provisioning and driver application function resources are enabled and report ready deployments.
- An unauthenticated driver-function request was correctly rejected with HTTP 401.

These checks do not establish that authenticated registration, driver onboarding, ride booking, matching, payments, or emergency operations work end to end.

## Appwrite project

- Project ID: `rydgo`
- Endpoint: `https://sgp.cloud.appwrite.io/v1`
- Database ID: `rydgo_main`
- Android application ID: `com.rydgo.app`
- iOS bundle identifier: `com.rydgo.app`

Never put an Appwrite API key or server secret in this mobile application. Use only the project endpoint and project ID. Configure least-privilege table permissions before allowing real users.

## Development

1. Install Flutter stable and Android Studio / Xcode.
2. Run `flutter create . --platforms=android,ios` if native platform folders are absent.
3. Run `flutter pub get`.
4. Run `flutter analyze`.
5. Run `flutter test`.
6. Run `flutter run`.

## Not production-ready

Live authenticated rider/driver journeys, automated dispatch, live GPS tracking, authoritative server-side fare calculation, payment processing, SOS delivery, driver verification operations, legal/compliance workflows, and store release remain incomplete. The website uses prototype route/fare estimates. Do not accept real bookings or describe requests as confirmed rides.
