package com.tongji.daily

import android.graphics.Color as AndroidColor
import android.net.Uri
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.animation.Crossfade
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.navigation.NavType
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.rememberNavController
import androidx.navigation.navArgument
import com.tongji.daily.data.AppStateViewModel
import com.tongji.daily.ui.components.FloatingNavPill
import com.tongji.daily.ui.components.ImmersiveAtmosphere
import com.tongji.daily.ui.components.WelcomeUpdateModal
import com.tongji.daily.ui.screens.AboutScreen
import com.tongji.daily.ui.screens.BusScheduleScreen
import com.tongji.daily.ui.screens.CanvasBatchSignScreen
import com.tongji.daily.ui.screens.CanvasHomeScreen
import com.tongji.daily.ui.screens.ExamScreen
import com.tongji.daily.ui.screens.GpaCalculatorScreen
import com.tongji.daily.ui.screens.HelpScreen
import com.tongji.daily.ui.screens.HomeScreen
import com.tongji.daily.ui.screens.MyPhoneScreen
import com.tongji.daily.ui.screens.ScheduleScreen
import com.tongji.daily.ui.screens.SettingsScreen
import com.tongji.daily.ui.screens.StudyFocusScreen
import com.tongji.daily.ui.screens.TodoScreen
import com.tongji.daily.ui.screens.WebViewScreen
import com.tongji.daily.ui.screens.WorkbenchScreen
import com.tongji.daily.ui.theme.LocalTongjiColors
import com.tongji.daily.ui.theme.TongjiDailyTheme
import com.tongji.daily.ui.theme.resolveIsDark

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setContent {
            val vm: AppStateViewModel = viewModel()
            val settings by vm.settings.collectAsState()
            val isDark = resolveIsDark(settings.darkMode)
            SideEffect {
                val barStyle = if (isDark) {
                    SystemBarStyle.dark(AndroidColor.TRANSPARENT)
                } else {
                    SystemBarStyle.light(AndroidColor.TRANSPARENT, AndroidColor.TRANSPARENT)
                }
                enableEdgeToEdge(statusBarStyle = barStyle, navigationBarStyle = barStyle)
            }
            TongjiDailyTheme(darkModeSetting = settings.darkMode) {
                TongjiDailyApp(vm = vm)
            }
        }
    }
}

