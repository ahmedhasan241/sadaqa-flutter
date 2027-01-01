package com.sadaqa.sadaqa_flutter

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BlurMaskFilter
import android.graphics.Canvas
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.min
import kotlin.math.sin
import kotlin.random.Random

/** What the prayer widget shows; null times mean the app has to be opened first. */
class PrayerWidgetState(
    val city: String,
    val date: String,
    val nextName: String,
    val nextClock: String,
    val next: Int, // index in the day's six times
    val soon: Boolean, // less than 15 minutes to the adhan
    val progress: Float, // 0..1 from the previous time to the next prayer
    val sky: Int, // 0 dawn, 1 day, 2 dusk, 3 night
    val reached: Int, // the last of the six times that has come (-1: none yet)
    val clocks: List<String>,
    val done: Set<Int>, // ticked as prayed
)

/**
 * Draws the prayer widget like the header of the home page (lib/widgets/prayer_hero.dart): the sky of
 * the hour, the next prayer beside its ring and the day's timeline, with the app's own fonts and icons.
 * Everything is a picture except the countdown, a live Chronometer laid over the ring at [Art.digits].
 */
object PrayerWidgetArt {
    /** [digits] is where the countdown goes, in dp from the top left; [digitSize] its text size in dp. */
    class Art(val bitmap: Bitmap, val digits: RectF, val digitSize: Float)

    val names = arrayOf("الفجر", "الشروق", "الظهر", "العصر", "المغرب", "العشاء")
    private val icons = intArrayOf(0xf02af, 0xf4bc, 0xf852, 0xf0575, 0xf216, 0xe42f) // prayerIcon() in the app
    private const val CHECK = 0xf636
    private const val MOON = 0xe42f
    private const val PLACE = 0xf8f8

    private const val GOLD = 0xFFF6B897.toInt()
    const val SOON = 0xFFFFE3CF.toInt()
    private const val MUTED = 0xFFE6ECD6.toInt()
    private const val FRAME = 0xFF263218.toInt()
    private const val WHITE = -1
    private val skies = arrayOf(
        intArrayOf(0xFF1F2A45.toInt(), 0xFF3A4266.toInt(), 0xFF6E5468.toInt()),
        intArrayOf(0xFF2B3A16.toInt(), 0xFF3F5222.toInt(), 0xFF4F6529.toInt()),
        intArrayOf(0xFF1E2A22.toInt(), 0xFF3D3F33.toInt(), 0xFF7A4E3A.toInt()),
        intArrayOf(0xFF0E1A12.toInt(), 0xFF16261A.toInt(), 0xFF203324.toInt()),
    )

    private val faces = HashMap<String, Typeface?>()
    private fun face(c: Context, file: String): Typeface? = faces.getOrPut(file) {
        try { Typeface.createFromAsset(c.assets, "flutter_assets/$file") } catch (_: Exception) { null }
    }

    private fun alpha(color: Int, a: Float) = (color and 0xFFFFFF) or ((a * 255).toInt() shl 24)

    private class Pen(val c: Canvas, ctx: Context) {
        val regular = face(ctx, "assets/fonts/Cairo_600SemiBold.ttf") ?: Typeface.DEFAULT
        val bold = face(ctx, "assets/fonts/Cairo_700Bold.ttf") ?: Typeface.DEFAULT_BOLD
        val serif = face(ctx, "assets/fonts/Amiri_700Bold.ttf") ?: Typeface.DEFAULT_BOLD
        val icon = face(ctx, "fonts/MaterialIcons-Regular.otf")
        val p = Paint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG)

        private fun set(f: Typeface, size: Float, color: Int, align: Paint.Align) {
            p.reset()
            p.isAntiAlias = true
            p.isSubpixelText = true
            p.typeface = f
            p.textSize = size
            p.color = color
            p.textAlign = align
        }

        fun width(s: String, f: Typeface, size: Float): Float { set(f, size, WHITE, Paint.Align.LEFT); return p.measureText(s) }

        /** One line centred on [y], shrunk to fit [max]; returns the width it took. */
        fun text(s: String, x: Float, y: Float, f: Typeface, size: Float, color: Int, align: Paint.Align, max: Float): Float {
            set(f, size, color, align)
            val w = p.measureText(s)
            if (w > max && w > 0) p.textSize = size * max / w
            // The middle of the letters, not of the font's tall Arabic line.
            c.drawText(s, x, y + p.textSize * (if (f === serif) 0.24f else 0.31f), p)
            return min(w, max)
        }

