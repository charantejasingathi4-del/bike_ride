import { Account, Client, Permission, Role, TablesDB } from "node-appwrite";

export default async ({ req, res, error }: any) => {
  try {
    const endpoint = process.env.APPWRITE_FUNCTION_API_ENDPOINT;
    const projectId = process.env.APPWRITE_FUNCTION_PROJECT_ID;
    const apiKey = req.headers["x-appwrite-key"];
    const jwt = req.headers["x-appwrite-user-jwt"];
    if (!endpoint || !projectId || !apiKey) return res.json({ ok: false, message: "Function server configuration is incomplete." }, 500);
    if (!jwt) return res.json({ ok: false, message: "Authentication required." }, 401);

    const account = new Account(new Client().setEndpoint(endpoint).setProject(projectId).setJWT(jwt));
    const user = await account.get();
    const db = new TablesDB(new Client().setEndpoint(endpoint).setProject(projectId).setKey(apiKey));
    const body = req.bodyJson ?? {};
    const suppliedName = typeof body.fullName === "string" ? body.fullName.trim() : "";
    const fullName = suppliedName || user.name || user.email.split("@")[0];
    if (!fullName || fullName.length > 120) return res.json({ ok: false, message: "Invalid profile name." }, 400);

    try {
      const existing = await db.getRow({ databaseId: "rydgo_main", tableId: "profiles", rowId: user.$id });
      return res.json({ ok: true, profile: existing, created: false });
    } catch (e: any) {
      if (e.code !== 404) throw e;
    }
    const row = await db.createRow({ databaseId: "rydgo_main", tableId: "profiles", rowId: user.$id, data: { user_id: user.$id, full_name: fullName, email: user.email, role: "rider", preferred_language: "en", created_at: new Date().toISOString() }, permissions: [Permission.read(Role.user(user.$id))] });
    return res.json({ ok: true, profile: row, created: true });
  } catch (e: any) {
    error(e?.stack ?? String(e));
    return res.json({ ok: false, message: e?.message ?? "Profile provisioning failed." }, 500);
  }
};
