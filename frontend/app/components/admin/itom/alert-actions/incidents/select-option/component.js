import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
export default class AdminItomAlertActionsSelectOptionComponent extends Component {
  @service intl;

  get defaultSelectedValue() {
    let id = this.args.model.actions[this.args.fieldName];
    return this.args.ticketFormField.choices.find((ele) => {
      return ele.id === id;
    });
  }

  @action
  onUpdateValue(newValueObj){
    this.args.model.actions[this.args.fieldName] = newValueObj?.id || null;
  }

}
