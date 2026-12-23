package kz.berikpos.berik_dst

import android.content.Context
import org.opencv.android.OpenCVLoader
import org.opencv.core.CvType
import org.opencv.core.Mat
import org.opencv.core.MatOfByte
import org.opencv.core.MatOfInt
import org.opencv.core.Rect
import org.opencv.core.Size
import org.opencv.imgcodecs.Imgcodecs
import org.opencv.imgproc.Imgproc
import org.opencv.objdetect.FaceDetectorYN
import org.opencv.objdetect.FaceRecognizerSF
import java.io.File
import kotlin.math.atan2
import kotlin.math.hypot
import kotlin.math.sqrt

/** Суреттегі бір бет. Нүктелері суреттің сол жағынан оңға: көз, көз, мұрын ұшы, ауыз бұрышы, ауыз бұрышы */
class FaceHit(val row: FloatArray) {
    val x get() = row[0]
    val y get() = row[1]
    val w get() = row[2]
    val h get() = row[3]
    val midX get() = x + w / 2
    val midY get() = y + h / 2
    private val dx get() = row[6] - row[4]
    private val dy get() = row[7] - row[5]
    private val eyes get() = maxOf(1f, hypot(dx, dy))

    /** Бастың бұрылуы: мұрын ұшы екі көздің ортасынан қаншаға ауытқыған (көз аралығына қатысты). iOS-тағы FaceHit.turn */
    val turn get() = ((row[8] - (row[4] + row[6]) / 2) * dx + (row[9] - (row[5] + row[7]) / 2) * dy) / eyes / eyes

    /** Бастың қисаюы, градус */
    val roll get() = Math.toDegrees(atan2(dy, dx).toDouble()).toFloat()
}

/**
 * Бетті телефонның өзінде 128 санға айналдырады: iPhone-дағымен бір модель (OpenCV Zoo SFace, Apache-2.0), сондықтан үлгісі екеуіне ортақ.
 * Бетті табатыны YuNet (MIT). Сурет ешқайда жіберілмейді. Дәлдігі tools/face_model/android.py ішінде тексеріледі.
 */
class FaceEngine private constructor(det: File, rec: File) {
    private val detector = FaceDetectorYN.create(det.path, "", Size(320.0, 320.0), .8f, .3f, 50)
    private val net = FaceRecognizerSF.create(rec.path, "")
    private var size = Size(320.0, 320.0)

    fun detect(bgr: Mat): List<FaceHit> {
        if (bgr.size() != size) {
            size = bgr.size()
            detector.inputSize = size
        }
        val out = Mat()
        detector.detect(bgr, out)
        val list = (0 until out.rows()).map { FaceHit(FloatArray(15).also { r -> out.get(it, 0, r) }) }
        out.release()
        return list
    }

    /** Бет үлгісі: ұзындығы 1-ге тең 128 сан */
    fun embed(bgr: Mat, f: FaceHit): FloatArray? {
        val row = Mat(1, 15, CvType.CV_32F)
        val face = Mat()
        val out = Mat()
        try {
            row.put(0, 0, f.row)
            net.alignCrop(bgr, row, face)
            net.feature(face, out)
            if (out.total() != 128L) return null
            return normalize(FloatArray(128).also { out.get(0, 0, it) })
        } finally {
            row.release()
            face.release()
            out.release()
        }
    }

    /** Бастық растайтын кішкентай сурет (240x240) */
    fun shot(bgr: Mat, f: FaceHit): ByteArray {
        val side = minOf((f.w * 1.7f).toInt(), bgr.cols(), bgr.rows())
        val x = (f.midX - side / 2).toInt().coerceIn(0, bgr.cols() - side)
        val y = (f.midY - side / 2).toInt().coerceIn(0, bgr.rows() - side)
        val cut = bgr.submat(Rect(x, y, side, side))
        val small = Mat()
        val jpg = MatOfByte()
        Imgproc.resize(cut, small, Size(240.0, 240.0), .0, .0, Imgproc.INTER_AREA)
        Imgcodecs.imencode(".jpg", small, jpg, MatOfInt(Imgcodecs.IMWRITE_JPEG_QUALITY, 80))
        return jpg.toArray().also {
            cut.release()
            small.release()
            jpg.release()
        }
    }

    companion object {
        private var one: FaceEngine? = null

        @Synchronized
        fun get(c: Context): FaceEngine {
            one?.let { return it }
            check(OpenCVLoader.initLocal()) { "opencv" }
            return FaceEngine(file(c, "yunet.onnx"), file(c, "sface.onnx")).also { one = it }
        }

        /** OpenCV модельді тек файлдан оқиды: бірінші жолы APK ішінен көшіріледі, программа жаңарса қайта көшіріледі */
        private fun file(c: Context, name: String): File {
            val f = File(c.noBackupFilesDir, name)
            val made = c.packageManager.getPackageInfo(c.packageName, 0).lastUpdateTime
            if (f.exists() && f.lastModified() > made) return f
            val part = File(f.path + ".part")
            c.assets.open("face/$name").use { i -> part.outputStream().use { o -> i.copyTo(o) } }
            check(part.renameTo(f)) { name }
            f.setLastModified(System.currentTimeMillis())
            return f
        }

        fun normalize(v: FloatArray): FloatArray? {
            val len = sqrt(v.fold(0f) { a, x -> a + x * x })
            if (!len.isFinite() || len < 1e-6f) return null
            return FloatArray(v.size) { v[it] / len }
        }

        fun cosine(a: FloatArray, b: FloatArray): Float = a.indices.fold(0f) { s, i -> s + a[i] * b[i] }

        /** Бірнеше кадрдың ортасы: бір кадрға қарағанда тұрақтырақ */
        fun average(l: List<FloatArray>): FloatArray? = if (l.isEmpty()) null else normalize(FloatArray(l[0].size) { i -> l.fold(0f) { s, v -> s + v[i] } })
    }
}
