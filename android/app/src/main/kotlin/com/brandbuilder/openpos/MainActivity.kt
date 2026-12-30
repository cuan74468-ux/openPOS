package com.brandbuilder.openpos

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var updater: UpdateChannel? = null
    private var starPrinter: StarPrinterChannel? = null
    private var sppPrinter: SppPrinterChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        if (BuildConfig.FLAVOR == "updates") updater = UpdateChannel(this, messenger)
        starPrinter = StarPrinterChannel(applicationContext, messenger)
        sppPrinter = SppPrinterChannel(applicationContext, messenger)
    }

    @Deprecated("FlutterActivity uses the classic result API")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (updater?.handleResult(requestCode, resultCode, data) == true) return
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        updater?.dispose()
        updater = null
        starPrinter?.dispose()
        starPrinter = null
        sppPrinter?.dispose()
        sppPrinter = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
