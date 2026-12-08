import 'package:http/http.dart' as http;
import 'package:just_storage/just_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:news_online/app/app.dart';
import 'package:news_online/app/di.dart';
import 'package:news_online/app/platform/link_actions.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await startServices(
    storage: await JustStorage.standard(),
    httpClient: http.Client(),
    links: LinkActions.platform(),
  );
  runApp(const NewsOnlineApp());
}
