/// Display name. Change it per build without touching package IDs,
/// signing, keychain groups or storage locations:
/// `--dart-define=RW_APP_NAME=NewName`. Store listings and the launcher
/// label (AndroidManifest android:label, iOS CFBundleDisplayName) are set
/// separately at release time.
const String appName = String.fromEnvironment('RW_APP_NAME', defaultValue: 'RetroWheel');
