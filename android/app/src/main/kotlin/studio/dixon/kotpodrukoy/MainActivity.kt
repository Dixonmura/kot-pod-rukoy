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
        val documentation = uri.host in setOf("docs.python.org", "docs.oracle.com")
        val oracleArchive = uri.host == "www.oracle.com" &&
            uri.path == "/java/technologies/javase-jdk21-doc-downloads.html"
        return uri.scheme == "https" && (documentation || oracleArchive)
    }
}
