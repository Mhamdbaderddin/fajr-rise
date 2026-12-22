import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'app/controller.dart';
import 'app/theme.dart';
import 'data/app_data.dart';
import 'data/prayer_api.dart';
import 'features/onboarding_screen.dart';
import 'features/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await AppStore.open();
  final controller = AppController(
    data: store.load(),
    save: store.save,
    api: PrayerApi(http.Client()),
  );
  WidgetsBinding.instance.addObserver(controller);
  runApp(FajrRiseApp(controller: controller));
  await controller.refresh();
}

class FajrRiseApp extends StatelessWidget {
  const FajrRiseApp({super.key, required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) => AppScope(
    controller: controller,
    child: Builder(
      builder: (context) {
        final data = AppScope.of(context).data;
        return MaterialApp(
          title: 'FajrRise',
          debugShowCheckedModeBanner: false,
          theme: appTheme(Brightness.light),
          darkTheme: appTheme(Brightness.dark),
          themeMode: ThemeMode.values.byName(data.theme),
          // Arabic also switches the whole layout to right-to-left.
          locale: Locale(data.language),
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: data.onboarded ? const Shell() : const OnboardingScreen(),
        );
      },
    ),
  );
}
