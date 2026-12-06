# One-time set-up (terminal)

Run on your computer, signed in to the Google account that owns the `fibro-coir` Firebase project
(the Fibro Coir admin account). Needs Node.js and the GitHub CLI (`gh`).

## 1. Firebase

```
npm install -g firebase-tools
firebase login
firebase use fibro-coir

# the database, in Mumbai — the region can't be changed later
firebase firestore:databases:create "(default)" --location=asia-south1

# the two apps: Android test app and the web app (for the iPhone and computers)
firebase apps:create android "FCP Test" --package-name=com.fibrocoir.fcp_crm
firebase apps:create web "FCP Web"
firebase apps:list
firebase apps:sdkconfig web
```

Send the output of the last two commands (app ids and the web `apiKey`) — they go into
`config/firebase.json`. None of them are secret.

Turning on user name + password sign-in has no command: Firebase console → Authentication →
Get started → Email/Password → Enable → Save.

## 2. Security rules

From a checkout of the `crm` branch:

```
firebase deploy --only firestore:rules
```

## 3. Signing key for test APKs

So each new test APK installs over the last one. `keytool` asks for a password; pick a long one and
use it again for the second `gh` command.

```
keytool -genkeypair -keystore fcp-test.jks -storetype PKCS12 -alias fcptest -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Fibro Coir Products Test, O=Fibro Coir Products, L=Pollachi, C=IN"
[Convert]::ToBase64String([IO.File]::ReadAllBytes("fcp-test.jks")) | gh secret set FCP_TEST_KEYSTORE_B64 -R atsvkvignesh/fcp-android
gh secret set FCP_TEST_KEYSTORE_PASSWORD -R atsvkvignesh/fcp-android
```

(The `[Convert]` line is PowerShell. In Git Bash: `base64 -w0 fcp-test.jks | gh secret set FCP_TEST_KEYSTORE_B64 -R atsvkvignesh/fcp-android`.)
Keep `fcp-test.jks` somewhere safe and out of the repo.

## 4. Old EC readings and the Sheets copy

See `apps-script/bridge/Code.gs`: paste it into a new Apps Script project in the same Google account,
run `importEcHistory`, then `startCopying`.

## 5. Web app (iPhone and computers) — https://fibro-coir.web.app

Every build saves the web app to the `crm-web` branch. To put the newest one online, in the
`fcp-crm` folder:

```
rmdir /s /q build
git clone -b crm-web --depth 1 https://github.com/atsvkvignesh/fcp-android build\web
firebase deploy --only hosting
```

To have every build go online by itself instead, run once:

```
firebase login:ci
gh secret set FIREBASE_TOKEN -R atsvkvignesh/fcp-android
```

(paste the token the first command prints when the second one asks for it).
