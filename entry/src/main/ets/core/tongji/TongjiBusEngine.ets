/**
 * 同济大学嘉定校区班车与轨交 11/14 号线实时发车倒计时引擎（100% 自研）。
 */
export interface BusLineSpec {
  id: string;
  name: string;
  metroLine: string;
  fare: string;
  stopFromCampus: string;
  stopToCampus: string;
  weekdayFromCampus: string[];
  weekdayToCampus: string[];
  weekendFromCampus: string[];
  weekendToCampus: string[];
}

export interface BusDepartureItem {
  lineId: string;
  lineName: string;
  metroLine: string;
  fare: string;
  boardingStop: string;
  nextTime: string;
  minutesLeft: number;
  endedToday: boolean;
  followingTimes: string[];
  allTimes: string[];
}

export const JIADING_BUS_LINES: BusLineSpec[] = [
  {
    id: 'shuttle_11',
    name: '嘉定校园短驳车',
    metroLine: '11号线',
    fare: '免费/校园卡',
    stopFromCampus: '嘉定校区校门口（曹安公路）',
    stopToCampus: '上海汽车城站 2 号口',
    weekdayFromCampus: [
      '07:15', '07:35', '07:55', '08:20', '09:00', '09:45', '10:30',
      '11:20', '12:00', '12:40', '13:20', '14:10', '15:00', '15:50',
      '16:30', '17:05', '17:30', '18:00', '18:35', '19:15', '20:00', '20:45', '21:20'
    ],
    weekdayToCampus: [
      '07:30', '07:50', '08:15', '08:45', '09:20', '10:05', '10:50',
      '11:40', '12:20', '13:00', '13:45', '14:30', '15:20', '16:10',
      '16:50', '17:25', '17:50', '18:20', '18:55', '19:35', '20:20', '21:05', '21:40'
    ],
    weekendFromCampus: [
      '08:00', '09:00', '10:00', '11:00', '12:00', '13:30',
      '15:00', '16:30', '17:30', '18:30', '19:30', '20:30', '21:20'
    ],
    weekendToCampus: [
      '08:20', '09:20', '10:20', '11:20', '12:20', '13:50',
      '15:20', '16:50', '17:50', '18:50', '19:50', '20:50', '21:40'
    ]
  },
  {
    id: 'jiading_112',
    name: '嘉定 112 路',
    metroLine: '11号线',
    fare: '2元',
    stopFromCampus: '同济大学嘉定校区站',
    stopToCampus: '上海汽车城地铁站',
    weekdayFromCampus: [
      '06:30', '07:00', '07:25', '07:50', '08:15', '08:45', '09:20', '10:00',
      '10:40', '11:20', '12:00', '12:40', '13:20', '14:00', '14:40', '15:20',
      '16:00', '16:40', '17:15', '17:50', '18:30', '19:15', '20:00', '20:50'
    ],
    weekdayToCampus: [
      '06:50', '07:20', '07:45', '08:10', '08:35', '09:05', '09:40', '10:20',
      '11:00', '11:40', '12:20', '13:00', '13:40', '14:20', '15:00', '15:40',
      '16:20', '17:00', '17:35', '18:10', '18:50', '19:35', '20:20', '21:10'
    ],
    weekendFromCampus: [
      '07:00', '07:45', '08:30', '09:15', '10:00', '10:45', '11:30', '12:15',
      '13:00', '13:45', '14:30', '15:15', '16:00', '16:45', '17:30', '18:15',
      '19:00', '19:45', '20:30'
    ],
    weekendToCampus: [
      '07:20', '08:05', '08:50', '09:35', '10:20', '11:05', '11:50', '12:35',
      '13:20', '14:05', '14:50', '15:35', '16:20', '17:05', '17:50', '18:35',
      '19:20', '20:05', '20:50'
    ]
  },
  {
    id: 'jiading_132',
    name: '嘉定 132 路',
    metroLine: '11号线',
    fare: '2元',
    stopFromCampus: '同济大学嘉定校区（曹安公路）',
    stopToCampus: '昌吉东路地铁站（11号线）',
    weekdayFromCampus: [
      '06:45', '07:15', '07:45', '08:15', '08:50', '09:30', '10:15', '11:00',
      '11:45', '12:30', '13:15', '14:00', '14:45', '15:30', '16:15', '17:00',
      '17:40', '18:20', '19:00', '19:45', '20:30'
    ],
    weekdayToCampus: [
      '07:05', '07:35', '08:05', '08:35', '09:10', '09:50', '10:35', '11:20',
      '12:05', '12:50', '13:35', '14:20', '15:05', '15:50', '16:35', '17:20',
      '18:00', '18:40', '19:20', '20:05', '20:50'
    ],
    weekendFromCampus: [
      '07:30', '08:30', '09:30', '10:30', '11:30', '12:30', '13:30',
      '14:30', '15:30', '16:30', '17:30', '18:30', '19:30', '20:30'
    ],
    weekendToCampus: [
      '07:50', '08:50', '09:50', '10:50', '11:50', '12:50', '13:50',
      '14:50', '15:50', '16:50', '17:50', '18:50', '19:50', '20:50'
    ]
  },
  {
    id: 'dz1_express',
    name: '定制 DZ1 专线',
    metroLine: '11号线',
    fare: '2元',
    stopFromCampus: '嘉定校区南门（高峰直达）',
    stopToCampus: '上海汽车城站 3 号口',
    weekdayFromCampus: [
      '07:20', '07:40', '08:00', '08:30', '11:45', '12:15',
      '16:40', '17:10', '17:35', '18:05', '18:35', '19:10', '20:15'
    ],
    weekdayToCampus: [
      '07:35', '07:55', '08:20', '08:50', '12:05', '12:35',
      '17:00', '17:30', '17:55', '18:25', '18:55', '19:30', '20:35'
    ],
    weekendFromCampus: [
      '08:30', '10:00', '12:00', '14:30', '17:00', '18:30', '20:00'
    ],
    weekendToCampus: [
      '08:50', '10:20', '12:20', '14:50', '17:20', '18:50', '20:20'
    ]
  },
  {
    id: 'beian_line',
    name: '北安跨线班车',
    metroLine: '14号线',
    fare: '4元',
    stopFromCampus: '曹安公路同济大学站',
    stopToCampus: '嘉怡路地铁站（14号线）',
    weekdayFromCampus: [
      '06:40', '07:10', '07:40', '08:10', '08:50', '09:30', '10:15', '11:00',
      '11:45', '12:30', '13:15', '14:00', '14:45', '15:30', '16:15', '16:55',
      '17:35', '18:15', '19:00', '19:45', '20:30', '21:15'
    ],
    weekdayToCampus: [
      '07:00', '07:30', '08:00', '08:30', '09:10', '09:50', '10:35', '11:20',
      '12:05', '12:50', '13:35', '14:20', '15:05', '15:50', '16:35', '17:15',
      '17:55', '18:35', '19:20', '20:05', '20:50', '21:35'
    ],
    weekendFromCampus: [
      '07:00', '07:50', '08:40', '09:30', '10:20', '11:10', '12:00', '12:50',
      '13:40', '14:30', '15:20', '16:10', '17:00', '17:50', '18:40', '19:30', '20:20'
    ],
    weekendToCampus: [
      '07:20', '08:10', '09:00', '09:50', '10:40', '11:30', '12:20', '13:10',
      '14:00', '14:50', '15:40', '16:30', '17:20', '18:10', '19:00', '19:50', '20:40'
    ]
  }
];

