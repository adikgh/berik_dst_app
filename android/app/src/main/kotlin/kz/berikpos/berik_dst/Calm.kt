package kz.berikpos.berik_dst

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.os.SystemClock
import android.util.Log
import kotlin.concurrent.thread

/** Бастау бетінің тынық әуені. Дыбыссыз режимде үнсіз, адамның өз музыкасы ойнап тұрса, оған кедергі жасамайды */
object Calm {
    private class Player(val c: Context, val file: String, val at: Double, val volume: Float) {
        @Volatile var off = false // жайлап басылып тоқтайды
        @Volatile var cut = false // бірден тоқтайды
    }

    private var now: Player? = null
    private var front = true

    /** Өзіміздің әлі басылып бітпеген әуеніміз «адамның музыкасы» болып саналмасын */
    @Volatile private var own = 0L

    fun play(c: Context, file: String, at: Double, volume: Float) {
        now?.cut = true
        now = null
        val am = c.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        val p = Player(c, file, at, volume)
        now = p
        if (!front || am.ringerMode != AudioManager.RINGER_MODE_NORMAL || (am.isMusicActive && SystemClock.elapsedRealtime() - own > 1000)) return
        begin(p)
    }

    private fun begin(p: Player) = thread(name = "calm", isDaemon = true) {
        try {
            run(p)
        } catch (e: Exception) {
            Log.w("berik", "calm", e)
        }
    }

    fun stop() {
        now?.off = true
        now = null
    }

    fun front(on: Boolean) {
        if (front == on) return
        front = on
        val p = now ?: return
        if (on) play(p.c, p.file, 0.0, p.volume) else p.cut = true
    }

    private fun run(p: Player) {
        val began = SystemClock.elapsedRealtime()
        val (pcm, rate, ch) = decode(p) ?: return
        // Файл: 1 секунд кіріспе, 44 секунд айналым, 1 секунд соңы. Тек айналымы алынады, жігі білінбейді
        val head = rate * ch
        val len = minOf(44 * rate * ch, pcm.size - head)
        if (len <= 0) return
        val mask = if (ch == 1) AudioFormat.CHANNEL_OUT_MONO else AudioFormat.CHANNEL_OUT_STEREO
        val size = maxOf(AudioTrack.getMinBufferSize(rate, mask, AudioFormat.ENCODING_PCM_16BIT), rate * ch * 2 / 5)
        val track = AudioTrack(
            AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA).setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build(),
            AudioFormat.Builder().setSampleRate(rate).setChannelMask(mask).setEncoding(AudioFormat.ENCODING_PCM_16BIT).build(),
            size, AudioTrack.MODE_STREAM, AudioManager.AUDIO_SESSION_ID_GENERATE,
        )
        try {
            val sec = (p.at + (SystemClock.elapsedRealtime() - began) / 1000.0) % 44
            var i = (sec * rate).toInt() * ch % len
            val part = rate / 20 * ch
            var x = 0f
            track.setVolume(0f)
            track.play()
            while (!p.cut) {
                // 3 секундта ашылады, 2.5 секундта басылады
                x = if (p.off) x - .05f / 2.5f else minOf(1f, x + .05f / 3f)
                if (x <= 0) break
                track.setVolume(p.volume * x * x * (3 - 2 * x))
                val n = minOf(part, len - i)
                own = SystemClock.elapsedRealtime()
                if (track.write(pcm, head + i, n) < 0) break
                i = (i + n) % len
            }
            track.pause()
            track.flush()
        } finally {
            track.release()
        }
    }

    private fun decode(p: Player): Triple<ShortArray, Int, Int>? {
        val ex = MediaExtractor()
        var codec: MediaCodec? = null
        try {
            p.c.assets.openFd(p.file).use { ex.setDataSource(it.fileDescriptor, it.startOffset, it.length) }
            val f = ex.getTrackFormat(0)
            ex.selectTrack(0)
            var rate = f.getInteger(MediaFormat.KEY_SAMPLE_RATE)
            var ch = f.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
            var out = ShortArray(47 * rate * ch)
            var n = 0
            codec = MediaCodec.createDecoderByType(f.getString(MediaFormat.KEY_MIME)!!)
            codec.configure(f, null, null, 0)
            codec.start()
            val info = MediaCodec.BufferInfo()
            var fed = false
            while (!p.cut) {
                if (!fed) {
                    val i = codec.dequeueInputBuffer(5_000)
                    if (i >= 0) {
                        val s = ex.readSampleData(codec.getInputBuffer(i)!!, 0)
                        if (s < 0) {
                            codec.queueInputBuffer(i, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                            fed = true
                        } else {
                            codec.queueInputBuffer(i, 0, s, ex.sampleTime, 0)
                            ex.advance()
                        }
                    }
                }
                val o = codec.dequeueOutputBuffer(info, 5_000)
                if (o == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                    rate = codec.outputFormat.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                    ch = codec.outputFormat.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                } else if (o >= 0) {
                    val b = codec.getOutputBuffer(o)!!
                    b.position(info.offset)
                    b.limit(info.offset + info.size)
                    val s = b.order(java.nio.ByteOrder.nativeOrder()).asShortBuffer()
                    val k = s.remaining()
                    if (n + k > out.size) out = out.copyOf((n + k) * 5 / 4)
                    s.get(out, n, k)
                    n += k
                    codec.releaseOutputBuffer(o, false)
                    if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) return Triple(out.copyOf(n), rate, ch)
                }
            }
            return null
        } finally {
            codec?.release()
            ex.release()
        }
    }
}
