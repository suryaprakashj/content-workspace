# Content Workspace

A private Android app for managing several YouTube channels and Instagram
accounts: stories, episodes, scripts, AI prompts, files, branding and
publishing info. Everything is stored on your phone. Google Drive backup is
optional.

**How to use the app:** see [USER_MANUAL.md](USER_MANUAL.md) or the PDF version, [USER_MANUAL.pdf](USER_MANUAL.pdf).

**Read `PROJECT_REQUIREMENTS.md` first.** It lists every feature and the
always-on rule that every screen must be responsive at all sizes.

---

## 1. Build the APK

The `android/` folder is not stored here. It is generated at build time by
`flutter create`, and then `tool/prepare_android.dart` adds what the app needs:
fingerprint unlock support, permissions, the app name, minimum Android 7.0 and
the signing key.

### Option A: GitHub (no installs needed)

1. Create a **private** repository on GitHub and upload this whole folder.
2. GitHub runs `.github/workflows/build-apk.yml` automatically. You can also run
   it yourself: **Actions → Build Android APK → Run workflow**.
3. When it finishes (about 10 minutes), open the run and download
   **content-workspace-apk** at the bottom. Unzip it to get `app-release.apk`.

### Option B: Your own computer

Install [Flutter](https://docs.flutter.dev/get-started/install) and Android
Studio (both free), then in this folder run:

```
flutter create --platforms=android --org com.personal --project-name content_workspace .
dart run tool/prepare_android.dart
flutter pub get
flutter build apk --release
```

The APK is at `build/app/outputs/flutter-apk/app-release.apk`.

### Install on your phone

Copy the APK to your phone and open it. Android asks you to allow
"Install unknown apps" for your file manager or browser once. Allow it.

Always build with the same signing key (see below). Then a new APK installs
over the old one and keeps your data.

---

## 2. Signing key (kept out of the repository)

The app is signed with a personal key that is **not** stored in this repository.
GitHub reads it from two repository secrets:
**Settings → Secrets and variables → Actions → New repository secret**

- `KEYSTORE_BASE64`: the key file, base64-encoded
- `KEYSTORE_PASSWORD`: its password

Keep a safe copy of the key file (`personal-release.jks`) and its password.
Every update must be signed with the same key, or Android won't install it over
the old app. If the secrets are missing, the build still works, but it uses a
temporary key (and Google sign-in won't work).

To build on your own computer, put `personal-release.jks` and a
`key.properties` file in a `signing/` folder at the project root:

```
storeFile=personal-release.jks
storePassword=YOUR_PASSWORD
keyAlias=content_workspace
keyPassword=YOUR_PASSWORD
```

Fingerprints of this key (needed for Google sign-in):
- SHA-1: `7B:37:C8:A3:1E:8E:26:56:09:25:D5:3B:D4:80:D2:CB:34:B9:9A:E6`
- SHA-256: `09:02:87:FD:E9:68:D7:9D:A2:3C:BD:86:B4:5E:35:12:08:1F:D3:94:4E:BD:1F:CC:E7:CE:BF:B9:9E:60:11:89`

---

## 3. Google Drive backup setup (one time, free, about 10 minutes)

Only needed if you want "Continue with Google". Everything else works without it.

1. Go to <https://console.cloud.google.com/> and create a project, for example
   "Content Workspace".
2. **APIs & Services → Library**: search for **Google Drive API** and click **Enable**.
3. **APIs & Services → OAuth consent screen** (also called "Google Auth Platform"):
   - User type: **External**. App name: Content Workspace. Add your email.
   - Scopes: add `.../auth/drive.file`. It is a non-sensitive scope, so it
     needs no Google review.
   - Test users: add your own Gmail address.
   - You can leave the app in "Testing". If Google asks you to sign in again
     after some days, switch it to **In production**. With only the drive.file
     scope, no review is needed.
4. **APIs & Services → Credentials → Create credentials → OAuth client ID**:
   - Application type: **Android**
   - Package name: `com.personal.content_workspace`
   - SHA-1: the SHA-1 above
5. Create a second OAuth client ID of type **Web application** (no settings
   needed). Some phones need it for sign-in to work.

Then in the app: **Settings → Google Drive backup → Continue with Google**.

Backups go to a Drive folder called **Content Workspace Backups**. They are
encrypted on the phone with your backup password before upload, so Google can't
read them. The app keeps the newest 5 backups.

---

## 4. How data is kept safe

- The database is encrypted (SQLCipher). Its random key is stored in the
  Android Keystore.
- Images, videos and documents are copied into the app's private storage, which
  other apps can't read.
- Optional app lock: fingerprint, face or phone PIN, at start-up and after
  30 seconds away.
- Backup files (Drive or phone) are encrypted with AES-256-GCM using your
  backup password. **Remember the password.** Without it a backup can't be
  restored.

---

## 5. Project layout

```
lib/
  core/        theme (light/dark), responsive helpers
  data/        models, encrypted database, repository (all reads/writes)
  services/    settings, app lock, backup/restore, Google Drive
  ui/
    shell.dart       bottom bar / rail / sidebar depending on width
    lock_gate.dart   app lock
    screens/         dashboard, platform lists, account workspace,
                     story, episode, library, settings, search, editors
    widgets/         shared building blocks
tool/prepare_android.dart   patches the generated android/ project
.github/workflows/          builds the APK on GitHub
```
