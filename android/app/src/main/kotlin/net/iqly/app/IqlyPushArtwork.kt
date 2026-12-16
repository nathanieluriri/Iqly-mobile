package net.iqly.app

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.os.SystemClock
import android.text.Layout
import android.text.StaticLayout
import android.text.TextPaint
import android.text.TextUtils
import android.util.Log
import androidx.core.content.ContextCompat
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest
import org.json.JSONObject

object IqlyPushArtwork {
    data class Rendered(val poster: Bitmap, val logo: Bitmap?)

    private const val MAX_BYTES = 3 * 1024 * 1024
    private const val CACHE_BYTES = 8L * 1024 * 1024
    private const val CACHE_AGE = 6L * 60 * 60 * 1000
    private val brand = Color.rgb(45, 0, 72)
    private val deep = Color.rgb(29, 0, 51)
    private val cream = Color.rgb(254, 251, 247)
    private val accent = Color.rgb(245, 128, 40)

    fun render(context: Context, data: JSONObject): Rendered? {
        if (data.optInt("version") != 1) return null
        val kind = data.optString("kind")
        if (kind !in setOf("poll", "brief", "activation")) return null
        val title = data.optString("title").take(180).trim()
        if (title.isEmpty()) return null
        val deadline = SystemClock.elapsedRealtime() + 6500
        val logo = image(context, data.optString("logoUrl"), 256, deadline)
        val cover = image(context, data.optString("coverUrl"), 1024, deadline)
        val poster = Bitmap.createBitmap(1200, 600, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(poster)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        canvas.drawColor(brand)
        if (cover != null) {
            fill(canvas, cover, RectF(730f, 0f, 1200f, 600f), paint)
            paint.shader = LinearGradient(620f, 0f, 1040f, 0f,
                intArrayOf(brand, Color.argb(120, 29, 0, 51)), null, Shader.TileMode.CLAMP)
            canvas.drawRect(620f, 0f, 1200f, 600f, paint)
            paint.shader = null
        }
        paint.color = cream
        canvas.drawCircle(94f, 80f, 38f, paint)
        if (logo != null) {
            canvas.save()
            canvas.clipPath(android.graphics.Path().apply { addCircle(94f, 80f, 34f, android.graphics.Path.Direction.CW) })
            fit(canvas, logo, RectF(60f, 46f, 128f, 114f), paint)
            canvas.restore()
        } else {
            ContextCompat.getDrawable(context, R.drawable.ic_stat_iqly)?.apply {
                setTint(brand)
                setBounds(72, 58, 116, 102)
                draw(canvas)
            }
        }
        val regular = font(context, "PlusJakartaSans-Regular.ttf", Typeface.NORMAL)
        val bold = font(context, "PlusJakartaSans-Bold.ttf", Typeface.BOLD)
        text(canvas, data.optString("eyebrow").take(100), 152f, 40f, 980, 30f, bold, cream, 1)
        val label = when (kind) { "poll" -> "QUICK POLL"; "brief" -> "CHALLENGE"; else -> "ACTIVATION" }
        text(canvas, label, 152f, 87f, 980, 22f, bold, accent, 1)
        val width = if (cover == null) 1088 else 670
        val titleHeight = text(canvas, title, 56f, 160f, width, 50f, bold, cream, 3)
        val captionY = 180f + titleHeight
        val lines = ((500f - captionY) / 38f).toInt().coerceIn(1, 4)
        text(canvas, data.optString("caption").take(500), 56f, captionY, width, 28f, regular, cream, lines)
        paint.color = accent
        canvas.drawRoundRect(RectF(56f, 540f, 68f, 574f), 6f, 6f, paint)
        text(canvas, "iQLY · iqly.net", 88f, 540f, 500, 24f, bold, cream, 1)
        cover?.recycle()
        Log.i("IqlyPush", "artwork rendered kind=$kind logo=${logo != null} cover=${cover != null}")
        return Rendered(poster, logo)
    }

    private fun font(context: Context, name: String, fallback: Int): Typeface = try {
        Typeface.createFromAsset(context.assets, "flutter_assets/assets/fonts/$name")
    } catch (_: Exception) { Typeface.create("sans-serif", fallback) }

    private fun text(canvas: Canvas, value: String, x: Float, y: Float, width: Int,
        size: Float, face: Typeface, color: Int, lines: Int): Float {
        val paint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            textSize = size
            typeface = face
            this.color = color
        }
        val layout = StaticLayout.Builder.obtain(value, 0, value.length, paint, width)
            .setAlignment(Layout.Alignment.ALIGN_NORMAL).setIncludePad(false)
            .setMaxLines(lines).setEllipsize(TextUtils.TruncateAt.END).setLineSpacing(5f, 1f).build()
        canvas.save()
        canvas.translate(x, y)
        layout.draw(canvas)
        canvas.restore()
        return layout.height.toFloat()
    }

