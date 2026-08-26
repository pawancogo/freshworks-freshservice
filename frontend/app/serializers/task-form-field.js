import { isPresent } from '@ember/utils';
import { inject as service } from '@ember/service';

import FormFieldSerializer from 'ember-dynamic-form/serializers/field';

export default class TaskFormFieldSerializer extends FormFieldSerializer {
  @service currentAccount;
  @service('module-fields') moduleFieldsService;

  // extend this serializer
  moduleName = '';

  get moduleTaskFields() {
    return `${this.moduleName}_task_fields`;
  }

  normalizeQueryResponse(store, primaryModelClass, payload) {
    /*
        Skipping the WS field from UI instead of BE as WS field is required in the api as its consumed by
        field configuration page for retaining the WS field position
    */
    if(this.currentAccount.isSingleWsMode) {
        payload[this.moduleTaskFields] = payload[this.moduleTaskFields].filter(field => field.name !== 'workspace_id');
    }

    this.moduleFieldsService.setModuleFormFieldsMeta(`${this.moduleName}Task`, payload.meta);

    payload[this.moduleTaskFields].forEach((field) => {
        field.custom = !field.default;
        // There are chances of having same id's for multiple choices. So creating a composite id.
        if (isPresent(field.choices)) {
          field.choices_hash = {};
          field.choices.forEach(function(choice) {
            field.choices_hash[choice.id] = choice.translated_value;
            choice.value = (field.default && choice.translated_value) ? choice.translated_value : choice.value;
            choice._id = choice.id;
            // choice.id = `${field.name}-${choice.id}`;
          });
        }
    });
    return super.normalizeQueryResponse(...arguments);
  }
}
