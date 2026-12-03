# SubCheck

An offline subscription tracker built with Flutter and GetX. Data is stored in
AES-encrypted Hive boxes on the device; there is no server or login. The free tier uses the network only to load ads.

## Features
- Subscriptions with weekly, monthly, yearly and 30-day billing cycles
- Automatic renewal rollover and "mark as paid"
- Local renewal reminders
- Spending insights with currency conversion (fixed offline rates)
- Backup and restore, optionally password protected

## Ads
Free users see a banner and an occasional interstitial (after every third new
subscription, at least 3 minutes apart). All requests are non-personalized. Pro
users never start the ads SDK. Offline, ads take no space.

Consent is collected with Google's User Messaging Platform before the SDK
starts. Publish a consent message under AdMob > Privacy & messaging, or EEA, UK
and Swiss users will not be handled correctly.

Debug builds use Google's test ads. For a release build with real ads:

- Android App ID: `ADMOB_APP_ID=...` in `~/.gradle/gradle.properties`
- iOS App ID: `ADMOB_APP_ID` in `ios/Flutter/Release.xcconfig`
- Ad unit IDs:
```
flutter build appbundle \
  --dart-define=ADMOB_ANDROID_BANNER_ID=... \
  --dart-define=ADMOB_ANDROID_INTERSTITIAL_ID=...
```
iOS uses `ADMOB_IOS_BANNER_ID` and `ADMOB_IOS_INTERSTITIAL_ID`. A release build
without unit IDs shows no ads.

## Development
```
flutter pub get
flutter analyze
flutter test
flutter run
```

## Structure
```
lib/src/core/      shared bindings, models, repository, services, widgets
lib/src/modules/   features: bindings / controller / views / widgets
```
Flow: view -> controller -> MainAppController -> ISubscriptionRepository -> HiveStorageService.

## Android release signing
Create a keystore, then `android/key.properties` (ignored by git):
```
storeFile=C:/path/to/upload-keystore.jks
storePassword=...
keyAlias=upload
keyPassword=...
```
Without this file, release builds are signed with debug keys and cannot be published.
