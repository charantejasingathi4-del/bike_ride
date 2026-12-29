# RYDGO feature status

Status snapshot: 2026-12-29. CI and deployment checks are distinguished from live product functionality.

| Feature | Current state |
|---|---|
| Flutter Android source | Implemented; Android debug CI build passed |
| Flutter iOS source | Implemented; iOS simulator CI build passed |
| Flutter analysis and widget tests | Passed in GitHub Actions |
| Appwrite project and TablesDB | Created; schema exists |
| Private driver verification bucket | Created; authenticated upload/review flow not yet verified |
| Email/password auth UI | Implemented; live registration/login and recovery tests pending |
| Phone OTP | Provider quota blocker previously observed |
| Keyboard-aware authentication UI | Updated and CI passed |
| Profile provisioning function | Deployed and ready; authenticated profile creation not yet verified |
| Driver application function | Latest manual deployment ready; authenticated application not yet verified |
| Owner approval | Server-side code exists; owner allowlist is empty and runtime test pending |
| Ride request | Server function source saves a request; authenticated booking not yet verified |
| Location search and route estimate | Prototype only; not production dispatch or authoritative fare |
| Telugu/Hindi localization | Starter strings exist; complete UI coverage and language QA pending |
| Driver dispatch/matching | Not implemented |
| Live GPS tracking | Not implemented |
| Payment processing/commission | Not implemented |
| SOS/emergency escalation | Not implemented |
| Production admin dashboard | Not verified |
| Store release | Not submitted |

Do not accept real bookings until authenticated end-to-end ride lifecycle, permissions, dispatch, safety, payments, legal and operational checks are complete.
