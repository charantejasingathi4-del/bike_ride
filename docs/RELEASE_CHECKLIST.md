# RYDGO release checklist

This is a development checklist, not a declaration that the app is production-ready.

## App and build
- [ ] Run `flutter pub get`
- [ ] Run `flutter analyze`
- [ ] Run `flutter test`
- [ ] Build and test Android APK/AAB on physical devices
- [ ] Configure and test iOS build on macOS/Xcode
- [ ] Verify deep links, app lifecycle, network failures and accessibility

## Appwrite
- [ ] Verify project endpoint and project ID
- [ ] Configure email/password and recovery settings
- [ ] Create server-controlled profile provisioning
- [ ] Configure least-privilege table permissions for each role
- [ ] Prevent client-side self-promotion to driver/admin or verification approval
- [ ] Keep payment and dispatch mutations server-side
- [ ] Test unauthorized reads and writes

## Ride operations
- [ ] GPS permission and location accuracy handling
- [ ] Driver identity and vehicle document verification
- [ ] Dispatch and race-condition handling
- [ ] Fare quotes generated and validated server-side
- [ ] Trip state machine and audit trail
- [ ] SOS and trusted-contact workflow tested
- [ ] Payment provider integration and webhook verification
- [ ] Cancellation, refunds, complaints and lost-property process

## Legal and store release
- [ ] Confirm applicable Telangana aggregator/operator requirements
- [ ] Privacy policy, terms, grievance and support contacts
- [ ] Google Play developer registration and policy review
- [ ] Apple Developer Program membership and App Store review
- [ ] Closed pilot and incident response plan
