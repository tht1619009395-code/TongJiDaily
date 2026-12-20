import { GpaRecord } from '../models/AppModels';

export interface GradeSpec {
  code: string;
  label: string;
  gpa5: number;
  gpa4: number;
}

export const TONGJI_GRADES: GradeSpec[] = [
  { code: 'A', label: '优 (90-100)', gpa5: 5.0, gpa4: 4.0 },
  { code: 'B', label: '良 (80-89)', gpa5: 4.0, gpa4: 3.3 },
  { code: 'C', label: '中 (70-79)', gpa5: 3.0, gpa4: 2.3 },
  { code: 'D', label: '及格 (60-69)', gpa5: 2.0, gpa4: 1.5 },
  { code: 'F', label: '不及格 (<60)', gpa5: 0.0, gpa4: 0.0 }
];

export interface GpaSummary {
  totalCredits: number;
  gpa5: number;
  gpa4: number;
}

export function findGradeSpec(code: string): GradeSpec {
  for (let i = 0; i < TONGJI_GRADES.length; i++) {
    if (TONGJI_GRADES[i].code === code) {
      return TONGJI_GRADES[i];
    }
  }
  return TONGJI_GRADES[0];
}

export function computeTongjiGpa(records: GpaRecord[]): GpaSummary {
  let totalCredits = 0;
  let sum5 = 0;
  let sum4 = 0;
  for (let i = 0; i < records.length; i++) {
    const r = records[i];
    if (r.credits <= 0) {
      continue;
    }
    const spec = findGradeSpec(r.gradeCode);
    totalCredits += r.credits;
    sum5 += r.credits * spec.gpa5;
    sum4 += r.credits * spec.gpa4;
  }
  if (totalCredits <= 0) {
    return { totalCredits: 0, gpa5: 0, gpa4: 0 };
  }
  return {
    totalCredits: totalCredits,
    gpa5: sum5 / totalCredits,
    gpa4: sum4 / totalCredits
  };
}

export function planRequiredGpa(
  currentCredits: number,
  currentGpa5: number,
  remainingCredits: number,
  targetGpa5: number
): number {
  if (remainingCredits <= 0) {
    return 0;
  }
  return ((targetGpa5 * (currentCredits + remainingCredits)) - (currentGpa5 * currentCredits)) / remainingCredits;
}
