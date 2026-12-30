import 'package:anilord/core/constants/storage_keys.dart';
import 'package:anilord/core/router/app_router.dart';
import 'package:anilord/features/notifications/domain/notification_target.dart';
import 'package:anilord/features/splash/presentation/splash_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<SharedPreferences> _prefs(Map<String, Object> values) async {
  SharedPreferences.setMockInitialValues(values);
  return SharedPreferences.getInstance();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the splash mark is the native Android 12 icon window', () {
    // The same window the native splash icon is drawn in, in dp.
    expect(SplashScreen.iconWindow, 288);
    // The decision never waits for more than two seconds.
    expect(SplashScreen.maxWait, const Duration(seconds: 2));
  });

  test('first run goes to setup regardless of the auth hint', () async {
    expect(
      splashDestination(
        preferences: await _prefs(<String, Object>{
          StorageKeys.lastAuthKind: LastAuthKind.account,
        }),
      ),
      AppRoutes.setup,
    );
  });

  test('the local hint picks the entrance without any network state', () async {
    expect(
      splashDestination(
        preferences: await _prefs(<String, Object>{
          StorageKeys.setupDone: true,
          StorageKeys.lastAuthKind: LastAuthKind.account,
        }),
      ),
      AppRoutes.latest,
    );
    expect(
      splashDestination(
        preferences: await _prefs(<String, Object>{
          StorageKeys.setupDone: true,
          StorageKeys.lastAuthKind: LastAuthKind.guest,
          StorageKeys.lastTab: 2,
        }),
      ),
      AppRoutes.library,
    );
    expect(
      splashDestination(
        preferences: await _prefs(<String, Object>{
          StorageKeys.setupDone: true,
          StorageKeys.lastAuthKind: LastAuthKind.guest,
          StorageKeys.lastTab: 99,
        }),
      ),
      AppRoutes.settings,
    );
    expect(
      splashDestination(
        preferences: await _prefs(<String, Object>{
          StorageKeys.setupDone: true,
          StorageKeys.lastAuthKind: LastAuthKind.signedOut,
          StorageKeys.lastTab: 2,
        }),
      ),
      AppRoutes.signIn,
    );
    // An older install has no hint: a stored account scope means an account.
    expect(
      splashDestination(
        preferences: await _prefs(<String, Object>{
          StorageKeys.setupDone: true,
          StorageKeys.sessionScope: 'user:u1',
        }),
      ),
      AppRoutes.latest,
    );
    expect(
      splashDestination(
        preferences: await _prefs(<String, Object>{StorageKeys.setupDone: true}),
      ),
      AppRoutes.signIn,
    );
  });

  test('a tapped notification target wins', () async {
    expect(
      splashDestination(
        preferences: await _prefs(<String, Object>{
          StorageKeys.setupDone: true,
          StorageKeys.lastAuthKind: LastAuthKind.signedOut,
        }),
        target: const NotificationTarget(AppRoutes.notifications),
      ),
      AppRoutes.notifications,
    );
  });
}
