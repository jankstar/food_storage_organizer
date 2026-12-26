/// Pages that open in the browser.
abstract final class Links {
  static final openFoodFacts = Uri.https('world.openfoodfacts.org', '/');
  static final databaseLicense = Uri.https(
    'opendatacommons.org',
    '/licenses/odbl/1-0/',
  );
  static final contentsLicense = Uri.https(
    'opendatacommons.org',
    '/licenses/dbcl/1-0/',
  );
  static final imagesLicense = Uri.https(
    'creativecommons.org',
    '/licenses/by-sa/3.0/',
  );

  /// Search of the web for [ean] (B-44).
  static Uri webSearch(String ean) =>
      Uri.https('duckduckgo.com', '/', {'q': ean});
}
