// Finishes the Android project after `flutter create` has generated it.
//
// Run from the project root:
//   flutter create --platforms=android --org com.personal --project-name content_workspace .
//   dart run tool/prepare_android.dart
//
// It is safe to run more than once.
import 'dart:io';

const _marker = '// ---- Added by tool/prepare_android.dart ----';

void main() {
  final root = Directory.current.path;
  final android = Directory('$root/android');
  if (!android.existsSync()) {
    stderr.writeln('android/ not found. Run `flutter create --platforms=android .` first.');
    exit(1);
  }
  _patchMainActivity(root);
  _patchManifest(root);
  _patchStyles(root);
  _patchGradle(root);
  _patchRootGradle(root);
  stdout.writeln('Android project prepared.');
}

void _patchMainActivity(String root) {
  final dir = Directory('$root/android/app/src/main');
  final files = dir
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('MainActivity.kt') || f.path.endsWith('MainActivity.java'));
  for (final f in files) {
    var s = f.readAsStringSync();
    if (s.contains('FlutterFragmentActivity')) continue;
    s = s
        .replaceAll('io.flutter.embedding.android.FlutterActivity', 'io.flutter.embedding.android.FlutterFragmentActivity')
        .replaceAll(RegExp(r'\bFlutterActivity\b'), 'FlutterFragmentActivity');
    f.writeAsStringSync(s);
    stdout.writeln('Patched ${f.path} (FlutterFragmentActivity for fingerprint unlock).');
  }
}

void _patchManifest(String root) {
  final f = File('$root/android/app/src/main/AndroidManifest.xml');
  var s = f.readAsStringSync();
  const perms = [
    'android.permission.INTERNET',
    'android.permission.USE_BIOMETRIC',
  ];
  final missing = perms.where((p) => !s.contains(p)).toList();
  if (missing.isNotEmpty) {
    final lines = missing.map((p) => '    <uses-permission android:name="$p"/>').join('\n');
    s = s.replaceFirst('<application', '$lines\n    <application');
  }
  s = s.replaceFirst(RegExp(r'android:label="[^"]*"'), 'android:label="Content Workspace"');
  f.writeAsStringSync(s);
  stdout.writeln('Patched AndroidManifest.xml.');
}

void _patchStyles(String root) {
  // local_auth needs an AppCompat theme to avoid crashes on Android 8 and older.
  for (final name in ['values', 'values-night']) {
    final f = File('$root/android/app/src/main/res/$name/styles.xml');
    if (!f.existsSync()) continue;
    var s = f.readAsStringSync();
    s = s
        .replaceAll('@android:style/Theme.Light.NoTitleBar', 'Theme.AppCompat.Light.NoActionBar')
        .replaceAll('@android:style/Theme.Black.NoTitleBar', 'Theme.AppCompat.NoActionBar');
    f.writeAsStringSync(s);
  }
}

void _patchGradle(String root) {
  final kts = File('$root/android/app/build.gradle.kts');
  final groovy = File('$root/android/app/build.gradle');
  if (kts.existsSync()) {
    final s = kts.readAsStringSync();
    if (s.contains(_marker)) return;
    // Imports must come first in a Kotlin script.
    final withImport = s.contains('import java.util.Properties') ? s : 'import java.util.Properties\n$s';
    kts.writeAsStringSync('$withImport\n$_ktsBlock');
    stdout.writeln('Patched app/build.gradle.kts (signing, minSdk).');
  } else if (groovy.existsSync()) {
    final s = groovy.readAsStringSync();
    if (s.contains(_marker)) return;
    groovy.writeAsStringSync('$s\n$_groovyBlock');
    stdout.writeln('Patched app/build.gradle (signing, minSdk).');
  } else {
    stderr.writeln('No app build.gradle found.');
    exit(1);
  }
}

/// Some plugins pin an old compileSdk; newer AndroidX libraries refuse that.
/// Raise every Android library module to at least compileSdk 36, at the
/// point where AGP finalises its settings.
void _patchRootGradle(String root) {
  final kts = File('$root/android/build.gradle.kts');
  final groovy = File('$root/android/build.gradle');
  if (kts.existsSync()) {
    final s = kts.readAsStringSync();
    if (s.contains(_marker)) return;
    kts.writeAsStringSync('$_rootKtsBlock\n$s');
    stdout.writeln('Patched android/build.gradle.kts (plugin compileSdk).');
  } else if (groovy.existsSync()) {
    final s = groovy.readAsStringSync();
    if (s.contains(_marker)) return;
    groovy.writeAsStringSync('$_rootGroovyBlock\n$s');
    stdout.writeln('Patched android/build.gradle (plugin compileSdk).');
  }
}

const _rootKtsBlock = '''
$_marker
subprojects {
    plugins.withId("com.android.library") {
        extensions.getByType(com.android.build.api.variant.LibraryAndroidComponentsExtension::class.java)
            .finalizeDsl { ext ->
                if ((ext.compileSdk ?: 0) < 36) ext.compileSdk = 36
            }
    }
}
''';

const _rootGroovyBlock = '''
$_marker
subprojects {
    plugins.withId("com.android.library") {
        project.extensions.getByName("androidComponents").finalizeDsl { ext ->
            if ((ext.compileSdk ?: 0) < 36) { ext.compileSdk = 36 }
        }
    }
}
''';

const _ktsBlock = '''
$_marker
val cwSigning = Properties().apply {
    val f = rootProject.file("../signing/key.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}

android {
    defaultConfig {
        minSdk = maxOf(24, flutter.minSdkVersion)
    }
    lint {
        checkReleaseBuilds = false
    }
    if (cwSigning.getProperty("storeFile") != null) {
        signingConfigs {
            create("personal") {
                storeFile = rootProject.file("../signing/" + cwSigning.getProperty("storeFile"))
                storePassword = cwSigning.getProperty("storePassword")
                keyAlias = cwSigning.getProperty("keyAlias")
                keyPassword = cwSigning.getProperty("keyPassword")
            }
        }
        buildTypes {
            getByName("release") {
                signingConfig = signingConfigs.getByName("personal")
            }
            getByName("debug") {
                signingConfig = signingConfigs.getByName("personal")
            }
        }
    }
}

dependencies {
    implementation("androidx.appcompat:appcompat:1.7.0")
}
''';

const _groovyBlock = '''
$_marker
def cwSigning = new Properties()
def cwSigningFile = rootProject.file("../signing/key.properties")
if (cwSigningFile.exists()) { cwSigningFile.withInputStream { cwSigning.load(it) } }

android {
    defaultConfig {
        minSdkVersion Math.max(24, flutter.minSdkVersion)
    }
    lint {
        checkReleaseBuilds false
    }
    if (cwSigning.getProperty("storeFile") != null) {
        signingConfigs {
            personal {
                storeFile rootProject.file("../signing/" + cwSigning.getProperty("storeFile"))
                storePassword cwSigning.getProperty("storePassword")
                keyAlias cwSigning.getProperty("keyAlias")
                keyPassword cwSigning.getProperty("keyPassword")
            }
        }
        buildTypes {
            release { signingConfig signingConfigs.personal }
            debug { signingConfig signingConfigs.personal }
        }
    }
}

dependencies {
    implementation "androidx.appcompat:appcompat:1.7.0"
}
''';