        fun glyph(code: Int, cx: Float, cy: Float, size: Float, color: Int) {
            val f = icon ?: return
            val s = String(Character.toChars(code))
            set(f, size, color, Paint.Align.CENTER)
            if (!p.hasGlyph(s)) return
            c.drawText(s, cx, cy - (p.ascent() + p.descent()) / 2, p)
        }

        fun fill(color: Int): Paint { p.reset(); p.isAntiAlias = true; p.color = color; return p }
        fun line(color: Int, w: Float): Paint { fill(color); p.style = Paint.Style.STROKE; p.strokeWidth = w; p.strokeCap = Paint.Cap.ROUND; return p }
        fun glow(color: Int, r: Float): Paint { fill(color); p.maskFilter = BlurMaskFilter(r, BlurMaskFilter.Blur.NORMAL); return p }
    }

    fun draw(ctx: Context, w: Float, h: Float, scale: Float, radius: Float, s: PrayerWidgetState?): Art {
        val bmp = Bitmap.createBitmap((w * scale).toInt().coerceAtLeast(1), (h * scale).toInt().coerceAtLeast(1), Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        c.scale(scale, scale)
        val pen = Pen(c, ctx)
        background(pen, w, h, radius, s?.sky ?: 3)
        if (s == null) {
            pen.text("مواقيت الصلاة", w / 2, h / 2 - 16, pen.serif, 26f, WHITE, Paint.Align.CENTER, w - 32)
            pen.text("افتح التطبيق لتحديث المواقيت", w / 2, h / 2 + 18, pen.regular, 13f, MUTED, Paint.Align.CENTER, w - 32)
            return Art(bmp, RectF(), 0f)
        }

        val pad = if (h < 150) 10f else 13f
        val right = w - pad
        val dots = h >= 150
        // The timeline keeps its shape on narrow widgets and grows a little on wide ones.
        val k = ((w - 2 * pad) / 6 / 52).coerceIn(0.62f, 1.15f) * (if (h < 190) 0.88f else 1f)
        val stripH = if (dots) 76 * k else 36 * k.coerceAtLeast(0.8f)
        val stripTop = h - pad - stripH
        val chips = h >= 200
        // The ring, on the left as in the app, as tall as the room above the timeline.
        val ringH = stripTop - 7 - pad
        val ring = min(min(ringH, (w - 2 * pad) * 0.42f), 158f)
        val cx = pad + ring / 2 + (if (w > 300) 4f else 0f)
        val cy = pad + ringH / 2
        ring(pen, cx, cy, ring, s)
        val tw = right - (cx + ring / 2) - 10
        var top = pad
        if (chips) {
            val y = top + 12
            val dw = chip(pen, s.date, MOON, right, y, tw)
            chip(pen, s.city, PLACE, right - dw - 6, y, tw - dw - 6)
            top += 24 + 5
        }
        val midH = stripTop - 7 - top
        val mid = top + midH / 2
        val rk = ring / 158
        val labels = ring >= 92
        val dw = ring - 2 * 27 * rk
        val size = 20 * dw / pen.width("00:00:00", Typeface.DEFAULT_BOLD, 20f) * 0.98f
        if (labels) {
            pen.text("متبقٍّ", cx, cy - size * 1.02f, pen.regular, (12 * rk).coerceAtLeast(9f), MUTED, Paint.Align.CENTER, dw)
            pen.text("${PrayerWidget.ar("${(s.progress * 100).toInt()}")}٪ من الوقت", cx, cy + size * 1.0f, pen.regular, (10.5f * rk).coerceAtLeast(8f), MUTED, Paint.Align.CENTER, dw * 0.9f)
        }

        // The next prayer, on the right.
        val extra = !chips // no chips: the place and date share the last line
        val t = (midH / (if (extra) 92f else 86f)).coerceIn(0.6f, 1.3f)
        val blockH = (if (extra) 88 else 78) * t
        var y = mid - blockH / 2
        pen.text(if (s.soon) "اقترب الأذان، تهيّأ للصلاة" else "الصلاة القادمة", right, y + 8 * t, pen.regular, 12.5f * t, if (s.soon) SOON else MUTED, Paint.Align.RIGHT, tw)
        y += 17 * t
        val icon = 27 * t
        pen.glyph(icons[s.next], right - icon / 2, y + 21 * t, icon, GOLD)
        pen.text(s.nextName, right - icon - 7 * t, y + 20 * t, pen.serif, 37 * t, WHITE, Paint.Align.RIGHT, tw - icon - 7 * t)
        y += 43 * t
        pen.text("الأذان ${s.nextClock}", right, y + 9 * t, pen.bold, 15 * t, WHITE, Paint.Align.RIGHT, tw)
        if (extra) pen.text("${s.city}، ${s.date}", right, y + 26 * t, pen.regular, 10.5f * t, MUTED, Paint.Align.RIGHT, tw)

        strip(pen, RectF(pad, stripTop, right, h - pad), k, dots, s)
        return Art(bmp, RectF(cx - ring / 2, cy - ring / 2, cx + ring / 2, cy + ring / 2), size)
    }

    private fun background(pen: Pen, w: Float, h: Float, radius: Float, sky: Int) {
        val c = pen.c
        c.clipPath(Path().apply { addRoundRect(RectF(0f, 0f, w, h), radius, radius, Path.Direction.CW) })
        val p = pen.fill(WHITE)
        p.shader = LinearGradient(0f, 0f, 0f, h, skies[sky], null, Shader.TileMode.CLAMP)
        c.drawRoundRect(RectF(0f, 0f, w, h), radius, radius, p)
        // The olive leaves of the app's pages.
        val len = 11 * 1.7f; val lw = len * 0.34f; val lh = len / 2
        val leaf = Path().apply {
            moveTo(0f, -lh); quadTo(lw, 0f, 0f, lh); quadTo(-lw, 0f, 0f, -lh); close()
            moveTo(0f, -lh * 0.78f); lineTo(0f, lh * 0.82f)
        }
        val lp = pen.line(alpha(WHITE, 0.045f), 1.1f)
        var row = 0
        var y = 0f
        while (y < h + 40) {
            var col = 0
            var x = if (row % 2 == 1) 20f else 0f
            while (x < w + 40) {
                c.save(); c.translate(x, y); c.rotate(if ((col + row) % 2 == 0) 36f else -39.6f); c.drawPath(leaf, lp); c.restore()
                x += 40; col++
            }
            y += 40; row++
        }
        if (sky != 1) {
            val rnd = Random(7)
            repeat(46) {
                val sx = rnd.nextFloat() * w; val sy = rnd.nextFloat() * h * 0.62f
                c.drawCircle(sx, sy, rnd.nextFloat() * 0.95f + 0.3f, pen.fill(alpha(WHITE, 0.2f + rnd.nextFloat() * 0.5f)))
            }
        }
        c.drawRoundRect(RectF(0.5f, 0.5f, w - 0.5f, h - 0.5f), radius, radius, pen.line(alpha(WHITE, 0.10f), 1f))
    }

    /** A glassy pill whose right edge is at [right]; returns its width. */
    private fun chip(pen: Pen, text: String, icon: Int, right: Float, cy: Float, max: Float): Float {
        if (text.isEmpty() || max < 40) return 0f
        val full = pen.width(text, pen.regular, 11.5f)
        if (full * 0.75f > max - 33) return 0f // too long for the room left: dropped rather than tiny
        val tw = min(full, max - 33)
        val w = tw + 33
        val r = RectF(right - w, cy - 12, right, cy + 12)
        pen.c.drawRoundRect(r, 12f, 12f, pen.fill(alpha(WHITE, 0.09f)))
        pen.c.drawRoundRect(r, 12f, 12f, pen.line(alpha(WHITE, 0.14f), 1f))
        pen.glyph(icon, right - 15, cy, 13f, GOLD)
        pen.text(text, right - 24, cy, pen.regular, 11.5f, WHITE, Paint.Align.RIGHT, tw)
        return w
    }

    private fun ring(pen: Pen, cx: Float, cy: Float, size: Float, s: PrayerWidgetState) {
        val c = pen.c
        val k = size / 158
        // The eight-pointed star behind the countdown.
        val rr = size / 2 - 26 * k
        for (turn in floatArrayOf(0f, 45f)) {
            val half = rr * 0.7071f
            c.save(); c.rotate(turn, cx, cy)
            c.drawRect(cx - half, cy - half, cx + half, cy + half, pen.line(alpha(WHITE, 0.08f), 1.1f))
            c.restore()
        }
        c.drawCircle(cx, cy, rr * 0.72f, pen.line(alpha(WHITE, 0.08f), 1.1f))

        val r = size / 2 - 10 * k
        val steps = if (size < 92) 30 else 60
        for (i in 0 until steps) {
            val a = -PI / 2 + 2 * PI * i / steps
            val inner = r - (if (i % 5 == 0) 15 else 12) * k
            val outer = r - 9 * k
            val p = pen.line(alpha(WHITE, 0.24f), 1.2f * k.coerceAtLeast(0.7f))
            c.drawLine(cx + (cos(a) * inner).toFloat(), cy + (sin(a) * inner).toFloat(), cx + (cos(a) * outer).toFloat(), cy + (sin(a) * outer).toFloat(), p)
        }
        val stroke = 7 * k.coerceAtLeast(0.65f)
        c.drawCircle(cx, cy, r, pen.line(alpha(WHITE, 0.13f), stroke))
        c.drawArc(RectF(cx - r, cy - r, cx + r, cy + r), -90f, 360 * s.progress, false, pen.line(if (s.soon) SOON else GOLD, stroke))
        // The sun (the moon at night) at the end of the arc.
        val a = -PI / 2 + 2 * PI * s.progress
        val ox = cx + (cos(a) * r).toFloat(); val oy = cy + (sin(a) * r).toFloat()
        val glow = if (s.sky == 3) 0xFFE8EEF2.toInt() else 0xFFF2B860.toInt()
        val d = k.coerceAtLeast(0.7f)
        c.drawCircle(ox, oy, 11 * d, pen.glow(alpha(glow, 0.5f), 6 * d))
        c.drawCircle(ox, oy, 6.5f * d, pen.fill(glow))
    }

    /** The day's six times on glass: ticked prayers in gold, the next one lit, a line gold up to now. */
    private fun strip(pen: Pen, box: RectF, k: Float, dots: Boolean, s: PrayerWidgetState) {
        val c = pen.c
        val round = min(20f, box.height() / 2.6f)
        c.drawRoundRect(box, round, round, pen.fill(alpha(WHITE, 0.09f)))
        c.drawRoundRect(box, round, round, pen.line(alpha(WHITE, 0.14f), 1f))
        val slot = (box.width() - 8) / 6
        fun x(i: Int) = box.right - 4 - (i + 0.5f) * slot
        val r = 16 * k
        val cy = box.top + 7 * k + r
        if (dots) {
            c.drawLine(x(0), cy, x(5), cy, pen.line(alpha(WHITE, 0.16f), 2 * k))
            if (s.reached > 0) c.drawLine(x(0), cy, x(s.reached), cy, pen.line(alpha(GOLD, 0.7f), 2 * k))
        }
        for (i in 0..5) {
            val next = i == s.next; val done = i in s.done; val sunrise = i == 1
            val missed = i <= s.reached && !done && !sunrise && !next
            if (dots) {
                if (next) c.drawCircle(x(i), cy, r + 1, pen.glow(alpha(GOLD, 0.55f), 7 * k))
                c.drawCircle(x(i), cy, r, pen.fill(if (done) GOLD else if (next) 0xFF0E3B45.toInt() else 0xFF0B2F38.toInt()))
                val edge = if (done || next) GOLD else alpha(WHITE, if (missed) 0.54f else 0.18f)
                c.drawCircle(x(i), cy, r, pen.line(edge, if (next || missed) 1.5f else 1f))
                if (done) pen.glyph(CHECK, x(i), cy, 18 * k, FRAME)
                else pen.glyph(icons[i], x(i), cy, 17 * k, if (next) GOLD else alpha(WHITE, if (sunrise) 0.4f else 0.72f))
            } else if (next) {
                val chip = RectF(x(i) - slot / 2 + 1, box.top + 2.5f, x(i) + slot / 2 - 1, box.bottom - 2.5f)
                c.drawRoundRect(chip, round - 2, round - 2, pen.fill(alpha(GOLD, 0.24f)))
                c.drawRoundRect(chip, round - 2, round - 2, pen.line(alpha(GOLD, 0.8f), 1.2f))
            }
            val ny = if (dots) cy + r + 11 * k else box.top + box.height() * 0.31f
            val ty = if (dots) ny + 14 * k else box.top + box.height() * 0.70f
            pen.text(names[i], x(i), ny, if (next || done) pen.bold else pen.regular, 11.5f * k.coerceAtLeast(0.8f), if (sunrise) alpha(WHITE, 0.85f) else WHITE, Paint.Align.CENTER, slot - 3)
            pen.text(s.clocks[i], x(i), ty, if (next) pen.bold else pen.regular, 11f * k.coerceAtLeast(0.8f), if (next) SOON else MUTED, Paint.Align.CENTER, slot - 3)
        }
    }
}
