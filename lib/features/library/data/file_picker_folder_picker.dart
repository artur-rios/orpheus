import 'package:file_picker/file_picker.dart';

import '../domain/library_access.dart';

/// [FolderPicker] over `file_picker`.
///
/// The platform's own dialog on all three targets — the Windows and GTK folder
/// choosers, and the Android document picker — which is what makes a folder
/// the owner chose one they recognise rather than a path they had to type.
class FilePickerFolderPicker implements FolderPicker {
  /// Creates the picker.
  const FilePickerFolderPicker();

  // file_picker 13.6 deprecates `getDirectoryPath` for `pickDirectory`, which
  // answers a Uri: a `content://` one on Android, where a path is often not
  // readable. The library-folder flow takes a path today, so moving is a
  // change to that flow (how an Android folder is kept and read), not a
  // rename. Until then this is the same call as before.
  @override
  // ignore: deprecated_member_use
  Future<String?> pickFolder() => FilePicker.getDirectoryPath();
}