    private fun fit(canvas: Canvas, image: Bitmap, box: RectF, paint: Paint) {
        val scale = minOf(box.width() / image.width, box.height() / image.height)
        val w = image.width * scale
        val h = image.height * scale
        canvas.drawBitmap(image, null, RectF(box.centerX() - w / 2, box.centerY() - h / 2,
            box.centerX() + w / 2, box.centerY() + h / 2), paint)
    }

    private fun fill(canvas: Canvas, image: Bitmap, box: RectF, paint: Paint) {
        val scale = maxOf(box.width() / image.width, box.height() / image.height)
        val w = image.width * scale
        val h = image.height * scale
        canvas.save()
        canvas.clipRect(box)
        canvas.drawBitmap(image, null, RectF(box.centerX() - w / 2, box.centerY() - h / 2,
            box.centerX() + w / 2, box.centerY() + h / 2), paint)
        canvas.restore()
    }

    private fun image(context: Context, address: String, maxSide: Int, deadline: Long): Bitmap? {
        if (address.isEmpty() || address.length > 1024) return null
        return try {
            val url = URL(address)
            if (!allowed(url)) return null
            val cache = File(context.cacheDir, "push-artwork").apply { mkdirs() }
            val hash = MessageDigest.getInstance("SHA-256").digest(address.toByteArray())
                .joinToString("") { "%02x".format(it.toInt() and 255) }
            val file = File(cache, hash)
            val fresh = file.isFile && file.length() <= MAX_BYTES &&
                System.currentTimeMillis() - file.lastModified() < CACHE_AGE
            val bytes = if (fresh) file.readBytes() else download(url, deadline) ?: return null
            if (!fresh) {
                val temp = File(cache, "$hash.${Thread.currentThread().id}.tmp")
                temp.writeBytes(bytes)
                temp.renameTo(file)
                trim(cache)
            }
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
            if (bounds.outWidth <= 0 || bounds.outHeight <= 0 ||
                bounds.outWidth > 20000 || bounds.outHeight > 20000) return null
            var sample = 1
            while (maxOf(bounds.outWidth, bounds.outHeight) / sample > maxSide) sample *= 2
            BitmapFactory.decodeByteArray(bytes, 0, bytes.size,
                BitmapFactory.Options().apply { inSampleSize = sample })
        } catch (error: Exception) {
            Log.w("IqlyPush", "asset unavailable: ${error.javaClass.simpleName}")
            null
        }
    }

    private fun allowed(url: URL): Boolean = url.protocol == "https" &&
        url.port in setOf(-1, 443) && (url.host == "iqly.net" || url.host.endsWith(".iqly.net"))

    private fun download(initial: URL, deadline: Long): ByteArray? {
        var url = initial
        repeat(4) {
            if (!allowed(url)) return null
            val remaining = (deadline - SystemClock.elapsedRealtime()).toInt()
            if (remaining <= 0) return null
            val connection = url.openConnection() as HttpURLConnection
            try {
                connection.connectTimeout = minOf(2500, remaining)
                connection.readTimeout = minOf(2500, remaining)
                connection.instanceFollowRedirects = false
                val status = connection.responseCode
                if (status in 300..399) {
                    val location = connection.getHeaderField("Location") ?: return null
                    url = URL(url, location)
                } else {
                    if (status != 200 || connection.contentLengthLong > MAX_BYTES ||
                        connection.contentType?.startsWith("image/") != true) return null
                    return connection.inputStream.use { input ->
                        val out = java.io.ByteArrayOutputStream()
                        val buffer = ByteArray(8192)
                        while (true) {
                            if (SystemClock.elapsedRealtime() >= deadline) return null
                            val count = input.read(buffer)
                            if (count < 0) break
                            if (out.size() + count > MAX_BYTES) return null
                            out.write(buffer, 0, count)
                        }
                        out.toByteArray()
                    }
                }
            } finally { connection.disconnect() }
        }
        return null
    }

    private fun trim(cache: File) {
        var bytes = 0L
        cache.listFiles()?.sortedByDescending { it.lastModified() }?.forEachIndexed { index, file ->
            bytes += file.length()
            if (index >= 24 || bytes > CACHE_BYTES) file.delete()
        }
    }
}
