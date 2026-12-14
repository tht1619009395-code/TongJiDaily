/**
 * 同济大学 5.0 制绩点（GPA）与目标绩点反推纯函数引擎。
 * 严格遵循同济大学本科生学业绩点换算标准：
 * - 优（90-100）：5.0
 * - 良（80-89）：4.0
 * - 中（70-79）：3.0
 * - 及格（60-69）：2.0
 * - 不及格（<60）：0.0
 */

export type TongjiGradeLevel = '优' | '良' | '中' | '及格' | '不及格';

export interface GpaCourseEntry {
  id: string;
  name: string;
  credits: number;
  /** 'level' 使用同济五级制，'score' 使用百分制分数自动换算 */
  inputMode: 'level' | 'score';
  level: TongjiGradeLevel;
  score: number;
}

export interface GpaSummary {
  totalCredits: number;
  passedCredits: number;
  gpa5: number;
  gpa4: number;
  weightedScore: number;
  excellentCount: number;
  goodCount: number;
  mediumCount: number;
  passCount: number;
  failCount: number;
}

export interface TargetGpaPlan {
  possible: boolean;
  alreadyReached: boolean;
  requiredGpa5: number;
  message: string;
}

export const TONGJI_GRADE_LEVELS: TongjiGradeLevel[] = ['优', '良', '中', '及格', '不及格'];

export function scoreToTongjiLevel(score: number): TongjiGradeLevel {
  const s = Math.max(0, Math.min(100, score));
  if (s >= 90) {
    return '优';
  }
  if (s >= 80) {
    return '良';
  }
  if (s >= 70) {
    return '中';
  }
  if (s >= 60) {
    return '及格';
  }
  return '不及格';
}

export function levelToTongjiGpa5(level: TongjiGradeLevel): number {
  switch (level) {
    case '优':
      return 5.0;
    case '良':
      return 4.0;
    case '中':
      return 3.0;
    case '及格':
      return 2.0;
    default:
      return 0.0;
  }
}

export function levelToStandardGpa4(level: TongjiGradeLevel): number {
  switch (level) {
    case '优':
      return 4.0;
    case '良':
      return 3.3;
    case '中':
      return 2.7;
    case '及格':
      return 2.0;
    default:
      return 0.0;
  }
}

export function levelToRepScore(level: TongjiGradeLevel): number {
  switch (level) {
    case '优':
      return 95;
    case '良':
      return 85;
    case '中':
      return 75;
    case '及格':
      return 65;
    default:
      return 50;
  }
}

export function resolveCourseLevel(course: GpaCourseEntry): TongjiGradeLevel {
  if (course.inputMode === 'score') {
    return scoreToTongjiLevel(course.score);
  }
  return course.level;
}

export function calculateTongjiGpa(courses: GpaCourseEntry[]): GpaSummary {
  let totalCredits = 0;
  let passedCredits = 0;
  let sumPoint5 = 0;
  let sumPoint4 = 0;
  let sumScore = 0;
  let excellentCount = 0;
  let goodCount = 0;
  let mediumCount = 0;
  let passCount = 0;
  let failCount = 0;

  for (let i = 0; i < courses.length; i++) {
    const c = courses[i];
    const cr = Number(c.credits);
    if (isNaN(cr) || cr <= 0) {
      continue;
    }
    const lv = resolveCourseLevel(c);
    const p5 = levelToTongjiGpa5(lv);
    const p4 = levelToStandardGpa4(lv);
    const sc = c.inputMode === 'score' ? Math.max(0, Math.min(100, c.score)) : levelToRepScore(lv);

    totalCredits += cr;
    if (p5 > 0) {
      passedCredits += cr;
    }
    sumPoint5 += cr * p5;
    sumPoint4 += cr * p4;
    sumScore += cr * sc;

    if (lv === '优') {
      excellentCount++;
    } else if (lv === '良') {
      goodCount++;
    } else if (lv === '中') {
      mediumCount++;
    } else if (lv === '及格') {
      passCount++;
    } else {
      failCount++;
    }
  }

  return {
    totalCredits: Number(totalCredits.toFixed(1)),
    passedCredits: Number(passedCredits.toFixed(1)),
    gpa5: totalCredits > 0 ? Number((sumPoint5 / totalCredits).toFixed(3)) : 0,
    gpa4: totalCredits > 0 ? Number((sumPoint4 / totalCredits).toFixed(3)) : 0,
    weightedScore: totalCredits > 0 ? Number((sumScore / totalCredits).toFixed(2)) : 0,
    excellentCount,
    goodCount,
    mediumCount,
    passCount,
    failCount
  };
}

export function calculateTargetGpaPlan(
  currentCredits: number,
  currentGpa5: number,
  remainingCredits: number,
  targetGpa5: number
): TargetGpaPlan {
  if (remainingCredits <= 0) {
    return {
      possible: false,
      alreadyReached: currentGpa5 >= targetGpa5,
      requiredGpa5: 0,
      message: '请输入大于 0 的后续预计学分'
    };
  }
  const required = (targetGpa5 * (currentCredits + remainingCredits) - currentGpa5 * currentCredits) / remainingCredits;
  const rounded = Number(required.toFixed(2));
  if (rounded <= 0) {
    return {
      possible: true,
      alreadyReached: true,
      requiredGpa5: 0,
      message: '当前绩点已足够达成该目标，保持及格以上即可！'
    };
  }
  if (rounded > 5.0) {
    const maxReachable = ((currentGpa5 * currentCredits + 5.0 * remainingCredits) / (currentCredits + remainingCredits)).toFixed(2);
    return {
      possible: false,
      alreadyReached: false,
      requiredGpa5: rounded,
      message: `需后续均绩 ${rounded.toFixed(2)}（超过 5.0 上限）；全优最高可达 ${maxReachable}`
    };
  }
  return {
    possible: true,
    alreadyReached: false,
    requiredGpa5: rounded,
    message: `后续 ${remainingCredits} 学分平均绩点需达到 ${rounded.toFixed(2)}（约 ${rounded >= 4.5 ? '半数以上拿优' : (rounded >= 4.0 ? '保持良以上' : '稳住中良即可')}）`
  };
}
