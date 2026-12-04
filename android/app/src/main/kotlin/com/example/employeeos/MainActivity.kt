package com.yashnautiyal.employeeos

import android.content.ContentResolver
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import android.util.Log
import android.webkit.MimeTypeMap
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.util.UUID
import java.util.concurrent.Executors

// Mirrors ShareLimits in lib/core/share/share_limits.dart (keep in sync). Enforced here too so we never
// copy what Dart would reject. Providers often report no size, so the byte cap is enforced while streaming.
private const val MAX_SHARE_FILE_BYTES = 25L * 1024 * 1024
private const val MAX_SHARE_FILES = 10

private const val TAG = "ShareReceive"
private const val METHODS_CHANNEL = "employeeos/share/methods"
private const val EVENTS_CHANNEL = "employeeos/share/events"

// activity-alias names in AndroidManifest.xml -> payload "destination".
private val SHARE_DESTINATIONS = mapOf(
    "com.yashnautiyal.employeeos.ShareToChat" to "chat",
    "com.yashnautiyal.employeeos.ShareToFiles" to "files",
    "com.yashnautiyal.employeeos.ShareToKanban" to "kanban",
)

/**
 * Receives ACTION_SEND / ACTION_SEND_MULTIPLE from other apps and hands them to Dart.
 *
 * Payload: {"files": [{"path", "name", "mime", "size"}], "text": String?, "skipped": [{"name", "reason"}]}.
 * `skipped` lists files that were not copied; reason is "too_large", "too_many" or "unreadable".
 * `destination` is "chat", "files" or "kanban" from the share-sheet entry (activity-alias) the user picked;
 * the key is absent when the share did not come through one of those aliases.
 * - Cold start: Dart calls `getInitialShare` on [METHODS_CHANNEL] (returns the payload once, then null).
 * - Warm start: payload is pushed on [EVENTS_CHANNEL]; kept as pending until Dart listens.
 */