function hhmmToMin(t: string): number {
  const parts = t.split(':');
  return (Number.parseInt(parts[0] || '0', 10) * 60) + Number.parseInt(parts[1] || '0', 10);
}

export function queryUpcomingBuses(
  nowMinutes: number,
  isWeekend: boolean,
  fromCampus: boolean,
  metroFilter: string = '全部'
): BusDepartureItem[] {
  const out: BusDepartureItem[] = [];
  for (let i = 0; i < JIADING_BUS_LINES.length; i++) {
    const line = JIADING_BUS_LINES[i];
    if (metroFilter !== '全部' && line.metroLine !== metroFilter) {
      continue;
    }
    const schedule = isWeekend
      ? (fromCampus ? line.weekendFromCampus : line.weekendToCampus)
      : (fromCampus ? line.weekdayFromCampus : line.weekdayToCampus);
    const stop = fromCampus ? line.stopFromCampus : line.stopToCampus;

    const upcoming: string[] = [];
    for (let k = 0; k < schedule.length; k++) {
      if (hhmmToMin(schedule[k]) >= nowMinutes) {
        upcoming.push(schedule[k]);
      }
    }
    if (upcoming.length === 0) {
      out.push({
        lineId: line.id,
        lineName: line.name,
        metroLine: line.metroLine,
        fare: line.fare,
        boardingStop: stop,
        nextTime: '今日已结束',
        minutesLeft: -1,
        endedToday: true,
        followingTimes: [],
        allTimes: schedule
      });
    } else {
      const nextT = upcoming[0];
      out.push({
        lineId: line.id,
        lineName: line.name,
        metroLine: line.metroLine,
        fare: line.fare,
        boardingStop: stop,
        nextTime: nextT,
        minutesLeft: Math.max(0, hhmmToMin(nextT) - nowMinutes),
        endedToday: false,
        followingTimes: upcoming.slice(1, 4),
        allTimes: schedule
      });
    }
  }
  out.sort((a, b) => {
    if (a.endedToday !== b.endedToday) {
      return a.endedToday ? 1 : -1;
    }
    return a.minutesLeft - b.minutesLeft;
  });
  return out;
}
