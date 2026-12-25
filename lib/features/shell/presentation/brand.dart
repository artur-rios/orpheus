import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/generated/app_localizations.dart';

/// The application's name at the head of the sidebar, the only place the
/// shell names the application.
///
/// One node for a screen reader, which reads the name.
class OrpheusBrand extends StatelessWidget {
  /// Creates the brand.
  const OrpheusBrand({super.key});

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Text(
        AppLocalizations.of(context).appTitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.titleMedium,
      ),
    );
  }
}
