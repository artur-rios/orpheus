import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../domain/shell_destination.dart';

/// How each destination presents itself.
///
/// An extension in the presentation layer rather than fields on the enum: an
/// icon and a localized label are what this destination *looks like*, and the
/// domain has no business holding either.
extension ShellDestinationPresentation on ShellDestination {
  /// The icon in the navigation panel.
  IconData get icon => switch (this) {
    ShellDestination.music => Icons.library_music_outlined,
    ShellDestination.genres => Icons.category_outlined,
    ShellDestination.playlists => Icons.playlist_play_outlined,
    ShellDestination.queue => Icons.queue_music_outlined,
    ShellDestination.folders => Icons.folder_outlined,
  };

  /// The icon shown for the selected destination.
  IconData get selectedIcon => switch (this) {
    ShellDestination.music => Icons.library_music,
    ShellDestination.genres => Icons.category,
    ShellDestination.playlists => Icons.playlist_play,
    ShellDestination.queue => Icons.queue_music,
    ShellDestination.folders => Icons.folder,
  };

  /// The localized label, in the panel and as the content area's heading.
  String label(AppLocalizations l10n) => switch (this) {
    ShellDestination.music => l10n.destinationMusic,
    ShellDestination.genres => l10n.destinationGenres,
    ShellDestination.playlists => l10n.playlistTab,
    ShellDestination.queue => l10n.destinationQueue,
    ShellDestination.folders => l10n.destinationFolders,
  };
}
