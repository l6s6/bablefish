# Translator service tests

This bundle contains:

- unit tests for `LTMessage`, `LTMessageList`, `MessageEvent`, `SSEHandler`, `SSEClient`, and `LTConnection`

## Suggested dev_dependencies

```yaml
dev_dependencies:
  flutter_test:
    sdk: flutter
  integration_test:
    sdk: flutter
  mocktail: ^1.0.4
```

`package:http/testing.dart` is already included through `package:http`.

## Suggested placement in your project

- copy `test/unit/*` into your project's `test/unit/`
- copy `test/helpers/*` into your project's `test/helpers/`
- copy `integration_test/*` into your project's `integration_test/`

## Run

```bash
flutter test
flutter test integration_test/translator_service_integration_test.dart
```

