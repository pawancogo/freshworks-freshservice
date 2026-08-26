import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';

export default class AdminItomAlertActionsIncidentsSubjectComponent extends Component {
  @service currentAccount;
  
  @tracked showInputElement = false;

  get isShowInputElement() {
    return this.showInputElement || !this.fieldValueAsModel;
  }

  get fieldValueAsModel() {
    return this.args.model.actions.subject ? [{ value: this.args.model.actions.subject }] : null;
  }

  @action
  onUpdateSubject(fieldName, newValue) {
    this.showInputElement = !newValue[0];
    this.args.model.actions[fieldName] = newValue[0] || '';
  }

  @action
  onUpdateSubjectWithPlaceholder(_, fieldName, value) {
    this.args.model.actions[fieldName] = value;
  }

  @action
  onEditSubject() {
    this.showInputElement = true;
  }
}
