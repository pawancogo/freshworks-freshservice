import Component from "@glimmer/component";
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

import { FROALA_TOOLBAR_OPTIONS_PLACEHOLDERS } from 'freshservice/constants/froala-editor/default';

export default class AdminItomAlertActionsIncidentsNoteComponent extends Component {

  @service intl;
  @service currentAccount;
  
  get noteFieldOptions() {
    const froalaConfig = FROALA_TOOLBAR_OPTIONS_PLACEHOLDERS.fieldOptions
    return {
      ...froalaConfig,
      richText: true,
      renderInPlace: true,
      placeholderText: this.intl.t("fs.ams.rules.form.label_for_note")
    }
  }

  @action
  onUpdateNote(fieldObject, fieldName, safeString) {
    this.args.model.actions[fieldName] = safeString.toString();
  }

}
