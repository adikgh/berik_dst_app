package kz.berikpos.berik_dst

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var att: AttChannel? = null

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        att = AttChannel(this, engine.dartExecutor.binaryMessenger)
    }

    override fun onResume() {
        super.onResume()
        Calm.front(true)
        ShiftService.front = true
        Geo.sync(this)
    }

    override fun onStop() {
        super.onStop()
        Calm.front(false)
        ShiftService.front = false
    }

    override fun onDestroy() {
        att?.close()
        att = null
        super.onDestroy()
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(code: Int, result: Int, data: Intent?) {
        if (att?.activityResult(code, data) != true) super.onActivityResult(code, result, data)
    }

    override fun onRequestPermissionsResult(code: Int, names: Array<out String>, results: IntArray) {
        if (att?.permissionResult(code) != true) super.onRequestPermissionsResult(code, names, results)
    }
}
