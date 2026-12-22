import 'package:material_ui/material_ui.dart';

import '../app/controller.dart';
import '../platform/alarm_engine.dart';
import 'challenge_screen.dart';
import 'home_screen.dart';
import 'routine_screen.dart';
import 'settings_screen.dart';
import 'sleep_screen.dart';
import 'stats_screen.dart';

/// The four main tabs. Also opens the challenge when one is waiting.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;
  AppController? _controller;
  bool _challengeOpen = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final c = AppScope.of(context);
    if (_controller != c) {
      _controller?.removeListener(_check);
      _controller = c..addListener(_check);
      WidgetsBinding.instance.addPostFrameCallback((_) => _check());
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_check);
    super.dispose();
  }

  Future<void> _check() async {
    final c = _controller!;
    final routine = c.routineDay;
    if (routine != null && mounted) {
      c.routineDay = null;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => RoutineScreen(day: routine)),
      );
      return;
    }
    final day = c.challengeDay;
    if (_challengeOpen || day == null || !mounted) return;
    _challengeOpen = true;
    try {
      if (c.report?.engine == AlarmEngineKind.androidAlarm &&
          await c.native.isRinging()) {
        // Android's own alarm screen handles a ringing alarm.
        await c.native.openRinging();
      } else if (mounted) {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            fullscreenDialog: true,
            builder: (_) => ChallengeScreen(day: day),
          ),
        );
      }
    } finally {
      _challengeOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Scaffold(
      body: SafeArea(
        child: switch (_tab) {
          0 => const HomeScreen(),
          1 => const SleepScreen(),
          2 => const StatsScreen(),
          _ => const SettingsScreen(),
        },
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          for (final (icon, key) in [
            (Icons.wb_twilight, 'home'),
            (Icons.bedtime_outlined, 'sleep'),
            (Icons.insights, 'stats'),
            (Icons.settings_outlined, 'settings'),
          ])
            NavigationDestination(icon: Icon(icon), label: s.t(key)),
        ],
      ),
    );
  }
}
