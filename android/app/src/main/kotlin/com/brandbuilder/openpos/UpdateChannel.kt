package com.brandbuilder.openpos

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest
import java.util.concurrent.Executors
import java.util.zip.ZipFile

class UpdateFiles : FileProvider()

/** Only the updates flavor registers this channel. No caller-provided file paths,
 * intents or package names. The final decision always belongs to Android. */
@Suppress("DEPRECATION")
class UpdateChannel(private val host: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "id.linggauai.kasirumkm/update")
    private val prefs = host.getSharedPreferences("pos_updates", Context.MODE_PRIVATE)
    private val worker = Executors.newSingleThreadExecutor()
    private val apk = File(host.cacheDir, "pos-update/update.apk")
    private val pm = host.packageManager
    @Volatile private var closed = false
    private val pickCode = 0x4259
    private var pending: MethodChannel.Result? = null
    private var expectedSize = 0L

    init {
        channel.setMethodCallHandler(::call)
        // Clean an installer left in private cache only on a new build.
        val code = version(pm.getPackageInfo(host.packageName, 0))
        if (prefs.getLong("build", -1L) != code) {
            apk.delete()
            File(apk.path + ".part").delete()
            prefs.edit().putLong("build", code).remove("version").remove("checked").apply()
        }
    }

    fun dispose() {
        closed = true
        pending = null
        channel.setMethodCallHandler(null)
        worker.shutdownNow()
    }

    private fun call(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "prefs" -> result.success(prefs.all)
                "remember" -> {
                    val edit = prefs.edit()
                    call.argument<Boolean>("auto")?.let { edit.putBoolean("auto", it) }
                    call.argument<Number>("checked")?.let { edit.putLong("checked", it.toLong()) }
                    call.argument<String>("version")?.let { edit.putString("version", it) }
                    edit.apply()
                    result.success(null)
                }
                "allowed" -> result.success(pm.canRequestPackageInstalls())
                "permission" -> {
                    host.startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                        Uri.parse("package:" + host.packageName)))
                    result.success(null)
                }
                "pick" -> {
                    check(pending == null)
                    expectedSize = requireNotNull(call.argument<Number>("bytes")).toLong()
                    check(expectedSize in 1L..209715200L)
                    val picker = Intent(Intent.ACTION_OPEN_DOCUMENT)
                        .addCategory(Intent.CATEGORY_OPENABLE)
                        .setType("application/vnd.android.package-archive")
                        .putExtra(Intent.EXTRA_LOCAL_ONLY, true)
                    host.startActivityForResult(picker, pickCode)
                    pending = result
                }
                "discard" -> {
                    apk.delete()
                    File(apk.path + ".part").delete()
                    result.success(null)
                }
                "verify", "install" -> worker.execute {
                    val valid = runCatching { verify(call) }.isSuccess
                    host.runOnUiThread {
                        if (closed) return@runOnUiThread
                        if (!valid) {
                            apk.delete()
                            result.error("invalid", "APK ditolak", null)
                        } else if (call.method == "verify") {
                            result.success(null)
                        } else {
                            try {
                                check(host.hasWindowFocus() && !host.isFinishing && pm.canRequestPackageInstalls())
                                val uri = FileProvider.getUriForFile(host, host.packageName + ".updates", apk)
                                val intent = Intent(Intent.ACTION_VIEW)
                                    .setDataAndType(uri, "application/vnd.android.package-archive")
                                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                // Only a system handler can receive the one read grant.
                                val installer = pm.queryIntentActivities(intent, PackageManager.MATCH_SYSTEM_ONLY)
                                    .first { it.activityInfo.exported }.activityInfo
                                intent.setClassName(installer.packageName, installer.name)
                                host.startActivity(intent)
                                result.success(null)
                            } catch (_: Exception) {
                                result.error("installer", "Pemasang tidak tersedia", null)
                            }
                        }
                    }
                }
                else -> result.notImplemented()
            }
        } catch (_: Exception) {
            result.error("android", "Periksa setelan Android", null)
        }
    }

    // Read one user-selected document with a transient grant, never a raw
    // filesystem path. Bound writes even if the provider misreports its size.
    fun handleResult(request: Int, status: Int, data: Intent?): Boolean {
        if (request != pickCode) return false
        val reply = pending ?: return true
        pending = null
        val uri = data?.data
        if (status != Activity.RESULT_OK || uri == null) {
            reply.success(false)
            return true
        }
        if (uri.scheme != "content" || uri.authority == host.packageName + ".updates") {
            reply.error("invalid", "Sumber berkas ditolak", null)
            return true
        }
        val expected = expectedSize
        worker.execute {
            val part = File(apk.path + ".part")
            val failure = runCatching {
                requireNotNull(apk.parentFile).mkdirs()
                apk.delete()
                var total = 0L
                requireNotNull(host.contentResolver.openInputStream(uri)).use { input ->
                    part.outputStream().use { output ->
                        val block = ByteArray(131072)
                        while (true) {
                            check(!closed)
                            val n = input.read(block)
                            if (n < 0) break
                            total += n
                            require(total <= expected)
                            output.write(block, 0, n)
                        }
                    }
                }
                require(total == expected)
                check(!closed && part.renameTo(apk))
            }.exceptionOrNull()
            part.delete()
            host.runOnUiThread {
                if (closed) return@runOnUiThread
                if (failure == null) reply.success(true)
                else reply.error(if (failure is IllegalArgumentException) "invalid" else "read",
                    "Berkas tidak dapat dipakai", null)
            }
        }
        return true
    }

    private fun version(info: PackageInfo) = if (Build.VERSION.SDK_INT >= 28)
        info.longVersionCode else info.versionCode.toLong()

    private fun signer(info: PackageInfo): ByteArray {
        val signers = if (Build.VERSION.SDK_INT >= 28)
            requireNotNull(info.signingInfo).apkContentsSigners else info.signatures
        return MessageDigest.getInstance("SHA-256").digest(requireNotNull(signers).single().toByteArray())
    }

    private fun verify(call: MethodCall) {
        val bytes = requireNotNull(call.argument<Number>("bytes")).toLong()
        check(bytes in 1L..209715200L && apk.isFile && apk.length() == bytes)
        val sha = MessageDigest.getInstance("SHA-256")
        apk.inputStream().use { stream ->
            val block = ByteArray(131072)
            while (true) {
                val n = stream.read(block)
                if (n < 0) break
                sha.update(block, 0, n)
            }
        }
        check(sha.digest().joinToString("") { "%02x".format(it) } == call.argument<String>("hash"))
        ZipFile(apk).use { zip ->
            for (name in listOf("classes.dex", "AndroidManifest.xml", "resources.arsc")) {
                check(zip.getEntry(name) != null)
            }
        }
        val flags = if (Build.VERSION.SDK_INT >= 28) PackageManager.GET_SIGNING_CERTIFICATES
            else PackageManager.GET_SIGNATURES
        val installed = pm.getPackageInfo(host.packageName, flags)
        val incoming = requireNotNull(pm.getPackageArchiveInfo(apk.path, flags))
        check(installed.packageName == "id.linggauai.kasirumkm" && incoming.packageName == installed.packageName)
        check(version(incoming) == requireNotNull(call.argument<Number>("build")).toLong())
        check(version(incoming) > version(installed) && incoming.versionName == call.argument<String>("version"))
        check(requireNotNull(incoming.applicationInfo).minSdkVersion <= Build.VERSION.SDK_INT)
        check(MessageDigest.isEqual(signer(installed), signer(incoming)))
    }
}
