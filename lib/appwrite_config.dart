import 'package:appwrite/appwrite.dart';

/// Public Appwrite project configuration. Never add API keys here.
class RydgoBackend {
  static const endpoint = 'https://cloud.appwrite.io/v1';
  static const projectId = 'rydgo';
  static const databaseId = 'rydgo_main';

  static final Client client = Client()
    ..setEndpoint(endpoint)
    ..setProject(projectId)
    ..setSelfSigned(status: false);

  static final Account account = Account(client);
  static final TablesDB tables = TablesDB(client);
}
