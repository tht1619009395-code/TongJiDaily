/**
 * 服务卡片纯类型定义（零 Kit 依赖，专供 FormKit 渲染进程导入）
 */

export const WIDGET_STATUS_ENDED: number = 0;
export const WIDGET_STATUS_ACTIVE: number = 1;
export const WIDGET_STATUS_NEXT: number = 2;
export const WIDGET_STATUS_UPCOMING: number = 3;
export const WIDGET_STATUS_TOMORROW: number = 4;

export interface CardCourseRow {
  name: string;
  location: string;
  teacher: string;
  timeRange: string;
  periodLabel: string;
  color: string;
  status: number;
}

export interface CardExamRow {
  subject: string;
  location: string;
  timeText: string;
  countdown: string;
  urgent: boolean;
}

export interface CardTodoRow {
  title: string;
  subText: string;
  overdue: boolean;
}
