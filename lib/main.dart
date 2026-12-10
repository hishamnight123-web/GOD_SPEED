import 'package:flutter/cupertino.dart';

import 'backend/backend.dart';
import 'backend/local_backend.dart';
import 'backend/supabase_backend.dart';
import 'screens/landing.dart';
import 'screens/shell.dart';
import 'state.dart';
import 'theme.dart';

// Set both with --dart-define to use the shared online database.
const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const _supabaseKey = String.fromEnvironment('SUPABASE_ANON_KEY');

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final Backend backend = _supabaseUrl.isEmpty || _supabaseKey.isEmpty
      ? LocalBackend()
      : SupabaseBackend(_supabaseUrl, _supabaseKey);
  final state = AppState(backend);
  state.boot();
  runApp(GodSpeedApp(state));
}

class GodSpeedApp extends StatelessWidget {
  const GodSpeedApp(this.state, {super.key});
  final AppState state;

  @override
  Widget build(BuildContext context) => AppScope(
        state: state,
        child: const CupertinoApp(
          title: 'GOD-SPEED',
          debugShowCheckedModeBanner: false,
          theme: appTheme,
          home: _Root(),
        ),
      );
}

class _Root extends StatelessWidget {
  const _Root();
  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    if (state.booting) return const CupertinoPageScaffold(child: Center(child: CupertinoActivityIndicator(radius: 16)));
    return state.user == null ? const LandingScreen() : const Shell();
  }
}
