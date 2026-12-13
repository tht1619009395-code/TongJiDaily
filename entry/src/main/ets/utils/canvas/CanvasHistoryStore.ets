import { fileIo } from '@kit.CoreFileKit';
import { hostContext } from '../../constants/BasicConstants';
import {
  CanvasHistoryAccountItem,
  CanvasHistoryRun,
  CanvasSignOutcome,
  isSignedCanvasStatus,
  statusLabelOf
} from './CanvasModels';

const HISTORY_FILE_NAME: string = 'canvasSignHistory.json';
const MAX_HISTORY_RUNS: number = 50;

function pad2(n: number): string {
  return n < 10 ? `0${n}` : `${n}`;
}

export function formatTimestamp(ts: number): string {
  const d = new Date(ts);
  return `${d.getFullYear()}-${pad2(d.getMonth() + 1)}-${pad2(d.getDate())} ${pad2(d.getHours())}:${pad2(d.getMinutes())}:${pad2(d.getSeconds())}`;
}

export function formatRunSummary(run: CanvasHistoryRun): string {
  const courseTitle = run.courseName !== '' ? `${run.courseName} (${run.course})` : run.course;
  let signedCount = 0;
  const lines: string[] = [];
  for (let i = 0; i < run.accounts.length; i++) {
    const item = run.accounts[i];
    if (isSignedCanvasStatus(item.status)) {
      signedCount++;
    }
    lines.push(`- ${item.name}：${statusLabelOf(item.status)}（${item.message}）`);
  }
  return [
    `同济 Canvas 批量签到汇总`,
    `课程：${courseTitle}`,
    `时间：${formatTimestamp(run.time)}`,
    `结果：${signedCount}/${run.accounts.length} 成功`,
    ...lines
  ].join('\n');
}

export function formatRunDiagnostics(run: CanvasHistoryRun): string {
  const lines: string[] = [
    `[TongJiDaily Canvas Diagnostics]`,
    `time=${formatTimestamp(run.time)}`,
    `courseCode=${run.course}`,
    `courseName=${run.courseName}`
  ];
  for (let i = 0; i < run.accounts.length; i++) {
    const item = run.accounts[i];
    lines.push(`${item.name} | status=${item.status} | http=${item.http} | elapsed=${item.elapsed}ms | msg=${item.message}`);
  }
  return lines.join('\n');
}

class CanvasHistoryStore {
  private loaded: boolean = false;
  private runs: CanvasHistoryRun[] = [];

  private filePath(): string {
    return `${hostContext().filesDir}/${HISTORY_FILE_NAME}`;
  }

  private ensureLoaded(): void {
    if (this.loaded) {
      return;
    }
    this.loaded = true;
    try {
      const path = this.filePath();
      if (!fileIo.accessSync(path)) {
        return;
      }
      const parsed = JSON.parse(fileIo.readTextSync(path)) as CanvasHistoryRun[];
      if (Array.isArray(parsed)) {
        this.runs = parsed;
      }
    } catch (error) {
      console.warn(`CanvasHistoryStore: load failed: ${JSON.stringify(error)}`);
    }
  }

  private persist(): void {
    try {
      const file = fileIo.openSync(
        this.filePath(),
        fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC
      );
      try {
        fileIo.writeSync(file.fd, JSON.stringify(this.runs));
      } finally {
        fileIo.closeSync(file);
      }
    } catch (error) {
      console.error(`CanvasHistoryStore: persist failed: ${JSON.stringify(error)}`);
    }
  }

  listRuns(): CanvasHistoryRun[] {
    this.ensureLoaded();
    return this.runs.slice();
  }

  latestRun(): CanvasHistoryRun | undefined {
    this.ensureLoaded();
    return this.runs.length > 0 ? this.runs[0] : undefined;
  }

  appendFromOutcomes(courseCode: string, courseName: string, outcomes: CanvasSignOutcome[]): CanvasHistoryRun {
    this.ensureLoaded();
    const items: CanvasHistoryAccountItem[] = outcomes.map((o: CanvasSignOutcome): CanvasHistoryAccountItem => ({
      name: o.displayName,
      status: o.status,
      message: o.message,
      http: o.httpStatus,
      elapsed: o.elapsedMs
    }));
    const run: CanvasHistoryRun = {
      id: `run_${Date.now().toString(36)}_${Math.floor(Math.random() * 10000).toString(36)}`,
      time: Date.now(),
      course: courseCode,
      courseName: courseName,
      accounts: items
    };
    this.runs.unshift(run);
    if (this.runs.length > MAX_HISTORY_RUNS) {
      this.runs = this.runs.slice(0, MAX_HISTORY_RUNS);
    }
    this.persist();
    return run;
  }

  deleteRun(runId: string): void {
    this.ensureLoaded();
    this.runs = this.runs.filter((r: CanvasHistoryRun): boolean => r.id !== runId);
    this.persist();
  }

  clearAll(): void {
    this.ensureLoaded();
    this.runs = [];
    this.persist();
  }
}

export default new CanvasHistoryStore();
