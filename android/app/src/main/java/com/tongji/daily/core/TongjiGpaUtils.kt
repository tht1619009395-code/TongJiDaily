package com.tongji.daily.core

import java.util.UUID

/**
 * 同济大学官方五分制（5.0）绩点计算器与目标 GPA 反推引擎（与鸿蒙版 TongjiGpaUtils.ets 1:1 同步）。
 */
enum class TongjiGradeLevel(val label: String, val gpa5: Double, val gpa4: Double, val scoreHint: String) {
    EXCELLENT("优 (90-100)", 5.0, 4.0, "90-100"),
    GOOD("良 (80-89)", 4.0, 3.3, "80-89"),
    MEDIUM("中 (70-79)", 3.0, 2.7, "70-79"),
    PASS("及格 (60-69)", 2.0, 2.0, "60-69"),
    FAIL("不及格 (<60)", 0.0, 0.0, "<60")
}

data class GpaCourseEntry(
    val id: String = UUID.randomUUID().toString(),
    val name: String,
    val credits: Double,
    val grade: TongjiGradeLevel
)

data class GpaSummary(
    val totalCredits: Double,
    val weightedGpa5: Double,
    val weightedGpa4: Double,
    val courseCount: Int
)

fun calculateTongjiGpa(entries: List<GpaCourseEntry>): GpaSummary {
    var totalCredits = 0.0
    var sum5 = 0.0
    var sum4 = 0.0
    for (e in entries) {
        if (e.credits > 0) {
            totalCredits += e.credits
            sum5 += e.credits * e.grade.gpa5
            sum4 += e.credits * e.grade.gpa4
        }
    }
    return GpaSummary(
        totalCredits = totalCredits,
        weightedGpa5 = if (totalCredits > 0) sum5 / totalCredits else 0.0,
        weightedGpa4 = if (totalCredits > 0) sum4 / totalCredits else 0.0,
        courseCount = entries.size
    )
}

/**
 * 目标 GPA 反推：给定当前总学分、当前五分制 GPA、未来剩余学分与目标总 GPA，计算剩余学分所需均绩。
 */
fun requiredFutureGpa(
    currentCredits: Double,
    currentGpa5: Double,
    remainingCredits: Double,
    targetGpa5: Double
): Double? {
    if (remainingCredits <= 0 || currentCredits < 0) return null
    val totalNeededPoints = targetGpa5 * (currentCredits + remainingCredits)
    val currentPoints = currentGpa5 * currentCredits
    return (totalNeededPoints - currentPoints) / remainingCredits
}
