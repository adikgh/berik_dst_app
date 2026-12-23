package kz.berikpos.berik_dst

import kotlin.math.abs
import kotlin.math.hypot
import kotlin.random.Random

/** Экранға не жазу керек */
enum class Say { NONE, MANY, CLOSER, FARTHER, CENTER, STRAIGHT, HOLD, LEFT, RIGHT }

/**
 * Тірі адам екенін тексеру қадамдары (iOS-тағы FaceCamera-мен бірдей): тік қарау → айтылған жаққа бас бұру → қайта тік қарау,
 * арасында бет кадрдан шықпауы және ауыспауы керек. Мұнда камера да, экран да жоқ, сондықтан бөлек тексеріледі.
 */
class FaceFlow(private val enroll: Boolean) {
    enum class Step { FRONT, LEFT, RIGHT, BACK }
    class Done(val vec: FloatArray, val photo: ByteArray?)

    var done: Done? = null
        private set
    private var steps = emptyList<Step>()
    private var at = 0
    private val before = ArrayList<FloatArray>()
    private val after = ArrayList<FloatArray>()
    private var base = 0f
    private var last: FaceHit? = null
    private var seen = 0L
    private var took = 0L
    private var photo: ByteArray? = null

    val step get() = steps[minOf(at, steps.size - 1)]

    init {
        restart()
    }

    /** Басынан бастау: бұрылатын жақ әр жолы кездейсоқ */
    private fun restart() {
        val turn = if (Random.nextBoolean()) listOf(Step.LEFT, Step.RIGHT) else listOf(Step.RIGHT, Step.LEFT)
        steps = listOf(Step.FRONT) + (if (enroll) turn else turn.take(1)) + Step.BACK
        at = 0
        before.clear()
        after.clear()
        photo = null
        last = null
        base = 0f
    }

    /** Бір кадр. [now] миллисекунд, [w] пен [h] кадрдың өлшемі (айналанбаған) */
    fun frame(list: List<FaceHit>, w: Int, h: Int, now: Long, embed: (FaceHit) -> FloatArray?, shot: (FaceHit) -> ByteArray): Say {
        val faces = list.sortedByDescending { it.w }
        val f = faces.firstOrNull()
        if (f == null) {
            if (now - seen > 1000 && (at > 0 || before.isNotEmpty())) restart()
            return Say.NONE
        }
        seen = now
        if (faces.size > 1 && faces[1].w > f.w * .6f) {
            restart()
            return Say.MANY
        }
        // Бет күрт секірсе (біреудің орнына басқасы шықса), басынан
        last?.let { if (at > 0 && hypot(it.midX - f.midX, it.midY - f.midY) > it.w * .6f) restart() }
        last = f
        if (f.w < w * MIN_W) return Say.CLOSER
        if (f.w > w * MAX_W) return Say.FARTHER
        if (abs(f.midX - w / 2f) > w * .2f || abs(f.midY - h / 2f) > h * .2f) return Say.CENTER
        when (val s = step) {
            Step.FRONT, Step.BACK -> {
                if (abs(f.turn) >= STRAIGHT || abs(f.roll) >= 18) return Say.STRAIGHT
                if (now - took <= 120) return Say.HOLD
                val v = embed(f) ?: return Say.HOLD
                took = now
                if (s == Step.FRONT) {
                    before.add(v)
                    base += f.turn / NEED
                    if (before.size >= NEED) at++
                } else {
                    after.add(v)
                    if (enroll && photo == null) photo = shot(f)
                    if (after.size >= NEED) check()
                }
                return Say.HOLD
            }
            // Сурет айналанбаған: адам өз солына бұрылса, мұрын суреттің оңына жылжиды
            Step.LEFT -> {
                if (f.turn - base > TURN) at++
                return Say.LEFT
            }
            Step.RIGHT -> {
                if (f.turn - base < -TURN) at++
                return Say.RIGHT
            }
        }
    }

    private fun check() {
        val a = FaceEngine.average(before)
        val b = FaceEngine.average(after)
        val v = FaceEngine.average(before + after)
        if (a == null || b == null || v == null || FaceEngine.cosine(a, b) <= .6f) return restart()
        done = Done(v, photo)
    }

    private companion object {
        const val NEED = 4

        // iPhone-дағы шектер (0.14, 0.22, 0.3, 0.8) YuNet-ке келтірілген: 1163 суретте бұрылуды 0.76 есе, беттің енін 0.86 есе етіп өлшейді
        const val STRAIGHT = .11f
        const val TURN = .17f
        const val MIN_W = .26f
        const val MAX_W = .69f
    }
}
