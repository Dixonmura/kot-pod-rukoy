package studio.dixon.kotpodrukoy

import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.content.pm.Signature
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "studio.dixon.kotpodrukoy/system")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "openDocumentation" -> {
                        val uri = (call.arguments as? String)?.let(Uri::parse)
                        result.success(
                            uri != null && isOfficialLink(uri) &&
                                launch(Intent(Intent.ACTION_VIEW, uri)),
                        )
                    }
                    "installUpdate" -> {
                        val path = call.arguments as? String
                        result.success(if (path == null) "error" else installUpdate(path))
                    }
                    "openInstallPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                            launch(
                                Intent(
                                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                    Uri.fromParts("package", packageName, null),
                                ),
                            )
                        ) {
                            result.success(null)
                        } else {
                            result.error("settingsUnavailable", "Android settings unavailable", null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun launch(intent: Intent): Boolean = try {
        startActivity(intent)
        true
    } catch (_: ActivityNotFoundException) {
        false
    } catch (_: SecurityException) {
        false
    }

    @Suppress("DEPRECATION")
    private fun installUpdate(path: String): String {
        return try {
            val root = File(cacheDir, "kot-updates").canonicalFile
            val file = File(path).canonicalFile
            if (file.parentFile != root || !file.isFile ||
                !Regex("""kot-pod-rukoy-\d+\.\d+\.\d+-android(?:-test)?\.apk""").matches(file.name)
            ) {
                return "error"
            }
            val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                PackageManager.GET_SIGNING_CERTIFICATES
            } else {
                PackageManager.GET_SIGNATURES
            }
            val candidate = packageManager.getPackageArchiveInfo(file.path, flags) ?: return "error"
            if (candidate.packageName != packageName) return "differentPackage"
            val current = packageManager.getPackageInfo(packageName, flags)
            val signers = signers(candidate)
            if (signers.isEmpty() || signers != signers(current)) return "differentSignature"
            if (versionCode(candidate) <= versionCode(current)) return "olderVersion"
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                !packageManager.canRequestPackageInstalls()
            ) {
                return "permissionRequired"
            }

            val content = FileProvider.getUriForFile(this, "$packageName.updates", file)
            val intent = Intent(Intent.ACTION_VIEW)
                .setDataAndType(content, "application/vnd.android.package-archive")
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            if (launch(intent)) "opened" else "error"
        } catch (_: IOException) {
            "error"
        } catch (_: PackageManager.NameNotFoundException) {
            "error"
        } catch (_: IllegalArgumentException) {
            "error"
        } catch (_: SecurityException) {
            "error"
        }
    }

    @Suppress("DEPRECATION")
    private fun signers(info: PackageInfo): Set<Signature> =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.signingInfo?.apkContentsSigners?.toSet().orEmpty()
        } else {
            info.signatures?.toSet().orEmpty()
        }

    @Suppress("DEPRECATION")
    private fun versionCode(info: PackageInfo): Long =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.longVersionCode
        } else {
            info.versionCode.toLong()
        }

    private fun isOfficialLink(uri: Uri): Boolean {
        val documentation = uri.host in setOf(
            "docs.python.org", "docs.oracle.com", "developer.mozilla.org",
            "www.typescriptlang.org", "en.cppreference.com", "cppreference.com",
            "go.dev", "pkg.go.dev", "doc.rust-lang.org", "kotlinlang.org",
            "www.php.net", "docs.ruby-lang.org", "www.postgresql.org",
            "www.gnu.org", "learn.microsoft.com", "docs.swift.org",
            "www.swift.org", "tc39.es", "git-scm.com",
        )
        val oracleArchive = uri.host == "www.oracle.com" &&
            uri.path == "/java/technologies/javase-jdk21-doc-downloads.html"
        val releases = uri.host == "github.com" &&
            uri.path == "/Dixonmura/kot-pod-rukoy/releases" &&
            uri.query == null && uri.fragment == null
        return uri.scheme == "https" && uri.userInfo == null &&
            (uri.port == -1 || uri.port == 443) && (documentation || oracleArchive || releases)
    }
}
