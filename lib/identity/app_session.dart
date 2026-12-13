import 'package:flutter/foundation.dart';

import '../learning_journey.dart';
import '../preview/studio.dart';
import 'learning_api.dart';
import 'preview_api.dart';

enum SessionStage { loading, welcome, preview, signedIn }

class AppSession extends ChangeNotifier {
  AppSession({required this.api, bool preview = false}) {
    if (preview) {
      stage = SessionStage.preview;
      journey = LearningJourney();
    }
  }

  final LearningApi api;
  SessionStage stage = SessionStage.loading;
  AccountSnapshot? account;
  LearningJourney? journey;
  PreviewStudio studio = PreviewStudio();
  String? error;
  bool busy = false;
  int _generation = 0;
  bool _disposed = false;

  String get navigationKey => '${stage.name}:${account?.id ?? ''}';

  String get travelerName => api is PreviewLearningApi
      ? (api as PreviewLearningApi).travelerName
      : 'Traveler';
  void setTravelerName(String value) {
    if (api is PreviewLearningApi) {
      (api as PreviewLearningApi).travelerName = value;
    }
  }

  void updateProfile(String name) {
    if (api is! PreviewLearningApi || account == null) return;
    final preview = api as PreviewLearningApi;
    preview.updateName(name);
    account = AccountSnapshot(
      id: account!.id,
      name: preview.travelerName,
      csrfToken: account!.csrfToken,
      introCompleted: journey?.introCompleted ?? false,
    );
    notifyListeners();
  }

  Future<void> initialize() async {
    final generation = ++_generation;
    stage = SessionStage.loading;
    error = null;
    notifyListeners();
    if (!api.supportsSignIn) {
      stage = SessionStage.welcome;
      notifyListeners();
      return;
    }
    try {
      final restored = await api.restore();
      if (_disposed || generation != _generation) return;
      if (restored == null) {
        _welcome();
        if (Uri.base.queryParameters['signin'] == 'failed') {
          error = 'Sign-in was not completed. Please try again.';
        }
      } else {
        account = restored;
        studio.dispose();
        final preview = api is PreviewLearningApi
            ? api as PreviewLearningApi
            : null;
        studio = PreviewStudio(
          initial: preview?.studioData,
          persist: preview?.saveStudio,
        );
        journey?.dispose();
        journey = LearningJourney(
          introCompleted: restored.introCompleted,
          savedLabel: () => api.savedProgressLabel,
          progressDescription: () => api.progressDescription,
          persistIntro: () async {
            try {
              await api.saveIntro(restored.csrfToken);
            } on ApiFailure catch (failure) {
              if (failure.sessionExpired &&
                  !_disposed &&
                  generation == _generation) {
                _welcome();
                error = failure.message;
                notifyListeners();
              }
              rethrow;
            }
          },
        );
        stage = SessionStage.signedIn;
      }
    } on ApiFailure catch (failure) {
      if (_disposed || generation != _generation) return;
      _welcome();
      error = failure.message;
    }
    if (!_disposed) notifyListeners();
  }

  void _welcome() {
    account = null;
    journey?.dispose();
    journey = null;
    stage = SessionStage.welcome;
    studio.dispose();
    studio = PreviewStudio();
  }

  void explore() {
    ++_generation;
    account = null;
    error = null;
    journey?.dispose();
    journey = LearningJourney();
    studio.dispose();
    studio = PreviewStudio();
    stage = SessionStage.preview;
    notifyListeners();
  }

  void leavePreview() {
    ++_generation;
    _welcome();
    error = null;
    notifyListeners();
  }

  Future<void> signIn() async {
    if (busy || !api.supportsSignIn) return;
    busy = true;
    error = null;
    notifyListeners();
    try {
      await api.signIn();
      if (api.isPreview && !_disposed) await initialize();
    } catch (_) {
      error = 'Could not open sign-in. Please try again.';
    }
    if (_disposed) return;
    busy = false;
    notifyListeners();
  }

  Future<void> signOut() async {
    if (busy ||
        account == null ||
        journey?.saveState == ProgressSaveState.saving) {
      return;
    }
    busy = true;
    error = null;
    notifyListeners();
    try {
      await api.signOut(account!.csrfToken);
      if (_disposed) return;
      ++_generation;
      _welcome();
    } on ApiFailure catch (failure) {
      if (_disposed) return;
      if (failure.sessionExpired) {
        ++_generation;
        _welcome();
      } else {
        error =
            'Could not sign out. You are still signed in; please try again.';
      }
    }
    if (_disposed) return;
    busy = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    ++_generation;
    journey?.dispose();
    studio.dispose();
    api.close();
    super.dispose();
  }
}
