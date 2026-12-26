/// Language of the user interface (B-07).
enum AppLanguage {
  /// Follows the system.
  system('system'),
  german('de'),
  english('en');

  const AppLanguage(this.code);

  /// Stored in the settings. Except for [system] also the language code.
  final String code;

  /// Falls back to [system] if the code is missing or unknown.
  static AppLanguage parse(String? code) =>
      values.firstWhere((l) => l.code == code, orElse: () => system);
}
