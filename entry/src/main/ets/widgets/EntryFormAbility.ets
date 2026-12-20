import { Want } from '@kit.AbilityKit';
import { formBindingData, FormExtensionAbility, formInfo, formProvider } from '@kit.FormKit';
import LocalStore from '../core/storage/LocalStore';
import {
  buildExamWidgetPayload,
  buildScheduleWidgetPayload,
  buildTodoWidgetPayload,
  findFormRecord,
  FORM_NAME_EXAM,
  FORM_NAME_SCHEDULE,
  FORM_NAME_TODO,
  registerForm,
  setFormActiveTab,
  unregisterForm
} from '../core/system/FormBridge';

interface WidgetMessagePayload {
  action?: string;
  tab?: number;
}

/**
 * 同济绳网 V2.0.0 原生 FormExtensionAbility（桌面 & 负一屏服务卡片）
 */
export default class EntryFormAbility extends FormExtensionAbility {
  private buildDataForForm(formName: string, dimension: number, activeTab: number): formBindingData.FormBindingData {
    if (formName === FORM_NAME_EXAM) {
      return formBindingData.createFormBindingData(buildExamWidgetPayload());
    }
    if (formName === FORM_NAME_TODO) {
      return formBindingData.createFormBindingData(buildTodoWidgetPayload());
    }
    return formBindingData.createFormBindingData(buildScheduleWidgetPayload(dimension, activeTab));
  }

  onAddForm(want: Want): formBindingData.FormBindingData {
    LocalStore.init(this.context);
    const params = want.parameters ?? {};
    const formId = String(params[formInfo.FormParam.IDENTITY_KEY] ?? '');
    const formName = String(params[formInfo.FormParam.NAME_KEY] ?? FORM_NAME_SCHEDULE);
    const rawDim = Number(params[formInfo.FormParam.DIMENSION_KEY] ?? formInfo.FormDimension.Dimension_2_4);
    const dimension = Number.isNaN(rawDim) || rawDim <= 0 ? formInfo.FormDimension.Dimension_2_4 : rawDim;
    const rawLoc = Number(params['ohos.extra.param.key.form_location'] ?? 0);
    const location = Number.isNaN(rawLoc) ? 0 : rawLoc;

    if (formId !== '') {
      registerForm(formId, formName, dimension, location);
    }
    return this.buildDataForForm(formName, dimension, 0);
  }

  onUpdateForm(formId: string): void {
    LocalStore.init(this.context);
    const rec = findFormRecord(formId);
    const formName = rec ? rec.formName : FORM_NAME_SCHEDULE;
    const dimension = rec ? rec.dimension : formInfo.FormDimension.Dimension_2_4;
    const activeTab = rec ? rec.activeTab : 0;
    const data = this.buildDataForForm(formName, dimension, activeTab);
    formProvider.updateForm(formId, data).catch((err: Error) => {
      console.error(`EntryFormAbility: onUpdateForm failed: ${JSON.stringify(err)}`);
    });
  }

  onFormEvent(formId: string, message: string): void {
    LocalStore.init(this.context);
    let parsed: WidgetMessagePayload = {};
    try {
      parsed = JSON.parse(message) as WidgetMessagePayload;
    } catch (_e) {
      parsed = {};
    }
    let rec = findFormRecord(formId);
    if (parsed.action === 'switchTab' && parsed.tab !== undefined) {
      const updated = setFormActiveTab(formId, parsed.tab);
      if (updated !== undefined) {
        rec = updated;
      }
    }
    const formName = rec ? rec.formName : FORM_NAME_SCHEDULE;
    const dimension = rec ? rec.dimension : formInfo.FormDimension.Dimension_2_4;
    const activeTab = parsed.action === 'switchTab' && parsed.tab !== undefined
      ? (parsed.tab === 1 ? 1 : 0)
      : (rec ? rec.activeTab : 0);
    const data = this.buildDataForForm(formName, dimension, activeTab);
    formProvider.updateForm(formId, data).catch((err: Error) => {
      console.error(`EntryFormAbility: onFormEvent update failed: ${JSON.stringify(err)}`);
    });
  }

  onRemoveForm(formId: string): void {
    LocalStore.init(this.context);
    unregisterForm(formId);
  }

  onAcquireFormState(_want: Want): formInfo.FormState {
    return formInfo.FormState.READY;
  }
}
