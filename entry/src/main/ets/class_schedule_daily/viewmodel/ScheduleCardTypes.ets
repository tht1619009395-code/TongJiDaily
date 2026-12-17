/**
 * 纯数据结构定义（不含任何非卡片 Kit 依赖），供 Class_schedule_dailyCard 卡片页面直接导入。
 */
export const CARD_DIM_2X2: number = 2;
export const CARD_DIM_2X4: number = 3;
export const CARD_DIM_4X4: number = 4;

export const STATUS_ENDED: number = 0;
export const STATUS_IN_SESSION: number = 1;
export const STATUS_NEXT: number = 2;
export const STATUS_UPCOMING: number = 3;
export const STATUS_TOMORROW: number = 4;

export interface ScheduleCardCourseItem {
  name: string;
  location: string;
  teacher: string;
  timeRange: string;
  periodLabel: string;
  color: string;
  status: number;
}
