package com.rimal.rimal2

import android.content.Context
import android.media.AudioAttributes
import android.media.SoundPool
import io.flutter.FlutterInjector
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import java.io.File
import java.io.IOException

class MainActivity : FlutterActivity() {
    private var sounds: SoundBank? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        sounds = SoundBank(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        sounds?.close()
        sounds = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}

/**
 * The sounds of the game (`lib/app/voices_phone.dart`). All lie in memory, and each begins with one call.
 * The messages come in order on a thread of their own, so a sound never waits for a picture.
 */
class SoundBank(private val context: Context, messenger: BinaryMessenger) : MethodChannel.MethodCallHandler {
    private val channel =
        MethodChannel(messenger, "rimal/sounds", StandardMethodCodec.INSTANCE, messenger.makeBackgroundTaskQueue())
    private val sounds = HashMap<String, Int>()
    private var pool: SoundPool? = null
    private var streams = IntArray(0)

    init {
        channel.setMethodCallHandler(this)
    }

    @Synchronized
    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "wake" -> {
                if (pool == null) {
                    val count = call.arguments as Int
                    streams = IntArray(count)
                    // the volume keys of the phone work, and the player's own music keeps playing
                    val game = AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_GAME)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()
                    pool = SoundPool.Builder().setMaxStreams(count).setAudioAttributes(game).build()
                }
                result.success(null)
            }
            "load" -> {
                val name = call.arguments as String
                try {
                    val p = pool
                    if (p != null && name !in sounds) sounds[name] = load(p, name)
                    result.success(null)
                } catch (e: IOException) {
                    result.error("sound", name, null)
                }
            }
            "play" -> {
                val (name, voice, volume) = call.arguments as List<*>
                val p = pool
                val sound = sounds[name]
                if (p != null && sound != null) {
                    val i = voice as Int
                    val v = (volume as Double).toFloat()
                    if (streams[i] != 0) p.stop(streams[i])
                    streams[i] = p.play(sound, v, v, 1, 0, 1f)
                }
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun load(p: SoundPool, name: String): Int {
        val key = FlutterInjector.instance().flutterLoader().getLookupKeyForAsset(name)
        return try {
            context.assets.openFd(key).use { p.load(it, 1) }
        } catch (_: IOException) {
            // packed into the app in a way that cannot be read directly: a copy of it can
            val copy = File(context.cacheDir, name.substringAfterLast('/'))
            context.assets.open(key).use { from -> copy.outputStream().use { from.copyTo(it) } }
            p.load(copy.path, 1)
        }
    }

    @Synchronized
    fun close() {
        channel.setMethodCallHandler(null)
        pool?.release()
        pool = null
        sounds.clear()
    }
}
