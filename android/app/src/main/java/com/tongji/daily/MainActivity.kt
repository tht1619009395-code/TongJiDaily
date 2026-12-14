package com.tongji.daily

import android.net.Uri
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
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

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setContent {
            val vm: AppStateViewModel = viewModel()
            val settings by vm.settings.collectAsState()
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

    fun openWeb(title: String, url: String) {
        val t = Uri.encode(title)
        val u = Uri.encode(url)
        navController.navigate("web?title=$t&url=$u")
    }

    NavHost(
        navController = navController,
        startDestination = "main",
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
                when (selectedTab) {
                    0 -> HomeScreen(vm = vm, onNavigate = { navController.navigate(it) })
                    1 -> WorkbenchScreen(
                        onOpenRoute = { navController.navigate(it) },
                        onOpenWeb = ::openWeb
                    )
                    else -> SettingsScreen(vm = vm, onNavigate = { navController.navigate(it) })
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
                onOpenImportWeb = { openWeb("同济 1 系统课表", "https://1.tongji.edu.cn/myCourses") }
            )
        }
        composable("exams") {
            ExamScreen(
                vm = vm,
                onBack = { navController.popBackStack() },
                onOpenImportWeb = { openWeb("同济 1 系统考试", "https://1.tongji.edu.cn/myExams") }
            )
        }
        composable("todos") {
            TodoScreen(
                vm = vm,
                onBack = { navController.popBackStack() },
                onOpenCanvasWeb = { openWeb("同济 Canvas 作业", "https://canvas.tongji.edu.cn") }
            )
        }
        composable("canvas_home") {
            CanvasHomeScreen(
                vm = vm,
                onBack = { navController.popBackStack() },
                onStartScan = { navController.navigate("canvas_scan") }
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
            BusScheduleScreen(onBack = { navController.popBackStack() })
        }
        composable("focus") {
            StudyFocusScreen(onBack = { navController.popBackStack() })
        }
        composable("my_phone") {
            MyPhoneScreen(onBack = { navController.popBackStack() })
        }
        composable("help") {
            HelpScreen(onBack = { navController.popBackStack() })
        }
        composable("about") {
            AboutScreen(
                onBack = { navController.popBackStack() },
                onOpenWeb = ::openWeb
            )
        }
        composable(
            route = "web?title={title}&url={url}",
            arguments = listOf(
                navArgument("title") { type = NavType.StringType; defaultValue = "校园服务" },
                navArgument("url") { type = NavType.StringType; defaultValue = "https://1.tongji.edu.cn" }
            )
        ) { backStackEntry ->
            val title = backStackEntry.arguments?.getString("title").orEmpty()
            val url = backStackEntry.arguments?.getString("url").orEmpty()
            WebViewScreen(
                vm = vm,
                initialTitle = title,
                initialUrl = url,
                onBack = { navController.popBackStack() }
            )
        }
    }
}
