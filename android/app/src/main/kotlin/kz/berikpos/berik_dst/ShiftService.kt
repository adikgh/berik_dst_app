package kz.berikpos.berik_dst

import android.app.AlarmManager
import android.app.NotificationManager
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.hardware.Sensor
import android.hardware.SensorManager
import android.hardware.TriggerEvent
import android.hardware.TriggerEventListener
import android.location.Location
import android.location.LocationManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat

/**
 * Смена ашық кезде ғана жүретін бақылау. Жоғарыда хабарламасы тұрады, Android онсыз фонда локация бермейді.
 * GPS үнемі қосулы емес: қозғалыс датчигі адам жүрді десе ғана 15 секундқа өлшейді, отырса 5 минутта бір.
 * Бір өлшемге сенбейді, «шықты» деп екі рет қатар шыққанда ғана жазады (iOS-тағы NearWatch сияқты).
 */
class ShiftService : Service() {
    private val main = Handler(Looper.getMainLooper())
    private val alarms by lazy { getSystemService(Context.ALARM_SERVICE) as AlarmManager }
    private val sensors by lazy { getSystemService(Context.SENSOR_SERVICE) as SensorManager }
    private val walk: Sensor? by lazy { sensors.getDefaultSensor(Sensor.TYPE_SIGNIFICANT_MOTION) }
    private lateinit var lock: PowerManager.WakeLock
    private var fix: Fix? = null
    private var suspect = 0L
    private var lastBurst = -HOUR
    private var lastWalk = -HOUR
    private var alive = false

    private val again = AlarmManager.OnAlarmListener { burst() }
    private val later = Runnable { burst() }
    private val rearm = Runnable { arm() }
    private val step = object : TriggerEventListener() {
        override fun onTrigger(e: TriggerEvent?) {
            lastWalk = SystemClock.elapsedRealtime()
            val wait = 40_000 - (lastWalk - lastBurst)
            if (fix == null) if (wait <= 0) burst() else plan(wait)
            main.postDelayed(rearm, 30_000)
        }
    }
    private val switched = object : BroadcastReceiver() {
        override fun onReceive(c: Context, i: Intent) {
            Geo.checkPermission(c)
            burst()
        }
    }

    override fun onBind(i: Intent?): IBinder? = null

