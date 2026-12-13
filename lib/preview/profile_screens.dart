import 'package:flutter/material.dart';

import '../design_system/adventure_page.dart';
import '../design_system/adventure_theme.dart';
import '../identity/app_session.dart';
import '../identity/welcome_screen.dart';
import 'staff_screens.dart';

class TravelerScreen extends StatefulWidget {
  const TravelerScreen({super.key, required this.session});
  final AppSession session;
  @override
  State<TravelerScreen> createState() => _TravelerScreenState();
}

class _TravelerScreenState extends State<TravelerScreen> {
  late final _name = TextEditingController(
    text: widget.session.account?.name ?? 'Guest traveler',
  );
  bool _saved = false;
  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.session.studio,
    builder: (context, _) => AdventurePage(
      title: 'Traveler profile',
      realm: AdventureRealm.traveler,
      chapter: 'YOUR PROFILE · THE STORY SO FAR',
      heading: 'Meet the maker.',
      width: 760,
      children: [
        const PreviewBadge(),
        const SizedBox(height: 24),
        StudioPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CircleAvatar(
                radius: 36,
                backgroundColor: AdventureColors.raised,
                child: Icon(
                  Icons.auto_awesome,
                  color: AdventureColors.gold,
                  size: 32,
                ),
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _name,
                maxLength: 60,
                decoration: const InputDecoration(labelText: 'Traveler name'),
                enabled: widget.session.account != null,
                onChanged: (_) => setState(() => _saved = false),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: widget.session.account == null
                    ? null
                    : () {
                        widget.session.updateProfile(_name.text);
                        setState(() => _saved = true);
                      },
                child: const Text('Save profile'),
              ),
              if (_saved)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Text(
                    'Preview profile updated',
                    style: TextStyle(color: AdventureColors.success),
                  ),
                ),
              if (widget.session.account == null)
                const Text(
                  'Enter a preview profile from the welcome screen to personalize your name.',
                ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 24,
          runSpacing: 16,
          children: [
            _stat(
              '${widget.session.studio.projects.length}',
              'Projects',
              Icons.handyman_outlined,
            ),
            _stat(
              '${widget.session.studio.demoXp}',
              'Demo XP',
              Icons.workspace_premium_outlined,
            ),
            _stat(
              '${widget.session.studio.portfolio.length}',
              'Showcase entries',
              Icons.flare,
            ),
          ],
        ),
        const SizedBox(height: 24),
        const LumaNote(
          message: 'Your work tells the story. Keep experimenting, and choose what you want your beacon to show.',
        ),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push<void>(
            MaterialPageRoute(
              builder: (_) => SettingsScreen(session: widget.session),
            ),
          ),
          icon: const Icon(Icons.tune),
          label: const Text('Preferences'),
        ),
        const SizedBox(height: 12),
        if (widget.session.account != null)
          TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => AccountDialog(session: widget.session),
            ),
            child: const Text('Preview profile controls'),
          ),
      ],
    ),
  );
  Widget _stat(String value, String label, IconData icon) => SizedBox(
    width: 180,
    child: StudioPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AdventureColors.gold, size: 28),
          const SizedBox(height: 16),
          Text(value, style: Theme.of(context).textTheme.headlineMedium),
          Text(label, style: const TextStyle(color: AdventureColors.muted)),
        ],
      ),
    ),
  );
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.session});
  final AppSession session;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session.studio,
    builder: (context, _) => AdventurePage(
      title: 'Preferences',
      realm: AdventureRealm.traveler,
      chapter: 'TRAVELER SETTINGS · MAKE YOURSELF AT HOME',
      heading: 'An adventure at your pace.',
      width: 760,
      children: [
        StudioPanel(
          child: Column(
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Reduce motion'),
                subtitle: const Text(
                  'Pause decorative and fan animation. System accessibility preferences are also respected.',
                ),
                value: session.studio.reduceMotion,
                onChanged: (value) =>
                    session.studio.setPreferences(motion: value),
              ),
              const Divider(),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Larger reading text'),
                subtitle: const Text(
                  'Increase text size throughout the frontend.',
                ),
                value: session.studio.largeText,
                onChanged: (value) =>
                    session.studio.setPreferences(text: value),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        StudioPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Your preview data',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Text(
                session.account == null
                    ? 'Guest changes remain in this session.'
                    : session.api.progressDescription,
              ),
              const SizedBox(height: 8),
              const Text(
                'Projects, snapshots, example results, and showcase entries are local preview data. Nothing is sent to a server or made public.',
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        StudioPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Staff screen previews',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text(
                'Explore the publishing and run-support interfaces with the same local demo data. This does not grant a real staff role.',
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) =>
                            ContentStudioScreen(studio: session.studio),
                      ),
                    ),
                    icon: const Icon(Icons.edit_note),
                    label: const Text('Content studio'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) =>
                            RunMonitorScreen(studio: session.studio),
                      ),
                    ),
                    icon: const Icon(Icons.monitor_heart_outlined),
                    label: const Text('Run monitor'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
