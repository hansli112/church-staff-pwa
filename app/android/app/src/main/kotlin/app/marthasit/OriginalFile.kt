package app.marthasit

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import androidx.core.content.FileProvider
import java.io.File

/** Its own class: plugins declare FileProviders too, and the names must differ. */
class OriginalFileProvider : FileProvider()

/**
 * The file a roster was read from (原檔, lib/state/original_file.dart),
 * opened in an app that shows such files.
 */
object OriginalFile {
    /** Where the app puts it, as res/xml/original_file.xml says. */
    fun folder(context: Context): String = File(context.cacheDir, "original_file").path

    /** False: no app opens it. */
    fun open(activity: Activity, path: String, type: String?): Boolean {
        val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.original_file", File(path))
        return try {
            activity.startActivity(
                Intent(Intent.ACTION_VIEW)
                    .setDataAndType(uri, type)
                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            )
            true
        } catch (_: ActivityNotFoundException) {
            false
        }
    }
}
