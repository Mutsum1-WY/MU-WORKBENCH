package com.mu.workbench

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.runtime.mutableStateOf
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import com.mu.workbench.ui.WorkbenchApp

class MainActivity : ComponentActivity() {

    companion object {
        const val EXTRA_OPEN_NEW_TODO = "extra_open_new_todo"
    }

    data class PendingLaunchAction(
        val openNewTodo: Boolean = false,
        val presetTitle: String = "",
        val seq: Long = System.nanoTime()
    )

    private val pendingAction = mutableStateOf<PendingLaunchAction?>(null)

    override fun onCreate(savedInstanceState: Bundle?) {
        setTheme(R.style.AppTheme_NoActionBar)
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            window.isNavigationBarContrastEnforced = false
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            if (ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS)
                != PackageManager.PERMISSION_GRANTED
            ) {
                ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.POST_NOTIFICATIONS), 101)
            }
        }

        handleIncomingIntent(intent)

        setContent {
            WorkbenchApp(
                launchAction = pendingAction.value,
                onConsumeLaunchAction = { pendingAction.value = null }
            )
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIncomingIntent(intent)
    }

    private fun handleIncomingIntent(intent: Intent?) {
        if (intent == null) return
        if (intent.getBooleanExtra(EXTRA_OPEN_NEW_TODO, false)) {
            pendingAction.value = PendingLaunchAction(openNewTodo = true)
            intent.removeExtra(EXTRA_OPEN_NEW_TODO)
            return
        }
        if (intent.action == Intent.ACTION_SEND && intent.type == "text/plain") {
            val shared = intent.getStringExtra(Intent.EXTRA_TEXT)?.trim().orEmpty()
            if (shared.isNotEmpty()) {
                pendingAction.value = PendingLaunchAction(openNewTodo = true, presetTitle = shared.take(120))
            }
        }
    }
}
