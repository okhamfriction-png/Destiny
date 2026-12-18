import 'apercu/notes_apercu.dart';
import 'main.dart' as appli;

/// L'appli avec Destiny Note ouvert sur des données d'essai (rien ne part
/// sur GitHub) : pour regarder un écran avant de publier.
/// `flutter build web -t lib/main_apercu.dart -o build/apercu`
Future<void> main() async {
  appli.notesApercu = notesDApercu;
  await appli.main();
}
