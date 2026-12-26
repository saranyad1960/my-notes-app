# My Notes

A Flutter app for saving personal notes, with phone number and OTP login. It works with a Django REST backend, which is kept separately and is not part of this repository.

## Features

- **Login and signup** with a 10-digit phone number and a 6-digit OTP, including resend
- **Home** with note totals and the five most recently updated notes
- **Notes** with a title, content, tags and a link: add, edit, delete and copy the link
- **Explore** to search notes by text and filter them by tag
- **Activity** timeline of added and edited notes, grouped by day
- **Profile** to edit your name and email, and to log out

The app keeps you logged in between restarts, stores tokens in secure storage and renews an expired session automatically.

## Tech stack

- Flutter (Dart SDK 3.12.2 or later)
- [flutter_riverpod](https://pub.dev/packages/flutter_riverpod) for state management
- [http](https://pub.dev/packages/http) for API calls
- [flutter_secure_storage](https://pub.dev/packages/flutter_secure_storage) for tokens

## Project structure

```
lib/
  main.dart     App entry point and login/logout navigation
  providers/    Riverpod state
  screens/      App screens
  services/     API clients and token storage
  theme/        Colors
  utils/        Date formatting and input validation
  widgets/      Reusable widgets
test/           Widget and unit tests
```

## Getting started

1. Start the backend on port 8000.
2. Install the dependencies:

   ```
   flutter pub get
   ```

3. Run the app:

   ```
   flutter run
   ```

The API address is set in `lib/services/api_client.dart`. The Android emulator uses `http://10.0.2.2:8000/api`, and other platforms use `http://127.0.0.1:8000/api`. A physical phone needs that address changed to one it can reach.

## Tests

```
flutter analyze
flutter test
```

## Status

This is a development build. Before a production release it needs a deployed HTTPS backend, a release signing key and removal of the on-screen development OTP.
