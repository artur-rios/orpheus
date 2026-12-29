/// The platform shells: the Android, Linux and Windows runners and the
/// installers, with the icon set Bifrost renders for Orpheus. Only some of
/// those builds run on a pull request, so these tests read the files and keep
/// what the others would show true.
library;

import 'dart:io';

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/icon_fingerprints.dart';

/// [color] as Android writes it, `#RRGGBB`.
String _hex(Color color) =>
    '#${(color.toARGB32() & 0xffffff).toRadixString(16).padLeft(6, '0')}'
        .toUpperCase();

/// Every file under [directory], or none where it does not exist.
Iterable<File> _filesUnder(String directory) =>
    Directory(directory).existsSync()
    ? Directory(directory).listSync(recursive: true).whereType<File>()
    : const <File>[];

void main() {
  group('The icon set', () {
    test(
      'GivenTheIconSetCopiedFromBifrost_WhenEachFileIsRead'
      '_ThenItsLengthAndFingerprintAreBifrosts',
      () {
        expect(iconFingerprints.keys.toSet(), iconSources.keys.toSet());
        for (final MapEntry(key: path, value: pinned)
            in iconFingerprints.entries) {
          expect(File(path).existsSync(), isTrue, reason: path);
          final bytes = iconBytes(path);
          expect(bytes.length, pinned.length, reason: path);
          expect(fingerprint(bytes), pinned.fnv, reason: path);
        }
      },
    );

    test(
      'GivenTheDesignSystemCheckedOutBesideThisRepository'
      '_WhenEachIconFileIsComparedWithItsSource_ThenTheBytesAreEqual',
      () {
        final dist = Directory('../bifrost/logos/orpheus/dist');
        if (!dist.existsSync()) {
          // Said, not passed in silence: this compared nothing. The pinned
          // fingerprints above are the guarantee wherever Bifrost is absent,
          // as on CI.
          markTestSkipped(
            'No Bifrost icon set at ${dist.path}: the icons were checked by '
            'their pinned fingerprints only',
          );
          return;
        }

        for (final MapEntry(key: path, value: source) in iconSources.entries) {
          final original = File('${dist.path}/$source');
          expect(original.existsSync(), isTrue, reason: source);
          expect(iconBytes(path), original.readAsBytesSync(), reason: path);
        }
      },
    );

    test(
      'GivenTheIconsMakeIconPyDrew_WhenTheShellsAreRead'
      '_ThenNoneOfItsFilesRemain',
      () {
        expect(File('packaging/icon/make_icon.py').existsSync(), isFalse);
        expect(File('packaging/icon/orpheus.png').existsSync(), isFalse);
        // The notification's own vector, which the PNGs replace: two
        // resources of one name would leave which is drawn to the density.
        expect(
          File('$androidRes/drawable/ic_notification.xml').existsSync(),
          isFalse,
        );
        final files = [
          ..._filesUnder(androidRes),
          ..._filesUnder('windows/runner/resources'),
          ..._filesUnder('linux/runner/resources'),
          ..._filesUnder('assets/brand'),
          ..._filesUnder('packaging'),
        ];
        expect(files, isNotEmpty);
        for (final file in files) {
          expect(
            makeIconOutputs,
            isNot(contains(fingerprint(file.readAsBytesSync()))),
            reason: file.path,
          );
        }
      },
    );
  });

  group('The Android shell', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();

    test(
      'GivenTheAdaptiveIcon_WhenItIsRead'
      '_ThenItNamesABackgroundAForegroundAndAMonochromeLayerOfItsOwn',
      () {
        final xml = File(adaptiveIcon).readAsStringSync();
        final background = File(
          '$androidRes/values/ic_launcher_background.xml',
        ).readAsStringSync();

        expect(xml, contains('<adaptive-icon'));
        expect(
          xml,
          contains(
            '<background android:drawable="@color/ic_launcher_background"/>',
          ),
        );
        expect(
          xml,
          contains(
            '<foreground android:drawable="@mipmap/ic_launcher_foreground"/>',
          ),
        );
        expect(
          xml,
          contains(
            '<monochrome android:drawable="@mipmap/ic_launcher_monochrome"/>',
          ),
        );
        expect(background, contains('name="ic_launcher_background"'));
        // Bifrost's logo tile, in Android's upper case.
        expect(background, contains('>${_hex(bifrostLogoTile)}<'));
      },
    );

    test(
      'GivenEachDensity_WhenItsIconsAreRead'
      '_ThenTheLegacyIconIs48DpTheLayers108DpAndTheNotificationIcon24Dp',
      () {
        expect(androidScale.keys, androidDensities);
        for (final MapEntry(key: density, value: factor)
            in androidScale.entries) {
          for (final (path, dp) in [
            for (final layer in androidLayers)
              (
                '$androidRes/mipmap-$density/$layer.png',
                layer == 'ic_launcher' ? 48 : 108,
              ),
            ('$androidRes/drawable-$density/ic_notification.png', 24),
          ]) {
            final file = File(path);
            expect(file.existsSync(), isTrue, reason: path);
            final side = (dp * factor).round();
            expect(pngSize(file.readAsBytesSync()), (side, side), reason: path);
          }
        }
      },
    );

    test(
      'GivenTheManifestAndTheMediaSession_WhenTheyAreRead'
      '_ThenTheyStillNameTheLauncherIconAndTheNotificationIcon',
      () {
        final session = File(
          'lib/features/playback/data/audio_service_media_session.dart',
        ).readAsStringSync();
        final keep = File('$androidRes/raw/keep.xml').readAsStringSync();

        expect(manifest, contains('android:icon="@mipmap/ic_launcher"'));
        expect(
          session,
          contains("androidNotificationIcon: 'drawable/ic_notification'"),
        );
        // Named only as a string, so kept from the resource shrinker.
        expect(keep, contains('@drawable/ic_notification'));
      },
    );

    test(
      'GivenTheManifestAndTheBuild_WhenTheyAreRead'
      '_ThenTheLabelAndTheIdentityAreAsTheyWere',
      () {
        final gradle = File('android/app/build.gradle.kts').readAsStringSync();

        expect(manifest, contains('android:label="Orpheus"'));
        expect(gradle, contains('namespace = "io.github.artur_rios.orpheus"'));
        expect(
          gradle,
          contains('applicationId = "io.github.artur_rios.orpheus"'),
        );
      },
    );
  });

  group('The desktop shells', () {
    test(
      'GivenTheLinuxRunner_WhenItIsRead'
      '_ThenTheWindowWearsBifrostsIconThatCMakeInstallsBesideTheData',
      () {
        final cmake = File('linux/CMakeLists.txt').readAsStringSync();
        final runner = File(
          'linux/runner/my_application.cc',
        ).readAsStringSync();
        const icon = 'linux/runner/resources/app_icon.png';

        expect(runner, contains('gtk_window_set_icon_from_file'));
        expect(runner, contains('"data", "app_icon.png"'));
        expect(
          cmake,
          contains(
            'install(FILES "\${CMAKE_CURRENT_SOURCE_DIR}/runner/resources/'
            'app_icon.png"\n'
            '  DESTINATION "\${INSTALL_BUNDLE_DATA_DIR}" COMPONENT Runtime)',
          ),
        );
        expect(pngSize(File(icon).readAsBytesSync()), (256, 256));
        expect(fingerprint(iconBytes(icon)), iconFingerprints[icon]!.fnv);
        expect(cmake, contains('set(BINARY_NAME "orpheus")'));
        expect(
          cmake,
          contains('set(APPLICATION_ID "io.github.artur_rios.orpheus")'),
        );
      },
    );

    test(
      'GivenTheLinuxInstallerBuild_WhenItIsRead'
      '_ThenItStillPacksTheRunnersIcon',
      () {
        final script = File(
          'tools/build-linux-installer.sh',
        ).readAsStringSync();

        expect(
          script,
          contains(r'ICON="$REPO_ROOT/linux/runner/resources/app_icon.png"'),
        );
      },
    );

    test(
      'GivenTheWindowsRunnerAndInstaller_WhenTheyAreRead'
      '_ThenBothUseTheIcoBifrostRendered',
      () {
        final resources = File('windows/runner/Runner.rc').readAsStringSync();
        final installer = File(
          'packaging/windows/installer.iss',
        ).readAsStringSync();
        const ico = 'windows/runner/resources/app_icon.ico';

        expect(
          resources,
          contains(
            r'IDI_APP_ICON            ICON                    '
            r'"resources\\app_icon.ico"',
          ),
        );
        expect(
          installer,
          contains(
            r'SetupIconFile=..\..\windows\runner\resources\app_icon.ico',
          ),
        );
        expect(fingerprint(iconBytes(ico)), iconFingerprints[ico]!.fnv);
      },
    );
  });

  group('The in-app mark', () {
    test(
      'GivenThePubspec_WhenItIsRead'
      '_ThenItDeclaresTheMarkWhose2xAnd3xVariantsSitBesideIt',
      () {
        final pubspec = File('pubspec.yaml').readAsStringSync();

        expect(pubspec, contains('  assets:\n    - assets/brand/mark.png\n'));
        for (final (path, side) in [
          ('assets/brand/mark.png', 32),
          ('assets/brand/2.0x/mark.png', 64),
          ('assets/brand/3.0x/mark.png', 96),
        ]) {
          final file = File(path);
          expect(file.existsSync(), isTrue, reason: path);
          expect(pngSize(file.readAsBytesSync()), (side, side), reason: path);
        }
      },
    );
  });
}
