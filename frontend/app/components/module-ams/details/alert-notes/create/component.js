import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { inject as service } from '@ember/service';
import { action } from "@ember/object";
import { task } from 'ember-concurrency';

import { FROALA_TOOLBAR_OPTIONS_DEFAULT } from 'freshservice/constants/froala-editor/default';

import { ALERT_RESOLVED } from 'freshservice/constants/ams/common';

export default class ModuleAmsDetailsAlertNotesCreateComponent extends Component {

  @service store;
  @service intl;
  @service flashMessages;
  @service fetch;

  @tracked modelScheme = this.args.model;
  @tracked isAddEditBtnDisabled = true;

  @tracked showError = false;

  constructor() {
    super(...arguments);
    this.cloneModel.perform();
  }

  get disableResolve() {
    return this.args.alert.state === ALERT_RESOLVED;
  }

  @(task(function* () {
    this.modelScheme = yield this.args.model.copy();
  }).drop()) cloneModel;

  get noteFieldOptions() {
    return {
      richText: true,
      ...FROALA_TOOLBAR_OPTIONS_DEFAULT.fieldOptions,
      placeholderText: this.intl.t("fs.ams.rules.form.label_for_note"),
      renderInPlace: true
    }
  }

  onSuccess(message) {
    this.args.closeNoteModal?.(true);
    this.flashMessages.success(this.intl.t(`fs.ams.notes.${message}`));
  }
  onFailure() {
    this.isAddEditBtnDisabled = false;
    this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
  }

  setAlertNoteDescription() {
    this.args.model.description = this.modelScheme.description;
  }

  isValidDescription() {
    return this.modelScheme.description?.trim().length > 0;
  }

  @action
  createAlertNote(alertId) {
    let isValid = this.isValidDescription();
    if (!this.isAddEditBtnDisabled && isValid) {
      this.showError = false;
      this.isAddEditBtnDisabled = true;
      this.setAlertNoteDescription();
      this.args.model.save({
        adapterOptions: {
          alert_id: alertId,
          mode: 'create',
        }
      }).then(() => {
        this.onSuccess('add_note_success', alertId);
      }).catch((e) => {
        this.onFailure(e);
      })
    }
    if(!isValid) this.showError = true;
  }

  @action
  createAndResolveAlertNote(alertId) {
    let isValid = this.isValidDescription();
    if (!this.isAddEditBtnDisabled && isValid) {
      this.isAddEditBtnDisabled = true;
      this.setAlertNoteDescription();
      this.args.model.save({
        adapterOptions: {
          alert_id: alertId,
          mode: 'create_and_resolve',
        }
      }).then(() => {
        this.args.alert.reload();
        this.onSuccess('add_note_success', alertId);
      }).catch((e) => {
        this.onFailure(e);
      })
    }
    if(!isValid) this.showError = true;
  }

  @action
  editAlertNote(alertId) {
    let isValid = this.isValidDescription();
    if (!this.isAddEditBtnDisabled && isValid) {
      this.isAddEditBtnDisabled = true;
      this.setAlertNoteDescription();
      this.args.model.save({
        adapterOptions: {
          alert_id: alertId,
        }
      }).then(() => {
        this.onSuccess('edit_note_success', alertId);
      }).catch((e) => {
        this.onFailure(e);
      });
    }
    if(!isValid) this.showError = true;
  }

  @action
  onUpdateDesc(fieldObject, fieldName, safeString) {
    this.modelScheme[fieldName] = safeString.toString();
    if(this.isValidDescription()) this.showError = false;
    if(this.modelScheme[fieldName] === this.args.model[fieldName]){
      this.isAddEditBtnDisabled = true;
    } else {
      this.isAddEditBtnDisabled = false;
    }
  }

}
