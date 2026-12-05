package studio.dixon.kotpodrukoy

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "studio.dixon.kotpodrukoy/system")
            .setMethodCallHandler { call, result ->
                if (call.method != "openDocumentation") {
                    result.notImplemented()
                } else {
                    val uri = (call.arguments as? String)?.let(Uri::parse)
                    if (uri != null && isOfficialLink(uri)) {
                        try {
                            startActivity(Intent(Intent.ACTION_VIEW, uri))
                            result.success(true)
                        } catch (_: ActivityNotFoundException) {
                            result.success(false)
                        } catch (_: SecurityException) {
                            result.success(false)
                        }
                    } else {
                        result.success(false)
                    }
                }
            }
    }

    private fun isOfficialLink(uri: Uri): Boolean {
        val documentation = uri.host in setOf(
            "docs.python.org", "docs.oracle.com", "developer.mozilla.org",
            "www.typescriptlang.org", "en.cppreference.com", "cppreference.com",
            "go.dev", "pkg.go.dev", "doc.rust-lang.org", "kotlinlang.org",
            "www.php.net", "docs.ruby-lang.org", "www.postgresql.org",
            "www.gnu.org", "learn.microsoft.com", "docs.swift.org",
            "www.swift.org", "tc39.es",
        )
        val oracleArchive = uri.host == "www.oracle.com" &&
            uri.path == "/java/technologies/javase-jdk21-doc-downloads.html"
        return uri.scheme == "https" && uri.userInfo == null &&
            (uri.port == -1 || uri.port == 443) && (documentation || oracleArchive)
    }
}
