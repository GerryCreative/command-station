package mx.gerrycreative.command

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.content.pm.ActivityInfo
import android.content.pm.PackageManager
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.speech.tts.TextToSpeech
import android.view.View
import android.view.WindowManager
import android.webkit.JavascriptInterface
import android.webkit.PermissionRequest
import android.webkit.WebChromeClient
import android.webkit.WebResourceError
import android.webkit.WebResourceRequest
import android.webkit.WebView
import android.webkit.WebViewClient
import java.util.Locale

class MainActivity : Activity(), TextToSpeech.OnInitListener {
    private lateinit var web: WebView
    private val handler = Handler(Looper.getMainLooper())
    private var recognizer: SpeechRecognizer? = null
    private var tts: TextToSpeech? = null

    inner class VoiceBridge {
        @JavascriptInterface fun start() { runOnUiThread { startListening() } }
        @JavascriptInterface fun openMuse(query: String) { runOnUiThread {
            val urls = listOf("hatch://chat?q=" + Uri.encode(query), "https://muse.ai/?q=" + Uri.encode(query))
            for (u in urls) { try { startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(u))); return@runOnUiThread } catch (e: Exception) {} }
        } }
        @JavascriptInterface fun speak(text: String) { tts?.speak(text, TextToSpeech.QUEUE_FLUSH, null, "muse") }
    }

    override fun onInit(status: Int) { if (status == TextToSpeech.SUCCESS) tts?.language = Locale("es", "MX") }

    private fun startListening() {
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 42)
            web.evaluateJavascript("voiceText.textContent='Permite el micrófono y tócame otra vez'", null)
            return
        }
        if (!SpeechRecognizer.isRecognitionAvailable(this)) {
            web.evaluateJavascript("voiceText.textContent='Este cel no tiene reconocimiento de voz de Google'", null); return
        }
        recognizer?.destroy()
        recognizer = SpeechRecognizer.createSpeechRecognizer(this)
        recognizer?.setRecognitionListener(object : RecognitionListener {
            override fun onResults(results: Bundle) {
                val text = results.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull() ?: ""
                val safe = text.replace("\\", "\\\\").replace("'", "\\'")
                web.evaluateJavascript("voiceText.textContent='$safe';handleVoice('$safe'.toLowerCase())", null)
            }
            override fun onError(error: Int) { web.evaluateJavascript("voiceText.textContent='No te escuché, tócame otra vez'", null) }
            override fun onReadyForSpeech(p: Bundle?) {}
            override fun onBeginningOfSpeech() {}
            override fun onRmsChanged(v: Float) {}
            override fun onBufferReceived(b: ByteArray?) {}
            override fun onEndOfSpeech() {}
            override fun onPartialResults(p: Bundle?) {}
            override fun onEvent(t: Int, p: Bundle?) {}
        })
        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, "es-MX")
        }
        recognizer?.startListening(intent)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_LANDSCAPE
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        @Suppress("DEPRECATION")
        window.decorView.systemUiVisibility = View.SYSTEM_UI_FLAG_FULLSCREEN or View.SYSTEM_UI_FLAG_HIDE_NAVIGATION or View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED)
            requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 42)
        tts = TextToSpeech(this, this)
        web = WebView(this)
        web.settings.javaScriptEnabled = true
        web.settings.domStorageEnabled = true
        web.settings.mediaPlaybackRequiresUserGesture = false
        web.settings.cacheMode = android.webkit.WebSettings.LOAD_NO_CACHE
        web.clearCache(true)
        web.addJavascriptInterface(VoiceBridge(), "AndroidVoice")
        web.webChromeClient = object : WebChromeClient() {
            override fun onPermissionRequest(request: PermissionRequest) { request.grant(request.resources) }
        }
        web.webViewClient = object : WebViewClient() {
            override fun onReceivedError(v: WebView, req: WebResourceRequest, err: WebResourceError) {
                if (req.isForMainFrame) handler.postDelayed({ web.loadUrl(URL) }, 5000)
            }
        }
        web.loadUrl(URL)
        setContentView(web)
    }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() { if (web.canGoBack()) web.goBack() else web.loadUrl(URL) }
    override fun onDestroy() { handler.removeCallbacksAndMessages(null); recognizer?.destroy(); tts?.shutdown(); super.onDestroy() }
    companion object { const val URL = "http://127.0.0.1:8766/" }
}
