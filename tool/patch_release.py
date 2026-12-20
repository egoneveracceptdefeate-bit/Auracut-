"""Release signing setup for the generated Android app module.

If android/key.properties exists the release build is signed with that key,
otherwise it falls back to the debug key (fine for testing, NOT for Play Store).
Also sets the launcher name to AURACUT. Safe to run twice.
"""
import pathlib
import re
import sys

kts = pathlib.Path("android/app/build.gradle.kts")
if not kts.exists():
    print("build.gradle.kts not found; skipping release patch")
    sys.exit(0)

s = kts.read_text()
if "keystoreProperties" not in s:
    s = "import java.io.FileInputStream\nimport java.util.Properties\n\n" + s
    s = s.replace(
        "android {",
        'val keystoreProperties = Properties()\n'
        'val keystorePropertiesFile = rootProject.file("key.properties")\n'
        'if (keystorePropertiesFile.exists()) {\n'
        '    keystoreProperties.load(FileInputStream(keystorePropertiesFile))\n'
        '}\n\n'
        'android {\n'
        '    lint {\n'
        '        // Lint crashes on a library with JDK 17 (tool bug); tests and\n'
        '        // flutter analyze still run in CI.\n'
        '        checkReleaseBuilds = false\n'
        '        abortOnError = false\n'
        '    }\n'
        '    signingConfigs {\n'
        '        create("release") {\n'
        '            if (keystorePropertiesFile.exists()) {\n'
        '                keyAlias = keystoreProperties["keyAlias"] as String\n'
        '                keyPassword = keystoreProperties["keyPassword"] as String\n'
        '                storeFile = file(keystoreProperties["storeFile"] as String)\n'
        '                storePassword = keystoreProperties["storePassword"] as String\n'
        '            }\n'
        '        }\n'
        '    }\n',
        1,
    )
    new, n = re.subn(
        r'signingConfig\s*=\s*signingConfigs\.getByName\("debug"\)',
        'signingConfig = if (keystorePropertiesFile.exists()) '
        'signingConfigs.getByName("release") else signingConfigs.getByName("debug")',
        s,
    )
    if n == 0:
        print("WARNING: release signingConfig line not found; release uses defaults")
    s = new
    kts.write_text(s)
    print("Release signing configured")

manifest = pathlib.Path("android/app/src/main/AndroidManifest.xml")
if manifest.exists():
    m = manifest.read_text()
    m2 = re.sub(r'android:label="[^"]*"', 'android:label="AURACUT"', m, count=1)
    if m2 != m:
        manifest.write_text(m2)
        print("App label set to AURACUT")
