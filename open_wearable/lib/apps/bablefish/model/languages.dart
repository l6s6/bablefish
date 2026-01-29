/// Languages supported by the lecture translator.
enum Languages {
  arabic,
  bangla,
  chinese,
  danish,
  dutch,
  english,
  filipino,
  french,
  german,
  greek,
  hindi,
  italian,
  japanese,
  korean,
  persian,
  portuguese,
  russian,
  spanish,
  tamil,
  thai,
  turkish,
  ukrainian,
  vietnamese,
}

/// Extension to get LT API language codes from Languages enum.
extension LanguageCode on Languages {
  /// Get the language code for the LT API.
  String get languageCode {
    const mapping = {
      Languages.arabic: 'ar',
      Languages.bangla: 'bn',
      Languages.chinese: 'zh',
      Languages.danish: 'da',
      Languages.dutch: 'nl',
      Languages.english: 'en',
      Languages.filipino: 'fil',
      Languages.french: 'fr',
      Languages.german: 'de',
      Languages.greek: 'el',
      Languages.hindi: 'hi',
      Languages.italian: 'it',
      Languages.japanese: 'ja',
      Languages.korean: 'ko',
      Languages.persian: 'fa',
      Languages.portuguese: 'pt',
      Languages.russian: 'ru',
      Languages.spanish: 'es',
      Languages.tamil: 'ta',
      Languages.thai: 'th',
      Languages.turkish: 'tr',
      Languages.ukrainian: 'uk',
      Languages.vietnamese: 'vi',
    };
    return mapping[this] ?? 'en';
  }
}
