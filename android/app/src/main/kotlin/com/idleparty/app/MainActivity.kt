package com.idleparty.app

import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.view.WindowManager
import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.RejectedExecutionException
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Play's edge-to-edge check. Bars stay hidden by the Flutter immersive lock.
        WindowCompat.setDecorFitsSystemWindows(window, false)
    }

    override fun onDestroy() {
        // Queued backup writes still finish; no new ones are taken.
        backupIo.shutdown()
        super.onDestroy()
    }

    private val screenChannel = "idle_party/screen"
    private val ranksChannel = "idle_party/ranks"
    private val snapshotsChannel = "idle_party/snapshots"

    // One thread keeps save-backup writes in order and off the UI thread.
    private val backupIo: ExecutorService = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    private fun backupFile(slot: Int): File =
        File(File(filesDir, "idle_party_backup"), "slot_${slot.coerceIn(0, 4)}.json")

    /** Runs [work] on the backup thread and answers on the main thread. */
    private fun onBackupThread(result: MethodChannel.Result, work: () -> Any?) {
        try {
            backupIo.execute {
                val value = try {
                    work()
                } catch (e: Exception) {
                    null
                }
                mainHandler.post { result.success(value) }
            }
        } catch (e: RejectedExecutionException) {
            result.success(null)
        }
    }

    /** Temp file, fsync, then rename, so Auto Backup never sees half a save. */
    private fun writeBackupAtomic(slot: Int, json: String) {
        val target = backupFile(slot)
        val dir = target.parentFile ?: throw IOException("no backup dir")
        dir.mkdirs()
        val tmp = File(dir, target.name + ".tmp")
        FileOutputStream(tmp).use { out ->
            out.write(json.toByteArray(Charsets.UTF_8))
            out.fd.sync()
        }
        if (!tmp.renameTo(target)) {
            tmp.delete()
            throw IOException("backup rename failed")
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, screenChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "elapsedRealtime" -> result.success(SystemClock.elapsedRealtime())
                    "writeSaveBackup" -> {
                        val slot = call.argument<Int>("slot") ?: 0
                        val json = call.argument<String>("json") ?: ""
                        if (json.isEmpty()) {
                            result.success(false)
                        } else {
                            onBackupThread(result) {
                                writeBackupAtomic(slot, json)
                                true
                            }
                        }
                    }
                    "readSaveBackup" -> {
                        val slot = call.argument<Int>("slot") ?: 0
                        onBackupThread(result) {
                            val file = backupFile(slot)
                            if (file.exists()) file.readText() else null
                        }
                    }
                    "setKeepScreenOn" -> {
                        val on = call.argument<Boolean>("on") == true
                        runOnUiThread {
                            if (on) {
                                window.addFlags(
                                    WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON,
                                )
                            } else {
                                window.clearFlags(
                                    WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON,
                                )
                            }
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ranksChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "loadAll" -> {
                        val id = call.argument<String>("id") ?: ""
                        PlayRankBoard.loadAll(this, id, result)
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, snapshotsChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "list" -> PlaySnapshotList.list(this, result)
                    else -> result.notImplemented()
                }
            }
    }
}