    override fun onStartCommand(i: Intent?, flags: Int, id: Int): Int {
        if (!Geo.shift(this) || !Geo.allowed(this)) {
            stopSelf()
            return START_NOT_STICKY
        }
        // Телефон программаны өзі жауып, қайта көтерді: бұл жолы локация берілмейді, адам программаны ашуы керек
        if (i == null) {
            wake(this)
            stopSelf()
            return START_NOT_STICKY
        }
        try {
            ServiceCompat.startForeground(this, ID, note(), if (Build.VERSION.SDK_INT >= 29) ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION else 0)
        } catch (e: Exception) {
            Log.w(TAG, "startForeground", e)
            wake(this)
            stopSelf()
            return START_NOT_STICKY
        }
        (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).cancel(WAKE_ID)
        if (!alive) {
            alive = true
            live = this
            lock = (getSystemService(Context.POWER_SERVICE) as PowerManager).newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "berik:shift").apply { setReferenceCounted(false) }
            ContextCompat.registerReceiver(this, switched, IntentFilter(LocationManager.PROVIDERS_CHANGED_ACTION).apply { addAction(LocationManager.MODE_CHANGED_ACTION) }, ContextCompat.RECEIVER_NOT_EXPORTED)
            arm()
            burst()
        }
        return START_STICKY
    }

    override fun onDestroy() {
        if (alive) {
            alive = false
            unregisterReceiver(switched)
            walk?.let { sensors.cancelTriggerSensor(step, it) }
            fix?.stop()
            fix = null
            main.removeCallbacksAndMessages(null)
            alarms.cancel(again)
            if (lock.isHeld) lock.release()
        }
        if (live === this) live = null
        super.onDestroy()
    }

    private fun note() = Geo.note(this, "shift", Geo.t(this, "Смена", "Смена", "Shift", "Smena", "Смена"), false)
        .setContentTitle(Geo.t(this, "Смена ашық", "Смена открыта", "Shift is open", "Smena ochiq", "Смена ачык"))
        .setContentText(
            if (Geo.near(this)) {
                Geo.t(
                    this, "Жұмыс орнынан шыққан және қайтқан уақыт жазылады", "Записывается время выхода с работы и возвращения", "Records when you leave work and come back",
                    "Ish joyidan chiqqan va qaytgan vaqt yoziladi", "Жумуш ордунан чыккан жана кайткан убакыт жазылат",
                )
            } else {
                Geo.t(
                    this, "Жұмыс орнына қайтқанда кезекке өзіңіз тұрасыз", "Вернётесь на место и сами встанете в очередь", "You join the queue when you are back at work",
                    "Ish joyiga qaytganda navbatga o‘zingiz turasiz", "Жумуш ордуна кайтканда кезекке өзүңүз турасыз",
                )
            },
        )
        .setOngoing(true).setSilent(true).setShowWhen(false).setCategory(NotificationCompat.CATEGORY_SERVICE).build()

    /** Датчик бір рет ғана белгі береді, сондықтан әр жолы қайта қосылады */
    private fun arm() {
        if (alive) walk?.let { sensors.requestTriggerSensor(step, it) }
    }

    private fun plan(wait: Long) {
        main.removeCallbacks(later)
        main.postDelayed(later, wait)
        // Экран өшіп, телефон ұйықтап жатса, Handler тұрып қалады
        val at = SystemClock.elapsedRealtime() + wait
        try {
            alarms.setExact(AlarmManager.ELAPSED_REALTIME_WAKEUP, at, TAG, again, main)
        } catch (e: SecurityException) {
            // Рұқсатты адам баптаудан алып тастаған: сәл кешігіп оянады
            alarms.setWindow(AlarmManager.ELAPSED_REALTIME_WAKEUP, at, 60_000, TAG, again, main)
        }
    }

    private fun burst() {
        if (!alive || fix != null) return
        main.removeCallbacks(later)
        alarms.cancel(again)
        Geo.checkPermission(this)
        Geo.send(this)
        lastBurst = SystemClock.elapsedRealtime()
        if (!Geo.allowed(this) || !Geo.turnedOn(this)) return plan(5 * MIN)
        lock.acquire(30_000)
        fix = Fix(this, 15_000, 12f) { l ->
            fix = null
            if (l != null) decide(l)
            next()
            // Оқиға кетіп үлгерсін
            main.postDelayed({ if (fix == null && lock.isHeld) lock.release() }, 3_000)
        }.also { it.start() }
    }

    private fun next() {
        val moving = SystemClock.elapsedRealtime() - lastWalk < 3 * MIN
        plan(
            when {
                suspect != 0L && Geo.inside(this) -> 12_000
                !Geo.inside(this) -> 45_000
                walk == null -> 150_000
                moving -> 45_000
                else -> 5 * MIN
            },
        )
    }

    /** Курьерге дәлдік керек емес, тек қайтып келгені: аймағы iOS-тағыдай кеңірек */
    private fun reach(p: Place) = if (Geo.near(this)) p.radius else maxOf(100.0, p.radius + 50)

    private fun decide(l: Location) {
        val places = Geo.places(this)
        if (l.accuracy > 50 || places.isEmpty() || Geo.fake(l)) return
        val at = System.currentTimeMillis() - (SystemClock.elapsedRealtimeNanos() - l.elapsedRealtimeNanos) / 1_000_000
        if (places.all { it.far(l) - l.accuracy > reach(it) + 5 }) {
            if (suspect == 0L) suspect = at
            if (at - suspect >= 10_000) Geo.judge(this, false, null, suspect)
        } else {
            val p = places.firstOrNull { it.far(l) - minOf(l.accuracy, 25f) <= reach(it) } ?: return
            suspect = 0
            Geo.judge(this, true, p.id, at)
        }
    }

    companion object {
        private const val TAG = "berik"
        private const val ID = 71
        private const val WAKE_ID = 72
        private const val MIN = 60_000L
        private const val HOUR = 60 * MIN
        private var live: ShiftService? = null

        /** Программа экранда тұр ма: фонда басталған бақылауға Android локация бермейді */
        var front = false

        /** Программа ашық тұрғанда шақырылады */
        fun sync(c: Context) {
            val want = Geo.shift(c) && Geo.allowed(c) && Geo.places(c).isNotEmpty()
            val i = Intent(c, ShiftService::class.java)
            if (!want) {
                c.stopService(i)
            } else if (live == null && front) {
                try {
                    ContextCompat.startForegroundService(c, i.putExtra("on", true))
                } catch (e: Exception) {
                    Log.w(TAG, "start", e)
                }
            }
        }

        fun wake(c: Context) {
            val m = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            m.notify(
                WAKE_ID,
                Geo.note(c, "shift_wake", Geo.t(c, "Смена тоқтап қалса", "Если смена прервалась", "If the shift is interrupted", "Smena uzilsa", "Смена үзүлсө"), true)
                    .setContentTitle(Geo.t(c, "Программаны ашыңыз", "Откройте программу", "Open the app", "Ilovani oching", "Программаны ачыңыз"))
                    .setContentText(
                        Geo.t(
                            c, "Сменаңыз ашық, бірақ телефон бақылауды тоқтатып қойды", "Смена открыта, но телефон остановил контроль", "Your shift is open, but the phone stopped tracking",
                            "Smenangiz ochiq, lekin telefon nazoratni to‘xtatib qo‘ydi", "Сменаңыз ачык, бирок телефон көзөмөлдү токтотуп койду",
                        ),
                    )
                    .setAutoCancel(true).build(),
            )
        }
    }
}

/** Телефон өшіп қосылса не программа жаңарса, ашық смена ұмытылмауы керек */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent) {
        if (i.action != Intent.ACTION_BOOT_COMPLETED && i.action != Intent.ACTION_MY_PACKAGE_REPLACED) return
        if (Geo.shift(c) && Geo.allowed(c)) ShiftService.wake(c)
    }
}
