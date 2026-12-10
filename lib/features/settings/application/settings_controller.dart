import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:blueprint_app/core/utils/app_logger.dart';
import 'package:blueprint_app/features/auth/domain/user_preferences.dart';
import 'package:blueprint_app/features/user_profile/application/user_profile_providers.dart';
import 'package:blueprint_app/features/user_profile/data/firebase_user_repository.dart';

part 'settings_controller.g.dart';

// keepAlive: SettingsScreen only ref.reads the notifier, so an auto-dispose
// provider would be disposed while a Firestore write is still in flight.
@Riverpod(keepAlive: true)
class SettingsController extends _$SettingsController {
  static const _log = AppLogger('SettingsController');

  @override
  FutureOr<void> build() {}

  Future<void> updateThemeMode(ThemeMode mode) async {
    final user = ref.read(currentUserProvider).value;
    if (user == null) return;
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final existing = await ref
          .read(userRepositoryProvider)
          .getUserStream(user.id)
          .first;
      final prefs = (existing?.preferences ?? const UserPreferences()).copyWith(
        themeMode: mode,
      );
      await ref.read(userRepositoryProvider).savePreferences(user.id, prefs);
      _log.info('Theme updated to ${mode.name}');
    });
  }

  Future<void> updateHaptics(bool enabled) async {
    final user = ref.read(currentUserProvider).value;
    if (user == null) return;
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final existing = await ref
          .read(userRepositoryProvider)
          .getUserStream(user.id)
          .first;
      final prefs = (existing?.preferences ?? const UserPreferences()).copyWith(
        hapticsEnabled: enabled,
      );
      await ref.read(userRepositoryProvider).savePreferences(user.id, prefs);
      _log.info('Haptics updated to $enabled');
    });
  }

  /// Saves the language preference. `null` means follow the device language.
  Future<void> updateLanguage(String? languageCode) async {
    final user = ref.read(currentUserProvider).value;
    if (user == null) return;
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final existing = await ref
          .read(userRepositoryProvider)
          .getUserStream(user.id)
          .first;
      final prefs = (existing?.preferences ?? const UserPreferences()).copyWith(
        languageCode: languageCode,
      );
      await ref.read(userRepositoryProvider).savePreferences(user.id, prefs);
      _log.info('Language updated to ${languageCode ?? 'system'}');
    });
  }

  // BEGIN_NOTIFICATIONS
  Future<void> updateNotificationTime(String? time) async {
    final user = ref.read(currentUserProvider).value;
    if (user == null) return;
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final existing = await ref
          .read(userRepositoryProvider)
          .getUserStream(user.id)
          .first;
      final prefs = (existing?.preferences ?? const UserPreferences()).copyWith(
        notificationTime: time,
      );
      await ref.read(userRepositoryProvider).savePreferences(user.id, prefs);
      _log.info('Notification time updated to $time');
    });
  }

  // END_NOTIFICATIONS
}
