package kz.berikpos.berik_dst

import android.Manifest
import android.annotation.SuppressLint
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import androidx.core.location.LocationListenerCompat
import androidx.core.location.LocationManagerCompat
import androidx.core.location.LocationRequestCompat
import io.flutter.plugin.common.MethodCall
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors

/** Жұмыс орны: ортасы мен радиусы (метр) */
class Place(val id: Int, val lat: Double, val lon: Double, val radius: Double) {
    fun far(l: Location): Double {
        val d = FloatArray(1)
        Location.distanceBetween(lat, lon, l.latitude, l.longitude, d)
        return d[0].toDouble()
    }
}

/**
 * Смена күйі мен оқиғалары (iOS-тағы GeoMon). Тек смена ашық кезде жазылады; координат сақталмайды және серверге жіберілмейді,
 * тек «шықты / кірді» мен уақыты. Бақылаудың өзін ShiftService жүргізеді.
 */
object Geo {
    private val io = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private var sending = false

    fun store(c: Context): SharedPreferences = c.applicationContext.getSharedPreferences("att", Context.MODE_PRIVATE)

    // Рұқсаттар

    fun allowed(c: Context) = ContextCompat.checkSelfPermission(c, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED
    /** Өлшемнің жасы, мс. Кей телефонның GPS-і бұл өріске басқа сағатты жазады (теріс не жылдармен өлшенеді): ондайда жаңа деп аламыз */
    fun age(l: Location): Long {
        val ms = (SystemClock.elapsedRealtimeNanos() - l.elapsedRealtimeNanos) / 1_000_000
        return if (ms < 0 || ms > 24 * 3_600_000L) 0 else ms
    }

    fun turnedOn(c: Context) = LocationManagerCompat.isLocationEnabled(c.getSystemService(Context.LOCATION_SERVICE) as LocationManager)
    fun awake(c: Context) = (c.getSystemService(Context.POWER_SERVICE) as PowerManager).isIgnoringBatteryOptimizations(c.packageName)

    /** always: экран өшкенде де бақылау тоқтамайды, precise: дәл локация рұқсаты бар және қосулы */
    fun permission(c: Context) = mapOf("always" to awake(c), "precise" to (allowed(c) && turnedOn(c)))

    @Suppress("DEPRECATION")
    fun fake(l: Location) = if (Build.VERSION.SDK_INT >= 31) l.isMock else l.isFromMockProvider

    // Күй

    fun shift(c: Context) = store(c).getBoolean("shift", false)
    fun near(c: Context) = store(c).getBoolean("near", false)
    fun inside(c: Context) = store(c).getBoolean("inside", true)
    fun places(c: Context): List<Place> = try {
        val a = JSONArray(store(c).getString("places", "[]"))
        (0 until a.length()).map { a.getJSONObject(it) }.map { Place(it.getInt("id"), it.getDouble("lat"), it.getDouble("lon"), it.getDouble("radius")) }
    } catch (_: Exception) {
        emptyList()
    }

    fun config(c: Context, a: MethodCall) {
        val on = a.argument<Boolean>("shift") == true
        val list = JSONArray()
        for (p in a.argument<List<Map<String, Any?>>>("places") ?: emptyList()) {
            val id = "${p["id"]}".toIntOrNull() ?: continue
            val lat = (p["lat"] as? Number)?.toDouble() ?: continue
            val lon = (p["lon"] as? Number)?.toDouble() ?: continue
            val r = (p["radius"] as? Number)?.toDouble() ?: continue
            list.put(JSONObject().put("id", id).put("lat", lat).put("lon", lon).put("radius", r))
        }
        val was = shift(c)
        store(c).edit().apply {
            putString("server", a.argument("server"))
            putString("token", a.argument("token"))
            putString("lang", a.argument("lang"))
            putString("places", list.toString())
            putBoolean("near", a.argument<Boolean>("near") == true)
            putBoolean("shift", on)
            // «Келдім» аймақ ішінде ғана өтеді, сондықтан смена «ішінде» деп басталады
            if (on != was) putBoolean("inside", true).remove("geo_off")
        }.apply()
        sync(c)
    }

    /** Смена ашық болса бақылау жүріп тұрсын, жабылса тоқтасын */
    fun sync(c: Context) {
        checkPermission(c)
        ShiftService.sync(c)
        send(c)
    }

    fun clear(c: Context) {
        store(c).edit().clear().apply()
        ShiftService.sync(c)
    }

    fun checkPermission(c: Context) {
        if (!shift(c)) return
        val off = !(allowed(c) && turnedOn(c))
        if (off == store(c).getBoolean("geo_off", false)) return
        store(c).edit().putBoolean("geo_off", off).apply()
        add(c, if (off) "geo_off" else "geo_on", null, System.currentTimeMillis())
    }

    /** Аймақ ішінде ме, сыртта ма: күй ауысса ғана жазылады */
    fun judge(c: Context, isIn: Boolean, place: Int?, at: Long) {
        if (!shift(c) || inside(c) == isIn) return
        store(c).edit().putBoolean("inside", isIn).apply()
        add(c, if (isIn) "enter" else "exit", place, at)
    }

    private fun queue(c: Context) = try {
        JSONArray(store(c).getString("queue", "[]"))
    } catch (_: Exception) {
        JSONArray()
    }

    private fun tail(a: JSONArray, from: Int) = JSONArray().also { for (i in maxOf(0, from) until a.length()) it.put(a.get(i)) }

    private fun add(c: Context, kind: String, place: Int?, at: Long) {
        val e = JSONObject().put("k", kind).put("t", at / 1000)
        if (place != null) e.put("place", place)
        val q = queue(c).put(e)
        store(c).edit().putString("queue", tail(q, q.length() - 200).toString()).apply()
        send(c)
    }

    /** Кезектегі оқиғаларды серверге жіберу (негізгі ағыннан шақырылады). Интернет болмаса кезекте қалып, келесі жолы кетеді */
    fun send(context: Context) {
        val c = context.applicationContext
        val list = queue(c)
        val server = store(c).getString("server", null)
        val token = store(c).getString("token", null)
        if (sending || list.length() == 0 || server == null || token == null) return
        sending = true
        val lock = (c.getSystemService(Context.POWER_SERVICE) as PowerManager).newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "berik:send")
        lock.acquire(45_000)
        io.execute {
            val ok = try {
                post("$server/api/?a=att_ev", token, JSONObject().put("events", list).toString())
            } catch (_: Exception) {
                false
            }
            main.post {
                sending = false
                // Осы арада басқа адам кірген болса, оның кезегіне тимейміз
                if (ok && store(c).getString("token", null) == token) {
                    val rest = tail(queue(c), list.length())
                    store(c).edit().putString("queue", rest.toString()).apply()
                    if (rest.length() > 0) send(c)
                }
                if (lock.isHeld) lock.release()
            }
        }
    }

