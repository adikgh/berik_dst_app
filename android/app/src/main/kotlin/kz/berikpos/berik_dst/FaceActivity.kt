package kz.berikpos.berik_dst

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Typeface
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import android.util.Size
import android.view.Gravity
import android.view.HapticFeedbackConstants
import android.view.View
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.TextView
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.addCallback
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
import androidx.camera.core.resolutionselector.AspectRatioStrategy
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.core.resolutionselector.ResolutionStrategy
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.core.content.ContextCompat
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import org.opencv.core.Core
import org.opencv.core.CvType
import org.opencv.core.Mat
import org.opencv.imgcodecs.Imgcodecs
import org.opencv.imgproc.Imgproc
import java.io.File
import java.util.concurrent.Executors

/** Бет түсіретін экран (iOS-тағы FaceCamera). Кадрлар тек телефонның жадында өңделеді, бейне жазылмайды */
class FaceActivity : ComponentActivity() {
    private val work = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private val enroll by lazy { intent.getBooleanExtra("enroll", false) }
    private val lang by lazy { intent.getStringExtra("lang") ?: "kz" }
    private val flow by lazy { FaceFlow(enroll) }
    private lateinit var preview: PreviewView
    private lateinit var oval: Oval
    private lateinit var hint: TextView
    private lateinit var arrow: TextView

    @Volatile private var closed = false

