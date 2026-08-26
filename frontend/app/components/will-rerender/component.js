import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

const NORMAL_KEY_TARGETS = ['input', 'button', 'textarea'];

export default class WillRerenderComponent extends Component {
  @service('gateway') gatewayService;

  get reloadComponent() {
    document.addEventListener('keydown', this.verifyKeyEvent, true);
    return this.gatewayService.refreshComponent;
  }

  @action
  verifyKeyEvent(event) {
    if(!NORMAL_KEY_TARGETS.includes(event.target.tagName.toLowerCase()) || event.keyCode === 9) {
      document.getElementsByTagName('body')[0].classList.add('keyboard-user');
      document.removeEventListener('keydown', this.verifyKeyEvent, true);
      document.addEventListener('mousedown', this.verifyMouseEvent, true);
    }
  }

  @action
  verifyMouseEvent() {
    document.getElementsByTagName('body')[0].classList.remove('keyboard-user');
    document.addEventListener('keydown', this.verifyKeyEvent, true);
    document.removeEventListener('mousedown', this.verifyMouseEvent, true);
  }
}
