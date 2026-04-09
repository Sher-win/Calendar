# My Calendar – Setup & Play Store Guide

## 1. Prerequisites

Install Flutter (includes Dart):
```bash
# On macOS/Linux
git clone https://github.com/flutter/flutter.git -b stable ~/flutter
export PATH="$HOME/flutter/bin:$PATH"
flutter doctor   # follow any prompts it gives you
```

Install Android Studio + Android SDK (needed for Play Store):
- Download: https://developer.android.com/studio
- During install, check "Android SDK", "Android SDK Platform", "Android Virtual Device"
- Open Android Studio → SDK Manager → install Android 14 (API 34)

---

## 2. Initialize the Flutter project

```bash
cd /path/to/Calendar

# Install dependencies
flutter pub get

# Run on your Android phone (USB debugging on)
flutter run

# Or run on emulator
flutter emulator --launch <emulator_id>
flutter run
```

---

## 3. Google Calendar – API setup (required for Google sync)

1. Go to https://console.cloud.google.com
2. Create a new project (e.g. "My Calendar")
3. Enable **Google Calendar API** under APIs & Services
4. Configure OAuth consent screen → External → add your Gmail as test user
5. Create credentials → OAuth 2.0 Client → Android
   - Package name: `com.yourname.mycalendar` (must match android/app/build.gradle)
   - SHA-1 fingerprint:
     ```bash
     keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android
     ```
6. Download the `google-services.json` and place it at:
   `android/app/google-services.json`
7. Add to `android/app/build.gradle`:
   ```gradle
   apply plugin: 'com.google.gms.google-services'
   ```
8. Add to `android/build.gradle` dependencies:
   ```gradle
   classpath 'com.google.gms:google-services:4.4.0'
   ```

---

## 4. Outlook / Microsoft – API setup (required for Outlook sync)

1. Go to https://portal.azure.com/#blade/Microsoft_AAD_RegisteredApps
2. New registration → name "My Calendar" → Accounts in any org + personal
3. Add Redirect URI:
   - Type: Mobile and desktop
   - URI: `msauth://com.yourname.mycalendar/<base64-sha1-hash>`
   - Get hash: `keytool -exportcert -alias androiddebugkey -keystore ~/.android/debug.keystore | openssl sha1 -binary | openssl base64`
4. Copy the **Application (client) ID**
5. Open `lib/services/outlook_service.dart` and replace:
   - `YOUR_AZURE_CLIENT_ID` → your client ID
   - `YOUR_PACKAGE_NAME` → `com.yourname.mycalendar`
   - `YOUR_BASE64_SIGNATURE_HASH` → hash from step 3
6. Also update `android/app/src/main/AndroidManifest.xml` with the same values

---

## 5. Set your package name

Edit `android/app/build.gradle`:
```gradle
android {
    defaultConfig {
        applicationId "com.yourname.mycalendar"  // Change this
        minSdk 21
        targetSdk 34
        versionCode 1
        versionName "1.0.0"
    }
}
```

---

## 6. Build a release APK / App Bundle

### Create a keystore (one time only – KEEP THIS SAFE)
```bash
keytool -genkey -v \
  -keystore ~/my-calendar-release.jks \
  -keyalg RSA -keysize 2048 -validity 10000 \
  -alias my-calendar \
  -dname "CN=Your Name, OU=Personal, O=Personal, L=YourCity, S=YourState, C=US"
```
Set a strong password. **Back this up. Losing it = can't update your app.**

### Create `android/key.properties`:
```
storePassword=YOUR_KEYSTORE_PASSWORD
keyPassword=YOUR_KEY_PASSWORD
keyAlias=my-calendar
storeFile=/home/yourusername/my-calendar-release.jks
```

### Update `android/app/build.gradle` to use the keystore:
```gradle
def keystoreProperties = new Properties()
def keystorePropertiesFile = rootProject.file('key.properties')
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(new FileInputStream(keystorePropertiesFile))
}

android {
    signingConfigs {
        release {
            keyAlias keystoreProperties['keyAlias']
            keyPassword keystoreProperties['keyPassword']
            storeFile keystoreProperties['storeFile'] ? file(keystoreProperties['storeFile']) : null
            storePassword keystoreProperties['storePassword']
        }
    }
    buildTypes {
        release {
            signingConfig signingConfigs.release
            minifyEnabled true
            shrinkResources true
        }
    }
}
```

### Build the App Bundle (required by Play Store):
```bash
flutter build appbundle --release
# Output: build/app/outputs/bundle/release/app-release.aab
```

---

## 7. Publish to Google Play Store

### One-time setup:
1. Go to https://play.google.com/console
2. Create a developer account ($25 one-time fee)
3. Accept the Developer Distribution Agreement

### Create your app:
1. Click **Create app**
2. App name: "My Calendar"
3. Default language: English
4. App type: App → Free
5. Fill in the content rating questionnaire (all "No" for a calendar app)

### Store listing (required):
- Short description (80 chars): "Personal calendar with Google & Outlook sync. No ads."
- Full description (4000 chars): describe features
- Screenshots: take 2-8 screenshots on your phone
- Feature graphic: 1024×500 px banner image
- App icon: 512×512 px PNG (Flutter generates this)
- Privacy policy URL: required — use a free generator at https://www.privacypolicygenerator.info

### Upload your build:
1. Go to **Release → Production → Create new release**
2. Upload your `app-release.aab`
3. Add release notes
4. Click **Save → Review release → Start rollout to Production**

### Review time:
- First submission: 1-7 days for Google to review
- Updates: usually reviewed within a few hours

---

## 8. App Icon

Replace the default Flutter icon with a custom one:
```bash
# Install the icon generator
flutter pub add --dev flutter_launcher_icons

# Add to pubspec.yaml:
# flutter_icons:
#   android: true
#   ios: false
#   image_path: "assets/icons/app_icon.png"  # 1024x1024 PNG

flutter pub run flutter_launcher_icons
```

---

## 9. Updating the app

After making changes:
1. Increment `versionCode` and `versionName` in `android/app/build.gradle`
2. Run `flutter build appbundle --release`
3. Upload the new `.aab` to Play Console → Production → New release

---

## Quick reference commands

```bash
flutter pub get              # Install packages
flutter run                  # Run in debug mode
flutter build apk --release  # Quick APK for sideloading
flutter build appbundle      # Play Store bundle
flutter doctor               # Check setup
```
