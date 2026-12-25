import 'dart:async';

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/di/providers.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../data_export/presentation/your_data_section.dart';
import '../../playback/domain/queue_continuation.dart';

/// The preferences.
///
/// A dialog rather than a destination, because it is a handful of switches an
/// owner touches twice a year: a fourth entry in the navigation panel for it
/// would put it in front of them every session in exchange for nothing.
class PreferencesDialog extends ConsumerWidget {
  /// Creates the dialog.
  const PreferencesDialog({super.key});

  /// Opens it over [context].
  static Future<void> show(BuildContext context) => showDialog<void>(
    context: context,
    builder: (context) => const PreferencesDialog(),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final preferences = ref.watch(preferencesControllerProvider);
    final controller = ref.read(preferencesControllerProvider.notifier);

    return AlertDialog(
      title: Text(l10n.settingsTitle),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _Heading(text: l10n.settingsAppearance),
              DropdownButtonFormField<ThemeMode>(
                initialValue: preferences.themeMode,
                decoration: InputDecoration(labelText: l10n.settingsTheme),
                items: [
                  DropdownMenuItem(
                    value: ThemeMode.system,
                    child: Text(l10n.themeSystem),
                  ),
                  DropdownMenuItem(
                    value: ThemeMode.light,
                    child: Text(l10n.themeLight),
                  ),
                  DropdownMenuItem(
                    value: ThemeMode.dark,
                    child: Text(l10n.themeDark),
                  ),
                ],
                onChanged: (mode) => mode == null
                    ? null
                    : unawaited(controller.setThemeMode(mode)),
              ),
              const SizedBox(height: BifrostSpace.s16),
              DropdownButtonFormField<String>(
                // The system choice is a `null` locale, and a dropdown cannot
                // hold `null` as a distinct value alongside real ones — so the
                // languages are keyed by their tag and the empty string is
                // "follow the system".
                initialValue: preferences.locale?.toLanguageTag() ?? '',
                decoration: InputDecoration(labelText: l10n.settingsLanguage),
                items: [
                  DropdownMenuItem(value: '', child: Text(l10n.languageSystem)),
                  DropdownMenuItem(
                    value: 'en',
                    child: Text(l10n.languageEnglish),
                  ),
                  DropdownMenuItem(
                    value: 'pt-BR',
                    child: Text(l10n.languagePortuguese),
                  ),
                ],
                onChanged: (tag) => unawaited(
                  controller.setLocale(switch (tag) {
                    'en' => const Locale('en'),
                    'pt-BR' => const Locale('pt', 'BR'),
                    _ => null,
                  }),
                ),
              ),

              const SizedBox(height: BifrostSpace.s24),
              _Heading(text: l10n.settingsPlayback),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: preferences.opensPlayerOnPlay,
                title: Text(l10n.settingsOpensPlayerOnPlay),
                onChanged: (value) =>
                    unawaited(controller.setOpensPlayerOnPlay(value)),
              ),
              // A list rather than a switch: "keep going" has to say from
              // where, and four choices in one place read as one decision.
              DropdownButtonFormField<QueueContinuation>(
                initialValue: preferences.continuation,
                // Expanded so a long choice — the Portuguese ones are — is
                // cut short with an ellipsis instead of overflowing a narrow
                // dialog.
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: l10n.settingsQueueContinuation,
                ),
                items: [
                  for (final mode in QueueContinuation.values)
                    DropdownMenuItem(
                      value: mode,
                      child: Text(
                        overflow: TextOverflow.ellipsis,
                        switch (mode) {
                          QueueContinuation.stop => l10n.queueContinuationStop,
                          QueueContinuation.sameArtist =>
                            l10n.queueContinuationSameArtist,
                          QueueContinuation.sameGenre =>
                            l10n.queueContinuationSameGenre,
                          QueueContinuation.library =>
                            l10n.queueContinuationLibrary,
                        },
                      ),
                    ),
                ],
                onChanged: (mode) => mode == null
                    ? null
                    : unawaited(controller.setContinuation(mode)),
              ),
              const SizedBox(height: BifrostSpace.s8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: preferences.rescansAtStartup,
                title: Text(l10n.settingsRescansAtStartup),
                onChanged: (value) =>
                    unawaited(controller.setRescansAtStartup(value)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: preferences.showsAutoPlaylists,
                title: Text(l10n.autoPlaylistShow),
                // A subtitle for what the switch does not do: hidden, the
                // auto playlists are still being kept, so turning them back on
                // finds them where the owner's listening has taken them.
                subtitle: Text(
                  l10n.autoPlaylistShowDetail,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                isThreeLine: true,
                onChanged: (value) =>
                    unawaited(controller.setShowsAutoPlaylists(value)),
              ),

              const SizedBox(height: BifrostSpace.s24),
              _Heading(text: l10n.settingsLyrics),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: preferences.fetchesLyricsOnline,
                title: Text(l10n.settingsFetchesLyricsOnline),
                // The one switch here that carries a subtitle, because it is
                // the one that decides whether anything leaves the machine.
                // What it sends and what it writes are said in full, on the
                // screen where it is turned on, rather than left to a
                // changelog nobody reads.
                subtitle: Text(
                  l10n.settingsFetchesLyricsOnlineDetail,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                isThreeLine: true,
                onChanged: (value) =>
                    unawaited(controller.setFetchesLyricsOnline(value)),
              ),

              // Desktop only, because it is the only place it means
              // anything: an Android package is installed by the platform, and
              // this application has no business replacing one.
              if (ref.watch(hostPlatformProvider).isDesktop) ...[
                const SizedBox(height: BifrostSpace.s24),
                _Heading(text: l10n.settingsUpdates),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: preferences.checksForUpdatesOnStartup,
                  title: Text(l10n.settingsChecksForUpdatesOnStartup),
                  // Carries a subtitle for the reason the lyrics switch does:
                  // it is the other control here that decides whether anything
                  // leaves the machine, and what it sends is said where it is
                  // turned on.
                  subtitle: Text(
                    l10n.settingsChecksForUpdatesOnStartupDetail,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  isThreeLine: true,
                  onChanged: (value) => unawaited(
                    controller.setChecksForUpdatesOnStartup(value),
                  ),
                ),
              ],

              const SizedBox(height: BifrostSpace.s8),
              Text(l10n.settingsVolume, style: theme.textTheme.bodyMedium),
              Slider(
                value: preferences.volume,
                onChanged: (value) => unawaited(controller.setVolume(value)),
              ),

              // With the preferences it describes, above the entry that is
              // not one of them.
              if (preferences.unsaved) ...[
                const SizedBox(height: BifrostSpace.s8),
                Text(
                  l10n.settingsUnsaved,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ],

              const SizedBox(height: BifrostSpace.s24),
              const YourDataSection(),
            ],
          ),
        ),
      ),
      actions: [
        // One button, and it closes: every control in here applies the moment
        // it is touched, so there is nothing to accept and nothing to cancel.
        FilledButton(
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.done),
        ),
      ],
    );
  }
}

/// A heading over a group of preferences.
class _Heading extends StatelessWidget {
  const _Heading({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: BifrostSpace.s8),
      child: Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }
}
