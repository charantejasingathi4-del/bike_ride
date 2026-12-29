import { Client, Account, TablesDB, ID, Query } from "node-appwrite";

type Body = {
  action?: string;
  vehicleType?: string;
  registrationNumber?: string;
  model?: string;
  driverUserId?: string;
  decision?: string;
};

const allowedTypes = new Set(["bike", "auto", "cab", "ev"]);

export default async ({ req, res, error, log }: any) => {
  try {
    const jwt = req.headers["x-appwrite-user-jwt"];
    if (!jwt) return res.json({ ok: false, message: "Authentication required" }, 401);
    const endpoint = process.env.APPWRITE_FUNCTION_API_ENDPOINT;
    const projectId = process.env.APPWRITE_FUNCTION_PROJECT_ID;
    const apiKey = process.env.APPWRITE_FUNCTION_API_KEY;
    const databaseId = process.env.RYDGO_DATABASE_ID || "rydgo_main";
    if (!endpoint || !projectId || !apiKey) {
      error("Missing required server configuration");
      return res.json({ ok: false, message: "Server configuration incomplete" }, 500);
    }

    const userClient = new Client().setEndpoint(endpoint).setProject(projectId).setJWT(jwt);
    const user = await new Account(userClient).get();
    const body: Body = req.bodyJson ?? {};
    const serverClient = new Client().setEndpoint(endpoint).setProject(projectId).setKey(apiKey);
    const tables = new TablesDB(serverClient);

    // Owner review actions are protected by a server-side user ID allowlist.
    if (body.action === "admin_list" || body.action === "admin_review") {
      const adminIds = (process.env.RYDGO_ADMIN_USER_IDS || "").split(",").map(x => x.trim()).filter(Boolean);
      if (!adminIds.includes(user.$id)) return res.json({ ok: false, message: "Owner access denied" }, 403);

      if (body.action === "admin_list") {
        const result = await tables.listRows({ databaseId, tableId: "driver_profiles", queries: [Query.orderDesc("$createdAt"), Query.limit(100)] });
        const drivers = await Promise.all(result.rows.map(async (driver: any) => {
          const vehicles = await tables.listRows({ databaseId, tableId: "vehicles", queries: [Query.equal("driver_user_id", driver.user_id)] });
          return { driver, vehicle: vehicles.rows[0] ?? null };
        }));
        return res.json({ ok: true, drivers });
      }

      const driverUserId = (body.driverUserId || "").trim();
      const decision = (body.decision || "").trim().toLowerCase();
      if (!driverUserId || !["approved", "rejected"].includes(decision)) {
        return res.json({ ok: false, message: "Invalid review request" }, 400);
      }
      const driver = await tables.getRow({ databaseId, tableId: "driver_profiles", rowId: driverUserId });
      if (driver.verification_status !== "pending") return res.json({ ok: false, message: "Application already reviewed" }, 409);

      await tables.updateRow({
        databaseId, tableId: "driver_profiles", rowId: driverUserId,
        data: { verification_status: decision, is_online: false },
      });
      const vehicles = await tables.listRows({ databaseId, tableId: "vehicles", queries: [Query.equal("driver_user_id", driverUserId)] });
      for (const vehicle of vehicles.rows) {
        await tables.updateRow({ databaseId, tableId: "vehicles", rowId: vehicle.$id, data: { verification_status: decision } });
      }
      if (decision === "approved") {
        await tables.updateRow({ databaseId, tableId: "profiles", rowId: driverUserId, data: { role: "driver" } });
      }
      log(`Owner reviewed driver application ${decision}: ${driverUserId}`);
      return res.json({ ok: true, status: decision });
    }

    // Normal driver application submission.
    const vehicleType = (body.vehicleType || "").trim().toLowerCase();
    const registrationNumber = (body.registrationNumber || "").trim().toUpperCase();
    const model = (body.model || "").trim();
    if (!allowedTypes.has(vehicleType)) return res.json({ ok: false, message: "Unsupported vehicle type" }, 400);
    if (!/^[A-Z0-9 -]{5,24}$/.test(registrationNumber)) return res.json({ ok: false, message: "Enter a valid registration number" }, 400);
    if (model.length > 80) return res.json({ ok: false, message: "Vehicle model is too long" }, 400);

    try {
      await tables.getRow({ databaseId, tableId: "driver_profiles", rowId: user.$id });
      return res.json({ ok: false, message: "A driver application already exists. Check its status." }, 409);
    } catch (e: any) {
      if (e.code !== 404) throw e;
    }

    await tables.createRow({
      databaseId, tableId: "driver_profiles", rowId: user.$id,
      data: { user_id: user.$id, verification_status: "pending", is_online: false, created_at: new Date().toISOString() },
    });
    await tables.createRow({
      databaseId, tableId: "vehicles", rowId: ID.unique(),
      data: { driver_user_id: user.$id, vehicle_type: vehicleType, registration_number: registrationNumber, model, verification_status: "pending" },
    });
    log(`Driver application received for user ${user.$id}`);
    return res.json({ ok: true, status: "pending", message: "Application submitted for review." });
  } catch (e: any) {
    error(e?.message || "Driver application failed");
    return res.json({ ok: false, message: "Could not complete request" }, 500);
  }
};
