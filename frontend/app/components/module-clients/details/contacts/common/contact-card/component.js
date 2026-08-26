import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';

export default class ContactCardComponent extends Component {

  @tracked disableAddAction = false;

  @action
  handleRemove(id) {
    if (this.args.removeCallback) {
      this.args.removeCallback(id);
    }
  }

  @action
  disableActionAfterAdd() {
    if (this.args.allowAddAction) {
      this.disableAddAction = true;
    }
  }
}
