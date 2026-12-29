import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/generated/app_localizations.dart';

/// Orpheus' mark: the lyre arc with its sound bars on the dark tile, copied
/// from Bifrost's rendered logo set (`logos/orpheus/dist/flutter`) into
/// `assets/brand/` (`mark.png`, with its 2.0x and 3.0x variants). The tile is
/// the same in both themes, so one image serves the light and the dark one.
const ImageProvider orpheusMark = AssetImage('assets/brand/mark.png');

/// The mark, then the application's name, at the head of the sidebar: the
/// only place the shell names the application.
///
/// One node for a screen reader, which reads the name: the mark is not read
/// out, since the name says it.
class OrpheusBrand extends StatelessWidget {
  /// Creates the brand.
  const OrpheusBrand({super.key});

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Image(
            image: orpheusMark,
            width: BifrostSpace.s32,
            height: BifrostSpace.s32,
            excludeFromSemantics: true,
          ),
          const SizedBox(width: BifrostSpace.s12),
          Flexible(
            child: Text(
              AppLocalizations.of(context).appTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ],
      ),
    );
  }
}