    private fun post(url: String, token: String, body: String): Boolean {
        val u = URL(url).openConnection() as HttpURLConnection
        try {
            u.connectTimeout = 15_000
            u.readTimeout = 20_000
            u.requestMethod = "POST"
            u.doOutput = true
            u.setRequestProperty("Content-Type", "application/json")
            u.setRequestProperty("Authorization", "Bearer $token")
            u.setRequestProperty("X-Token", token)
            u.outputStream.use { it.write(body.toByteArray()) }
            return u.responseCode == 200 && JSONObject(u.inputStream.bufferedReader().readText()).optBoolean("ok")
        } finally {
            u.disconnect()
        }
    }

    // Хабарламалар

    fun t(c: Context, kz: String, ru: String, en: String, uz: String, ky: String) = when (store(c).getString("lang", "kz")) {
        "ru" -> ru
        "en" -> en
        "uz" -> uz
        "ky" -> ky
        else -> kz
    }

    fun note(c: Context, channel: String, name: String, high: Boolean): NotificationCompat.Builder {
        if (Build.VERSION.SDK_INT >= 26) {
            val m = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            m.createNotificationChannel(NotificationChannel(channel, name, if (high) NotificationManager.IMPORTANCE_HIGH else NotificationManager.IMPORTANCE_LOW).apply { setShowBadge(false) })
        }
        val open = PendingIntent.getActivity(
            c, 0, Intent(c, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        return NotificationCompat.Builder(c, channel).setSmallIcon(R.drawable.ic_stat).setColor(0xFF0EA768.toInt()).setContentIntent(open)
    }
}

/** Бір реттік дәл өлшем: бірнеше көзден (GPS, желі) ең дәлі алынады. [good] метрге жетсе, күтпей бітеді */
class Fix(private val c: Context, private val time: Long, private val good: Float, private val done: (Location?) -> Unit) {
    private val manager = c.getSystemService(Context.LOCATION_SERVICE) as LocationManager
    private val main = Handler(Looper.getMainLooper())
    private val listeners = ArrayList<LocationListener>()
    private var best: Location? = null
    private var over = false
    private val end = Runnable { finish() }

    @SuppressLint("MissingPermission")
    fun start() {
        main.postDelayed(end, time)
        val all = manager.allProviders
        val use = listOfNotNull(
            if (Build.VERSION.SDK_INT >= 31) LocationManager.FUSED_PROVIDER else null,
            LocationManager.GPS_PROVIDER,
            LocationManager.NETWORK_PROVIDER,
        ).filter { it in all }
        val req = LocationRequestCompat.Builder(1000).setQuality(LocationRequestCompat.QUALITY_HIGH_ACCURACY).setMinUpdateIntervalMillis(500).build()
        for (p in use) {
            val l = LocationListenerCompat { got(it) }
            try {
                LocationManagerCompat.requestLocationUpdates(manager, p, req, l, Looper.getMainLooper())
                listeners.add(l)
            } catch (_: Exception) {
                // рұқсат осы сәтте алынған не бұл көз жоқ
            }
        }
        if (listeners.isEmpty()) main.post(end)
    }

    private fun got(l: Location) {
        if (over || !l.hasAccuracy() || Geo.age(l) > 15_000) return
        val b = best
        // Жалған локация бір рет келсе де, нағызы оны жасырып қалмауы керек
        if (b != null && Geo.fake(b) && !Geo.fake(l)) return
        if (b == null || l.accuracy <= b.accuracy || Geo.fake(l)) best = l
        if (l.accuracy <= good) finish()
    }

    fun stop() {
        over = true
        main.removeCallbacks(end)
        for (l in listeners) manager.removeUpdates(l)
        listeners.clear()
    }

    private fun finish() {
        if (over) return
        stop()
        done(best)
    }
}
