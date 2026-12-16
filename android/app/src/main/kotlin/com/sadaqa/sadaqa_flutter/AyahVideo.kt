package com.sadaqa.sadaqa_flutter

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaCodecList
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.floor
import kotlin.math.roundToInt

/**
 * The video of «مقطع من القرآن» (lib/services/ayah_clip.dart): still slides, each shown for as long as its
 * ayah is recited, over the recitations re-encoded to AAC, written as an H.264 MP4 by the phone's own
 * encoders. A slide without a recitation shows for its given time over silence.
 */
object AyahVideo {
    class Segment(val image: String, val audio: String?, val ms: Long)

    class Cancelled : Exception("cancelled")

    @Volatile var cancelled = false

    private const val RATE = 44100
    private const val CHANNELS = 2
    private const val TIMEOUT = 10_000L
    private const val AVC = MediaFormat.MIMETYPE_VIDEO_AVC
    /** A breath after each recited ayah, so the next slide doesn't cut the last word. */
    private const val GAP_MS = 300L

    private fun check() {
        if (cancelled) throw Cancelled()
    }

    fun make(segments: List<Segment>, out: String, width: Int, height: Int, fps: Int, report: (Double) -> Unit) {
        cancelled = false
        var shown = -1
        // Every whole per cent at most, not every frame.
        val progress = { f: Double ->
            val pc = (f * 100).toInt().coerceIn(0, 100)
            if (pc != shown) {
                shown = pc
                report(pc / 100.0)
            }
        }
        val part = File("$out.part")
        part.delete()
        val (w, h) = size(width, height)
        val muxer = MediaMuxer(part.path, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        var muxing = false
        try {
            // 1. Sound: every recitation decoded to 16-bit PCM at 44.1 kHz stereo, silence for the other slides.
            val aac = Aac()
            val durations = LongArray(segments.size)
            segments.forEachIndexed { i, s ->
                check()
                val before = aac.frames
                if (s.audio != null) {
                    decode(s.audio, aac)
                    aac.silence(GAP_MS * RATE / 1000)
                } else {
                    aac.silence(s.ms * RATE / 1000)
                }
                durations[i] = (aac.frames - before) * 1_000_000L / RATE
                progress(0.3 * (i + 1) / segments.size)
            }
            aac.finish()
            val total = durations.sum()

            // 2. Picture: each slide repeated at [fps] for its time.
            val fmt = MediaFormat.createVideoFormat(AVC, w, h).apply {
                setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible)
                setInteger(MediaFormat.KEY_BIT_RATE, if (w * h > 1_500_000) 3_000_000 else 2_000_000)
                setInteger(MediaFormat.KEY_FRAME_RATE, fps)
                setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 2)
            }
            val enc = MediaCodec.createEncoderByType(AVC)
            try {
            enc.configure(fmt, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
            enc.start()
            val info = MediaCodec.BufferInfo()
            var videoTrack = -1
            var sawEnd = false

            fun drain(end: Boolean) {
                var idle = 0
                while (true) {
                    val o = enc.dequeueOutputBuffer(info, if (end) TIMEOUT else 0)
                    when {
                        o == MediaCodec.INFO_TRY_AGAIN_LATER -> {
                            if (!end || ++idle > 50) return
                        }
                        o == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                            videoTrack = muxer.addTrack(enc.outputFormat)
                            val audioTrack = muxer.addTrack(aac.format!!)
                            muxer.start()
                            muxing = true
                            for ((bytes, bi) in aac.chunks) muxer.writeSampleData(audioTrack, ByteBuffer.wrap(bytes), bi)
                            aac.chunks.clear()
                        }
                        o >= 0 -> {
                            val buf = enc.getOutputBuffer(o)!!
                            if (info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG != 0) info.size = 0
                            if (info.size > 0 && muxing) {
                                buf.position(info.offset)
                                buf.limit(info.offset + info.size)
                                muxer.writeSampleData(videoTrack, buf, info)
                            }
                            enc.releaseOutputBuffer(o, false)
                            if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) {
                                sawEnd = true
                                return
                            }
                        }
                    }
                }
            }

            val frameUs = 1_000_000L / fps
            var frame = 0L
            var start = 0L
            segments.forEachIndexed { i, s ->
                val end = start + durations[i]
                val yuv = Yuv(load(s.image, w, h), w, h)
                while (frame * frameUs < end) {
                    check()
                    val idx = enc.dequeueInputBuffer(TIMEOUT)
                    if (idx >= 0) {
                        val cap = enc.getInputBuffer(idx)!!.capacity()
                        val img = enc.getInputImage(idx)!!
                        yuv.write(img)
                        // The whole buffer: with padded strides a frame is larger than w × h × 1.5.
                        enc.queueInputBuffer(idx, 0, cap, frame * frameUs, 0)
                        frame++
                        progress(0.3 + 0.7 * (frame * frameUs).toDouble() / total)
                    }
                    drain(false)
                }
                start = end
            }
            var idx: Int
            do {
                idx = enc.dequeueInputBuffer(TIMEOUT)
                if (idx < 0) drain(false)
            } while (idx < 0)
            enc.queueInputBuffer(idx, 0, 0, frame * frameUs, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
            val deadline = System.currentTimeMillis() + 30_000
            while (!sawEnd) {
                check()
                if (System.currentTimeMillis() > deadline) throw IllegalStateException("encoder did not finish")
                drain(true)
            }
            enc.stop()
            } finally {
                enc.release()
            }
            if (!muxing) throw IllegalStateException("no video")
            muxer.stop()
            muxing = false
            muxer.release()
            File(out).delete()
            if (!part.renameTo(File(out))) throw IllegalStateException("rename")
        } catch (e: Exception) {
            try {
                if (muxing) muxer.stop()
            } catch (_: Exception) {
            }
            try {
                muxer.release()
            } catch (_: Exception) {
            }
            part.delete()
            throw e
        }
    }

    /** The asked size if this phone's H.264 encoder takes it, else the same shape at 720 wide. */
    private fun size(w: Int, h: Int): Pair<Int, Int> {
        val small = Pair(720, (h * 720 / w) / 2 * 2)
        return try {
            val name = MediaCodecList(MediaCodecList.REGULAR_CODECS).findEncoderForFormat(MediaFormat.createVideoFormat(AVC, w, h))
            if (name != null) Pair(w, h) else small
        } catch (_: Exception) {
            small
        }
    }

    private fun load(path: String, w: Int, h: Int): Bitmap {
        val b = BitmapFactory.decodeFile(path, BitmapFactory.Options().apply { inPreferredConfig = Bitmap.Config.ARGB_8888 })
            ?: throw IllegalArgumentException("slide")
        if (b.width == w && b.height == h) return b
        val s = Bitmap.createScaledBitmap(b, w, h, true)
        b.recycle()
        return s
    }

    /**
     * One slide in the encoder's own YUV 4:2:0 layout. The planes' strides are only known from the first input
     * image, so that frame is written pixel by pixel (each chroma plane touching only its own samples, which is
     * right for planar and both semi-planar orders) and read back; later frames copy those bytes whole.
     */
    private class Yuv(bmp: Bitmap, val w: Int, val h: Int) {
        private val y = ByteArray(w * h)
        private val u = ByteArray((w / 2) * (h / 2))
        private val v = ByteArray((w / 2) * (h / 2))
        private var planes: Array<ByteArray>? = null

        init {
            val px = IntArray(w * h)
            bmp.getPixels(px, 0, w, 0, 0, w, h)
            bmp.recycle()
            for (r in 0 until h) {
                for (c in 0 until w) {
                    val p = px[r * w + c]
                    val R = (p shr 16) and 0xff
                    val G = (p shr 8) and 0xff
                    val B = p and 0xff
                    y[r * w + c] = (((66 * R + 129 * G + 25 * B + 128) shr 8) + 16).toByte()
                    if (r % 2 == 0 && c % 2 == 0) {
                        val i = (r / 2) * (w / 2) + c / 2
                        u[i] = (((-38 * R - 74 * G + 112 * B + 128) shr 8) + 128).toByte()
                        v[i] = (((112 * R - 94 * G - 18 * B + 128) shr 8) + 128).toByte()
                    }
                }
            }
        }

        fun write(img: android.media.Image) {
            val p = img.planes
            val ready = planes
            if (ready != null) {
                for (k in 0 until 3) {
                    val b = p[k].buffer
                    b.rewind()
                    b.put(ready[k], 0, minOf(ready[k].size, b.remaining()))
                }
                return
            }
            val src = arrayOf(y, u, v)
            val read = Array(3) { ByteArray(0) }
            for (k in 0 until 3) {
                val b = p[k].buffer
                b.rewind()
                val arr = ByteArray(b.remaining())
                b.get(arr)
                val rs = p[k].rowStride
                val ps = p[k].pixelStride
                val pw = if (k == 0) w else w / 2
                val ph = if (k == 0) h else h / 2
                for (r in 0 until ph) {
                    for (c in 0 until pw) {
                        val at = r * rs + c * ps
                        if (at < arr.size) arr[at] = src[k][r * pw + c]
                    }
                }
                b.rewind()
                b.put(arr)
            }
            // Read back once all three are written: semi-planar U and V share memory.
            for (k in 0 until 3) {
                val b = p[k].buffer
                b.rewind()
                read[k] = ByteArray(b.remaining())
                b.get(read[k])
            }
            planes = read
        }
    }

    /** AAC-LC encoder that keeps its output in memory until the muxer starts (a minute is about 1 MB). */
    private class Aac {
        private val codec: MediaCodec = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC)
        var format: MediaFormat? = null
        val chunks = ArrayList<Pair<ByteArray, MediaCodec.BufferInfo>>()
        var frames = 0L
        private val info = MediaCodec.BufferInfo()

        init {
            val f = MediaFormat.createAudioFormat(MediaFormat.MIMETYPE_AUDIO_AAC, RATE, CHANNELS).apply {
                setInteger(MediaFormat.KEY_AAC_PROFILE, MediaCodecInfo.CodecProfileLevel.AACObjectLC)
                setInteger(MediaFormat.KEY_BIT_RATE, 128_000)
                setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, 16384)
            }
            codec.configure(f, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
            codec.start()
        }

        /** [pcm]: interleaved 16-bit stereo, [count] shorts of it. */
        fun feed(pcm: ShortArray, count: Int) {
            var off = 0
            while (off < count) {
                val i = codec.dequeueInputBuffer(TIMEOUT)
                if (i < 0) {
                    drain(false)
                    continue
                }
                val b = codec.getInputBuffer(i)!!
                b.clear()
                var n = minOf(count - off, b.capacity() / 2)
                n -= n % CHANNELS
                b.order(ByteOrder.LITTLE_ENDIAN).asShortBuffer().put(pcm, off, n)
                codec.queueInputBuffer(i, 0, n * 2, frames * 1_000_000L / RATE, 0)
                frames += n / CHANNELS
                off += n
                drain(false)
            }
        }

        fun silence(count: Long) {
            val block = ShortArray(4096 * CHANNELS)
            var left = count
            while (left > 0) {
                val n = minOf(left, 4096L).toInt()
                feed(block, n * CHANNELS)
                left -= n
            }
        }

        fun finish() {
            while (true) {
                val i = codec.dequeueInputBuffer(TIMEOUT)
                if (i >= 0) {
                    codec.queueInputBuffer(i, 0, 0, frames * 1_000_000L / RATE, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                    break
                }
                drain(false)
            }
            drain(true)
            codec.stop()
            codec.release()
            if (format == null) throw IllegalStateException("no audio format")
        }

        private fun drain(end: Boolean) {
            var idle = 0
            while (true) {
                val o = codec.dequeueOutputBuffer(info, if (end) TIMEOUT else 0)
                when {
                    o == MediaCodec.INFO_TRY_AGAIN_LATER -> if (!end || ++idle > 100) return
                    o == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> format = codec.outputFormat
                    o >= 0 -> {
                        val b = codec.getOutputBuffer(o)!!
                        if (info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG != 0) info.size = 0
                        if (info.size > 0) {
                            val bytes = ByteArray(info.size)
                            b.position(info.offset)
                            b.get(bytes)
                            chunks.add(Pair(bytes, MediaCodec.BufferInfo().apply { set(0, info.size, info.presentationTimeUs, info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM.inv()) }))
                        }
                        codec.releaseOutputBuffer(o, false)
                        if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) return
                    }
                }
            }
        }
    }

    /** Decodes one MP3 (or any audio the phone reads) into [aac], as 44.1 kHz stereo. */
    private fun decode(path: String, aac: Aac) {
        val ex = MediaExtractor()
        ex.setDataSource(path)
        var track = -1
        for (i in 0 until ex.trackCount) {
            if (ex.getTrackFormat(i).getString(MediaFormat.KEY_MIME)?.startsWith("audio/") == true) {
                track = i
                break
            }
        }
        if (track < 0) {
            ex.release()
            throw IllegalArgumentException("no audio in $path")
        }
        ex.selectTrack(track)
        val fmt = ex.getTrackFormat(track)
        val dec = MediaCodec.createDecoderByType(fmt.getString(MediaFormat.KEY_MIME)!!)
        dec.configure(fmt, null, null, 0)
        dec.start()
        var conv = Stereo44(fmt.getInteger(MediaFormat.KEY_SAMPLE_RATE), fmt.getInteger(MediaFormat.KEY_CHANNEL_COUNT))
        val info = MediaCodec.BufferInfo()
        var inEnd = false
        try {
            while (true) {
                check()
                if (!inEnd) {
                    val i = dec.dequeueInputBuffer(TIMEOUT)
                    if (i >= 0) {
                        val n = ex.readSampleData(dec.getInputBuffer(i)!!, 0)
                        if (n < 0) {
                            dec.queueInputBuffer(i, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                            inEnd = true
                        } else {
                            dec.queueInputBuffer(i, 0, n, ex.sampleTime, 0)
                            ex.advance()
                        }
                    }
                }
                val o = dec.dequeueOutputBuffer(info, TIMEOUT)
                if (o == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                    val f = dec.outputFormat
                    conv = Stereo44(f.getInteger(MediaFormat.KEY_SAMPLE_RATE), f.getInteger(MediaFormat.KEY_CHANNEL_COUNT))
                } else if (o >= 0) {
                    if (info.size > 0) {
                        val b = dec.getOutputBuffer(o)!!
                        b.position(info.offset)
                        b.limit(info.offset + info.size)
                        val sb = b.order(ByteOrder.LITTLE_ENDIAN).asShortBuffer()
                        val shorts = ShortArray(sb.remaining())
                        sb.get(shorts)
                        val st = conv.convert(shorts)
                        aac.feed(st, st.size)
                    }
                    dec.releaseOutputBuffer(o, false)
                    if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) break
                }
            }
        } finally {
            dec.stop()
            dec.release()
            ex.release()
        }
    }

    /** Any channel count and sample rate → stereo at 44.1 kHz (linear interpolation, continuous across chunks). */
    private class Stereo44(val rate: Int, val ch: Int) {
        private var t = 0.0
        private var lastL = 0
        private var lastR = 0

        fun convert(input: ShortArray): ShortArray {
            val n = input.size / ch
            if (n == 0) return ShortArray(0)
            fun l(i: Int) = if (i < 0) lastL else input[i * ch].toInt()
            fun r(i: Int) = if (i < 0) lastR else input[i * ch + (if (ch > 1) 1 else 0)].toInt()
            val out: ShortArray
            if (rate == RATE) {
                out = ShortArray(n * 2)
                for (i in 0 until n) {
                    out[2 * i] = l(i).toShort()
                    out[2 * i + 1] = r(i).toShort()
                }
            } else {
                val step = rate.toDouble() / RATE
                val list = ShortArray(((n - t) / step).toInt() * 2 + 8)
                var k = 0
                while (t < n - 1 && k + 1 < list.size) {
                    val i = floor(t).toInt()
                    val f = t - i
                    list[k++] = (l(i) * (1 - f) + l(i + 1) * f).roundToInt().toShort()
                    list[k++] = (r(i) * (1 - f) + r(i + 1) * f).roundToInt().toShort()
                    t += step
                }
                t -= n
                out = list.copyOf(k)
            }
            lastL = l(n - 1)
            lastR = r(n - 1)
            return out
        }
    }
}
