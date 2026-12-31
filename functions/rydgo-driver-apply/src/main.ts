import { Account, Client, ID, Permission, Query, Role, TablesDB } from "node-appwrite";

const distanceKm = (aLat: number, aLon: number, bLat: number, bLon: number): number => {
  const radians = (value: number) => value * Math.PI / 180;
  const dLat = radians(bLat - aLat);
  const dLon = radians(bLon - aLon);
  const h = Math.sin(dLat / 2) ** 2 + Math.cos(radians(aLat)) * Math.cos(radians(bLat)) * Math.sin(dLon / 2) ** 2;
  return 6371 * 2 * Math.atan2(Math.sqrt(h), Math.sqrt(1 - h));
};

type Payload = { action?: string; fullName?: string; vehicleType?: string; registrationNumber?: string; model?: string; driverUserId?: string; decision?: string; pickupLatitude?: number; pickupLongitude?: number; destinationLatitude?: number; destinationLongitude?: number };

export default async ({ req, res, log, error }: any) => {
  try {
    const endpoint = process.env.APPWRITE_FUNCTION_API_ENDPOINT;
    const projectId = process.env.APPWRITE_FUNCTION_PROJECT_ID;
    const apiKey = req.headers["x-appwrite-key"];
    const jwt = req.headers["x-appwrite-user-jwt"];
    if (!endpoint || !projectId || !apiKey) return res.json({ ok: false, message: "Function server configuration is incomplete." }, 500);
    if (!jwt) return res.json({ ok: false, message: "Authentication required." }, 401);

    const client = new Client().setEndpoint(endpoint).setProject(projectId).setKey(apiKey);
    const account = new Account(new Client().setEndpoint(endpoint).setProject(projectId).setJWT(jwt));
    const user = await account.get();
    const db = new TablesDB(client);
    const body = (req.bodyJson ?? {}) as Payload;

    if (body.action === "driver_set_online" || body.action === "driver_set_offline") {
      const profile = await db.getRow({ databaseId: "rydgo_main", tableId: "driver_profiles", rowId: user.$id });
      if (profile.verification_status !== "approved") {
        return res.json({ ok: false, message: "Only approved drivers can go online." }, 403);
      }
      const online = body.action === "driver_set_online";
      if (!online) {
        const activeRides = await db.listRows({
          databaseId: "rydgo_main", tableId: "rides",
          queries: [Query.equal("driver_user_id", [user.$id]), Query.equal("status", ["accepted", "started"]), Query.limit(1)]
        });
        if (activeRides.total > 0) {
          return res.json({ ok: false, message: "Finish your active ride before going offline." }, 409);
        }
      }
      const now = new Date().toISOString();
      await db.updateRow({
        databaseId: "rydgo_main",
        tableId: "driver_profiles",
        rowId: user.$id,
        data: { is_online: online, last_seen_at: now }
      });
      return res.json({ ok: true, isOnline: online, message: online ? "Driver is online." : "Driver is offline." });
    }

    if (body.action === "driver_location_update") {
      const profile = await db.getRow({ databaseId: "rydgo_main", tableId: "driver_profiles", rowId: user.$id });
      if (profile.verification_status !== "approved" || profile.is_online !== true) {
        return res.json({ ok: false, message: "Only approved online drivers can share live location." }, 403);
      }
      const latitude = Number((body as any).latitude);
      const longitude = Number((body as any).longitude);
      const accuracy = Number((body as any).accuracy ?? 0);
      const heading = Number((body as any).heading ?? 0);
      const speed = Number((body as any).speed ?? 0);
      if (!Number.isFinite(latitude) || latitude < -90 || latitude > 90 ||
          !Number.isFinite(longitude) || longitude < -180 || longitude > 180 ||
          !Number.isFinite(accuracy) || accuracy < 0 || accuracy > 100 ||
          !Number.isFinite(heading) || heading < 0 || heading >= 360 ||
          !Number.isFinite(speed) || speed < 0) {
        return res.json({ ok: false, message: "Invalid GPS coordinates or sensor values." }, 400);
      }
      const now = new Date().toISOString();
      await db.updateRow({
        databaseId: "rydgo_main",
        tableId: "driver_profiles",
        rowId: user.$id,
        data: {
          last_location_json: JSON.stringify({ latitude, longitude, accuracy, heading, speed }),
          location_updated_at: now,
          last_seen_at: now
        }
      });
      return res.json({ ok: true, locationUpdatedAt: now });
    }

    if (body.action === "rider_my_rides") {
      const rows = await db.listRows({
        databaseId: "rydgo_main", tableId: "rides",
        queries: [Query.equal("rider_user_id", [user.$id]), Query.orderDesc("created_at"), Query.limit(50)]
      });
      return res.json({
        ok: true,
        rides: rows.rows.map((ride: any) => ({
          rideId: ride.$id,
          pickup: ride.pickup_label,
          destination: ride.drop_label,
          vehicleType: ride.vehicle_type,
          status: ride.status,
          createdAt: ride.created_at ?? ride.$createdAt,
          requestedAt: ride.requested_at ?? null,
          acceptedAt: ride.accepted_at ?? null,
          startedAt: ride.started_at ?? null,
          completedAt: ride.completed_at ?? null,
          estimatedFare: ride.estimated_fare ?? null
        }))
      });
    }

    if (body.action === "rider_cancel_ride") {
      const rideId = String((body as any).rideId ?? "").trim();
      if (!rideId) return res.json({ ok: false, message: "Ride ID is required." }, 400);
      const ride = await db.getRow({ databaseId: "rydgo_main", tableId: "rides", rowId: rideId });
      if (ride.rider_user_id !== user.$id) return res.json({ ok: false, message: "You cannot cancel another rider's booking." }, 403);
      if (ride.status !== "requested" || ride.driver_user_id) {
        return res.json({ ok: false, message: "A ride can only be cancelled before a driver accepts it." }, 409);
      }
      const now = new Date().toISOString();
      // Share the deterministic claim row with driver acceptance. Only one side
      // can win the race between accepting and cancelling a requested ride.
      try {
        await db.createRow({
          databaseId: "rydgo_main", tableId: "ride_events", rowId: rideId,
          data: { ride_id: rideId, actor_user_id: user.$id, event_type: "cancelled", details: JSON.stringify({ previousStatus: ride.status, nextStatus: "cancelled", reason: "rider_cancelled_before_acceptance", claim: true }), created_at: now },
          permissions: [Permission.read(Role.user(user.$id))]
        });
      } catch (claimError: any) {
        if (claimError?.code === 409) return res.json({ ok: false, message: "A driver has already accepted this ride or the booking is being updated." }, 409);
        throw claimError;
      }
      let updated: any;
      try {
        updated = await db.updateRow({
          databaseId: "rydgo_main", tableId: "rides", rowId: rideId,
          data: { status: "cancelled", cancelled_at: now, cancelled_by: user.$id }
        });
      } catch (updateError) {
        try { await db.deleteRow({ databaseId: "rydgo_main", tableId: "ride_events", rowId: rideId }); } catch (_) {}
        throw updateError;
      }
      log("Rider " + user.$id + " cancelled unassigned ride " + rideId);
      return res.json({ ok: true, rideId: updated.$id, status: "cancelled", cancelledAt: now });
    }

    if (body.action === "rider_ride_tracking") {
      const rideId = String((body as any).rideId ?? "").trim();
      if (!rideId) return res.json({ ok: false, message: "Ride ID is required." }, 400);
      const ride = await db.getRow({ databaseId: "rydgo_main", tableId: "rides", rowId: rideId });
      if (ride.rider_user_id !== user.$id) return res.json({ ok: false, message: "You cannot view this ride." }, 403);
      let driverLocation: Record<string, unknown> | null = null;
      let locationUpdatedAt: string | null = null;
      // Share live driver location only while the trip is active. Once a ride is
      // completed or cancelled, the rider can still see its final status but
      // must not continue receiving the driver's personal location.
      if (ride.driver_user_id && ["accepted", "started"].includes(String(ride.status))) {
        const driver = await db.getRow({ databaseId: "rydgo_main", tableId: "driver_profiles", rowId: String(ride.driver_user_id) });
        if (driver.last_location_json && driver.location_updated_at) {
          const ageMs = Date.now() - new Date(String(driver.location_updated_at)).getTime();
          if (Number.isFinite(ageMs) && ageMs >= 0 && ageMs <= 120000) {
            try { driverLocation = JSON.parse(String(driver.last_location_json)); locationUpdatedAt = String(driver.location_updated_at); } catch { driverLocation = null; }
          }
        }
      }
      return res.json({
        ok: true,
        ride: {
          rideId: ride.$id,
          status: ride.status,
          pickup: ride.pickup_label,
          destination: ride.drop_label,
          vehicleType: ride.vehicle_type,
          driverAssigned: Boolean(ride.driver_user_id),
          driverLocation,
          locationUpdatedAt
        }
      });
    }

    if (body.action === "driver_my_active_rides") {
      const driver = await db.getRow({ databaseId: "rydgo_main", tableId: "driver_profiles", rowId: user.$id });
      if (driver.verification_status !== "approved") return res.json({ ok: false, message: "Only approved drivers can view assigned rides." }, 403);
      const active = await db.listRows({
        databaseId: "rydgo_main", tableId: "rides",
        queries: [Query.equal("driver_user_id", [user.$id]), Query.equal("status", ["accepted", "started"]), Query.orderDesc("accepted_at"), Query.limit(30)]
      });
      return res.json({ ok: true, rides: active.rows.map((ride: any) => ({
        rideId: ride.$id, pickup: ride.pickup_label, destination: ride.drop_label,
        vehicleType: ride.vehicle_type, status: ride.status
      })) });
    }

    if (body.action === "driver_available_rides") {
      const driver = await db.getRow({ databaseId: "rydgo_main", tableId: "driver_profiles", rowId: user.$id });
      if (driver.verification_status !== "approved" || driver.is_online !== true) return res.json({ ok: false, message: "Only approved online drivers can view available rides." }, 403);
      let driverLocation: any;
      try { driverLocation = JSON.parse(String(driver.last_location_json ?? "")); } catch { driverLocation = null; }
      const locationAge = driver.location_updated_at ? Date.now() - new Date(String(driver.location_updated_at)).getTime() : Number.POSITIVE_INFINITY;
      if (!driverLocation || !Number.isFinite(Number(driverLocation.latitude)) || !Number.isFinite(Number(driverLocation.longitude)) || locationAge < 0 || locationAge > 120000) return res.json({ ok: true, rides: [], message: "Waiting for a fresh driver GPS location." });
      const vehicleRows = await db.listRows({ databaseId: "rydgo_main", tableId: "vehicles", queries: [Query.equal("driver_user_id", [user.$id]), Query.equal("verification_status", ["approved"]), Query.limit(10)] });
      const vehicleTypes = [...new Set(vehicleRows.rows.map((v: any) => String(v.vehicle_type ?? "").toLowerCase()).filter(Boolean))];
      if (vehicleTypes.length === 0) return res.json({ ok: true, rides: [], message: "No approved vehicle is linked to this driver." });
      const requested = await db.listRows({ databaseId: "rydgo_main", tableId: "rides", queries: [Query.equal("status", ["requested"]), Query.equal("vehicle_type", vehicleTypes), Query.orderAsc("created_at"), Query.limit(100)] });
      const rides = requested.rows.flatMap((ride: any) => {
        if (ride.driver_user_id) return [];
        try {
          const route = JSON.parse(String(ride.route_json ?? ""));
          const pickupLat = Number(route.pickup?.latitude);
          const pickupLon = Number(route.pickup?.longitude);
          if (!Number.isFinite(pickupLat) || !Number.isFinite(pickupLon)) return [];
          const distance = distanceKm(Number(driverLocation.latitude), Number(driverLocation.longitude), pickupLat, pickupLon);
          if (distance > 10) return [];
          return [{ rideId: ride.$id, pickup: ride.pickup_label, destination: ride.drop_label, vehicleType: ride.vehicle_type, requestedAt: ride.requested_at ?? ride.created_at, estimatedFare: ride.estimated_fare ?? null, pickupDistanceKm: Math.round(distance * 10) / 10 }];
        } catch { return []; }
      }).sort((a: any, b: any) => a.pickupDistanceKm - b.pickupDistanceKm);
      return res.json({ ok: true, rides, matchingRadiusKm: 10, sort: "nearest_first" });
    }

    if (body.action === "ride_status_update") {
      const rideId = String((body as any).rideId ?? "").trim();
      const nextStatus = String((body as any).status ?? "").trim().toLowerCase();
      if (!rideId || !["accepted", "started", "completed", "cancelled"].includes(nextStatus)) {
        return res.json({ ok: false, message: "Invalid ride status update." }, 400);
      }
      const ride = await db.getRow({ databaseId: "rydgo_main", tableId: "rides", rowId: rideId });
      const now = new Date().toISOString();
      const riderOwnsRide = ride.rider_user_id === user.$id;
      const assignedDriver = ride.driver_user_id === user.$id;
      let patch: Record<string, unknown> = {};
      if (nextStatus === "cancelled") {
        if (!riderOwnsRide || ride.status !== "requested") {
          return res.json({ ok: false, message: "Only the rider can cancel a ride before driver acceptance." }, 403);
        }
        patch = { status: "cancelled" };
      } else {
        if (nextStatus === "accepted") {
          const driver = await db.getRow({ databaseId: "rydgo_main", tableId: "driver_profiles", rowId: user.$id });
          if (driver.verification_status !== "approved" || driver.is_online !== true || ride.status !== "requested" || ride.driver_user_id) {
            return res.json({ ok: false, message: "Only an approved online driver can accept an unassigned requested ride." }, 403);
          }

          // Enforce the same vehicle and proximity rules at acceptance time;
          // the available-rides feed is only a convenience and is not a security boundary.
          const driverLocation = (() => {
            try { return JSON.parse(String(driver.last_location_json ?? "")); } catch { return null; }
          })();
          const locationAge = driver.location_updated_at ? Date.now() - new Date(String(driver.location_updated_at)).getTime() : Number.POSITIVE_INFINITY;
          if (!driverLocation || !Number.isFinite(Number(driverLocation.latitude)) ||
              !Number.isFinite(Number(driverLocation.longitude)) || locationAge < 0 || locationAge > 120000) {
            return res.json({ ok: false, message: "Share a fresh GPS location before accepting rides." }, 409);
          }
          const approvedVehicles = await db.listRows({
            databaseId: "rydgo_main", tableId: "vehicles",
            queries: [Query.equal("driver_user_id", [user.$id]), Query.equal("verification_status", ["approved"]), Query.equal("vehicle_type", [String(ride.vehicle_type ?? "").toLowerCase()]), Query.limit(1)]
          });
          if (approvedVehicles.total === 0) {
            return res.json({ ok: false, message: "You do not have an approved vehicle for this ride type." }, 403);
          }
          let pickup: any;
          try { pickup = JSON.parse(String(ride.route_json ?? "")).pickup; } catch { pickup = null; }
          const pickupLat = Number(pickup?.latitude);
          const pickupLon = Number(pickup?.longitude);
          if (!Number.isFinite(pickupLat) || !Number.isFinite(pickupLon) ||
              distanceKm(Number(driverLocation.latitude), Number(driverLocation.longitude), pickupLat, pickupLon) > 10) {
            return res.json({ ok: false, message: "This pickup is outside your 10 km matching area." }, 403);
          }
          patch = { status: "accepted", driver_user_id: user.$id, accepted_at: now };
          // A deterministic event row is the atomic claim: only one driver can create it.
          try {
            await db.createRow({
              databaseId: "rydgo_main", tableId: "ride_events", rowId: rideId,
              data: { ride_id: rideId, actor_user_id: user.$id, event_type: "accepted", details: JSON.stringify({ previousStatus: ride.status, nextStatus: "accepted", claim: true }), created_at: now },
              permissions: [Permission.read(Role.user(ride.rider_user_id)), Permission.read(Role.user(user.$id))]
            });
          } catch (claimError: any) {
            if (claimError?.code === 409) return res.json({ ok: false, message: "Another driver has already claimed this ride." }, 409);
            throw claimError;
          }
        } else {
          if (!assignedDriver || (nextStatus === "started" && ride.status !== "accepted") ||
              (nextStatus === "completed" && ride.status !== "started")) {
            return res.json({ ok: false, message: "Ride is not assigned to you or the status transition is invalid." }, 403);
          }
          patch = nextStatus === "started" ? { status: "started", started_at: now } : { status: "completed", completed_at: now };
        }
      }
      let updated: any;
      try {
        updated = await db.updateRow({ databaseId: "rydgo_main", tableId: "rides", rowId: rideId, data: patch });
      } catch (updateError) {
        if (nextStatus === "accepted") {
          try { await db.deleteRow({ databaseId: "rydgo_main", tableId: "ride_events", rowId: rideId }); } catch (_) {}
        }
        throw updateError;
      }
      if (nextStatus !== "accepted") {
        await db.createRow({
          databaseId: "rydgo_main", tableId: "ride_events", rowId: ID.unique(),
          data: { ride_id: rideId, actor_user_id: user.$id, event_type: nextStatus, details: JSON.stringify({ previousStatus: ride.status, nextStatus }), created_at: now },
          permissions: [Permission.read(Role.user(ride.rider_user_id)), ...(ride.driver_user_id ? [Permission.read(Role.user(ride.driver_user_id))] : [])]
        });
      }
      log("Ride " + rideId + " transitioned to " + nextStatus + " by " + user.$id);
      return res.json({ ok: true, rideId: updated.$id, status: nextStatus });
    }

    if (body.action === "ride_request") {
      const pickup = String((body as any).pickup ?? "").trim();
      const destination = String((body as any).destination ?? "").trim();
      const vehicleType = String((body as any).vehicleType ?? "").trim().toLowerCase();
      const pickupLatitude = Number(body.pickupLatitude);
      const pickupLongitude = Number(body.pickupLongitude);
      const destinationLatitude = Number(body.destinationLatitude);
      const destinationLongitude = Number(body.destinationLongitude);
      if (pickup.length < 2 || pickup.length > 255 || destination.length < 2 || destination.length > 255) {
        return res.json({ ok: false, message: "Enter valid pickup and destination locations." }, 400);
      }
      const fareRates: Record<string, { base: number; perKm: number }> = {
        bike: { base: 22, perKm: 8 },
        auto: { base: 35, perKm: 12 },
        cab: { base: 60, perKm: 17 },
        pool: { base: 18, perKm: 6 }
      };
      const rate = fareRates[vehicleType];
      if (!rate) {
        return res.json({ ok: false, message: "Unsupported vehicle type or fare pricing is not configured yet." }, 400);
      }
      const coordinatesValid =
        Number.isFinite(pickupLatitude) && pickupLatitude >= -90 && pickupLatitude <= 90 &&
        Number.isFinite(pickupLongitude) && pickupLongitude >= -180 && pickupLongitude <= 180 &&
        Number.isFinite(destinationLatitude) && destinationLatitude >= -90 && destinationLatitude <= 90 &&
        Number.isFinite(destinationLongitude) && destinationLongitude >= -180 && destinationLongitude <= 180;
      if (!coordinatesValid) {
        return res.json({ ok: false, message: "Choose valid pickup and destination map locations." }, 400);
      }
      // Server-side indicative fare: straight-line distance with a 1.3 road-distance
      // factor. This is an estimate only; final fare may differ from actual route distance.
      const straightLineKm = distanceKm(pickupLatitude, pickupLongitude, destinationLatitude, destinationLongitude);
      const estimatedDistanceKm = straightLineKm * 1.3;
      const estimatedFare = Math.max(rate.base, Math.round(rate.base + estimatedDistanceKm * rate.perKm));
      const now = new Date().toISOString();
      const ride = await db.createRow({
        databaseId: "rydgo_main",
        tableId: "rides",
        rowId: ID.unique(),
        data: {
          rider_user_id: user.$id,
          pickup_label: pickup,
          drop_label: destination,
          vehicle_type: vehicleType,
          estimated_fare: estimatedFare,
          route_json: JSON.stringify({
            fareEstimate: { currency: "INR", amount: estimatedFare, distanceKm: Math.round(estimatedDistanceKm * 10) / 10, method: "straight_line_x1.3", pricingVersion: "2026-12-31-v1" },
            routeStatus: "coordinates_received",
            pickup: { latitude: pickupLatitude, longitude: pickupLongitude },
            destination: { latitude: destinationLatitude, longitude: destinationLongitude }
          }),
          status: "requested",
          created_at: now,
          requested_at: now
        },
        permissions: [Permission.read(Role.user(user.$id))]
      });
      log("Ride request created for rider " + user.$id + " (" + ride.$id + ")");
      return res.json({ ok: true, rideId: ride.$id, status: "requested", estimatedFare, estimatedDistanceKm: Math.round(estimatedDistanceKm * 10) / 10, currency: "INR", fareType: "indicative", message: "Ride request saved. The fare is an indicative estimate; the final fare may change with the actual route." });
    }

    if (body.action === "admin_list" || body.action === "admin_review") {
      const ownerIds = (process.env.OWNER_USER_IDS ?? "").split(",").map(x => x.trim()).filter(Boolean);
      const ownerEmails = (process.env.OWNER_EMAILS ?? "").split(",").map(x => x.trim().toLowerCase()).filter(Boolean);
      const isVerifiedOwnerEmail = user.emailVerification === true && ownerEmails.includes(String(user.email ?? "").toLowerCase());
      if (!ownerIds.includes(user.$id) && !isVerifiedOwnerEmail) return res.json({ ok: false, message: "Owner access denied." }, 403);

      if (body.action === "admin_list") {
        const rows = await db.listRows({ databaseId: "rydgo_main", tableId: "driver_profiles", queries: [Query.equal("verification_status", ["pending"]), Query.limit(100)] });
        const applications = await Promise.all(rows.rows.map(async (row: any) => {
          const vehicles = await db.listRows({ databaseId: "rydgo_main", tableId: "vehicles", queries: [Query.equal("driver_user_id", [row.user_id]), Query.limit(1)] });
          const vehicle = (vehicles.rows[0] ?? {}) as Record<string, unknown>;
          return { userId: row.user_id, verification_status: row.verification_status, vehicle_type: vehicle["vehicle_type"], registration_number: vehicle["registration_number"], model: vehicle["model"] };
        }));
        return res.json({ ok: true, applications });
      }

      const driverUserId = String(body.driverUserId ?? "");
      const decision = body.decision;
      if (!driverUserId || !["approved", "rejected"].includes(String(decision))) return res.json({ ok: false, message: "Invalid review request." }, 400);
      const current = await db.getRow({ databaseId: "rydgo_main", tableId: "driver_profiles", rowId: driverUserId });
      if (current.verification_status !== "pending") return res.json({ ok: false, message: "Only pending applications can be reviewed." }, 409);
      await db.updateRow({ databaseId: "rydgo_main", tableId: "driver_profiles", rowId: driverUserId, data: { verification_status: decision, is_online: false } });
      const vehicles = await db.listRows({ databaseId: "rydgo_main", tableId: "vehicles", queries: [Query.equal("driver_user_id", [driverUserId]), Query.limit(10)] });
      for (const vehicle of vehicles.rows) {
        await db.updateRow({ databaseId: "rydgo_main", tableId: "vehicles", rowId: vehicle.$id, data: { verification_status: decision } });
      }
      log("Owner reviewed driver " + driverUserId + ": " + decision);
      return res.json({ ok: true, message: "Driver application " + decision + "." });
    }

    const vehicleType = String(body.vehicleType ?? "");
    const registrationNumber = String(body.registrationNumber ?? "").trim().toUpperCase();
    const model = String(body.model ?? "").trim();
    if (!["bike", "auto", "cab", "ev"].includes(vehicleType)) return res.json({ ok: false, message: "Unsupported vehicle type." }, 400);
    if (!/^[A-Z0-9 -]{5,24}$/.test(registrationNumber)) return res.json({ ok: false, message: "Invalid vehicle registration number." }, 400);
    if (model.length > 80) return res.json({ ok: false, message: "Vehicle model is too long." }, 400);

    try {
      await db.getRow({ databaseId: "rydgo_main", tableId: "driver_profiles", rowId: user.$id });
      return res.json({ ok: false, message: "A driver application already exists." }, 409);
    } catch (e: any) {
      if (e.code !== 404) throw e;
    }
    const now = new Date().toISOString();
    await db.createRow({ databaseId: "rydgo_main", tableId: "driver_profiles", rowId: user.$id, data: { user_id: user.$id, verification_status: "pending", is_online: false, created_at: now }, permissions: [Permission.read(Role.user(user.$id))] });
    await db.createRow({ databaseId: "rydgo_main", tableId: "vehicles", rowId: ID.unique(), data: { driver_user_id: user.$id, vehicle_type: vehicleType, registration_number: registrationNumber, model, verification_status: "pending" }, permissions: [Permission.read(Role.user(user.$id))] });
    return res.json({ ok: true, message: "Driver application submitted for review." });
  } catch (e: any) {
    error(e?.stack ?? String(e));
    return res.json({ ok: false, message: e?.message ?? "Driver workflow failed." }, 500);
  }
};