    private val permit = registerForActivityResult(ActivityResultContracts.RequestPermission()) { if (it) open() else fail("no_camera") }

    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        enableEdgeToEdge(SystemBarStyle.dark(Color.TRANSPARENT), SystemBarStyle.dark(Color.TRANSPARENT))
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        buildView()
        onBackPressedDispatcher.addCallback(this) { close(null) }
        say(Say.NONE)
        main.postDelayed({ fail("timeout") }, 60_000)
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED) open() else permit.launch(Manifest.permission.CAMERA)
    }

    // Көрініс

    private fun dp(x: Int) = (x * resources.displayMetrics.density).toInt()

    private fun text(size: Float) = TextView(this).apply {
        setTextColor(Color.WHITE)
        textSize = size
        gravity = Gravity.CENTER
        typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
    }

    private fun buildView() {
        val root = FrameLayout(this).apply { setBackgroundColor(Color.BLACK) }
        // TextureView: терезе ашылғанда жыпылықтамайды, ескі телефондарда да дұрыс қиылады
        preview = PreviewView(this).apply {
            implementationMode = PreviewView.ImplementationMode.COMPATIBLE
            scaleType = PreviewView.ScaleType.FILL_CENTER
        }
        oval = Oval(this)
        hint = text(22f).apply { accessibilityLiveRegion = View.ACCESSIBILITY_LIVE_REGION_POLITE }
        arrow = text(48f).apply { importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO }
        val close = text(18f).apply {
            text = t("Болдырмау", "Отмена", "Cancel", "Bekor qilish", "Жокко чыгаруу")
            setPadding(dp(28), dp(12), dp(28), dp(12))
            minHeight = dp(48)
            isClickable = true
            isFocusable = true
            setOnClickListener { close(null) }
        }
        val all = FrameLayout.LayoutParams.MATCH_PARENT
        val wrap = FrameLayout.LayoutParams.WRAP_CONTENT
        root.addView(preview, FrameLayout.LayoutParams(all, all))
        root.addView(oval, FrameLayout.LayoutParams(all, all))
        val box = FrameLayout(this)
        box.addView(hint, FrameLayout.LayoutParams(all, wrap, Gravity.TOP).apply { setMargins(dp(24), dp(28), dp(24), 0) })
        box.addView(arrow, FrameLayout.LayoutParams(wrap, wrap, Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL).apply { bottomMargin = dp(76) })
        box.addView(close, FrameLayout.LayoutParams(wrap, wrap, Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL).apply { bottomMargin = dp(16) })
        root.addView(box, FrameLayout.LayoutParams(all, all))
        ViewCompat.setOnApplyWindowInsetsListener(box) { v, i ->
            val b = i.getInsets(WindowInsetsCompat.Type.systemBars() or WindowInsetsCompat.Type.displayCutout())
            v.setPadding(b.left, b.top, b.right, b.bottom)
            i
        }
        setContentView(root)
    }

    private fun t(kz: String, ru: String, en: String, uz: String, ky: String) = when (lang) {
        "ru" -> ru
        "en" -> en
        "uz" -> uz
        "ky" -> ky
        else -> kz
    }

    private fun say(s: Say) {
        val x = when (s) {
            Say.NONE -> t("Бетіңізді шеңберге келтіріңіз", "Поместите лицо в овал", "Place your face in the oval", "Yuzingizni doiraga keltiring", "Бетиңизди тегерекке келтириңиз")
            Say.MANY -> t("Кадрда бір адам болуы керек", "В кадре должен быть один человек", "Only one person should be in the frame", "Kadrda bitta odam bo‘lishi kerak", "Кадрда бир адам болушу керек")
            Say.CLOSER -> t("Жақынырақ келіңіз", "Подойдите ближе", "Come closer", "Yaqinroq keling", "Жакыныраак келиңиз")
            Say.FARTHER -> t("Сәл алыстаңыз", "Отодвиньтесь немного", "Move back a little", "Biroz uzoqlashing", "Бир аз алыстаңыз")
            Say.CENTER -> t("Бетіңізді шеңбердің ортасына келтіріңіз", "Поместите лицо в центр овала", "Move your face to the center of the oval", "Yuzingizni doira markaziga keltiring", "Бетиңизди тегеректин ортосуна келтириңиз")
            Say.STRAIGHT -> t("Камераға тік қараңыз", "Смотрите прямо в камеру", "Look straight at the camera", "Kameraga tik qarang", "Камерага түз караңыз")
            Say.HOLD -> t("Қозғалмай, тік қараңыз", "Не двигайтесь, смотрите прямо", "Hold still and look straight", "Qimirlamay, tik qarang", "Кыймылдабай, түз караңыз")
            Say.LEFT -> t("Басыңызды солға бұрыңыз", "Поверните голову влево", "Turn your head left", "Boshingizni chapga buring", "Башыңызды солго буруңуз")
            Say.RIGHT -> t("Басыңызды оңға бұрыңыз", "Поверните голову вправо", "Turn your head right", "Boshingizni o‘ngga buring", "Башыңызды оңго буруңуз")
        }
        if (hint.text.toString() != x) hint.text = x
        arrow.text = when (s) {
            Say.LEFT -> "←"
            Say.RIGHT -> "→"
            else -> ""
        }
        oval.good = s == Say.HOLD
    }

    // Камера

    private fun open() {
        work.execute {
            val engine = try {
                FaceEngine.get(this)
            } catch (e: Throwable) {
                Log.e("berik", "face model", e)
                return@execute fail("face_model")
            }
            main.post { if (!closed) camera(engine) }
        }
    }

    private fun camera(engine: FaceEngine) {
        if (BuildConfig.FACE_TEST && File(filesDir, "face_test").isDirectory) return fake(engine)
        val wait = ProcessCameraProvider.getInstance(this)
        wait.addListener({
            if (closed) return@addListener
            try {
                val provider = wait.get()
                val four = ResolutionSelector.Builder().setAspectRatioStrategy(AspectRatioStrategy.RATIO_4_3_FALLBACK_AUTO_STRATEGY)
                val show = Preview.Builder().setResolutionSelector(four.build()).build().also { it.surfaceProvider = preview.surfaceProvider }
                val look = ImageAnalysis.Builder()
                    .setResolutionSelector(four.setResolutionStrategy(ResolutionStrategy(Size(640, 480), ResolutionStrategy.FALLBACK_RULE_CLOSEST_HIGHER_THEN_LOWER)).build())
                    .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                    .setOutputImageFormat(ImageAnalysis.OUTPUT_IMAGE_FORMAT_RGBA_8888)
                    .build()
                look.setAnalyzer(work) { frame(engine, it) }
                provider.unbindAll()
                provider.bindToLifecycle(this, CameraSelector.DEFAULT_FRONT_CAMERA, show, look)
            } catch (e: Exception) {
                Log.e("berik", "camera", e)
                fail("no_camera")
            }
        }, ContextCompat.getMainExecutor(this))
    }

    private fun frame(engine: FaceEngine, image: ImageProxy) = image.use {
        if (closed) return@use
        val p = it.planes[0]
        val rgba = Mat(it.height, it.width, CvType.CV_8UC4, p.buffer, p.rowStride.toLong())
        val bgr = Mat()
        Imgproc.cvtColor(rgba, bgr, Imgproc.COLOR_RGBA2BGR)
        when (it.imageInfo.rotationDegrees) {
            90 -> Core.rotate(bgr, bgr, Core.ROTATE_90_CLOCKWISE)
            180 -> Core.rotate(bgr, bgr, Core.ROTATE_180)
            270 -> Core.rotate(bgr, bgr, Core.ROTATE_90_COUNTERCLOCKWISE)
        }
        look(engine, bgr)
        bgr.release()
        rgba.release()
    }

    private fun look(engine: FaceEngine, bgr: Mat) {
        try {
            val s = flow.frame(engine.detect(bgr), bgr.cols(), bgr.rows(), SystemClock.elapsedRealtime(), { engine.embed(bgr, it) }, { engine.shot(bgr, it) })
            val d = flow.done
            if (d != null) close(Intent().putExtra("vec", d.vec).apply { if (enroll) putExtra("photo", d.photo) }) else main.post { if (!closed) say(s) }
        } catch (e: Exception) {
            Log.e("berik", "face", e)
            fail("face_model")
        }
    }

    /** Эмулятордағы тексеру (android_check.yml): камераның орнына дайын суреттер. Жіберілетін APK-да FACE_TEST әрқашан false */
    private fun fake(engine: FaceEngine) {
        val dir = File(filesDir, "face_test")
        fun next() {
            if (closed) return
            work.execute {
                val name = when (flow.step) {
                    FaceFlow.Step.LEFT -> "left"
                    FaceFlow.Step.RIGHT -> "right"
                    else -> "front"
                }
                val m = Imgcodecs.imread(File(dir, "$name.png").path)
                val t = SystemClock.elapsedRealtime()
                look(engine, m)
                Log.i("berik", "FACE_TEST $name ${SystemClock.elapsedRealtime() - t} ms")
                m.release()
            }
            main.postDelayed({ next() }, 700)
        }
        next()
    }

    private fun fail(code: String) = close(Intent().putExtra("error", code))

    /** null: адам өзі жапты */
    private fun close(data: Intent?) = runOnUiThread {
        if (closed) return@runOnUiThread
        closed = true
        main.removeCallbacksAndMessages(null)
        if (data?.hasExtra("vec") == true) window.decorView.performHapticFeedback(HapticFeedbackConstants.LONG_PRESS)
        setResult(if (data == null) RESULT_CANCELED else RESULT_OK, data)
        finish()
    }

    override fun onDestroy() {
        closed = true
        main.removeCallbacksAndMessages(null)
        work.shutdown()
        super.onDestroy()
    }

    /** Қараңғы фондағы сопақша терезе */
    private class Oval(c: android.content.Context) : View(c) {
        var good = false
            set(v) {
                if (field != v) {
                    field = v
                    invalidate()
                }
            }
        private val d = resources.displayMetrics.density
        private val shade = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = 0x99000000.toInt() }
        private val ring = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 4 * d
        }
        private val path = Path()
        private val box = RectF()

        override fun onSizeChanged(w: Int, h: Int, ow: Int, oh: Int) {
            val a = minOf(w * .74f, 340 * d)
            val b = a * 1.3f
            box.set((w - a) / 2, (h - b) / 2 - 10 * d, (w + a) / 2, (h + b) / 2 - 10 * d)
            path.reset()
            path.fillType = Path.FillType.EVEN_ODD
            path.addRect(0f, 0f, w.toFloat(), h.toFloat(), Path.Direction.CW)
            path.addOval(box, Path.Direction.CW)
        }

        override fun onDraw(c: Canvas) {
            c.drawPath(path, shade)
            ring.color = if (good) 0xFF0DBF73.toInt() else Color.WHITE
            c.drawOval(box, ring)
        }
    }
}
