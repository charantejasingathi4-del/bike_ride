# RYDGO driver verification storage

A private Appwrite Storage bucket has been created:

- Bucket ID: `driver-verification`
- Name: `RYDGO Driver Verification`
- File-level security: enabled
- Bucket permissions: none (private)
- Encryption: enabled
- Antivirus scanning: enabled
- Metadata stripping: enabled
- Maximum file size: 10 MiB
- Allowed extensions: PDF, JPG, JPEG, PNG

## Required workflow before production

1. Authenticated driver submits their own documents through the Flutter Appwrite Storage SDK.
2. Each uploaded file receives an explicit user-scoped permission; never make this bucket public.
3. Driver application remains pending until a trusted admin review.
4. Only an authenticated admin/review service may mark the application approved or rejected.
5. Driver clients must never be able to change verification status or approve their own vehicle.
6. Keep identity document access limited to the driver and authorized reviewers. Do not expose permanent public URLs.
7. Define retention, deletion, appeal and incident-response procedures before collecting real identity documents.

## Current status

The private storage bucket is created and configured. Flutter upload UI, per-file permission enforcement, admin review UI, and a trusted server-side approval endpoint are not yet implemented or tested. Do not collect real driver identity documents until those controls are in place.
