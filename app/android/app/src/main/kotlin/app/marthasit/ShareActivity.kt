package app.marthasit

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.view.Gravity
import android.widget.FrameLayout
import android.widget.ProgressBar
import android.widget.Toast
import kotlin.concurrent.thread

/**
 * Where images shared from another app arrive: keeps them (SharedImages.kt)
 * and brings the app to the front, which finds them there.
 *
 * Not MainActivity itself: the share sheet starts what it opens in a task of
 * its own, which would be a second copy of the app beside the one running.
 */
class ShareActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val uris = shared(intent)
        // Made again by the system: what was shared was dealt with.
        if (savedInstanceState != null || uris.isEmpty()) return finish()
        setContentView(FrameLayout(this).apply {
            addView(ProgressBar(context), FrameLayout.LayoutParams(-2, -2, Gravity.CENTER))
        })
        val images = SharedImages(applicationContext)
        val turn = images.turn()
        thread {
            val put = images.put(uris, turn) { !isFinishing && !isDestroyed }
            runOnUiThread {
                val left = isFinishing || isDestroyed
                when (put) {
                    // Backed out of just as they were kept. Only these: more
                    // may have been shared since.
                    is SharedImages.Put.Kept -> if (left) thread { images.clear(put.at) } else openApp()
                    SharedImages.Put.Failed ->
                        if (!left) Toast.makeText(this, R.string.share_unreadable, Toast.LENGTH_LONG).show()
                    SharedImages.Put.Late -> Unit
                }
                finish()
            }
        }
    }

    /** As its icon does: the app as it was left, or started. */
    private fun openApp() {
        startActivity(
            packageManager.getLaunchIntentForPackage(packageName)
                ?: Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        )
    }

    private fun shared(intent: Intent): List<Uri> = try {
        when (intent.action) {
            Intent.ACTION_SEND -> listOfNotNull(
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
                } else {
                    @Suppress("DEPRECATION") intent.getParcelableExtra(Intent.EXTRA_STREAM)
                }
            )
            Intent.ACTION_SEND_MULTIPLE -> (
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM, Uri::class.java)
                } else {
                    @Suppress("DEPRECATION") intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)
                }
            ).orEmpty().filterNotNull()
            else -> emptyList()
        }
    } catch (_: RuntimeException) {
        // Extras another app made up.
        emptyList()
    }
}
