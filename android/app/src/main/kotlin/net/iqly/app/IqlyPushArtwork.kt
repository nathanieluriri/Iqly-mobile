package net.iqly.app

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.os.SystemClock
import android.util.Log
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest
import org.json.JSONObject

/** Picks and draws a push's picture: the business's own cover whole, else the poster of its kind. */
object IqlyPushArtwork {
    /** [picture] shows when the push expands; [icon] is all a push that needs its text gets. */
    data class Rendered(val picture: Bitmap?, val icon: Bitmap?)

    private data class Look(val poster: String, val picture: Boolean)

    private const val MAX_BYTES = 3 * 1024 * 1024
    private const val CACHE_BYTES = 8L * 1024 * 1024
    private const val CACHE_AGE = 6L * 60 * 60 * 1000
    private const val ICON = 256

    fun artworkOf(data: JSONObject): JSONObject? =
        data.optJSONObject("artwork")?.takeIf { it.optInt("version") == 1 }

    fun render(context: Context, data: JSONObject): Rendered? {
        val artwork = artworkOf(data)
        val look = lookOf(data, artwork) ?: return null
        val deadline = SystemClock.elapsedRealtime() + 6500
        val cover = artwork?.let { image(context, it.optString("coverUrl"), 1200, deadline) }
        val logo = artwork?.let { image(context, it.optString("logoUrl"), ICON, deadline) }
        val picture = cover?.let(::whole) ?: poster(context, look.poster) ?: return null
        Log.i("IqlyPush", "artwork poster=${look.poster} logo=${logo != null} cover=${cover != null}")
        return Rendered(picture.takeIf { look.picture }, logo ?: square(picture))
    }

    private fun lookOf(data: JSONObject, artwork: JSONObject?): Look? {
        val max = data.optInt("progressMax")
        return when (data.optString("key").substringBefore(':')) {
            "won" -> Look("won", true)
            "results" -> Look("results", true)
            "deadline" -> Look("deadline", true)
            "referral", "referral-welcome" -> Look("referral", true)
            "brief" -> Look("brief", true)
            "poll" -> Look(if (artwork != null) "poll" else "results", true)
            "activation" -> when {
                artwork != null -> Look("activation", true)
                data.optBoolean("private") -> Look("paid", true)
                else -> Look("activation", false)
            }
            "payout" -> when {
                max == 0 -> Look("returned", false)
                data.optInt("progress") < max -> Look("payout", false)
                else -> Look("paid", true)
            }
            "support" -> Look("support", false)
            "pin-locked" -> Look("security", false)
            else -> artwork?.optString("kind")
                ?.takeIf { it in setOf("poll", "brief", "activation") }
                ?.let { Look(it, true) }
        }
    }

    private fun poster(context: Context, name: String): Bitmap? = try {
        context.assets.open("flutter_assets/assets/notifications/$name.png")
            .use(BitmapFactory::decodeStream)
    } catch (_: Exception) { null }

    /**
     * Android crops a big picture that is not wide, so a square or tall
     * cover sits whole on a wide blur of itself.
     */
    private fun whole(cover: Bitmap): Bitmap {
        if (cover.width / cover.height.toFloat() in 1.6f..2.4f) return cover
        val picture = Bitmap.createBitmap(1200, 675, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(picture)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        val box = RectF(0f, 0f, 1200f, 675f)
        val tiny = Bitmap.createScaledBitmap(cover, 12, 12, true)
        place(canvas, Bitmap.createScaledBitmap(tiny, 120, 120, true), box, paint, ::maxOf)
        place(canvas, cover, box, paint, ::minOf)
        return picture
    }

    private fun square(image: Bitmap): Bitmap {
        val side = minOf(image.width, image.height)
        val crop = Bitmap.createBitmap(
            image, (image.width - side) / 2, (image.height - side) / 2, side, side)
        return Bitmap.createScaledBitmap(crop, ICON, ICON, true)
    }

    private fun place(canvas: Canvas, image: Bitmap, box: RectF, paint: Paint,
        pick: (Float, Float) -> Float) {
        val scale = pick(box.width() / image.width, box.height() / image.height)
        val w = image.width * scale
        val h = image.height * scale
        canvas.drawBitmap(image, null, RectF(box.centerX() - w / 2, box.centerY() - h / 2,
            box.centerX() + w / 2, box.centerY() + h / 2), paint)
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