class MainActivity : FlutterActivity() {
    // Copies run here so big files never block the UI thread.
    private val io = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    // All fields below are only touched on the main thread.
    private var pending: Map<String, Any?>? = null
    private var copiesInFlight = 0
    private val waitingForInitial = mutableListOf<MethodChannel.Result>()
    private var sink: EventChannel.EventSink? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, METHODS_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitialShare" ->
                    // Cold start copy may still be running: answer when it finishes.
                    if (copiesInFlight > 0) waitingForInitial += result else result.success(takePending())
                else -> result.notImplemented()
            }
        }

        EventChannel(messenger, EVENTS_CHANNEL).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                sink = events
                takePending()?.let(events::success)
            }

            override fun onCancel(arguments: Any?) {
                sink = null
            }
        })
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Non-null state means the activity was recreated: its intent was already handled.
        if (savedInstanceState == null) readShare(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        readShare(intent)
    }

    override fun onDestroy() {
        io.shutdown()
        super.onDestroy()
    }

    private fun readShare(intent: Intent?) {
        if (intent == null) return
        val action = intent.action
        if (action != Intent.ACTION_SEND && action != Intent.ACTION_SEND_MULTIPLE) return
        // Reopening from Recents re-delivers the original share intent; skip it.
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return

        val uris = streamUris(intent)
        val text = intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()?.takeIf { it.isNotBlank() }
        // When launched through an alias, component names the alias, not MainActivity.
        val destination = SHARE_DESTINATIONS[intent.component?.className]
        setIntent(Intent()) // consume, so getIntent() never returns this share again
        if (uris.isEmpty() && text == null) return

        copiesInFlight++
        io.execute {
            // Copy right away: the read grant on these URIs ends when this activity goes away.
            val dir = File(cacheDir, "shared/${UUID.randomUUID()}").apply { mkdirs() }
            val skipped = mutableListOf<Map<String, String>>()
            val files = uris.take(MAX_SHARE_FILES).mapNotNull { copyToCache(it, dir, skipped) }
            uris.drop(MAX_SHARE_FILES).forEach { skipped += skip(it, null, "too_many") }
            if (files.isEmpty()) dir.delete()
            // Delivered even when nothing was copied, so Dart can tell the user why.
            val payload = buildMap {
                put("files", files)
                put("text", text)
                put("skipped", skipped)
                if (destination != null) put("destination", destination)
            }
            main.post {
                copiesInFlight--
                deliver(payload)
            }
        }
    }

    // Main thread only. Each MethodChannel.Result is answered exactly once.
    private fun deliver(payload: Map<String, Any?>?) {
        if (payload != null) pending = payload // shortcut: keeps only the newest undelivered share
        if (waitingForInitial.isNotEmpty()) {
            val value = takePending()
            waitingForInitial.forEach { it.success(value) }
            waitingForInitial.clear()
        } else {
            sink?.let { s -> takePending()?.let(s::success) }
        }
    }

    private fun takePending(): Map<String, Any?>? = pending.also { pending = null }

    private fun streamUris(intent: Intent): List<Uri> {
        val fromExtra: List<Uri> = if (intent.action == Intent.ACTION_SEND_MULTIPLE) {
            if (Build.VERSION.SDK_INT >= 34) {
                intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM, Uri::class.java)
            } else {
                @Suppress("DEPRECATION") intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)
            }.orEmpty()
        } else {
            listOfNotNull(
                if (Build.VERSION.SDK_INT >= 34) {
                    intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
                } else {
                    @Suppress("DEPRECATION") intent.getParcelableExtra(Intent.EXTRA_STREAM)
                }
            )
        }
        // Some senders only fill ClipData.
        val uris = fromExtra.ifEmpty {
            val clip = intent.clipData ?: return@ifEmpty emptyList()
            (0 until clip.itemCount).mapNotNull { clip.getItemAt(it).uri }
        }
        return uris.filter(::isSafeToRead).distinct()
    }

    // Only content:// from other apps. file:// or our own providers would let a sender trick us into
    // copying (and then uploading) this app's private files.
    private fun isSafeToRead(uri: Uri): Boolean {
        if (uri.scheme != ContentResolver.SCHEME_CONTENT) return false
        val authority = uri.authority ?: return false
        return packageManager.resolveContentProvider(authority, 0)?.packageName != packageName
    }

    private fun skip(uri: Uri, displayName: String?, reason: String) =
        mapOf("name" to sanitizeName(displayName ?: uri.lastPathSegment), "reason" to reason)

    // Runs on the io thread. Returns null (and adds to [skipped]) on any failure or when over the size cap.
    private fun copyToCache(uri: Uri, dir: File, skipped: MutableList<Map<String, String>>): Map<String, Any>? {
        var out: File? = null
        var displayName: String? = null
        var reason = "unreadable"
        try {
            var reportedSize: Long? = null
            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE), null, null, null)
                ?.use { c ->
                    if (c.moveToFirst()) {
                        val n = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                        val s = c.getColumnIndex(OpenableColumns.SIZE)
                        if (n >= 0 && !c.isNull(n)) displayName = c.getString(n)
                        if (s >= 0 && !c.isNull(s)) reportedSize = c.getLong(s)
                    }
                }
            if ((reportedSize ?: -1L) > MAX_SHARE_FILE_BYTES) {
                Log.w(TAG, "skipped $uri: $reportedSize bytes")
                skipped += skip(uri, displayName, "too_large")
                return null
            }

            val name = sanitizeName(displayName ?: uri.lastPathSegment)
            val mime = contentResolver.getType(uri) ?: guessMime(name)
            val target = uniqueFile(dir, name).also { out = it }

            val input = contentResolver.openInputStream(uri) ?: return null
            var written = 0L
            input.use { i ->
                target.outputStream().use { o ->
                    val buf = ByteArray(64 * 1024)
                    while (true) {
                        val n = i.read(buf)
                        if (n < 0) break
                        written += n
                        if (written > MAX_SHARE_FILE_BYTES) {
                            reason = "too_large"
                            throw IOException("over $MAX_SHARE_FILE_BYTES bytes")
                        }
                        o.write(buf, 0, n)
                    }
                }
            }
            return mapOf("path" to target.absolutePath, "name" to target.name, "mime" to mime, "size" to written)
        } catch (e: SecurityException) { // grant missing or revoked
            Log.w(TAG, "skipped $uri", e)
        } catch (e: IOException) { // includes FileNotFoundException and the size cap
            Log.w(TAG, "skipped $uri", e)
        } catch (e: IllegalArgumentException) { // malformed URI from the sender
            Log.w(TAG, "skipped $uri", e)
        }
        out?.delete()
        skipped += skip(uri, displayName, reason)
        return null
    }

    private fun sanitizeName(raw: String?): String {
        val base = raw.orEmpty().substringAfterLast('/').substringAfterLast('\\')
            .replace("..", "").filter { it >= ' ' }.trim().take(150)
        return base.ifEmpty { "file" }
    }

    private fun guessMime(name: String): String =
        MimeTypeMap.getSingleton().getMimeTypeFromExtension(name.substringAfterLast('.', "").lowercase())
            ?: "application/octet-stream"

    // Two shared files can have the same name ("image.jpg"); keep both.
    private fun uniqueFile(dir: File, name: String): File {
        var f = File(dir, name)
        var i = 2
        while (f.exists()) {
            val dot = name.lastIndexOf('.').takeIf { it > 0 } ?: name.length
            f = File(dir, "${name.substring(0, dot)} ($i)${name.substring(dot)}")
            i++
        }
        return f
    }
}
