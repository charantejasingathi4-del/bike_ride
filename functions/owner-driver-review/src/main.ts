import { Client, Account, TablesDB, Query } from "node-appwrite";

type Body = { action?: string; driverUserId?: string; decision?: string; note?: string };

export default async ({ req, res, error, log }: any) => {
  try {
    const jwt = req.headers["x-appwrite-user-jwt"];
    if (!jwt) return res.json({ ok: false, message: "Authentication required" }, 401);
    const endpoint = process.env.APPWRITE_FUNCTION_API_ENDPOINT;
    const projectId = process.env.APPWRITE_FUNCTION_PROJECT_ID;
    const apiKey = process.env.APPWRITE_FUNCTION_API_KEY;
    const databaseId = process.env.RYDGO_DATABASE_ID || "rydgo_main";
    const adminIds = (process.env.RYDGO_ADMIN_USER_IDS || "").split(",").map(x => x.trim()).filter(Boolean);
    if (!endpoint || !projectId || !apiKey || adminIds.length === 0) {
      error("Admin function is not configured");
      return res.json({ ok: false, message: "Owner access is not configured yet." }, 503);
    }

    const userClient = new Client().setEndpoint(endpoint).setProject(projectId).setJWT(jwt);
    const user = await new Account(userClient).get();
    if (!adminIds.includes(user.$id)) return res.json({ ok: false, message: "Owner access denied" }, 403);

    const body: Body = req.bodyJson ?? {};
    const serverClient = new Client().setEndpoint(endpoint).setProject(projectId).setKey(apiKey);
    const tables = new TablesDB(serverClient);

    if (body.action === "list") {
      const result = await tables.listRows({ databaseId, tableId: "driver_profiles", queries: [] });
      const drivers = await Promise.all(result.rows.map(async (driver: any) => {
        let vehicle = null;
        try {
          const vehicles = await tables.listRows({ databaseId, tableId: "vehicles", queries: [Query.equal("driver_user_id", driver.user_id)]});
          vehicle = vehicles.rows[0] ?? null;
        } catch { /* Keep the driver row visible even if vehicle lookup fails. */ }
        return { driver, vehicle };
      }));
      return res.json({ ok: true, drivers });
    }

    const driverUserId = (body.driverUserId || "").trim();
    const decision = (body.decision || "").trim().toLowerCase();
    if (!driverUserId || !["approved", "rejected"].includes(decision)) {
      return res.json({ ok: false, message: "Invalid review request" }, 400);
    }
    const driver = await tables.getRow({ databaseId, tableId: "driver_profiles", rowId: driverUserId });
    if (driver.verification_status !== "pending") {
      return res.json({ ok: false, message: "This application has already been reviewed." }, 409);
    }
    await tables.updateRow({
      databaseId, tableId: "driver_profiles", rowId: driverUserId,
      data: {
        verification_status: decision,
        is_online: false,
      },
    });
    const vehicles = await tables.listRows({ databaseId, tableId: "vehicles", queries: [Query.equal("driver_user_id", driverUserId)] });
    for (const vehicle of vehicles.rows) {
      await tables.updateRow({ databaseId, tableId: "vehicles", rowId: vehicle.$id, data: { verification_status: decision } });
    }
    if (decision === "approved") {
      await tables.updateRow({ databaseId, tableId: "profiles", rowId: driverUserId, data: { role: "driver" } });
    }
    log(`Driver application ${decision}: ${driverUserId}`);
    return res.json({ ok: true, status: decision });
  } catch (e: any) {
    error(e?.message || "Owner review failed");
    return res.json({ ok: false, message: "Could not complete owner review" }, 500);
  }
};
