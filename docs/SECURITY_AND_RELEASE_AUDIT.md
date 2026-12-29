# RYDGO backend security and release audit

Audit date: 2026-12-29

## Verified project resources

- Appwrite project: `rydgo`
- Region: `sgp`
- TablesDB database: `rydgo_main`
- Tables present: `profiles`, `driver_profiles`, `vehicles`, `rides`, `ride_events`, `payments`, `emergency_contacts`, `travel_passes`, `recurring_rides`, `ride_ratings`.
- All ten tables have row security enabled.
- All ten tables currently report empty table-level permissions.
- Appwrite project currently reports zero Functions, Storage buckets, and Messaging resources.

## Important schema observations

- `profiles` requires `user_id`, `full_name`, and `created_at`.
- `driver_profiles` requires `user_id` and `created_at`.
- `vehicles` requires `driver_user_id`, `vehicle_type`, and `registration_number`.
- `rides` requires `rider_user_id`, `pickup_label`, `drop_label`, `vehicle_type`, and `created_at`.
- `payments` contains payment references and amounts. It must not be writable by mobile clients.
- `emergency_contacts` contains personal contact data and must only be readable/writable by the owning user and trusted server workflows.

## Current application code review

- Flutter uses the public Appwrite endpoint and project ID; no server API key is embedded.
- Email/password sign-up and sign-in are implemented in `lib/auth_page.dart`.
- Registration currently creates the Appwrite Auth account and session but does not provision a matching `profiles` row.
- Driver onboarding writes to `driver_profiles` and `vehicles`, but it does not upload or verify identity/vehicle documents.
- Ride request code writes a request record from the client. It does not calculate a trusted fare or dispatch a driver.
- The mobile client must not be allowed to update payment records, verification status, ride assignment, final fare, or commission.

## Blocking security work before enabling real users

1. Add a trusted Appwrite Function (or equivalent server endpoint) for profile provisioning. It must validate the caller's Appwrite identity and derive the user ID from the verified session/JWT, not trust a client-supplied user ID.
2. Configure least-privilege table permissions. Do not use public write permissions. Keep payment writes and driver approval server-only.
3. Ensure driver applicants can submit their own application but cannot set `verification_status=approved` or `is_online=true` before approval.
4. Ensure riders can create only their own ride requests and cannot choose a driver, set a final fare, or alter trip status.
5. Add private document storage and a server-side review workflow before enabling driver activation.
6. Add indexes for the actual query patterns after permission design is finalized.
7. Add tests for cross-user reads/writes and privilege escalation.

## Release status

This repository is a development starter. It is not ready for public ride operations. There is no verified end-to-end mobile build, live GPS dispatch, payment processing, emergency alert delivery, or driver identity verification. Do not advertise demo estimates or requests as confirmed bookings.

## Recommended next implementation sequence

1. Trusted profile provisioning and role-safe permissions.
2. Driver document upload and manual verification.
3. Server-side ride request validation and dispatch state machine.
4. Location updates and realtime subscriptions.
5. Payment provider integration and webhook verification.
6. Safety workflows, operational support, compliance, and device/store testing.
