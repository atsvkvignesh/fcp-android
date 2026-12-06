# Fibro Coir app — Flutter + Firebase (test)

The new app, built separately from the live one. It installs next to the current Fibro Coir app
as **FCP Test** (`com.fibrocoir.fcp_crm`) and has its own data in Firebase, so nothing in the
live app or its Google Sheets changes while this is tested.

- Android: real Flutter app, no web page inside.
- iPhone and computers: the same app built for the browser (Firebase Hosting).
- Data: Cloud Firestore in the `fibro-coir` Firebase project; sign-in with Firebase Auth.
- Access: each user gets none / view / enter / manage per module, checked by
  `firebase/firestore.rules` on Google's side.

## Modules

| Module | State |
|---|---|
| EC readings | entry, overview, readings list, settings |
| Husk purchase | next |
| Fuel | planned |
| Stock (incl. fibre in bundles and kilos) | planned |
| Stores, Fleet, Water tanker, Attendance | later |

## Builds

Every push to `crm` runs **CRM build**: checks the code, builds the web app and the APK, and
publishes a GitHub pre-release `crm-test-<n>` with `FCP-Test.apk`. It never becomes the
"latest" release, so the live app's download link is unaffected.

Firebase settings for the build are in `config/firebase.json` (not secret; the rules protect the data).
