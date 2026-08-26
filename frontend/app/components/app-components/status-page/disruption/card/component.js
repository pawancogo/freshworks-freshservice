import Component from '@glimmer/component';
import { action } from '@ember/object';

export default class DisruptionCardComponent extends Component {
  
  @action
  onDisruptionKeyDown(event) {
    if (event.key === 'Enter') {
      this.args.onDisruptionSelect(this.args.disruption.item);
    }
  }
}