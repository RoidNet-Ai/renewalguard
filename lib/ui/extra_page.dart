import 'package:material_ui/material_ui.dart';

import '../app.dart';

/// The second bespoke screen an app can have, next to its signature page.
///
/// The kit ships an empty one so every app compiles; an app that wants this
/// screen ships its own version of this file and the build copies it in.
class ExtraPage extends StatelessWidget {
  const ExtraPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(c.spec.nameEn)),
      body: const SizedBox.shrink(),
    );
  }
}
