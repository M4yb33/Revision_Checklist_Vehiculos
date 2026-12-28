import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app/routes/app_routes.dart';
import 'app/theme/app_theme.dart';
import 'core/network/api_client.dart';
import 'core/storage/secure_token_storage.dart';
import 'data/datasources/local/auth_local_datasource.dart';
import 'data/datasources/remote/auth_remote_datasource.dart';
import 'data/repositories/auth_repository_impl.dart';
import 'presentation/providers/auth_provider.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const VehicleInspectionApp());
}

/// Builds the default production [AuthProvider] wiring [ApiClient] auth callbacks
/// without creating circular dependencies between network and presentation layers.
AuthProvider createDefaultAuthProvider({TokenStorage? tokenStorage}) {
  AuthProvider? authProvider;
  final storage = tokenStorage ?? SecureTokenStorage();
  final apiClient = ApiClient(
    tokenStorage: storage,
    onUnauthorized: () => authProvider?.handleUnauthorized(),
    onPasswordChangeRequired: () => authProvider?.handlePasswordChangeRequired(),
  );
  final repository = AuthRepositoryImpl(
    remoteDataSource: AuthRemoteDataSourceImpl(apiClient: apiClient),
    localDataSource: AuthLocalDataSourceImpl(tokenStorage: storage),
  );
  authProvider = AuthProvider(repository: repository);
  return authProvider;
}

class VehicleInspectionApp extends StatelessWidget {
  const VehicleInspectionApp({
    super.key,
    this.authProvider,
    this.initialRoute = AppRoutes.splash,
  });

  final AuthProvider? authProvider;
  final String initialRoute;

  @override
  Widget build(BuildContext context) {
    final app = MaterialApp(
      title: 'Revisión de Vehículos',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      initialRoute: initialRoute,
      onGenerateRoute: AppRoutes.onGenerateRoute,
    );

    if (authProvider != null) {
      return ChangeNotifierProvider<AuthProvider>.value(
        value: authProvider!,
        child: app,
      );
    }

    return ChangeNotifierProvider<AuthProvider>(
      create: (_) => createDefaultAuthProvider(),
      child: app,
    );
  }
}
