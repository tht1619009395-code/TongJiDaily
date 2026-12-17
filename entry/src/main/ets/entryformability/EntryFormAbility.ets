import { Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { formBindingData, FormExtensionAbility, formInfo, formProvider } from '@kit.FormKit';
import * as ScheduleStorage from '../utils/ScheduleStorage';
import { examAttribute } from '../utils/ExamStorage';
import examManager from '../utils/ExamManager';
import * as ExamStorage from '../utils/ExamStorage';
import UnifiedPreferences from '../utils/UnifyPreference';
import { i18n } from '@kit.LocalizationKit';
import * as TodoStorage from '../utils/TodoStorage';
import { TodoCardItem } from '../todo_info/viewmodel/TodoCardItem';
import {
  buildLiveScheduleCardPayload,
  EXAM_FORM_NAME,
  getFormRecord,
  removeFormRecord,
  SCHEDULE_FORM_NAME,
  TODO_FORM_NAME,
  updateFormActiveTab,
  updateFormDimension,
  updateFormLocation,
  upsertFormRecord
} from '../utils/FormCardManager';

const TAG: string = 'EntryFormAbility';
const DOMAIN_NUMBER: number = 0xFF00;

interface OtherFormData {
  title: ResourceStr;
  count: number;
  examInfo: examAttribute[];
  todoList: TodoCardItem[];
  lastRefresh: string;
  currentTime: number;
}

interface CardEventPayload {
  msgTest?: string;
  action?: string;
  tab?: number;
}

function buildNonScheduleFormData(refreshType: number): OtherFormData {
  const now = new Date();
  const nowMs = now.getTime();
  let is24Hour = true;
  try {
    is24Hour = i18n.System.is24HourClock();
  } catch (_e) {
    is24Hour = true;
  }
  const lastRefresh = '上次刷新: ' + now.toLocaleString('zh-cn', {
    month: 'short',
    day: 'numeric',
    hour: '2-digit',
    minute: 'numeric',
    hourCycle: is24Hour ? 'h23' : 'h12'
  });

  if (refreshType === 2) {
    const unfinished = TodoStorage.getUnfinished();
    unfinished.sort((a, b) => TodoStorage.getEffectiveTime(a.item) - TodoStorage.getEffectiveTime(b.item));
    const todoList: TodoCardItem[] = unfinished.map((entry: TodoStorage.IndexedTodoItem): TodoCardItem => {
      const item = entry.item;
      return {
        text: (item.course ? item.course + '：' : '') + item.text,
        timeDesc: TodoStorage.todoTimeDescription(item, 'DDL'),
        overdue: TodoStorage.getEffectiveTime(item) <= nowMs,
        priority: item.priority ?? 0,
        isAssignment: item.type === TodoStorage.TodoType.Assignment,
        done: item.done
      } as TodoCardItem;
    });
    return {
      title: $r('app.string.todo_card_title'),
      count: todoList.length,
      examInfo: [],
      todoList: todoList,
      lastRefresh: lastRefresh,
      currentTime: nowMs
    };
  }

  examManager.readStoredExam();
  const examInfo = examManager.allExamInfo.filter(item => nowMs <= item.endTimeStamp);
  return {
    title: $r('app.string.exam_detail'),
    count: examInfo.length,
    examInfo: examInfo,
    todoList: [],
    lastRefresh: lastRefresh,
    currentTime: nowMs
  };
}

export default class EntryFormAbility extends FormExtensionAbility {
  private reloadStorages(): void {
    UnifiedPreferences.init(this.context);
    // 服务卡片运行在独立进程，必须强制重新读盘，避免使用陈旧内存缓存
    ScheduleStorage.init(this.context, true);
    ExamStorage.init(this.context, true);
    TodoStorage.init(this.context, true);
  }

  private pushScheduleForm(formId: string, dimension?: number, activeTab?: number, location?: number): void {
    const record = getFormRecord(this.context, formId);
    const dim = dimension ?? record?.dimension ?? formInfo.FormDimension.Dimension_2_4;
    const tab = activeTab ?? record?.activeTab ?? 0;
    const loc = location ?? record?.location ?? 0;
    const payload = buildLiveScheduleCardPayload(dim, tab, loc);
    formProvider.updateForm(formId, formBindingData.createFormBindingData(payload)).then(() => {
      hilog.info(DOMAIN_NUMBER, TAG, `FormAbility updateForm(${formId}) schedule success.`);
    }).catch((error: Error) => {
      hilog.error(DOMAIN_NUMBER, TAG, `Operation updateForm failed. Cause: ${JSON.stringify(error)}`);
    });
  }

  onAddForm(want: Want): formBindingData.FormBindingData {
    this.reloadStorages();
    const params = want.parameters;
    const formName: string = params && params[formInfo.FormParam.NAME_KEY]
      ? String(params[formInfo.FormParam.NAME_KEY])
      : SCHEDULE_FORM_NAME;
    const formId: string = params && params[formInfo.FormParam.IDENTITY_KEY]
      ? String(params[formInfo.FormParam.IDENTITY_KEY])
      : '';
    const dimension: number = params && params[formInfo.FormParam.DIMENSION_KEY] !== undefined
      ? Number(params[formInfo.FormParam.DIMENSION_KEY])
      : formInfo.FormDimension.Dimension_2_4;
    const location: number = params && params[formInfo.FormParam.FORM_LOCATION_KEY] !== undefined
      ? Number(params[formInfo.FormParam.FORM_LOCATION_KEY])
      : 0;

    let formType: number = 1;
    if (formName === SCHEDULE_FORM_NAME) {
      formType = 0;
    } else if (formName === TODO_FORM_NAME) {
      formType = 2;
    }

    if (formId !== '') {
      UnifiedPreferences.putSync('CardType_id' + formId, formType);
      upsertFormRecord(this.context, formId, formName, dimension, location);
    }

    if (formType === 0) {
      const payload = buildLiveScheduleCardPayload(dimension, 0, location);
      return formBindingData.createFormBindingData(payload);
    }
    return formBindingData.createFormBindingData(buildNonScheduleFormData(formType));
  }

  onCastToNormalForm(_formId: string): void {
    // Normal form lifecycle hook
  }

  onUpdateForm(formId: string): void {
    this.reloadStorages();
    const record = getFormRecord(this.context, formId);
    let formType: number = UnifiedPreferences.getNumberSync('CardType_id' + formId, -1);
    if (formType === -1 && record !== undefined) {
      if (record.formName === SCHEDULE_FORM_NAME) {
        formType = 0;
      } else if (record.formName === TODO_FORM_NAME) {
        formType = 2;
      } else if (record.formName === EXAM_FORM_NAME) {
        formType = 1;
      }
    }

    if (formType === 0) {
      this.pushScheduleForm(formId);
    } else if (formType === 1 || formType === 2) {
      const formData = buildNonScheduleFormData(formType);
      formProvider.updateForm(formId, formBindingData.createFormBindingData(formData)).then(() => {
        hilog.info(DOMAIN_NUMBER, TAG, `FormAbility updateForm(${formId}) success.`);
      }).catch((error: Error) => {
        hilog.error(DOMAIN_NUMBER, TAG, `Operation updateForm failed. Cause: ${JSON.stringify(error)}`);
      });
    }
  }

  onFormEvent(formId: string, message: string): void {
    hilog.info(DOMAIN_NUMBER, TAG, `FormAbility onFormEvent, formId = ${formId}, message: ${message}`);
    this.reloadStorages();

    let parsed: CardEventPayload = {};
    try {
      parsed = JSON.parse(message) as CardEventPayload;
    } catch (_e) {
      parsed = {};
    }

    // 交互切换今日 / 明日标签（2×2 小卡或支持切换的卡片）
    if (parsed.action === 'switchTab') {
      const nextTab = parsed.tab === 1 ? 1 : 0;
      const updated = updateFormActiveTab(this.context, formId, nextTab);
      if (updated === undefined) {
        upsertFormRecord(this.context, formId, SCHEDULE_FORM_NAME, formInfo.FormDimension.Dimension_2_2, 0);
        updateFormActiveTab(this.context, formId, nextTab);
      }
      this.pushScheduleForm(formId, undefined, nextTab, undefined);
      return;
    }

    const eventSource: string = parsed.msgTest ?? '';
    if (eventSource === 'schedule' || parsed.action === 'refreshSchedule') {
      if (getFormRecord(this.context, formId) === undefined) {
        upsertFormRecord(this.context, formId, SCHEDULE_FORM_NAME, formInfo.FormDimension.Dimension_2_4, 0);
      }
      this.pushScheduleForm(formId);
      return;
    }

    const refreshType: number = eventSource === 'todo' ? 2 : 1;
    const formData = buildNonScheduleFormData(refreshType);
    formProvider.updateForm(formId, formBindingData.createFormBindingData(formData)).then(() => {
      hilog.info(DOMAIN_NUMBER, TAG, 'FormAbility updateForm success.');
    }).catch((error: Error) => {
      hilog.error(DOMAIN_NUMBER, TAG, `Operation updateForm failed. Cause: ${JSON.stringify(error)}`);
    });
  }

  onSizeChanged(formId: string, newDimension: formInfo.FormDimension, _newRect: formInfo.Rect): void {
    this.reloadStorages();
    const record = updateFormDimension(this.context, formId, Number(newDimension));
    if (record === undefined || record.formName === SCHEDULE_FORM_NAME) {
      if (record === undefined) {
        upsertFormRecord(this.context, formId, SCHEDULE_FORM_NAME, Number(newDimension), 0);
      }
      this.pushScheduleForm(formId, Number(newDimension), undefined, undefined);
    }
  }

  onFormLocationChanged(formId: string, newFormLocation: formInfo.FormLocation): void {
    this.reloadStorages();
    const record = updateFormLocation(this.context, formId, Number(newFormLocation));
    if (record !== undefined && record.formName === SCHEDULE_FORM_NAME) {
      this.pushScheduleForm(formId, record.dimension, record.activeTab, Number(newFormLocation));
    }
  }

  onRemoveForm(formId: string): void {
    UnifiedPreferences.init(this.context);
    UnifiedPreferences.deleteSync('CardType_id' + formId);
    removeFormRecord(this.context, formId);
  }

  onAcquireFormState(_want: Want): formInfo.FormState {
    return formInfo.FormState.READY;
  }
}
