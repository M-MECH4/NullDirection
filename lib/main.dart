import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'config/app_config.dart';
import 'data/repositories/app_repository.dart';
import 'data/services/firebase_backend_service.dart';
import 'data/services/location_service.dart';
import 'firebase_options.dart';
import 'ui/core/app_theme.dart';
import 'ui/features/auth/view_models/auth_view_model.dart';
import 'ui/features/auth/views/login_screen.dart';
import 'ui/features/shell/views/main_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  final repository = AppRepository(
    backendService: FirebaseBackendService(),
    locationService: LocationService(),
  );

  runApp(NullDirectionApp(repository: repository));
}

class NullDirectionApp extends StatefulWidget {
  const NullDirectionApp({super.key, required this.repository});

  final AppRepository repository;

  @override
  State<NullDirectionApp> createState() => _NullDirectionAppState();
}

class _NullDirectionAppState extends State<NullDirectionApp> {
  late final AuthViewModel _authViewModel;

  @override
  void initState() {
    super.initState();
    _authViewModel = AuthViewModel(repository: widget.repository)..initialize();
  }

  @override
  void dispose() {
    _authViewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.buildLightTheme(),
      home: ListenableBuilder(
        listenable: _authViewModel,
        builder: (context, _) {
          if (_authViewModel.isInitializing) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }

          final user = _authViewModel.currentUser;
          if (user == null) {
            return LoginScreen(viewModel: _authViewModel);
          }

          return MainShell(
            key: ValueKey('shell_${user.id}'),
            repository: widget.repository,
            user: user,
            onLogout: _authViewModel.logout,
          );
        },
      ),
    );
  }
}
