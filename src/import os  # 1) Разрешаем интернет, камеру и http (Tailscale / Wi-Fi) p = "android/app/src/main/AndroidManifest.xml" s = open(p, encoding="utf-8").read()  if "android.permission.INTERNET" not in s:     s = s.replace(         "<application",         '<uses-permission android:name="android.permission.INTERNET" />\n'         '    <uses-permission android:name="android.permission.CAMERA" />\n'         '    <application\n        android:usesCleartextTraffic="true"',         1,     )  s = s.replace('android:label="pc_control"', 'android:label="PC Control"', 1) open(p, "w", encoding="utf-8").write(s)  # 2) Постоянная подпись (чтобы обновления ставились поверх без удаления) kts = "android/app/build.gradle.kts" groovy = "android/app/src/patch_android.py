import os

# 1) Разрешаем интернет, камеру и http (Tailscale / Wi-Fi)
p = "android/app/src/main/AndroidManifest.xml"
s = open(p, encoding="utf-8").read()

if "android.permission.INTERNET" not in s:
    s = s.replace(
        "<application",
        '<uses-permission android:name="android.permission.INTERNET" />\n'
        '    <uses-permission android:name="android.permission.CAMERA" />\n'
        '    <application\n        android:usesCleartextTraffic="true"',
        1,
    )

s = s.replace('android:label="pc_control"', 'android:label="PC Control"', 1)
open(p, "w", encoding="utf-8").write(s)

# 2) Постоянная подпись (чтобы обновления ставились поверх без удаления)
kts = "android/app/build.gradle.kts"
groovy = "android/app/build.gradle"
path = kts if os.path.exists(kts) else groovy
b = open(path, encoding="utf-8").read()

assert "    buildTypes {" in b, "buildTypes block not found"

if path == kts:
    sign = (
        '    signingConfigs {\n'
        '        create("release") {\n'
        '            storeFile = file("../../release.jks")\n'
        '            storePassword = "adreson123"\n'
        '            keyAlias = "pccontrol"\n'
        '            keyPassword = "adreson123"\n'
        '        }\n'
        '    }\n'
    )
    if "signingConfigs" not in b:
        b = b.replace("    buildTypes {", sign + "    buildTypes {", 1)
    b = b.replace('signingConfigs.getByName("debug")', 'signingConfigs.getByName("release")')
    b = b.replace('signingConfig = signingConfigs.debug', 'signingConfig = signingConfigs.getByName("release")')
else:
    sign = (
        '    signingConfigs {\n'
        '        release {\n'
        '            storeFile file("../../release.jks")\n'
        "            storePassword 'adreson123'\n"
        "            keyAlias 'pccontrol'\n"
        "            keyPassword 'adreson123'\n"
        '        }\n'
        '    }\n'
    )
    if "signingConfigs" not in b:
        b = b.replace("    buildTypes {", sign + "    buildTypes {", 1)
    b = b.replace("signingConfig signingConfigs.debug", "signingConfig signingConfigs.release")
    b = b.replace("signingConfig = signingConfigs.debug", "signingConfig = signingConfigs.release")

open(path, "w", encoding="utf-8").write(b)
print("Patched:", path)
