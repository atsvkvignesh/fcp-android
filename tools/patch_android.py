"""Adds what the Flutter template leaves out: our signing key, app name, internet permission.
Safe to run more than once.

The signing key is never in the repo: CI writes it from the FCP_TEST_KEYSTORE_B64 secret to
android/app/fcp-test.jks and passes its password in the FCP_TEST_KEYSTORE_PASSWORD variable.
Without them the build is signed with a throw-away debug key (fine for a first look only)."""
import os, pathlib, re, sys

root = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else '.')
gradle = root / 'android/app/build.gradle.kts'
g = gradle.read_text()
if 'fcp-test.jks' not in g and (root / 'android/app/fcp-test.jks').exists():
    g = g.replace('    buildTypes {', '''    signingConfigs {
        create("release") {
            storeFile = file("fcp-test.jks")
            storePassword = System.getenv("FCP_TEST_KEYSTORE_PASSWORD")
            keyAlias = "fcptest"
            keyPassword = System.getenv("FCP_TEST_KEYSTORE_PASSWORD")
        }
    }

    buildTypes {''', 1)
    g = g.replace('signingConfig = signingConfigs.getByName("debug")', 'signingConfig = signingConfigs.getByName("release")')
    gradle.write_text(g)

manifest = root / 'android/app/src/main/AndroidManifest.xml'
m = manifest.read_text()
m = re.sub(r'android:label="[^"]*"', 'android:label="FCP Test"', m, count=1)
if 'android.permission.INTERNET' not in m:
    m = m.replace('<application', '<uses-permission android:name="android.permission.INTERNET"/>\n    <application', 1)
manifest.write_text(m)

web = root / 'web/index.html'
if web.exists():
    w = web.read_text()
    w = re.sub(r'<title>.*?</title>', '<title>Fibro Coir</title>', w, flags=re.S)
    web.write_text(w)
man = root / 'web/manifest.json'
if man.exists():
    import json
    j = json.loads(man.read_text())
    j.update(name='Fibro Coir', short_name='Fibro Coir', background_color='#0F1B2D', theme_color='#0F1B2D',
             description='Fibro Coir operations')
    man.write_text(json.dumps(j, indent=2))
print('patched', gradle, manifest)
