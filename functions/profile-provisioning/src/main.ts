import { Client, Account, TablesDB, ID } from "node-appwrite";

type Payload = {
  fullName?: string;
};

export default async ({ req, res, log, error }: any) => {
  try {
    const jwt = req.headers["x-appwrite-user-jwt"];
    if (!jwt) return res.json({ ok: false, message: "Authentication required" }, 401);

    const endpoint = process.env.APPWRITE_FUNCTION_API_ENDPOINT;
    const projectId = process.env.APPWRITE_FUNCTION_PROJECT_ID;
    const apiKey = process.env.RYDGO_SERVER_API_KEY;
    const databaseId = process.env.RYDGO_DATABASE_ID || "rydgo_main";
    if (!endpoint || !projectId || !apiKey) {
      error("Missing required server configuration");
      return res.json({ ok: false, message: "Server configuration incomplete" }, 500);
    }

    // Verify the caller's JWT with Appwrite; never trust a client-supplied user ID.
    const userClient = new Client().setEndpoint(endpoint).setProject(projectId).setJWT(jwt);
    const account = new Account(userClient);
    const user = await account.get();

    let payload: Payload = {};
    try { payload = req.bodyJson ?? {}; } catch { payload = {}; }
    const fullName = (payload.fullName || user.name || "").trim();
    if (!fullName) return res.json({ ok: false, message: "Full name is required" }, 400);

    // Server credential is used only after caller identity has been verified.
    const serverClient = new Client().setEndpoint(endpoint).setProject(projectId).setKey(apiKey);
    const tables = new TablesDB(serverClient);
    try {
      await tables.getRow({ databaseId, tableId: "profiles", rowId: user.$id });
      return res.json({ ok: true, profileId: user.$id, created: false });
    } catch (e: any) {
      if (e.code !== 404) throw e;
    }

    await tables.createRow({
      databaseId,
      tableId: "profiles",
      rowId: user.$id,
      data: {
        user_id: user.$id,
        full_name: fullName,
        created_at: new Date().toISOString(),
      },
    });
    log(`Provisioned profile for authenticated user ${user.$id}`);
    return res.json({ ok: true, profileId: user.$id, created: true });
  } catch (e: any) {
    error(e?.message || "Profile provisioning failed");
    return res.json({ ok: false, message: "Profile provisioning failed" }, 500);
  }
};
