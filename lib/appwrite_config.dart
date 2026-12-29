import 'package:appwrite/appwrite.dart';

/// Public Appwrite configuration only. Never add an API key or server secret here.
class RydgoBackend {
  static const endpoint = 'https://sgp.cloud.appwrite.io/v1';
  static const projectId = 'rydgo';
  static const databaseId = 'rydgo_main';

  static final Client client = Client()
    ..setEndpoint(endpoint)
    ..setProject(projectId)
    ..setSelfSigned(status: false);

  static final Account account = Account(client);
  static final TablesDB tables = TablesDB(client);
}
