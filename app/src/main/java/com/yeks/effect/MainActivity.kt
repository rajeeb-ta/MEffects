package com.yeks.effect
import android.app.Activity
import android.content.*
import android.hardware.*
import android.net.Uri
import android.os.*
import android.provider.Settings
import android.webkit.*
import java.security.MessageDigest

class MainActivity : Activity(), SensorEventListener {
  private lateinit var web: WebView
  private var pick: ValueCallback<Array<Uri>>? = null
  private val sensors by lazy { getSystemService(SensorManager::class.java) }

  override fun onCreate(b: Bundle?) {
    super.onCreate(b)
    window.addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
    web = WebView(this)
    web.settings.apply { javaScriptEnabled = true; domStorageEnabled = true; mediaPlaybackRequiresUserGesture = false }
    web.addJavascriptInterface(Bridge(), "N")
    web.webChromeClient = object : WebChromeClient() {
      override fun onShowFileChooser(v: WebView, cb: ValueCallback<Array<Uri>>, p: FileChooserParams): Boolean {
        pick?.onReceiveValue(null); pick = cb
        startActivityForResult(p.createIntent(), 1); return true
      }
    }
    setContentView(web)
    web.loadUrl("file:///android_asset/index.html")
  }
  override fun onActivityResult(r: Int, c: Int, d: Intent?) {
    pick?.onReceiveValue(WebChromeClient.FileChooserParams.parseResult(c, d)); pick = null
  }
  override fun onResume() {
    super.onResume()
    sensors.registerListener(this, sensors.getDefaultSensor(Sensor.TYPE_ACCELEROMETER), SensorManager.SENSOR_DELAY_GAME)
  }
  override fun onPause() { super.onPause(); sensors.unregisterListener(this) }
  override fun onSensorChanged(e: SensorEvent) =
    web.evaluateJavascript("window.accel&&accel(${e.values[0]},${e.values[1]},${e.values[2]})", null)
  override fun onAccuracyChanged(s: Sensor?, a: Int) {}
  @Deprecated("Deprecated in Java")
  override fun onBackPressed() = web.evaluateJavascript("back()", null)

  inner class Bridge {
    @JavascriptInterface fun id(): String {
      val a = Settings.Secure.getString(contentResolver, Settings.Secure.ANDROID_ID)
      return MessageDigest.getInstance("SHA-256").digest("yeks-salt-v1:$a".toByteArray())
        .joinToString("") { "%02x".format(it) }.take(12)
    }
    @JavascriptInterface fun copy(s: String) =
      getSystemService(ClipboardManager::class.java).setPrimaryClip(ClipData.newPlainText("ID", s))
    @JavascriptInterface fun exit() = runOnUiThread { finishAndRemoveTask() }
    @JavascriptInterface fun buzz(ms: Int, amp: Int) {
      if (amp > 0) getSystemService(Vibrator::class.java).vibrate(VibrationEffect.createOneShot(ms.toLong(), amp.coerceAtMost(255)))
    }
  }
}
