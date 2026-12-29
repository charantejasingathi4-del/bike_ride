import { Client, Account, TablesDB } from "node-appwrite";

type Payload = { fullName?: string };

export default async ({ req, res, log, error }: any) => {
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
    const payload: Payload = req.bodyJson ?? {};
    const fullName = (payload.fullName || user.name || "").trim();
    if (!fullName) return res.json({ ok: false, message: "Full name is required" }, 400);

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
        email: user.email,
        role: "rider",
        preferred_language: "en",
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