@Composable
private fun TongjiDailyApp(vm: AppStateViewModel) {
    val navController = rememberNavController()
    val colors = LocalTongjiColors.current
    val settings by vm.settings.collectAsState()
    var selectedTab by rememberSaveable { mutableIntStateOf(0) }
    var showWelcomeModal by remember { mutableStateOf(false) }
    val homeListState = rememberLazyListState()
    val workbenchListState = rememberLazyListState()
    val settingsListState = rememberLazyListState()

    LaunchedEffect(Unit) {
        if (vm.hasUnseenUpdate()) {
            showWelcomeModal = true
        }
    }

    fun openWeb(title: String, url: String, mode: String = "none") {
        val t = Uri.encode(title)
        val u = Uri.encode(url)
        val m = Uri.encode(mode)
        navController.navigate("web?title=$t&url=$u&mode=$m")
    }

    NavHost(
        navController = navController,
        startDestination = "main",
        enterTransition = { slideInHorizontally(tween(260)) { it / 4 } + fadeIn(tween(220)) },
        exitTransition = { fadeOut(tween(180)) },
        popEnterTransition = { fadeIn(tween(200)) },
        popExitTransition = { slideOutHorizontally(tween(240)) { it / 4 } + fadeOut(tween(180)) },
        modifier = Modifier
            .fillMaxSize()
            .background(colors.pageBg)
    ) {
        composable("main") {
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .background(colors.pageBg)
            ) {
                ImmersiveAtmosphere(
                    immersionLevel = settings.immersionLevel,
                    particlesEnabled = settings.particleEnabled
                )
                Crossfade(
                    targetState = selectedTab,
                    animationSpec = tween(200),
                    label = "mainTabCrossfade"
                ) { tab ->
                    when (tab) {
                        0 -> HomeScreen(
                            vm = vm,
                            listState = homeListState,
                            onNavigate = { navController.navigate(it) }
                        )
                        1 -> WorkbenchScreen(
                            listState = workbenchListState,
                            onOpenRoute = { navController.navigate(it) },
                            onOpenWeb = { t, u -> openWeb(t, u, "none") }
                        )
                        else -> SettingsScreen(
                            vm = vm,
                            listState = settingsListState,
                            onNavigate = { navController.navigate(it) }
                        )
                    }
                }
                FloatingNavPill(
                    selectedTab = selectedTab,
                    onSelect = { selectedTab = it },
                    modifier = Modifier.align(Alignment.BottomCenter)
                )
            }
        }

        composable("schedule") {
            ScheduleScreen(
                vm = vm,
                onBack = { navController.popBackStack() },
                onOpenImportWeb = { openWeb("同济 1 系统课表导入", "https://1.tongji.edu.cn", "schedule") }
            )
        }
        composable("exams") {
            ExamScreen(
                vm = vm,
                onBack = { navController.popBackStack() },
                onOpenImportWeb = { openWeb("同济 1 系统考试导入", "https://1.tongji.edu.cn", "exam") }
            )
        }
        composable("todos") {
            TodoScreen(
                vm = vm,
                onBack = { navController.popBackStack() },
                onOpenCanvasWeb = { openWeb("同济 Canvas 作业", "https://canvas.tongji.edu.cn", "none") }
            )
        }
        composable("canvas_home") {
            CanvasHomeScreen(
                vm = vm,
                onBack = { navController.popBackStack() },
                onStartScan = { navController.navigate("canvas_scan") },
                onOpenWebLogin = { title, url -> openWeb(title, url, "canvas_cookie") }
            )
        }
        composable("canvas_scan") {
            CanvasBatchSignScreen(
                vm = vm,
                onBack = { navController.popBackStack() }
            )
        }
        composable("gpa") {
            GpaCalculatorScreen(vm = vm, onBack = { navController.popBackStack() })
        }
        composable("bus") {
            BusScheduleScreen(vm = vm, onBack = { navController.popBackStack() })
        }
        composable("focus") {
            StudyFocusScreen(vm = vm, onBack = { navController.popBackStack() })
        }
        composable("my_phone") {
            MyPhoneScreen(vm = vm, onBack = { navController.popBackStack() })
        }
        composable("help") {
            HelpScreen(vm = vm, onBack = { navController.popBackStack() })
        }
        composable("about") {
            AboutScreen(
                vm = vm,
                onBack = { navController.popBackStack() },
                onOpenWeb = { t, u -> openWeb(t, u, "none") },
                onShowChangelog = { showWelcomeModal = true }
            )
        }
        composable(
            route = "web?title={title}&url={url}&mode={mode}",
            arguments = listOf(
                navArgument("title") { type = NavType.StringType; defaultValue = "校园服务" },
                navArgument("url") { type = NavType.StringType; defaultValue = "https://1.tongji.edu.cn" },
                navArgument("mode") { type = NavType.StringType; defaultValue = "none" }
            )
        ) { backStackEntry ->
            val title = backStackEntry.arguments?.getString("title").orEmpty()
            val url = backStackEntry.arguments?.getString("url").orEmpty()
            val mode = backStackEntry.arguments?.getString("mode").orEmpty().ifBlank { "none" }
            WebViewScreen(
                vm = vm,
                initialTitle = title,
                initialUrl = url,
                extractMode = mode,
                onBack = { navController.popBackStack() }
            )
        }
    }

    if (showWelcomeModal) {
        WelcomeUpdateModal(
            onDismiss = {
                vm.markCurrentVersionSeen()
                showWelcomeModal = false
            }
        )
    }
}
