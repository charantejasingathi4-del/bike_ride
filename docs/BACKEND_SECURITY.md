# RYDGO backend security requirements

The mobile client must not be treated as trusted. Do not enable public table access.

## Identity and profiles
- Appwrite Auth is the identity provider.
- Profile row ID should equal the authenticated Appwrite user ID.
- A trusted server-side function should provision profiles after signup.
- The client must never assign or update the admin role.
- Driver approval and vehicle verification are admin-only server operations.

## Table access policy design
- profiles: a user may read their own row; profile edits restricted to safe fields.
- driver_profiles: driver may read their own status; online state updated through validated server workflow; verification fields server-only.
- vehicles: driver may read their own vehicles; verification state server-only.
- rides: rider may create a request for themselves and read their own rides; driver may read only dispatch offers assigned to them; assignment and state transitions server-side.
- ride_events: participants may read events for their ride; event creation server-side.
- payments: user may read their own payment summaries; all writes server-side.
- emergency_contacts: owner-only read/write; never public.
- travel_passes: owner may read their own; purchase/activation server-side.
- recurring_rides: owner-only read/write.
- ride_ratings: participants may read relevant ratings; enforce one rating per eligible completed ride.

## Critical controls
- Never expose Appwrite API keys in Flutter, web JavaScript or source control.
- Never accept fare totals, commission amounts, payment status or driver verification from an untrusted client.
- Verify payment provider webhooks server-side.
- Add rate limits and abuse monitoring for OTP, login and ride requests.
- Validate every ride transition on the server.
- Use audit logs for admin actions.
- Test unauthorized access using separate rider and driver accounts before a pilot.
