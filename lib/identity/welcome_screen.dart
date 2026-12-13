import 'package:flutter/material.dart';

import '../design_system/adventure_theme.dart';
import '../learning_journey.dart';
import '../world_map_painter.dart';
import 'app_session.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, required this.session});
  final AppSession session;

  @override
  Widget build(BuildContext context) {
    final loading = session.stage == SessionStage.loading;
    return Scaffold(
      body: AdventureBackdrop(
        child: Stack(
          fit: StackFit.expand,
          children: [
            const IgnorePointer(
              child: ExcludeSemantics(
                child: Opacity(
                  opacity: .18,
                  child: CustomPaint(painter: WorldMapPainter()),
                ),
              ),
            ),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.auto_awesome,
                              color: AdventureColors.gold,
                              size: 36,
                            ),
                            const SizedBox(height: 24),
                            const Text(
                              'LEARNABLE · THE AETHER ARCHIPELAGO',
                              style: TextStyle(
                                color: AdventureColors.cyan,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Every journey begins with curiosity.',
                              style: Theme.of(context).textTheme.headlineLarge,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              session.api.isPreview
                                  ? 'Choose a traveler name and explore your learning world. This is a frontend preview; no account or password is required.'
                                  : 'Sign in to keep your learning progress and continue your adventure when you return.',
                            ),
                            if (session.api.isPreview) ...[
                              const SizedBox(height: 16),
                              const Text(
                                'FRONTEND PREVIEW',
                                style: TextStyle(
                                  color: AdventureColors.gold,
                                  fontSize: 12,
                                  letterSpacing: 1.5,
                                ),
                              ),
                            ],
                            const SizedBox(height: 24),
                            if (loading) ...[
                              const LinearProgressIndicator(
                                semanticsLabel: 'Restoring your account',
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'Finding your place in the archipelago…',
                              ),
                            ] else ...[
                              if (session.error != null) ...[
                                Semantics(
                                  liveRegion: true,
                                  child: Text(
                                    session.error!,
                                    style: TextStyle(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .error,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                TextButton.icon(
                                  onPressed: session.busy
                                      ? null
                                      : session.initialize,
                                  icon: const Icon(Icons.refresh),
                                  label: const Text('Retry connection'),
                                ),
                              ],
                              if (session.api.isPreview) ...[
                                TextFormField(
                                  initialValue: session.travelerName,
                                  maxLength: 60,
                                  textInputAction: TextInputAction.done,
                                  decoration: const InputDecoration(
                                    labelText: 'Traveler name',
                                    prefixIcon: Icon(Icons.person_outline),
                                  ),
                                  onChanged: session.setTravelerName,
                                  onFieldSubmitted: (_) => session.signIn(),
                                ),
                                const SizedBox(height: 20),
                              ],
                              if (session.api.supportsSignIn)
                                SizedBox(
                                  width: double.infinity,
                                  child: FilledButton.icon(
                                    onPressed: session.busy
                                        ? null
                                        : session.signIn,
                                    icon: Icon(
                                      session.api.isPreview
                                          ? Icons.explore_outlined
                                          : Icons.login,
                                    ),
                                    label: Text(
                                      session.busy
                                          ? 'Opening…'
                                          : session.api.isPreview
                                          ? 'Enter preview'
                                          : 'Sign in',
                                    ),
                                  ),
                                )
                              else
                                const Text(
                                  'Account sign-in is available in the web app. You can explore this device’s preview below.',
                                  style: TextStyle(
                                    color: AdventureColors.muted,
                                  ),
                                ),
                            ],
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton(
                                onPressed: session.busy
                                    ? null
                                    : session.explore,
                                child: Text(
                                  session.api.isPreview
                                      ? 'Explore as a guest'
                                      : 'Explore without signing in',
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              session.api.isPreview
                                  ? session.api.progressDescription
                                  : 'Guest progress stays in this session and is not transferred when you sign in.',
                              style: const TextStyle(
                                color: AdventureColors.muted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AccountDialog extends StatelessWidget {
  const AccountDialog({super.key, required this.session});
  final AppSession session;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([session, session.journey]),
      builder: (context, _) {
        final account = session.account;
        if (account == null) return const SizedBox.shrink();
        final journey = session.journey!;
        return AlertDialog(
          title: Text(account.name),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  session.api.isPreview
                      ? 'Your local preview profile'
                      : 'Your traveler account',
                ),
                if (session.api.isPreview) ...[
                  const SizedBox(height: 8),
                  Text(session.api.progressDescription),
                ],
                const SizedBox(height: 12),
                Text(
                  journey.introCompleted
                      ? journey.completionLabel
                      : 'Ready to save your learning progress.',
                ),
                if (journey.saveState == ProgressSaveState.failed) ...[
                  const Text(
                    'This completion has not been saved. Retry before signing out to keep it.',
                  ),
                  TextButton(
                    onPressed: journey.retrySave,
                    child: const Text('Retry saving'),
                  ),
                ],
                if (session.error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    session.error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
            FilledButton(
              onPressed:
                  session.busy || journey.saveState == ProgressSaveState.saving
                  ? null
                  : session.signOut,
              child: Text(
                session.busy
                    ? 'Leaving…'
                    : session.api.isPreview
                    ? 'Leave preview'
                    : 'Sign out',
              ),
            ),
          ],
        );
      },
    );
  }
}
