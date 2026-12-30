package io.github.prokc.habeat

import android.content.Intent
import com.dexterous.flutterlocalnotifications.ForegroundService
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    /** On older phones the back button closes the app, and its sound with it. */
    override fun onDestroy() {
        if (isFinishing) stopService(Intent(this, ForegroundService::class.java))
        super.onDestroy()
    }
}
