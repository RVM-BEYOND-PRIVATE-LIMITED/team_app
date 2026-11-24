import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The SIL Open Font License text of each bundled font family (team_app
/// #156: "bundle Outfit, Inter, JetBrains Mono, Noto Sans Devanagari ...
/// with licences"). The texts ship as assets beside the fonts and are added
/// to [LicenseRegistry], so the licence page lists them with the packages.
///
/// The keys are the pubspec family names (core_ui `RvmType`).
const fontLicenseAssets = <String, String>{
  'Outfit': 'assets/fonts/licenses/Outfit-OFL.txt',
  'Inter': 'assets/fonts/licenses/Inter-OFL.txt',
  'JetBrains Mono': 'assets/fonts/licenses/JetBrainsMono-OFL.txt',
  'Noto Sans Devanagari': 'assets/fonts/licenses/NotoSansDevanagari-OFL.txt',
};

/// One licence entry per bundled font family, read from [bundle].
Stream<LicenseEntry> fontLicenses([AssetBundle? bundle]) async* {
  final assets = bundle ?? rootBundle;
  for (final font in fontLicenseAssets.entries) {
    yield LicenseEntryWithLineBreaks(
        <String>[font.key], await assets.loadString(font.value));
  }
}

bool _registered = false;

/// Adds [fontLicenses] to [LicenseRegistry], once. Called from `main()`.
/// The texts are only read when something asks for the licences.
void registerFontLicenses() {
  if (_registered) return;
  _registered = true;
  LicenseRegistry.addLicense(fontLicenses);
}
