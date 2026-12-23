package kz.berikpos.berik_dst

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import android.util.Base64
import androidx.core.app.ActivityCompat
import io.flutter.FlutterInjector
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** Flutter (lib/native.dart) мен Android арасындағы көпір. iOS-тағы сыңары: ios/Runner/AttChannel.swift, командалары мен қате кодтары бірдей */
class AttChannel(private val act: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "berik/att")
    private var face: MethodChannel.Result? = null
    private var locate: MethodChannel.Result? = null
    private var ask: MethodChannel.Result? = null
    private var fix: Fix? = null

    init {
        channel.setMethodCallHandler(::on)
    }

    private fun on(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "face" -> {
                if (face != null) return result.error("no_camera", null, null)
                face = result
                act.startActivityForResult(
                    Intent(act, FaceActivity::class.java)
                        .putExtra("enroll", call.argument<Boolean>("enroll") == true)
                        .putExtra("lang", call.argument<String>("lang") ?: "kz"),
                    FACE,
                )
            }
            "locate" -> {
                if (locate != null) return result.error("no_gps", null, null)
                locate = result
                if (Geo.allowed(act)) {
                    runFix()
                } else {
                    ActivityCompat.requestPermissions(act, arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION), PLACE)
                }
            }
            "config" -> {
                Geo.config(act, call)
                result.success(Geo.permission(act))
            }
            "askAlways" -> askAlways(result)
            "openSettings" -> {
                // Локацияның өзі өшірулі тұрса, керегі сол баптау
                if (Geo.allowed(act) && !Geo.turnedOn(act)) open(Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS)) else open(appSettings())
                result.success(emptyMap<String, Any>())
            }
            "music" -> {
                val file = call.argument<String>("file")
                if (file == null) {
                    Calm.stop()
                } else {
                    val key = FlutterInjector.instance().flutterLoader().getLookupKeyForAsset(file)
                    Calm.play(act.applicationContext, key, call.argument<Number>("at")?.toDouble() ?: 0.0, call.argument<Number>("volume")?.toFloat() ?: 0f)
                }
                result.success(emptyMap<String, Any>())
            }
            "clear" -> {
                Geo.clear(act)
                result.success(emptyMap<String, Any>())
            }
            else -> result.notImplemented()
        }
    }

    private fun appSettings() = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + act.packageName))

    private fun open(i: Intent): Boolean = try {
        act.startActivity(i)
        true
    } catch (_: ActivityNotFoundException) {
        false
    }

    /** Смена кезінде телефон программаны «батарея үнемдеп» жауып тастамауы керек. Локацияға рұқсат болмаса, алдымен сол */
    @SuppressLint("BatteryLife")
    private fun askAlways(result: MethodChannel.Result) {
        if (!Geo.allowed(act)) {
            open(appSettings())
        } else if (!Geo.turnedOn(act)) {
            open(Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS))
        } else if (!Geo.awake(act) && ask == null) {
            try {
                act.startActivityForResult(Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:" + act.packageName)), BATTERY)
                ask = result
                return
            } catch (_: ActivityNotFoundException) {
                open(appSettings())
            }
        }
        result.success(Geo.permission(act))
    }

    private fun runFix() {
        if (!Geo.turnedOn(act)) return doneFix { it.error("loc_off", null, null) }
        fix = Fix(act, 10_000, 20f) { l ->
            fix = null
            doneFix {
                if (l == null) {
                    it.error("no_gps", null, null)
                } else {
                    it.success(mapOf("lat" to l.latitude, "lon" to l.longitude, "acc" to Math.ceil(l.accuracy.toDouble()).toInt(), "mock" to Geo.fake(l)))
                }
            }
        }.also { it.start() }
    }

    private fun doneFix(f: (MethodChannel.Result) -> Unit) {
        val r = locate ?: return
        locate = null
        f(r)
    }

    fun permissionResult(code: Int): Boolean {
        if (code != PLACE) return false
        // «Шамамен» ғана берсе, жұмыс орнын ажырату мүмкін емес
        if (Geo.allowed(act)) runFix() else doneFix { it.error("loc_denied", null, null) }
        return true
    }

    fun activityResult(code: Int, data: Intent?): Boolean {
        when (code) {
            FACE -> {
                val r = face ?: return true
                face = null
                val error = data?.getStringExtra("error")
                val vec = data?.getFloatArrayExtra("vec")
                when {
                    error != null -> r.error(error, null, null)
                    vec == null -> r.success(mapOf("cancel" to true))
                    else -> {
                        val out = hashMapOf<String, Any>("vec" to vec.map { it.toDouble() })
                        data.getByteArrayExtra("photo")?.let { out["photo"] = Base64.encodeToString(it, Base64.NO_WRAP) }
                        r.success(out)
                    }
                }
            }
            BATTERY -> {
                ask?.success(Geo.permission(act))
                ask = null
            }
            else -> return false
        }
        return true
    }

    fun close() {
        channel.setMethodCallHandler(null)
        fix?.stop()
        fix = null
        face = null
        locate = null
        ask = null
    }

    private companion object {
        const val FACE = 7101
        const val PLACE = 7102
        const val BATTERY = 7103
    }
}
