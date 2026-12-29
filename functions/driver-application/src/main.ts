import { Client, Account, TablesDB, ID } from "node-appwrite";

type Application = {
  vehicleType?: string;
  registrationNumber?: string;
  model?: string;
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
    const body: Application = req.bodyJson ?? {};
    const vehicleType = (body.vehicleType || "").trim().toLowerCase();
    const registrationNumber = (body.registrationNumber || "").trim().toUpperCase();
    const model = (body.model || "").trim();

    if (!allowedTypes.has(vehicleType)) {
      return res.json({ ok: false, message: "Unsupported vehicle type" }, 400);
    }
    if (!/^[A-Z0-9 -]{5,24}$/.test(registrationNumber)) {
      return res.json({ ok: false, message: "Enter a valid registration number" }, 400);
    }
    if (model.length > 80) return res.json({ ok: false, message: "Vehicle model is too long" }, 400);

    const serverClient = new Client().setEndpoint(endpoint).setProject(projectId).setKey(apiKey);
    const tables = new TablesDB(serverClient);
    try {
      await tables.getRow({ databaseId, tableId: "driver_profiles", rowId: user.$id });
      return res.json({ ok: false, message: "A driver application already exists. Check its status." }, 409);
    } catch (e: any) {
      if (e.code !== 404) throw e;
    }

    const now = new Date().toISOString();
    await tables.createRow({
      databaseId,
      tableId: "driver_profiles",
      rowId: user.$id,
      data: {
        user_id: user.$id,
        verification_status: "pending",
        is_online: false,
        created_at: now,
      },
    });
    await tables.createRow({
      databaseId,
      tableId: "vehicles",
      rowId: ID.unique(),
      data: {
        driver_user_id: user.$id,
        vehicle_type: vehicleType,
        registration_number: registrationNumber,
        model,
        verification_status: "pending",
      },
    });

    log(`Driver application received for user ${user.$id}`);
    return res.json({ ok: true, status: "pending", message: "Application submitted for review." });
  } catch (e: any) {
    error(e?.message || "Driver application failed");
    return res.json({ ok: false, message: "Could not submit driver application" }, 500);
  }
};
