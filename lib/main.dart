import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:go_router/go_router.dart';
import 'package:scroll_edge_fade/scroll_edge_fade.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import 'package:employeeos/core/index.dart';

void main() {
  runZonedGuarded(() async {
    final widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
    FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);

    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      if (AuthErrorHandler.handleUnhandledError(error, stack)) {
        return true;
      }
      if (error is RemoteDataException) {
        if (kDebugMode) {
          debugPrint('[RemoteDataException] ${error.message}');
        }
        return true;
      }
      FlutterError.presentError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
      return true;
    };

    PlatformDispatcher.instance.onPlatformConfigurationChanged = () {};
    await dotenv.load(fileName: '.env');
    await supabase.Supabase.initialize(
      url: dotenv.env['VITE_SUPABASE_URL'] ?? '',
      anonKey: dotenv.env['VITE_SUPABASE_ANON_KEY'] ?? '',
    );
    final themeBloc = await ThemeBloc.create();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(
      systemOverlayStyleFor(themeBloc.state.brightness),
    );
    await initDependencies();
    runApp(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<AuthRepository>(
            create: (_) => AuthRepository(supabase.Supabase.instance.client),
          ),
          RepositoryProvider<UserInfoService>(
            create: (_) => UserInfoService(),
          ),
          RepositoryProvider<UserAccountSyncService>(
            create: (context) => UserAccountSyncService(
              context.read<AuthRepository>(),
              context.read<UserInfoService>(),
            ),
          ),
          RepositoryProvider<UserCreationService>(
            create: (context) => UserCreationService(
              context.read<AuthRepository>(),
              context.read<UserInfoService>(),
            ),
          ),
        ],
        child: MultiBlocProvider(
          providers: [
            BlocProvider.value(value: themeBloc),
            BlocProvider(
              create: (context) => AuthBloc(
                context.read<AuthRepository>(),
                context.read<UserInfoService>(),
              ),
            ),
            // Not lazy: must start listening at launch to catch the share
            // that opened the app.
            BlocProvider(
              create: (_) => ShareCubit()..start(),
              lazy: false,
            ),
          ],
          child: const MyApp(),
        ),
      ),
    );
  }, (Object error, StackTrace stack) {
    if (AuthErrorHandler.handleUnhandledError(error, stack)) {
      return;
    }
    if (error is RemoteDataException) {
      if (kDebugMode) {
        debugPrint('[RemoteDataException] ${error.message}');
      }
      return;
    }
    FlutterError.presentError(
      FlutterErrorDetails(exception: error, stack: stack),
    );
  });
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _router = AppRouterFactory.create(context.read<AuthBloc>());
    _removeNativeSplashIfAuthResolved(context.read<AuthBloc>().state);
  }

  void _removeNativeSplashIfAuthResolved(AuthState authState) {
    if (authState is! AuthInitial && authState is! AuthLoading) {
      FlutterNativeSplash.remove();
    }
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listenWhen: (_, current) =>
          current is! AuthInitial && current is! AuthLoading,
      listener: (_, authState) => _removeNativeSplashIfAuthResolved(authState),
      child: ShareAppListener(
        navigatorKey: _router.routerDelegate.navigatorKey,
        child: BlocConsumer<ThemeBloc, ThemeState>(
          listenWhen: (previous, current) =>
              previous.brightness != current.brightness,
          listener: (_, state) {
            SystemChrome.setSystemUIOverlayStyle(
              systemOverlayStyleFor(state.brightness),
            );
          },
          builder: (context, state) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: systemOverlayStyleFor(state.brightness),
            child: AnimatedTheme(
              data: buildTheme(
                preset: state.preset,
                brightness: state.brightness,
              ),
              duration: const Duration(milliseconds: 100),
              child: MaterialApp.router(
                title: 'EmployeeOS',
                debugShowCheckedModeBanner: false,
                theme: state.themeData,
                routerConfig: _router,
                scrollBehavior: const ScrollEdgeFadeBehavior(),
                localizationsDelegates: const [
                  GlobalMaterialLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                  FlutterQuillLocalizations.delegate,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
